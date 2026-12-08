# Background attendance worker

The background attendance worker registers `callbackDispatcher` with `workmanager` at app startup so Android WorkManager can construct `AttendanceService` and run `runScheduledCheck()`.

## Sub-features

- `worker-wire` initializes `Workmanager().initialize(callbackDispatcher)` during `bootstrap()`.
- `worker-factory` builds `AttendanceService` with fake implementations (`FakeClock`, `FakeAttendanceApiClient`, `FakeLocationProvider`, `FakeAttendanceNotifier`) in `buildBackgroundAttendanceService()`.
- `worker-run` invokes `AttendanceService.runScheduledCheck()` and returns `true`.

## How to get to it (user POV)

- Open the app once so `bootstrap()` registers `callbackDispatcher` with Android WorkManager.
- Android WorkManager triggers `callbackDispatcher` in a background isolate when scheduled work executes.

## Driving it with verify_android.sh

Preconditions:

- Dependencies are installed with `flutter pub get`.
- Background login, check-in, and location logic are not yet implemented (skeleton only).

- **Verify dispatcher assembly and execution.** Run `very_good test --coverage test/background/workmanager_dispatcher_test.dart test/attendance/service/attendance_service_test.dart`. Both test files pass with exit code `0`, confirming `buildBackgroundAttendanceService()` wires the four fake interfaces and `runScheduledCheck()` returns `true`.
- **Verify Android APK packaging with workmanager.** Run `.agents/skills/verify/scripts/verify_android.sh drive "$RUN_ID" patrol_test/app_smoke_test.dart`. Gradle packages `workmanager_android` into the development APK and the smoke test passes with exit code `0`.

## Gotchas

- `workmanager` 0.9.0 and newer removed the `isInDebugMode` parameter from `Workmanager().initialize()`.
- `callbackDispatcher` must remain a top-level function annotated with `@pragma('vm:entry-point')` or AOT release builds strip it.
- Real OS-scheduled background execution is not exercised until a periodic or one-off task is registered in a later feature.
