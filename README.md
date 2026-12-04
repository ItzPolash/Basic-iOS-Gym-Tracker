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

Run the data-layer persistence and deletion tests on macOS with `swift test`.
These tests save to isolated disk stores, release the containers, and reopen them
to verify records, relationships, and edits survive. Build the app using the
`Gym track` scheme in Xcode.
