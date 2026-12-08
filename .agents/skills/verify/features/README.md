# auto_attendance verification map

This directory is the maintained source for verifying user-facing behavior in `auto_attendance`. Read this index before driving the app, then follow the matching feature file.

## Baseline preconditions

- Install dependencies with `flutter pub get` and `flutter gen-l10n`.
- Ensure no other Android device or emulator is attached to `adb`.
- Launch the emulator with `.agents/skills/verify/scripts/verify_android.sh launch "$RUN_ID"`.
- Run `.agents/skills/verify/scripts/verify_android.sh doctor "$RUN_ID"` and require `DOCTOR_OK`.
- Never drive an emulator instance that was not started by the current verification run.

## Driving conventions

- Drive Android UI flows through `.agents/skills/verify/scripts/verify_android.sh drive "$RUN_ID" <target>`.
- Use the `development` flavor only so every run uses `FakeAttendanceApiClient` and `FakeClock`.
- Target stable widget keys (`Key('attendance_status_text')`) and localized labels (`Auto Attendance`, `Idle`, `Ready`, `Error`).
- Always run `.agents/skills/verify/scripts/verify_android.sh cleanup "$RUN_ID"` after driving, including after failures.

## Proof and skip reporting

- Save artifacts in `build/verify-artifacts/$RUN_ID/` and verify they remain on disk after cleanup.
- Android UI proof requires `patrol.log` with exit code `0`, `screen.png`, and `androidTests/index.html`.
- Unit and background skeleton proof requires stdout and exit code `0` from `very_good test --coverage`.
- Report any unimplemented path (such as real login, check-in HTTP requests, or GPS lookup) as not yet implemented rather than marking it verified.

## Feature entry contract

Each feature file starts with an H1 title and one paragraph describing the user-visible behavior, followed by four H2 sections in order:

1. `Sub-features` lists short IDs with one line per behavior.
2. `How to get to it (user POV)` lists every user entry point.
3. `Driving it with verify_android.sh` starts with `Preconditions:` and pairs each action with an exact command and observable result.
4. `Gotchas` lists traps that can invalidate a run.

## Features

- [Attendance status screen](./attendance-status.md) covers launching the `development` flavor and loading status from the fake repository.
- [Background attendance worker](./background-check.md) covers `workmanager` dispatcher dependency assembly and `AttendanceService` invocation.
- [Logbook pool and settings](./logbook-and-settings.md) covers first-launch login, logbook pool CRUD and JSON import, and schedule settings updates.
