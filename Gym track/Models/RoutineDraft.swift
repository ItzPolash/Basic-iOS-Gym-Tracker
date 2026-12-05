import Foundation
import SwiftData

/// Value types keep unfinished edits out of SwiftData and its autosave.
struct RoutineDraft {
    var name: String
    var exercises: [ExerciseDraft]

    init(routine: Routine? = nil) {
        name = routine?.name ?? ""
        exercises = routine?.orderedExercises.map { ExerciseDraft(exercise: $0) }
            ?? [ExerciseDraft()]
    }

    var validationMessage: String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter a routine name."
        }
        if exercises.isEmpty {
            return "Add at least one exercise."
        }
        if exercises.contains(where: {
            $0.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }) {
            return "Enter a name for every exercise."
        }
        if exercises.contains(where: {
            !(1...100).contains($0.sets.count) || $0.sets.contains {
                !$0.weight.isFinite || $0.weight < 0 || !(1...1000).contains($0.reps)
            }
        }) {
            return "Use 1–100 sets, a weight of zero or more, and 1–1,000 reps per set."
        }
        return nil
    }

    @MainActor
    @discardableResult
    func save(routine: Routine? = nil, in context: ModelContext) throws -> Routine {
        if let validationMessage {
            throw ValidationError(message: validationMessage)
        }

        let savedRoutine = routine ?? Routine(name: "")
        if routine == nil {
            context.insert(savedRoutine)
        }
        savedRoutine.name = name.trimmingCharacters(in: .whitespacesAndNewlines)

        let existingExercises = savedRoutine.exercises
        let keptIDs = Set(exercises.map(\.id))
        for exercise in existingExercises where !keptIDs.contains(exercise.id) {
            context.delete(exercise)
        }
        savedRoutine.exercises = exercises.enumerated().map { position, draft in
            let exercise = existingExercises.first { $0.id == draft.id }
                ?? Exercise(name: "")
            exercise.name = draft.name.trimmingCharacters(in: .whitespacesAndNewlines)
            exercise.targetSets = draft.targetSets
            exercise.targetReps = draft.targetReps
            exercise.setTargets = draft.sets
            exercise.position = position
            return exercise
        }

        do {
            try context.save()
            return savedRoutine
        } catch {
            context.rollback()
            throw error
        }
    }

    struct ValidationError: LocalizedError {
        var message: String
        var errorDescription: String? { message }
    }
}

struct ExerciseDraft: Identifiable {
    var id: UUID
    var name: String
    var sets: [RoutineSetTarget]

    var targetSets: Int {
        get { sets.count }
        set {
            if newValue < sets.count {
                sets = Array(sets.prefix(max(0, newValue)))
            } else {
                let last = sets.last ?? RoutineSetTarget()
                sets += (sets.count..<newValue).map { _ in
                    RoutineSetTarget(weight: last.weight, reps: last.reps)
                }
            }
        }
    }

    var targetReps: Int {
        get { sets.first?.reps ?? 10 }
        set {
            for index in sets.indices { sets[index].reps = newValue }
        }
    }

    init(exercise: Exercise? = nil) {
        id = exercise?.id ?? UUID()
        name = exercise?.name ?? ""
        sets = exercise?.plannedSets ?? (0..<3).map { _ in RoutineSetTarget() }
    }
}
