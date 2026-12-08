---
name: verify
description: Drive the auto_attendance Flutter Android app on a headless Android emulator using Patrol and fake data sources, capture screenshots and test reports as proof, and clean up the emulator. Use when proving UI, flavor, or end-to-end changes work in maganghub-flutter.
---

# Verify auto_attendance

Run the real `development` flavor of `auto_attendance` on an Android emulator with Patrol. Never call a real attendance endpoint during verification; the `development` flavor and `patrol_test/` suite use `FakeAttendanceApiClient` and `FakeClock` only.

Read [features/README.md](features/README.md) before driving a feature.

## Launch

Start an isolated headless emulator run with a unique `RUN_ID` (for example `run-$(date +%s)`):

```bash
.agents/skills/verify/scripts/verify_android.sh launch "$RUN_ID"
```

The script refuses to start if another Android device is already attached to `adb` so it never collides with an interactive session. It boots the `auto_attendance_test` AVD (`system-images;android-35;google_apis;x86_64`) with `-no-window -no-audio -no-boot-anim -gpu swiftshader_indirect -no-snapshot-save`, writes the emulator PID and serial to `/tmp/auto-attendance-verify-$RUN_ID.env`, and waits until `adb shell getprop sys.boot_completed` returns `1`.

## Doctor

Run the read-only health check before driving tests or whenever a run behaves unexpectedly:

```bash
.agents/skills/verify/scripts/verify_android.sh doctor "$RUN_ID"
```

Doctor checks:

- `ANDROID_HOME`, `ANDROID_AVD_HOME`, `JAVA_HOME`, `patrol`, `adb`, and `emulator` are resolved.
- The emulator PID recorded in `/tmp/auto-attendance-verify-$RUN_ID.env` is alive.
- `adb -s "$SERIAL" get-state` returns `device` and `sys.boot_completed` equals `1`.

## Drive

Run a Patrol test target against the launched emulator:

```bash
.agents/skills/verify/scripts/verify_android.sh drive "$RUN_ID" patrol_test/app_smoke_test.dart
```

Default target is `patrol_test/app_smoke_test.dart`. Prefer stable handles (`Key('attendance_status_text')`, visible localized labels `Auto Attendance`, `Idle`, `Ready`, `Error`) over screen coordinates.

Before driving Android UI tests, confirm unit and widget checks pass with:

```bash
dart format --set-exit-if-changed .
flutter analyze
very_good test --coverage
```

## Evidence

Artifacts are written to `build/verify-artifacts/$RUN_ID/` and survive cleanup:

- `patrol.log`: full stdout and stderr from `patrol test`.
- `screen.png`: emulator framebuffer captured via `adb exec-out screencap -p` right after the Patrol run.
- `androidTests/`: copied Gradle HTML test report from `build/app/reports/androidTests/connected/debug/flavors/development/`.

Proof standards:

- Exercise the user-visible path through `App` and `AttendancePage`, not internal setters.
- Capture both the action (command and exit code) and the resulting state (`patrol.log`, `screen.png`, HTML report).
- Verify side effects alongside visible text (fake call counts in unit tests, exit code `0` and `Successful: 1` in `patrol.log`).
- Never treat the `development` flavor fake API as proof of a real network integration; note explicitly that network calls are stubbed by `FakeAttendanceApiClient`.

## Cleanup

Always run cleanup after verification, including after failed runs:

```bash
.agents/skills/verify/scripts/verify_android.sh cleanup "$RUN_ID"
```

Cleanup sends `emu kill` to the specific serial and terminates only the PID recorded in `/tmp/auto-attendance-verify-$RUN_ID.env`, then removes `/tmp/auto-attendance-verify-$RUN_ID.env` and `/tmp/auto-attendance-verify-$RUN_ID-emulator.log`. It never deletes `build/verify-artifacts/$RUN_ID/`.

## Helpers

- [.agents/skills/verify/scripts/verify_android.sh](scripts/verify_android.sh): executable bash helper supporting `launch <run-id>`, `doctor <run-id>`, `drive <run-id> [target]`, and `cleanup <run-id>`.
