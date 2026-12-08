---- MODULE AttendanceBloc ----
EXTENDS Naturals, Sequences

(*
  TLA+ model of AttendanceBloc (lib/attendance/bloc/attendance_bloc.dart)
  and AttendanceState (lib/attendance/bloc/attendance_state.dart).

  Each action corresponds to one indivisible step in AttendanceBloc:
  - EnqueueRequest: UI or caller dispatches AttendanceStatusRequested
  - StartRequest: _onStatusRequested emits AttendanceViewStatus.loading
  - FinishSuccess: repository.fetchTodayStatus returns a record and emits loaded
  - FinishFailure: repository.fetchTodayStatus throws Exception and emits failure
*)

CONSTANTS MaxRequests

VARIABLES
  viewStatus,     \* "initial" | "loading" | "loaded" | "failure"
  recordStatus,   \* "unknown" | "notCheckedIn" | "checkedIn"
  hasLoadedOnce,  \* TRUE once at least one fetchTodayStatus succeeded
  pending,        \* queued AttendanceStatusRequested count (Bloc sequential transformer)
  inFlight,       \* TRUE while _onStatusRequested is awaiting _repository.fetchTodayStatus
  totalDispatched \* bound on total AttendanceStatusRequested events

vars == <<viewStatus, recordStatus, hasLoadedOnce, pending, inFlight, totalDispatched>>

Init ==
  /\ viewStatus = "initial"
  /\ recordStatus = "unknown"
  /\ hasLoadedOnce = FALSE
  /\ pending = 0
  /\ inFlight = FALSE
  /\ totalDispatched = 0

EnqueueRequest ==
  /\ totalDispatched < MaxRequests
  /\ pending' = pending + 1
  /\ totalDispatched' = totalDispatched + 1
  /\ UNCHANGED <<viewStatus, recordStatus, hasLoadedOnce, inFlight>>

StartRequest ==
  /\ ~inFlight
  /\ pending > 0
  /\ pending' = pending - 1
  /\ inFlight' = TRUE
  /\ viewStatus' = "loading"
  /\ UNCHANGED <<recordStatus, hasLoadedOnce, totalDispatched>>

FinishSuccess(nextRecord) ==
  /\ inFlight
  /\ inFlight' = FALSE
  /\ viewStatus' = "loaded"
  /\ recordStatus' = nextRecord
  /\ hasLoadedOnce' = TRUE
  /\ UNCHANGED <<pending, totalDispatched>>

FinishFailure ==
  /\ inFlight
  /\ inFlight' = FALSE
  /\ viewStatus' = "failure"
  /\ UNCHANGED <<recordStatus, hasLoadedOnce, pending, totalDispatched>>

Done ==
  /\ totalDispatched = MaxRequests
  /\ pending = 0
  /\ ~inFlight
  /\ UNCHANGED vars

Next ==
  \/ EnqueueRequest
  \/ StartRequest
  \/ FinishSuccess("notCheckedIn")
  \/ FinishSuccess("checkedIn")
  \/ FinishFailure
  \/ Done

Spec == Init /\ [][Next]_vars

\* Type invariant
TypeOK ==
  /\ viewStatus \in {"initial", "loading", "loaded", "failure"}
  /\ recordStatus \in {"unknown", "notCheckedIn", "checkedIn"}
  /\ hasLoadedOnce \in BOOLEAN
  /\ pending \in 0..MaxRequests
  /\ inFlight \in BOOLEAN
  /\ totalDispatched \in 0..MaxRequests

\* Property 1: Loading state matches an active in-flight repository call.
LoadingMatchesInFlight ==
  (viewStatus = "loading") <=> inFlight

\* Property 2: Loaded state never exposes an unknown AttendanceStatus once fetched.
LoadedHasKnownRecord ==
  (viewStatus = "loaded") => (recordStatus /= "unknown")

\* Property 3: Once a record has been loaded, later loading or failure states
\* preserve a known record instead of resetting it back to unknown.
RecordPreservedAfterFirstLoad ==
  hasLoadedOnce => (recordStatus /= "unknown")

====
