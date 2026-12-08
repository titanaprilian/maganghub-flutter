---- MODULE AttendanceService ----
EXTENDS Naturals

(*
  TLA+ model of AttendanceService.runScheduledCheck()
  (lib/attendance/service/attendance_service.dart).

  Models background WorkManager ticks across WIB time slots, transient/auth
  failures, dry-run mode, crashes, manual user check-ins, weekly off-days,
  national holidays, and credential updates.
*)

CONSTANTS MaxTicks

VARIABLES
  isOffDay,             \* TRUE if today (WIB) is a configured weekly off-day
  isHoliday,            \* TRUE if today (WIB) is a national holiday
  timeSlot,             \* "before_start" | "slot_16" | "slot_17" | "deadline"
  phase,                \* "idle" | "fetching_status" | "submitting"
  serverCheckedIn,      \* TRUE once user checked in (manually or auto-submitted)
  authReLoginRequired,  \* persisted DailyCheckStateStore.isAuthReLoginRequired
  lastRemindedSlot,     \* "none" | "slot_16" | "slot_17"
  remindersSlot16,      \* count of reminders fired in slot_16
  remindersSlot17,      \* count of reminders fired in slot_17
  remindedAfterCheckIn, \* TRUE if a reminder fired when serverCheckedIn was TRUE
  submitCalls,          \* count of apiClient.submitCheckIn calls today
  confirmedSubmits,     \* count of confirmed check-in submissions today
  poolPointer,          \* logbookPool rotation count
  apiCallWhileHalted,   \* TRUE if an API call ran while authReLoginRequired
  tickCount             \* bound on WorkManager ticks

vars == <<
  isOffDay, isHoliday, timeSlot, phase, serverCheckedIn,
  authReLoginRequired, lastRemindedSlot, remindersSlot16, remindersSlot17,
  remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
  apiCallWhileHalted, tickCount
>>

TimeSlots == {"before_start", "slot_16", "slot_17", "deadline"}
Phases == {"idle", "fetching_status", "submitting"}
ReminderSlots == {"none", "slot_16", "slot_17"}

Init ==
  /\ isOffDay \in BOOLEAN
  /\ isHoliday \in BOOLEAN
  /\ timeSlot = "before_start"
  /\ phase = "idle"
  /\ serverCheckedIn = FALSE
  /\ authReLoginRequired = FALSE
  /\ lastRemindedSlot = "none"
  /\ remindersSlot16 = 0
  /\ remindersSlot17 = 0
  /\ remindedAfterCheckIn = FALSE
  /\ submitCalls = 0
  /\ confirmedSubmits = 0
  /\ poolPointer = 0
  /\ apiCallWhileHalted = FALSE
  /\ tickCount = 0

\* WorkManager fires a periodic or retried check tick.
TickStart ==
  /\ phase = "idle"
  /\ tickCount < MaxTicks
  /\ tickCount' = tickCount + 1
  /\ IF authReLoginRequired \/ isOffDay \/ timeSlot = "before_start"
     THEN phase' = "idle"
     ELSE phase' = "fetching_status"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn,
       authReLoginRequired, lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
       apiCallWhileHalted
     >>

\* fetchTodayStatus returns checkedIn -> skip without reminder or submit.
FetchStatusCheckedIn ==
  /\ phase = "fetching_status"
  /\ serverCheckedIn = TRUE
  /\ apiCallWhileHalted' = (apiCallWhileHalted \/ authReLoginRequired)
  /\ phase' = "idle"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn,
       authReLoginRequired, lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
       tickCount
     >>

