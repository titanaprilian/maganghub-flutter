# Attendance status screen

The attendance status screen opens on app launch, requests today's status through `AttendanceBloc` and `AttendanceRepository`, and displays the current status label.

## Sub-features

- `status-launch` opens the `[DEV] Auto Attendance` app and displays the `Auto Attendance` app bar title.
- `status-loaded` requests today's status from `FakeAttendanceApiClient` and transitions the status text to `Ready`.
- `status-error` displays `Error` when `AttendanceRepository.fetchTodayStatus()` throws an exception (covered in widget tests).

## How to get to it (user POV)

- Tap the `[DEV] Auto Attendance` launcher icon on Android to open the root route (`AttendancePage`).

## Driving it with verify_android.sh

Preconditions:

- `verify_android.sh launch "$RUN_ID"` succeeded and `verify_android.sh doctor "$RUN_ID"` printed `DOCTOR_OK`.
- No real attendance server is configured or reachable.

- **Launch and load status.** Run `.agents/skills/verify/scripts/verify_android.sh drive "$RUN_ID" patrol_test/app_smoke_test.dart`. Patrol launches `App` wired to `FakeAttendanceApiClient` and `FakeClock`, asserts `Auto Attendance` and `Ready` appear, and exits with code `0`.
- **Inspect proof artifacts.** Check `build/verify-artifacts/$RUN_ID/patrol.log` for `Successful: 1`, confirm `build/verify-artifacts/$RUN_ID/screen.png` is non-empty, and confirm `build/verify-artifacts/$RUN_ID/androidTests/index.html` exists.
- **Clean up.** Run `.agents/skills/verify/scripts/verify_android.sh cleanup "$RUN_ID"` and confirm `build/verify-artifacts/$RUN_ID/` still exists.

## Gotchas

- `patrol_cli` fails if `JAVA_HOME` points at a `mise` shim. `verify_android.sh` defaults `JAVA_HOME` to `/usr`.
- `avdmanager` stores AVDs under `~/.config/.android/avd` on this machine, so `ANDROID_AVD_HOME` must point there.
- Patrol generates `patrol_test/test_bundle.dart` during each run. It is ignored in `.gitignore`.
