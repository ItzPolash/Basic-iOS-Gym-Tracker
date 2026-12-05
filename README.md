# Basic-iOS-Gym-Tracker

Workout data uses a local SwiftData store attached to the app's scene. The store
persists between launches and does not use CloudKit. SwiftUI's model context
autosaves changes; call `try modelContext.save()` when completing a user action
that must be committed immediately.

`Routine` owns its ordered `Exercise` templates. `WorkoutSession` copies those
templates into `WorkoutExercise` snapshots, which own `WorkoutSet` records with
reps, weight, weight unit (kg or lb), completion status, and notes. Routines,
exercise templates, sessions, and session exercises also support notes. Sort
relationships with `orderedExercises` and `orderedSets`, since SwiftData arrays
do not guarantee order.

Deleting a routine removes its templates and preserves session history. Deleting
a session removes its exercises and sets. A weight of zero supports unweighted
sets; `completedAt == nil` represents a workout in progress.

The Routines tab supports creating, viewing, editing, and deleting routines.
Each routine needs a name and at least one named exercise with 1–100 sets.
Every set has its own KG and reps (1–1,000) inputs. Zero KG supports unweighted
sets. New exercises default to 3 sets of 10 reps. The editor
supports adding, removing, and reordering exercises; Cancel discards unfinished
changes. Save validates and persists the draft immediately. Routine deletion
requires confirmation and keeps workout history.
Tap Edit Routine on any saved routine card, or open the routine and tap Edit
Routine, to update its name, exercises, and planned sets without recreating it.

Home offers Create Routine for a new plan, Start Workout to choose a saved
routine, or Resume Workout for the latest open session. You can also start a
workout from a routine in the Routines tab. The Appearance menu on Home lets
you follow the system setting (the default) or choose Light or Dark.
The workout screen shows live duration,
completed-set progress, and total lifted volume (completed reps × kilograms).
Workout and exercise notes save immediately and remain visible in the summary
and History. Closing or swiping down keeps the session available to resume.
Finishing explicitly saves the workout date, routine name, ordered exercises,
each set's reps and weight (including its unit), completion status, and notes
before showing a read-only summary. The summary uses a compact set table and
only shows notes when present; tap Done to return to the app. History groups
saved sessions by workout date. Open any session to see its recorded details,
even after the original routine has been edited or deleted. Duration stays
fixed at the time the workout was finished.

Home shows a compact dashboard that updates when a workout is finished and saved:
all-time workouts, distinct gym days, the current day streak, and the latest
workout (tap to open its summary). A seven-day strip shows attendance this calendar
week, and a progress bar shows gym days out of the days in this calendar month.
Periods follow the local calendar and its first weekday, including empty and
upcoming days. Multiple sessions on one date count as one gym day; overnight
sessions use their start date. A streak counts consecutive gym days through today
or yesterday and resets after a full missed day. Only finished workouts with at
least one completed set count. Older saved sessions with zero completed sets are
excluded from History, Calendar, and all statistics.
The three most-used exercises show their workout counts and personal best sets.
Exercise names are matched across routines regardless of case or extra whitespace,
and an exercise counts once per workout only when at least one set was completed.
Personal bests use the heaviest completed set, comparing kg and lb consistently
while displaying the saved unit; reps break weight ties. Unweighted exercises show
their best rep count. Skipped sets never affect exercise counts or personal bests.
An empty dashboard shows zero totals and guidance for the first workout.

History opens with a training overview for the last 30 days. Switch to 7 days
or All time to update the totals and date-grouped session log. See session count,
completed sets and reps, lifted volume in kilograms, and total training time,
plus session-count changes against the previous equal-length period. Periods
include today and use local calendar days. Volume counts completed sets only
and converts pound-based logs to kilograms; unweighted reps still count.
A six-week activity chart shows sessions per local calendar week, including
empty weeks, independently of the selected log period. Session cards preview
exercises, completed and skipped sets, duration, volume, and saved notes. Open a
card for every exercise's sets, original weight units, reps, and workout,
exercise, and set notes. Empty periods offer a shortcut to All time, and new
users can go straight to their routines.

