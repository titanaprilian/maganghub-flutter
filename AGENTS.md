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

## Project skills and proof

Use the repository skills under `.agents/skills/` instead of ad-hoc verification commands:

- **Android UI and Patrol verification:** follow `.agents/skills/verify/SKILL.md` and drive tests through `.agents/skills/verify/scripts/verify_android.sh` (`launch`, `doctor`, `drive`, `cleanup`). Keep proof artifacts in `build/verify-artifacts/<run-id>/`. Run `/maintain-verification-skill` when adding or changing user-facing flows.
- **AttendanceBloc formal verification:** run `.agents/skills/attendance-state-machine/scripts/run_check.sh` whenever you edit `lib/attendance/bloc/attendance_bloc.dart`, `attendance_state.dart`, `attendance_event.dart`, or `AttendanceRepository.fetchTodayStatus()`. Read TLC results with `/statechart`, and update the sync commit with `/maintain-formal-verification-skill`.
- **AttendanceService formal verification:** run `.agents/skills/attendance-service/scripts/run_check.sh` whenever you edit `lib/attendance/service/attendance_service.dart`, `schedule_config.dart`, `daily_check_state.dart`, or `logbook_pool_repository.dart`. Read TLC results with `/statechart`, and update the sync commit with `/maintain-formal-verification-skill`.

## Test-first workflow

Write a failing unit or widget test before implementing new logic.

- Use `mocktail` for interface mocks and `bloc_test` for `AttendanceBloc` tests.
- Use the fake implementations in `lib/attendance/data/` (`FakeClock`, `FakeAttendanceApiClient`, `FakeLocationProvider`, `FakeAttendanceNotifier`) for deterministic tests.
- Assert observable behavior (state emissions, return values, and recorded fake calls) instead of internal call order.

## Toolchain and repo gotchas

- Dart 3.14 with `very_good_analysis` and `bloc_lint` enforces `const new(...)` and `new(...)` constructor shorthand, initializing formals, and `;` for empty mock class bodies. Run `dart fix --apply` to normalize them.
- `workmanager` 0.10.x has no `isInDebugMode` parameter on `Workmanager().initialize()`. Keep `callbackDispatcher` top-level with `@pragma('vm:entry-point')`.
- After editing `lib/l10n/arb/*.arb`, run `flutter gen-l10n`. Add new technical or Spanish words used in Markdown or ARB files to `.github/cspell.json` so CI `spell-check` passes.
- Patrol requires `JAVA_HOME=/usr` (not a `mise` shim) and `ANDROID_AVD_HOME=~/.config/.android/avd`. `.agents/skills/verify/scripts/verify_android.sh` sets both automatically.

## Security rules

Never log or commit tokens or cookies.

- Do not print authentication headers, session cookies, credentials, or raw HTTP responses that may contain secrets.
- Keep secrets out of `lib/`, `test/`, `patrol_test/`, `android/`, and git history.

## Verification commands and CI gates

Run these checks from the repository root before committing or opening a pull request:

```bash
dart format --set-exit-if-changed .
flutter analyze
very_good test --coverage
npx --yes jscpd@5
flutter build apk --flavor development --target lib/main_development.dart --debug
```

Run `.agents/skills/attendance-state-machine/scripts/run_check.sh` after `AttendanceBloc` or `AttendanceRepository` changes, run `.agents/skills/attendance-service/scripts/run_check.sh` after `AttendanceService` changes, and run the `.agents/skills/verify/` workflow for Android UI, flavor, or Patrol changes.

CI in `.github/workflows/main.yaml` runs `semantic-pull-request` (Conventional Commit PR titles such as `feat:`, `fix:`, `chore:`, `docs:`), `flutter_package` (format check, `flutter analyze`, `bloc lint`, `very_good test --coverage`), `spell-check` across `**/*.md`, and `duplicate-check` (`npx --yes jscpd@5` using `.jscpd.json`).
