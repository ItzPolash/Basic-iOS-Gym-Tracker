import Foundation
import SwiftData

@MainActor
enum WorkoutLogger {
    static func startOrResume(
        routine: Routine, in context: ModelContext, startedAt: Date = .now
    ) throws -> WorkoutSession {
        if let active = routine.sessions.filter({ $0.completedAt == nil })
            .max(by: { $0.startedAt < $1.startedAt }) {
            return active
        }
        let session = WorkoutSession(routine: routine, startedAt: startedAt)
        context.insert(session)
        let finishedWorkouts = finishedWorkouts(for: routine)
        for (template, exercise) in zip(routine.orderedExercises, session.orderedExercises) {
            exercise.sets = template.plannedSets.enumerated().map { position, target in
                let previousSet = previousCompletedSet(for: exercise, position: position, in: finishedWorkouts)
                return WorkoutSet(
                    position: position, reps: previousSet?.reps ?? target.reps,
                    weight: previousSet.map(weightInKilograms) ?? target.weight
                )
            }
        }
        try persist(context)
        return session
    }

    static func update(
        _ set: WorkoutSet, weight: Double, reps: Int, in context: ModelContext
    ) throws {
        try requireActive(set.exercise?.session)
        try validate(weight: weight, reps: reps)
        // Completion also calls update; unchanged values need no extra disk save.
        guard set.weight != weight || set.reps != reps || set.weightUnit != .kilograms else { return }
        set.isCompleted = false
        set.weight = weight
        set.weightUnit = .kilograms
        set.reps = reps
        try persist(context)
    }

    static func setCompleted(_ completed: Bool, for set: WorkoutSet, in context: ModelContext) throws {
        try requireActive(set.exercise?.session)
        if completed { try validate(weight: set.weight, reps: set.reps) }
        guard set.isCompleted != completed else { return }
        set.isCompleted = completed
        try persist(context)
    }

    static func updateNotes(_ notes: String, for session: WorkoutSession, in context: ModelContext) throws {
        try requireActive(session)
        guard session.notes != notes else { return }
        session.notes = notes
        try persist(context)
    }

    static func updateNotes(_ notes: String, for exercise: WorkoutExercise, in context: ModelContext) throws {
        try requireActive(exercise.session)
        guard exercise.notes != notes else { return }
        exercise.notes = notes
        try persist(context)
    }

    static func addSet(to exercise: WorkoutExercise, in context: ModelContext) throws {
        try requireActive(exercise.session)
        guard exercise.sets.count < 100 else { throw LogError("Use at most 100 sets per exercise.") }
        let position = (exercise.sets.map(\.position).max() ?? -1) + 1
        let previousSet = exercise.session?.routine.flatMap {
            previousCompletedSet(for: exercise, position: position, in: finishedWorkouts(for: $0))
        }
        let fallback = exercise.orderedSets.last
        exercise.sets.append(WorkoutSet(
            position: position, reps: previousSet?.reps ?? fallback?.reps ?? 10,
            weight: (previousSet ?? fallback).map(weightInKilograms) ?? 0
        ))
        try persist(context)
    }

    static func finish(_ session: WorkoutSession, in context: ModelContext, at date: Date = .now) throws {
        try requireActive(session)
        guard session.completedSetCount > 0 else {
            throw LogError("Complete at least one set, or discard this workout.")
        }
        for exercise in session.exercises {
            for set in exercise.sets where set.isCompleted {
                try validate(weight: set.weight, reps: set.reps)
            }
        }
        session.completedAt = date
        try persist(context)
    }

    static func discardEmptyWorkout(_ session: WorkoutSession, in context: ModelContext) throws {
        try requireActive(session)
        guard session.completedSetCount == 0 else {
            throw LogError("This workout has completed sets. Finish it to save your training.")
        }
        context.delete(session)
        try persist(context)
    }

    static func removeLastSet(from exercise: WorkoutExercise, in context: ModelContext) throws {
        try requireActive(exercise.session)
        guard exercise.sets.count > 1, let last = exercise.orderedSets.last else {
            throw LogError("Keep at least one set per exercise.")
        }
        context.delete(last)
        try persist(context)
    }

    private static func matchingExercise(
        _ exercise: WorkoutExercise, in previous: WorkoutSession?
    ) -> WorkoutExercise? {
        previous?.exercises.first {
            if let sourceID = $0.sourceExerciseID { return sourceID == exercise.sourceExerciseID }
            // Sessions saved before exercise IDs were recorded can still supply defaults.
            return $0.position == exercise.position && $0.name == exercise.name
        }
    }

    private static func finishedWorkouts(for routine: Routine) -> [WorkoutSession] {
        routine.sessions.filter { $0.completedAt != nil }.sorted {
            ($0.completedAt ?? .distantPast) > ($1.completedAt ?? .distantPast)
        }
    }

    /// Skipped sets keep their last performed values, even across partial workouts.
    private static func previousCompletedSet(
        for exercise: WorkoutExercise, position: Int, in finishedWorkouts: [WorkoutSession]
    ) -> WorkoutSet? {
        for workout in finishedWorkouts {
            if let set = matchingExercise(exercise, in: workout)?.sets.first(where: {
                $0.position == position && $0.isCompleted
            }) {
                return set
            }
        }
        return nil
    }

    private static func weightInKilograms(_ set: WorkoutSet) -> Double {
        set.weightUnit == .pounds ? set.weight * 0.45359237 : set.weight
    }

    private static func requireActive(_ session: WorkoutSession?) throws {
        guard let session, session.completedAt == nil else {
            throw LogError("Completed workouts cannot be changed.")
        }
    }

    private static func validate(weight: Double, reps: Int) throws {
        guard weight.isFinite, weight >= 0, (1...1000).contains(reps) else {
            throw LogError("Enter a weight of zero or more and 1–1,000 reps.")
        }
    }

    private static func persist(_ context: ModelContext) throws {
        do { try context.save() }
        catch { context.rollback(); throw error }
    }

    struct LogError: LocalizedError {
        let message: String
        init(_ message: String) { self.message = message }
        var errorDescription: String? { message }
    }
}
