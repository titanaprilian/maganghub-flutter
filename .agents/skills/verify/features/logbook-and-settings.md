# Logbook pool and settings

The app provides a three-tab shell after SIAPkerja sign-in: Dashboard (`AttendancePage`), Logbook (`LogbookPoolPage`), and Settings (`SettingsPage`).

## Sub-features

- `auth-login` signs in via `FakeAuthRepository` on first launch and opens the Dashboard tab.
- `logbook-add-import` adds a logbook entry via dialog and imports a JSON array in `LogbookPoolPage`, marking the next entry with `Next up`.
- `settings-schedule` updates `reminderStartTime` and `autoAbsentDeadline` in `SettingsPage` and reflects the updated schedule on the Dashboard tab.

## How to get to it (user POV)

- Sign in on `LoginPage` with any non-empty username and password in the `development` flavor.
- Use the bottom navigation bar (`Dashboard`, `Logbook`, `Settings`) to switch between screens.

## Driving it with verify_android.sh

Preconditions:

- `verify_android.sh launch "$RUN_ID"` succeeded and `verify_android.sh doctor "$RUN_ID"` printed `DOCTOR_OK`.
- No real attendance server is configured or reachable.

- **Run full E2E flow.** Run `.agents/skills/verify/scripts/verify_android.sh drive "$RUN_ID" patrol_test/app_smoke_test.dart`. Patrol signs in, adds and imports logbook entries, updates reminder and deadline times, verifies the Dashboard summary, and exits with code `0`.
- **Inspect proof artifacts.** Check `build/verify-artifacts/$RUN_ID/patrol.log` for `Successful: 1`, confirm `build/verify-artifacts/$RUN_ID/screen.png` is non-empty, and confirm `build/verify-artifacts/$RUN_ID/androidTests/index.html` exists.
- **Clean up.** Run `.agents/skills/verify/scripts/verify_android.sh cleanup "$RUN_ID"`.

## Gotchas

- Keep `verify_android.sh` timeouts and `JAVA_HOME=/usr` intact when running `patrol test`.
- `FakeAuthRepository` and `FakeLogbookPoolRepository` keep state in memory for the run duration only.
