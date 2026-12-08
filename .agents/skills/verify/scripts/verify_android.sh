#!/usr/bin/env bash
set -euo pipefail

export ANDROID_HOME="${ANDROID_HOME:-$HOME/Android/Sdk}"
export ANDROID_SDK_ROOT="$ANDROID_HOME"
export ANDROID_AVD_HOME="${ANDROID_AVD_HOME:-$HOME/.config/.android/avd}"
export JAVA_HOME="${JAVA_HOME:-/usr}"
export PATH="$HOME/.pub-cache/bin:$ANDROID_HOME/cmdline-tools/latest/bin:$ANDROID_HOME/platform-tools:$ANDROID_HOME/emulator:$PATH"

AVD_NAME="${AUTO_ATTENDANCE_AVD:-auto_attendance_test}"

usage() {
  echo "Usage: $0 <launch|doctor|drive|cleanup> <run-id> [patrol-target]" >&2
  exit 2
}

[ $# -ge 2 ] || usage
CMD="$1"
RUN_ID="$2"
TARGET="${3:-patrol_test/app_smoke_test.dart}"

ENV_FILE="/tmp/auto-attendance-verify-${RUN_ID}.env"
EMU_LOG="/tmp/auto-attendance-verify-${RUN_ID}-emulator.log"
ARTIFACT_DIR="build/verify-artifacts/${RUN_ID}"

cmd_launch() {
  if [ -f "$ENV_FILE" ]; then
    echo "ERROR: run $RUN_ID already has state at $ENV_FILE. Run cleanup first." >&2
    exit 1
  fi

  EXISTING="$(adb devices | awk 'NR>1 && $2=="device" {print $1}')"
  if [ -n "$EXISTING" ]; then
    echo "ERROR: refusing to launch while another device is attached: $EXISTING" >&2
    exit 1
  fi

  if ! emulator -list-avds | grep -qx "$AVD_NAME"; then
    echo "ERROR: AVD '$AVD_NAME' not found in $ANDROID_AVD_HOME" >&2
    exit 1
  fi

  emulator -avd "$AVD_NAME" \
    -no-window \
    -no-audio \
    -no-boot-anim \
    -gpu swiftshader_indirect \
    -no-snapshot-save >"$EMU_LOG" 2>&1 &
  EMU_PID=$!

  SERIAL=""
  BOOTED=""
  for _ in $(seq 1 90); do
    if ! kill -0 "$EMU_PID" 2>/dev/null; then
      echo "ERROR: emulator exited early. Tail of $EMU_LOG:" >&2
      tail -n 25 "$EMU_LOG" >&2 || true
      exit 1
    fi
    SERIAL="$(adb devices | awk 'NR>1 && $2=="device" {print $1; exit}')"
    if [ -n "$SERIAL" ]; then
      BOOTED="$(adb -s "$SERIAL" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
      if [ "$BOOTED" = "1" ]; then
        break
      fi
    fi
    sleep 2
  done

  if [ "$BOOTED" != "1" ] || [ -z "$SERIAL" ]; then
    kill "$EMU_PID" 2>/dev/null || true
    echo "ERROR: emulator failed to finish booting within timeout" >&2
    exit 1
  fi

  cat >"$ENV_FILE" <<EOF
EMU_PID=$EMU_PID
SERIAL=$SERIAL
AVD_NAME=$AVD_NAME
EOF
  echo "LAUNCHED run=$RUN_ID serial=$SERIAL pid=$EMU_PID avd=$AVD_NAME"
}

cmd_doctor() {
  for bin in adb emulator patrol flutter; do
    if ! command -v "$bin" >/dev/null 2>&1; then
      echo "ERROR: missing required command: $bin" >&2
      exit 1
    fi
  done

  if [ ! -f "$ENV_FILE" ]; then
    echo "ERROR: no active run state at $ENV_FILE" >&2
    exit 1
  fi
  # shellcheck disable=SC1090
  source "$ENV_FILE"

  if ! kill -0 "$EMU_PID" 2>/dev/null; then
    echo "ERROR: emulator pid $EMU_PID is not running" >&2
    exit 1
  fi

  STATE="$(adb -s "$SERIAL" get-state 2>/dev/null || true)"
  BOOTED="$(adb -s "$SERIAL" shell getprop sys.boot_completed 2>/dev/null | tr -d '\r' || true)"
  if [ "$STATE" != "device" ] || [ "$BOOTED" != "1" ]; then
    echo "ERROR: device $SERIAL not ready (state=$STATE boot_completed=$BOOTED)" >&2
    exit 1
  fi

  echo "DOCTOR_OK run=$RUN_ID serial=$SERIAL pid=$EMU_PID android_home=$ANDROID_HOME java_home=$JAVA_HOME"
}

cmd_drive() {
  cmd_doctor >/dev/null
  # shellcheck disable=SC1090
  source "$ENV_FILE"

  mkdir -p "$ARTIFACT_DIR"
  set +e
  patrol test \
    --device "$SERIAL" \
    --flavor development \
    --target "$TARGET" 2>&1 | tee "$ARTIFACT_DIR/patrol.log"
  PATROL_EXIT=${PIPESTATUS[0]}
  set -e

  adb -s "$SERIAL" exec-out screencap -p >"$ARTIFACT_DIR/screen.png" || true
  REPORT_SRC="build/app/reports/androidTests/connected/debug/flavors/development"
  if [ -d "$REPORT_SRC" ]; then
    rm -rf "$ARTIFACT_DIR/androidTests"
    cp -r "$REPORT_SRC" "$ARTIFACT_DIR/androidTests"
  fi

  echo "DRIVE_DONE run=$RUN_ID exit=$PATROL_EXIT artifacts=$ARTIFACT_DIR"
  exit "$PATROL_EXIT"
}

cmd_cleanup() {
  if [ -f "$ENV_FILE" ]; then
    # shellcheck disable=SC1090
    source "$ENV_FILE"
    if [ -n "${SERIAL:-}" ]; then
      adb -s "$SERIAL" emu kill >/dev/null 2>&1 || true
    fi
    if [ -n "${EMU_PID:-}" ] && kill -0 "$EMU_PID" 2>/dev/null; then
      kill "$EMU_PID" >/dev/null 2>&1 || true
      for _ in $(seq 1 15); do
        kill -0 "$EMU_PID" 2>/dev/null || break
        sleep 1
      done
    fi
    rm -f "$ENV_FILE"
  fi
  rm -f "$EMU_LOG"
  echo "CLEANUP_OK run=$RUN_ID artifacts_preserved=$ARTIFACT_DIR"
}

case "$CMD" in
  launch) cmd_launch ;;
  doctor) cmd_doctor ;;
  drive) cmd_drive ;;
  cleanup) cmd_cleanup ;;
  *) usage ;;
esac
