# Agent guidelines

This repository holds `auto_attendance`, a Flutter Android app that runs scheduled background attendance checks without a custom backend server.

## Layer rules

Follow one dependency direction across the app:

1. UI widgets read state from a `Bloc` and dispatch events only. Never make HTTP, platform, or `workmanager` calls inside widgets.
2. `AttendanceBloc` calls `AttendanceRepository` and owns UI state transitions.
3. `AttendanceRepository` wraps data source interfaces (`AttendanceApiClient`, `Clock`).
4. `AttendanceService` accepts `Clock`, `AttendanceApiClient`, `LocationProvider`, and `AttendanceNotifier` through its constructor.
5. `callbackDispatcher` in `lib/background/workmanager_dispatcher.dart` only builds dependencies and calls `AttendanceService`. Keep business logic out of the dispatcher.
6. Development builds and automated tests use the fake implementations only. Never call a real attendance endpoint from tests or the `development` flavor.

## Test-first workflow

Write a failing unit or widget test before implementing new logic.

- Use `mocktail` for interface mocks and `bloc_test` for `AttendanceBloc` tests.
- Use the fake implementations in `lib/attendance/data/` (`FakeClock`, `FakeAttendanceApiClient`, `FakeLocationProvider`, `FakeAttendanceNotifier`) for deterministic tests.
- Assert observable behavior (state emissions, return values, and recorded fake calls) instead of internal call order.

## Security rules

Never log or commit tokens or cookies.

- Do not print authentication headers, session cookies, credentials, or raw HTTP responses that may contain secrets.
- Keep secrets out of `lib/`, `test/`, `patrol_test/`, `android/`, and git history.

## Verification commands

Run every command below from the repository root before committing or opening a pull request:

```bash
dart format --set-exit-if-changed .
flutter analyze
very_good test --coverage
flutter build apk --flavor development --target lib/main_development.dart
patrol test --flavor development --target patrol_test/app_smoke_test.dart
```
