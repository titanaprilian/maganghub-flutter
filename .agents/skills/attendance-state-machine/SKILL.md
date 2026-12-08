---
name: attendance-state-machine
description: Formally verify AttendanceBloc state transitions and record-preservation invariants using TLA+/TLC and an exhaustive Dart conformance check. Use when changing lib/attendance/bloc/attendance_bloc.dart, attendance_state.dart, attendance_event.dart, or AttendanceRepository.fetchTodayStatus().
---

# Attendance state machine formal verification

This skill verifies the state-transition and record-preservation contract of `AttendanceBloc`.

## What is verified

- **LoadingMatchesInFlight:** `AttendanceViewStatus.loading` holds if and only if `_onStatusRequested` is actively awaiting `_repository.fetchTodayStatus()`. Harm if broken: the UI spins forever or drops a loading indicator while a request is active.
- **LoadedHasKnownRecord:** `AttendanceViewStatus.loaded` never displays `AttendanceStatus.unknown` after a repository response. Harm if broken: the user sees a "Ready" screen with no known check-in state.
- **RecordPreservedAfterFirstLoad:** once any `fetchTodayStatus()` succeeds, subsequent `loading` or `failure` emissions keep the last known `AttendanceRecord` instead of resetting it to `unknown`. Harm if broken: a transient refresh error wipes the user's known attendance status.

## Scope and bounds

- **TLA+ model (`model/AttendanceBloc.tla`):** exhaustively checks all interleavings of up to `MaxRequests = 3` `AttendanceStatusRequested` dispatches under Bloc's default sequential event transformer (`inFlight` serializes `_onStatusRequested`).
- **Real-code conformance (`scripts/conformance_test.dart`):** runs all 39 exhaustive outcome sequences (`notCheckedIn`, `checkedIn`, `failure` of lengths 1 to 3) directly against `AttendanceBloc` and `AttendanceRepository`.
- **Not covered:** real HTTP transport, network timeouts, Android WorkManager background scheduling, or future `AttendanceService` check-in/retry logic (add a dedicated model when that logic lands).

## Coverage record

- `lib/attendance/bloc/attendance_bloc.dart`: `AttendanceBloc._onStatusRequested`
- `lib/attendance/bloc/attendance_state.dart`: `AttendanceState`, `AttendanceViewStatus`, `AttendanceState.copyWith`
- `lib/attendance/bloc/attendance_event.dart`: `AttendanceEvent`, `AttendanceStatusRequested`
- `lib/attendance/data/attendance_repository.dart`: `AttendanceRepository.fetchTodayStatus`
- **Last confirmed in sync at commit:** `45a057e`

Move the sync commit forward only after confirming that both `model/AttendanceBloc.tla` and `scripts/conformance_test.dart` still match the code at the new commit.

## Run the check

```bash
.agents/skills/attendance-state-machine/scripts/run_check.sh
```

Read every TLC result with the pstack `/statechart` skill so invariant violations appear as shortest paths in plain words and passing models render as a state chart.

## Interpreting failures

1. If `conformance_test.dart` fails while TLC passes, the real Dart code violates an invariant that the model still assumes. Fix the code unless the product contract intentionally changed.
2. If TLC fails after editing `model/AttendanceBloc.tla`, inspect the counterexample with `/statechart` to determine whether the new transition introduces a real state bug or a modeling error.
3. If an intentional change alters `AttendanceBloc` events, concurrency (for example switching from sequential to concurrent event transformers), or state fields, update `model/AttendanceBloc.tla` and `scripts/conformance_test.dart` in the same change and update the sync commit above.