\* fetchTodayStatus returns notCheckedIn -> check holiday, deadline, or reminder.
FetchStatusNotCheckedIn ==
  /\ phase = "fetching_status"
  /\ serverCheckedIn = FALSE
  /\ apiCallWhileHalted' = (apiCallWhileHalted \/ authReLoginRequired)
  /\ IF isHoliday
     THEN /\ phase' = "idle"
          /\ UNCHANGED <<lastRemindedSlot, remindersSlot16, remindersSlot17, remindedAfterCheckIn>>
     ELSE IF timeSlot = "deadline"
          THEN /\ phase' = "submitting"
               /\ UNCHANGED <<lastRemindedSlot, remindersSlot16, remindersSlot17, remindedAfterCheckIn>>
          ELSE \* timeSlot \in {"slot_16", "slot_17"}
               /\ phase' = "idle"
               /\ IF lastRemindedSlot /= timeSlot
                  THEN /\ lastRemindedSlot' = timeSlot
                       /\ remindedAfterCheckIn' = (remindedAfterCheckIn \/ serverCheckedIn)
                       /\ IF timeSlot = "slot_16"
                          THEN /\ remindersSlot16' = remindersSlot16 + 1
                               /\ UNCHANGED remindersSlot17
                          ELSE /\ remindersSlot17' = remindersSlot17 + 1
                               /\ UNCHANGED remindersSlot16
                  ELSE UNCHANGED <<lastRemindedSlot, remindersSlot16, remindersSlot17, remindedAfterCheckIn>>
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn,
       authReLoginRequired, submitCalls, confirmedSubmits, poolPointer,
       tickCount
     >>

\* fetchTodayStatus fails with transient error -> WorkManager may retry later.
FetchStatusTransientError ==
  /\ phase = "fetching_status"
  /\ apiCallWhileHalted' = (apiCallWhileHalted \/ authReLoginRequired)
  /\ phase' = "idle"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn,
       authReLoginRequired, lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
       tickCount
     >>

\* fetchTodayStatus fails with AuthCredentialsException -> halts further API calls.
FetchStatusAuthError ==
  /\ phase = "fetching_status"
  /\ apiCallWhileHalted' = (apiCallWhileHalted \/ authReLoginRequired)
  /\ authReLoginRequired' = TRUE
  /\ phase' = "idle"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn,
       lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
       tickCount
     >>

\* submitCheckIn succeeds (200) -> marks checked in and rotates logbook pool.
SubmitSuccess ==
  /\ phase = "submitting"
  /\ ~serverCheckedIn
  /\ apiCallWhileHalted' = (apiCallWhileHalted \/ authReLoginRequired)
  /\ submitCalls' = submitCalls + 1
  /\ serverCheckedIn' = TRUE
  /\ confirmedSubmits' = confirmedSubmits + 1
  /\ poolPointer' = poolPointer + 1
  /\ phase' = "idle"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, authReLoginRequired,
       lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, tickCount
     >>

\* submitCheckIn encounters 409 (already checked in on server) -> completes once.
SubmitConflict409 ==
  /\ phase = "submitting"
  /\ serverCheckedIn
  /\ apiCallWhileHalted' = (apiCallWhileHalted \/ authReLoginRequired)
  /\ submitCalls' = submitCalls + 1
  /\ confirmedSubmits' = confirmedSubmits + 1
  /\ poolPointer' = poolPointer + 1
  /\ phase' = "idle"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn, authReLoginRequired,
       lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, tickCount
     >>

\* submitCheckIn fails transiently or runs in dry-run mode -> pool does not rotate.
SubmitTransientOrDryRun ==
  /\ phase = "submitting"
  /\ apiCallWhileHalted' = (apiCallWhileHalted \/ authReLoginRequired)
  /\ submitCalls' = submitCalls + 1
  /\ phase' = "idle"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn, authReLoginRequired,
       lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, confirmedSubmits, poolPointer, tickCount
     >>

\* submitCheckIn fails with AuthCredentialsException -> halts retries, pool untouched.
SubmitAuthError ==
  /\ phase = "submitting"
  /\ apiCallWhileHalted' = (apiCallWhileHalted \/ authReLoginRequired)
  /\ submitCalls' = submitCalls + 1
  /\ authReLoginRequired' = TRUE
  /\ phase' = "idle"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn,
       lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, confirmedSubmits, poolPointer, tickCount
     >>

\* Process crash / OS kill mid-tick resets in-memory phase while keeping persisted state.
Crash ==
  /\ phase /= "idle"
  /\ phase' = "idle"
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, serverCheckedIn,
       authReLoginRequired, lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
       apiCallWhileHalted, tickCount
     >>

