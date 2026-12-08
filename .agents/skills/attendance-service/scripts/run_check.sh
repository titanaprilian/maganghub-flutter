#!/usr/bin/env bash
set -euo pipefail

SKILL_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TLA_JAR="${TLA2TOOLS_JAR:-}"
if [ -z "$TLA_JAR" ] && command -v mise >/dev/null 2>&1; then
  TLA_JAR="$(mise which tla2tools.jar 2>/dev/null || true)"
fi
if [ -z "$TLA_JAR" ]; then
  TLA_JAR="$(find "$HOME/.local/share/mise/installs" -maxdepth 3 -name "tla2tools*.jar" 2>/dev/null | head -n 1 || true)"
fi
META_DIR="/tmp/tlc-attendance-service"

if [ -z "$TLA_JAR" ] || [ ! -f "$TLA_JAR" ]; then
  echo "ERROR: tla2tools.jar not found (set TLA2TOOLS_JAR)" >&2
  exit 1
fi

echo "=== 1. TLC model check (AttendanceService.tla) ==="
rm -rf "$META_DIR"
java -XX:+UseParallelGC -cp "$TLA_JAR" tlc2.TLC \
  -metadir "$META_DIR" \
  -config "$SKILL_DIR/model/AttendanceService.cfg" \
  "$SKILL_DIR/model/AttendanceService.tla"

echo "=== 2. Real-code exhaustive sequence check (AttendanceService) ==="
flutter test "$SKILL_DIR/scripts/conformance_test.dart"