Numeric inputs have a Done keyboard action, and completing a set gives haptic
feedback on supported devices.

The Calendar tab opens on the current month with every week visible at once.
Gym days have a soft blue circle, today has a circular outline, and the selected
date is filled blue with no dot markers. The month stays in place while
selected-day details scroll.
Use the arrows to browse months or Today to return to the current date.
Attendance shows gym days in the displayed month and total gym days across all
history. Both count distinct local dates, so multiple workouts on one date count
as one gym day. Finished sessions with completed sets count, using the day they
started, including workouts that finish after midnight. Tap a date to see every saved workout that
day, with its routine name, start time, duration, completed sets, reps, lifted
volume, exercises, and a note preview. Open a workout for the full saved summary.
Days without workouts and an empty calendar still show the complete month.

Every set prefills its KG and reps from
the last time that set was completed in a finished workout of the same routine,
matched by exercise identity and set position. Skipped sets retain their earlier
performed values; unchecked edits never become future defaults. New exercises
and sets use their routine targets (or the last
set's values when adding a set during a workout). Each set is checked off
individually; changing its values clears the checkmark. Valid changes and
completion status save immediately. Close keeps the workout in progress, and
Resume Workout (also available on Home) restores it after relaunch. Finish is
available anytime, including when exercises or sets are incomplete. Confirm
Finish Workout to save completed sets and mark unfinished sets as skipped in
History. With zero completed sets, Finish Workout offers Discard Workout or Keep
Working Out. Discard removes the session, logged values, and notes. Closing keeps
it available to resume. Logging workouts never changes the saved routine. Only Edit
Routine changes the plan. Finished workouts remain unchanged when routines or
future workouts change.

Run the data-layer persistence and deletion tests on macOS with `swift test`.
These tests save to isolated disk stores, release the containers, and reopen them
to verify records, relationships, and edits survive. Build the app using the
`Gym track` scheme in Xcode.

## Phase 10 verification — December 5, 2026

Core flows were exercised through the iOS simulator UI in a separate Release
installation (`local.gymtrack.phase10`), preserving the existing app's data.
The test device was an iPhone 17 simulator on iOS 27.2, hosted by a MacBook Air
with an Apple M5 (10 CPU cores), 16 GB RAM, and macOS 27.2.1. Builds used
Xcode 27.2 (27B52). The SwiftData tests ran natively on this Mac.

### Core flows

| Check | Result |
| --- | --- |
| Create and edit a routine | Passed; independent 40 kg / 8 rep target persisted after editing its name. |
| Start from routine details and Home's picker | Passed. |
| Enter weight/reps, complete and edit sets | Passed; 42.5 kg × 9 reps produced 382.5 kg volume; zero reps disabled completion and cleared its previous checkmark. Valid input recovered. |
| Enter workout and exercise notes | Passed; both survived termination and relaunch. |
| Resume an in-progress workout | Passed after process termination; weight, reps, completion, and notes restored. |
| Finish a partial workout | Passed; confirmation saved one completed set and two skipped sets; summary duration stayed fixed. |
| History | Passed; saved workout, metrics, notes, and skipped sets appeared; its summary stayed intact after routine deletion. |
| Calendar and Home | Passed; one workout, one gym day, one-day streak, attendance, and personal best updated. |
| Delete a routine | Passed; its plan disappeared while recorded history remained readable. |
| Empty and invalid states | Passed for empty Home/Routines/History/Calendar, unnamed routine validation, invalid reps, and recovery. |

After cleanup, the same Release installation resumed the longer workout,
accepted 60 kg × 5 reps plus two unweighted sets, and saved all three completed
sets with 25 reps and 300 kg volume. Routine editing, deletion, recalled set
defaults, and empty-workout discard were rechecked. The routine editor's Done
action was visible and dismissed input. A final termination/relaunch retained
both workouts (four completed sets, 34 reps, 682.5 kg total volume), with one
distinct gym day and a one-day streak. Both routines had been deleted; their
original workout snapshots remained readable.

### Cleanup and regression coverage

Routine numeric inputs now have a Done keyboard action. Unchanged logged values,
completion states, and notes avoid redundant storage writes. Starting a workout
sorts its completed history once and reuses it for all planned sets. The tracked
Xcode user workspace settings were removed; `xcuserdata/` remains ignored.

The data suite covers disk-store reopen, cascaded deletion, immutable history,
partial and discarded workouts, kg/lb conversion, date boundaries, empty states,
and finishing a persisted active workout after its routine has been deleted.
It also checks that re-entering unchanged values preserves a completed set.
Final result: **39 tests in 7 suites passed**. Debug and Release simulator builds
and an unsigned Release build for generic iOS hardware succeeded. Hardware
compilation does not substitute for installing and testing on a real device.

Run the suite with `swift test`. The app builds with:

```sh
xcodebuild -project 'Gym track.xcodeproj' -scheme 'Gym track' \
  -configuration Release -destination 'generic/platform=iOS Simulator' \
  -derivedDataPath /tmp/gym-verification CODE_SIGNING_ALLOWED=NO build
```

### CPU and RAM

Live measurements use one-second samples of the app process's resident memory
(`ps` RSS, converted from KiB to MiB) and cumulative user/system CPU time. CPU is
the CPU-time delta divided by elapsed wall time, where 100% means one host core.
These are simulator process measurements, including loaded system frameworks;
they are not physical-iPhone memory footprint or battery measurements. Samples
exclude the separate Device Hub process. Interactive bursts include keyboard,
navigation, rendering, and storage work. No precise screen-latency measurement
was taken; no visible stalls or crashes occurred in the exercised flows.

The live sampling window ran from 19:16:17 to 19:39:40 Asia/Dhaka, across three
app processes. The longer workout lasted 16 minutes 50 seconds, including rest,
backgrounding, and an app update/relaunch. The long rest sample below includes
a final set completion and the transition to background. Raw one-second samples
are in [Testing/Phase10/simulator-resources.csv](Testing/Phase10/simulator-resources.csv);
timestamps in that file are UTC. CPU averages below use elapsed time between
samples, excluding gaps longer than two seconds.

| Phase | Measured duration | CPU average / peak | RSS range (MiB) |
| --- | --- | --- | --- |
| Initial routine/logging flows | 1m 58s | 10.02% / 67.23% | 376.23–455.94 |
| Resume, finish, History, Calendar, delete | 2m 54s | 5.56% / 66.47% | 374.34–465.95 |
| Longer workout/rest | 14m 20s wall; 9m 41s sampled | 0.73% / 25.67% | 107.25–465.66 |
| Background | 51.5s | 0.00% / 0.00% | 275.91–294.36 |
| Flows after cleanup | 2m 39s | 7.90% / 75.45% | 383.00–464.63 |

The longer sample has three sampling interruptions (83.17s, 169.28s, 26.24s);
it is not an uninterrupted endurance test. Its resident memory fell from
465.64 to 294.36 MiB, and the background interval added no measurable CPU time
at `ps`'s 0.01-second precision. Interactive CPU spikes subsided during rest.
These observations showed no sustained CPU load or steadily growing resident
memory in this small-data smoke test. They do not establish an absence of leaks,
large-history performance, physical-device efficiency, or acceptable battery use.
The simulator emitted UIKit/CoreAnimation diagnostics; a targeted app Storage
and Core Data error-log query returned no errors during the checked interval.

### Battery and physical-device follow-up

Battery impact remains **unverified**: device discovery found simulators only.
Simulator battery indicators cannot establish real drain. Phase 10 is therefore
pending physical-device energy validation, despite the completed simulator and
data checks.

On an unplugged iPhone, record its model, iOS/build, build configuration, battery
health, starting charge, brightness, connectivity, Low Power Mode, temperature,
and start/end times. Run a 10-minute routine/logging/history/calendar session,
then a 45–60-minute workout with realistic rest periods, and a 5-minute background
interval. Record ending charge, CPU average/peak, memory baseline/peak/end,
energy impact from device profiling, and any warmth, stalls, or sustained work
after backgrounding. Compare against an idle baseline under the same conditions
before claiming acceptable battery use.