\* Advance WIB time slot monotonically between ticks.
AdvanceTime ==
  /\ phase = "idle"
  /\ timeSlot /= "deadline"
  /\ timeSlot' =
       CASE timeSlot = "before_start" -> "slot_16"
         [] timeSlot = "slot_16" -> "slot_17"
         [] timeSlot = "slot_17" -> "deadline"
  /\ UNCHANGED <<
       isOffDay, isHoliday, phase, serverCheckedIn,
       authReLoginRequired, lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
       apiCallWhileHalted, tickCount
     >>

\* User manually checks in via browser/SIAPkerja between background ticks.
ManualCheckIn ==
  /\ phase = "idle"
  /\ ~serverCheckedIn
  /\ serverCheckedIn' = TRUE
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, phase,
       authReLoginRequired, lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
       apiCallWhileHalted, tickCount
     >>

\* User re-authenticates and clears authReLoginRequired.
UpdateCredentials ==
  /\ phase = "idle"
  /\ authReLoginRequired
  /\ authReLoginRequired' = FALSE
  /\ UNCHANGED <<
       isOffDay, isHoliday, timeSlot, phase, serverCheckedIn,
       lastRemindedSlot, remindersSlot16, remindersSlot17,
       remindedAfterCheckIn, submitCalls, confirmedSubmits, poolPointer,
       apiCallWhileHalted, tickCount
     >>

Done ==
  /\ phase = "idle"
  /\ tickCount = MaxTicks
  /\ timeSlot = "deadline"
  /\ UNCHANGED vars

Next ==
  \/ TickStart
  \/ FetchStatusCheckedIn
  \/ FetchStatusNotCheckedIn
  \/ FetchStatusTransientError
  \/ FetchStatusAuthError
  \/ SubmitSuccess
  \/ SubmitConflict409
  \/ SubmitTransientOrDryRun
  \/ SubmitAuthError
  \/ Crash
  \/ AdvanceTime
  \/ ManualCheckIn
  \/ UpdateCredentials
  \/ Done

Spec == Init /\ [][Next]_vars

TypeOK ==
  /\ isOffDay \in BOOLEAN
  /\ isHoliday \in BOOLEAN
  /\ timeSlot \in TimeSlots
  /\ phase \in Phases
  /\ serverCheckedIn \in BOOLEAN
  /\ authReLoginRequired \in BOOLEAN
  /\ lastRemindedSlot \in ReminderSlots
  /\ remindersSlot16 \in 0..MaxTicks
  /\ remindersSlot17 \in 0..MaxTicks
  /\ remindedAfterCheckIn \in BOOLEAN
  /\ submitCalls \in 0..MaxTicks
  /\ confirmedSubmits \in 0..MaxTicks
  /\ poolPointer \in 0..MaxTicks
  /\ apiCallWhileHalted \in BOOLEAN
  /\ tickCount \in 0..MaxTicks

\* Invariant 1: POST is never fired on a weekly off-day or national holiday.
NoSubmitOnOffDayOrHoliday ==
  (isOffDay \/ isHoliday) => (submitCalls = 0)

\* Invariant 2: POST is never fired before autoAbsentDeadline.
NoSubmitBeforeDeadline ==
  (timeSlot /= "deadline") => (submitCalls = 0)

\* Invariant 3: At most one confirmed submission per calendar day.
AtMostOneSubmitPerDay ==
  confirmedSubmits <= 1

\* Invariant 4: Once today is marked checked in, no further reminders fire that day.
NoReminderAfterCheckIn ==
  ~remindedAfterCheckIn

\* Invariant 5: Each hourly reminder slot fires at most once per day.
AtMostOneReminderPerSlot ==
  /\ remindersSlot16 <= 1
  /\ remindersSlot17 <= 1

\* Invariant 6: Logbook pool pointer advances iff a submission succeeded.
PoolPointerMonotonicOnConfirmedSubmit ==
  poolPointer = confirmedSubmits

\* Invariant 7: After an auth failure, no further API calls run until credentials update.
AuthFailureHaltsRetries ==
  ~apiCallWhileHalted

====
