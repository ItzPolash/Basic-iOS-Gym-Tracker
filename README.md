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
