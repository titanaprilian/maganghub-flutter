---
name: attendance-service
description: Formally verify AttendanceService scheduling, reminder, retry, auth-halt, and logbook pool-rotation invariants using TLA+/TLC and an exhaustive Dart conformance check. Use when changing lib/attendance/service/attendance_service.dart, schedule_config.dart, daily_check_state.dart, or logbook_pool_repository.dart.
---

# AttendanceService formal verification

This skill verifies the background scheduling, reminder, submission, auth-halt, and logbook pool-rotation contract of `AttendanceService.runScheduledCheck()`.

## What is verified

- **NoSubmitOnOffDayOrHoliday:** `submitCheckIn` (`POST`) is never fired on a weekly off-day or national holiday. Harm if broken: the app submits false attendance on non-working days.
- **NoSubmitBeforeDeadline:** `submitCheckIn` (`POST`) is never fired before `autoAbsentDeadline`. Harm if broken: the user loses the chance to check in manually before auto-submission.
- **AtMostOneSubmitPerDay:** at most one confirmed submission per calendar day even under concurrent or retried WorkManager ticks. Harm if broken: duplicate check-in attempts or double logbook rotation.
- **NoReminderAfterCheckIn:** once today is marked checked in (manually or automatically), no further reminders fire that day. Harm if broken: the user receives nagging reminders after already checking in.
- **AtMostOneReminderPerSlot:** each hourly reminder slot (`16:00`, `17:00`, ...) fires at most once per day despite 15-minute WorkManager ticks. Harm if broken: repeated notifications every 15 minutes.
- **PoolPointerMonotonicOnConfirmedSubmit:** the logbook pool pointer advances if and only if a submission succeeded (`200` or `409`), never on transient failures, auth failures, or dry-run mode. Harm if broken: unused logbook entries are skipped or the same entry is reused on failure.
- **AuthFailureHaltsRetries:** after an `AuthCredentialsException`, no further API calls are made until credentials are updated (`setAuthReLoginRequired(false)`). Harm if broken: background ticks hammer the auth endpoint with stale credentials.

## Scope and bounds

- **TLA+ model (`model/AttendanceService.tla`):** exhaustively checks all interleavings of up to `MaxTicks = 4` WorkManager ticks across WIB time slots (`before_start`, `slot_16`, `slot_17`, `deadline`), transient/auth errors, dry-run mode, `409` conflict handling, mid-tick crashes, manual user check-ins, weekly off-days, national holidays, and credential updates.
- **Real-code conformance (`scripts/conformance_test.dart`):** runs all 84 exhaustive 3-tick fetch-outcome sequences (`notCheckedIn`, `checkedIn`, `transientFetchError`, `authFetchError` across `16:00`, `17:00`, `23:30` WIB), plus off-day/holiday sweeps, 15-minute slot deduplication, all 5 submit outcomes (`success`, `dryRun`, `transientError`, `authError`, `conflict409`) under retried ticks, and credential-update recovery directly against `AttendanceService`.
- **Not covered:** real HTTP transport, OS WorkManager battery/doze scheduling, or `AttendanceBloc` UI state (covered by `.agents/skills/attendance-state-machine/`).

## Coverage record

- `lib/attendance/service/attendance_service.dart`: `AttendanceService.runScheduledCheck`
- `lib/attendance/data/schedule_config.dart`: `ScheduleConfig`, `ClockTime`
- `lib/attendance/data/daily_check_state.dart`: `DailyCheckState`, `DailyCheckStateStore`
- `lib/attendance/data/logbook_pool_repository.dart`: `LogbookPoolRepository.markCurrentUsed`
- **Last confirmed in sync at commit:** `0424dc8`

Move the sync commit forward only after confirming that both `model/AttendanceService.tla` and `scripts/conformance_test.dart` still match the code at the new commit.

## Run the check

```bash
.agents/skills/attendance-service/scripts/run_check.sh
```

Read every TLC result with the pstack `/statechart` skill so invariant violations appear as shortest paths in plain words and passing models render as a state chart.

## Interpreting failures

1. If `conformance_test.dart` fails while TLC passes, the real Dart code violates an invariant that the model still assumes. Fix the code unless the product contract intentionally changed.
2. If TLC fails after editing `model/AttendanceService.tla`, inspect the counterexample with `/statechart` to determine whether the new transition introduces a real state bug or a modeling error.
3. If an intentional change alters `AttendanceService` scheduling, reminders, retry handling, or pool rotation, update `model/AttendanceService.tla` and `scripts/conformance_test.dart` in the same change and update the sync commit above.
