import Foundation
import SwiftData

@Model
final class Routine {
    @Attribute(.unique) var id: UUID
    var name: String
    var notes: String
    var createdAt: Date

    @Relationship(deleteRule: .cascade, inverse: \Exercise.routine)
    var exercises: [Exercise] = []

    @Relationship(deleteRule: .nullify, inverse: \WorkoutSession.routine)
    var sessions: [WorkoutSession] = []

    var orderedExercises: [Exercise] {
        exercises.sorted { $0.position < $1.position }
    }

    init(name: String, notes: String = "", createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.notes = notes
        self.createdAt = createdAt
    }
}

/// An exercise template owned by a routine. Sessions keep their own snapshots.
@Model
final class Exercise {
    @Attribute(.unique) var id: UUID
    var name: String
    var notes: String
    var position: Int
    var targetSets: Int = 3
    var targetReps: Int = 10
    var setTargets: [RoutineSetTarget] = []
    var routine: Routine?

    init(
        name: String, notes: String = "", position: Int = 0,
        targetSets: Int = 3, targetReps: Int = 10
    ) {
        self.id = UUID()
        self.name = name
        self.notes = notes
        self.position = position
        self.targetSets = targetSets
        self.targetReps = targetReps
    }
}

@Model
final class WorkoutSession {
    @Attribute(.unique) var id: UUID
    var name: String
    var startedAt: Date
    var completedAt: Date?
    var notes: String
    var routine: Routine?

    @Relationship(deleteRule: .cascade, inverse: \WorkoutExercise.session)
    var exercises: [WorkoutExercise] = []

    var orderedExercises: [WorkoutExercise] {
        exercises.sorted { $0.position < $1.position }
    }

    init(
        name: String,
        startedAt: Date = .now,
        completedAt: Date? = nil,
        notes: String = ""
    ) {
        self.id = UUID()
        self.name = name
        self.startedAt = startedAt
        self.completedAt = completedAt
        self.notes = notes
    }

    /// Copies the routine so future template changes cannot alter workout history.
    convenience init(routine: Routine, startedAt: Date = .now) {
        self.init(name: routine.name, startedAt: startedAt, notes: routine.notes)
        self.routine = routine
        self.exercises = routine.orderedExercises.map {
            WorkoutExercise(name: $0.name, notes: $0.notes, position: $0.position,
                            sourceExerciseID: $0.id)
        }
    }
}

@Model
final class WorkoutExercise {
    @Attribute(.unique) var id: UUID
    var name: String
    var notes: String
    var position: Int
    var sourceExerciseID: UUID? = nil
    var session: WorkoutSession?

    @Relationship(deleteRule: .cascade, inverse: \WorkoutSet.exercise)
    var sets: [WorkoutSet] = []

    var orderedSets: [WorkoutSet] {
        sets.sorted { $0.position < $1.position }
    }

    init(name: String, notes: String = "", position: Int = 0, sourceExerciseID: UUID? = nil) {
        self.id = UUID()
        self.name = name
        self.notes = notes
        self.position = position
        self.sourceExerciseID = sourceExerciseID
    }
}

enum WeightUnit: String, Codable, CaseIterable {
    case kilograms = "kg"
    case pounds = "lb"
}

/// Independent planned values for every set in a routine.
struct RoutineSetTarget: Codable, Identifiable {
    var id: UUID = UUID()
    var weight: Double = 0
    var reps: Int = 10
}

extension Exercise {
    var plannedSets: [RoutineSetTarget] {
        if !setTargets.isEmpty { return setTargets }
        return (0..<max(0, targetSets)).map { _ in RoutineSetTarget(reps: targetReps) }
    }
}

/// Reps, weight, and notes belong to each individual set.
@Model
final class WorkoutSet {
    @Attribute(.unique) var id: UUID
    var position: Int
    var reps: Int
    var weight: Double
    var weightUnit: WeightUnit
    var notes: String
    var isCompleted: Bool
    var exercise: WorkoutExercise?

    init(
        position: Int = 0,
        reps: Int = 0,
        weight: Double = 0,
        weightUnit: WeightUnit = .kilograms,
        notes: String = "",
        isCompleted: Bool = false
    ) {
        self.id = UUID()
        self.position = position
        self.reps = reps
        self.weight = weight
        self.weightUnit = weightUnit
        self.notes = notes
        self.isCompleted = isCompleted
    }
}
