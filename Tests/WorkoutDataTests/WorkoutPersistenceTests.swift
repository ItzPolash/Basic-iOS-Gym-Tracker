import Foundation
import SwiftData
import Testing
@testable import WorkoutData

@MainActor
struct WorkoutPersistenceTests {
    @Test
    func savesAndReopensCompleteWorkoutGraph() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")
        let startedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let completedAt = startedAt.addingTimeInterval(3_600)

        let sessionID = try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = Routine(name: "Push day", notes: "Warm up first", createdAt: startedAt)
            routine.exercises = [
                Exercise(name: "Shoulder press", position: 1),
                Exercise(name: "Bench press", notes: "Pause at the bottom", position: 0)
            ]
            context.insert(routine)

            let session = WorkoutSession(routine: routine, startedAt: startedAt)
            session.completedAt = completedAt
            session.notes = "Felt strong"
            let exercise = try #require(session.orderedExercises.first)
            exercise.sets = [
                WorkoutSet(position: 1, reps: 8, weight: 100, weightUnit: .pounds),
                WorkoutSet(
                    position: 0, reps: 10, weight: 42.5, notes: "Good form", isCompleted: true
                )
            ]
            context.insert(session)
            try context.save()
            return session.id
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = try #require(context.fetch(FetchDescriptor<Routine>()).first)
            let session = try #require(context.fetch(FetchDescriptor<WorkoutSession>()).first)
            #expect(routine.name == "Push day")
            #expect(routine.notes == "Warm up first")
            #expect(routine.createdAt == startedAt)
            #expect(routine.orderedExercises.map(\.name) == ["Bench press", "Shoulder press"])
            #expect(routine.exercises.allSatisfy { $0.routine?.id == routine.id })
            #expect(routine.sessions.map(\.id) == [sessionID])
            #expect(session.id == sessionID)
            #expect(session.routine?.id == routine.id)
            #expect(session.name == "Push day")
            #expect(session.startedAt == startedAt)
            #expect(session.completedAt == completedAt)
            #expect(session.notes == "Felt strong")
            let exercise = try #require(session.orderedExercises.first)
            #expect(exercise.name == "Bench press")
            #expect(exercise.notes == "Pause at the bottom")
            #expect(exercise.session?.id == sessionID)
            let sets = exercise.orderedSets
            #expect(sets.count == 2)
            let firstSet = try #require(sets.first)
            #expect(firstSet.exercise?.id == exercise.id)
            #expect(firstSet.reps == 10)
            #expect(firstSet.weight == 42.5)
            #expect(firstSet.weightUnit == .kilograms)
            #expect(firstSet.notes == "Good form")
            #expect(firstSet.isCompleted)
            #expect(sets.last?.weightUnit == .pounds)

            firstSet.reps = 12
            firstSet.weight = 45
            firstSet.notes = "Updated after the workout"
            try context.save()
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let sets = try context.fetch(FetchDescriptor<WorkoutSet>())
            let updatedSet = try #require(sets.first { $0.position == 0 })
            #expect(updatedSet.reps == 12)
            #expect(updatedSet.weight == 45)
            #expect(updatedSet.notes == "Updated after the workout")
        }
    }

    @Test
    func deletingRoutinePreservesWorkoutHistory() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = Routine(name: "Leg day", notes: "Original routine notes")
            routine.exercises = [Exercise(name: "Squat", notes: "Original exercise notes")]
            context.insert(routine)
            let session = WorkoutSession(routine: routine)
            session.exercises[0].sets = [WorkoutSet(reps: 5, weight: 80)]
            context.insert(session)
            try context.save()

            routine.name = "Renamed routine"
            routine.notes = "Changed routine notes"
            routine.exercises[0].name = "Renamed exercise"
            routine.exercises[0].notes = "Changed exercise notes"
            try context.save()
            #expect(session.name == "Leg day")
            #expect(session.notes == "Original routine notes")
            #expect(session.exercises[0].name == "Squat")
            #expect(session.exercises[0].notes == "Original exercise notes")

            context.delete(routine)
            try context.save()
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
            #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)
            let session = try #require(context.fetch(FetchDescriptor<WorkoutSession>()).first)
            #expect(session.routine == nil)
            #expect(session.name == "Leg day")
            #expect(session.notes == "Original routine notes")
            #expect(session.exercises.first?.name == "Squat")
            #expect(session.exercises.first?.sets.first?.weight == 80)
        }
    }

    @Test
    func deletingSessionRemovesItsExercisesAndSetsOnly() throws {
        let directory = try makeTemporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = Routine(name: "Pull day")
            routine.exercises = [Exercise(name: "Pull-up")]
            context.insert(routine)
            let session = WorkoutSession(routine: routine)
            session.exercises[0].sets = [WorkoutSet(reps: 8)]
            context.insert(session)
            try context.save()
            context.delete(session)
            try context.save()
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 0)
            #expect(try context.fetchCount(FetchDescriptor<WorkoutExercise>()) == 0)
            #expect(try context.fetchCount(FetchDescriptor<WorkoutSet>()) == 0)
            let routine = try #require(context.fetch(FetchDescriptor<Routine>()).first)
            #expect(routine.sessions.isEmpty)
            #expect(routine.exercises.first?.name == "Pull-up")
        }
    }

    private func makeTemporaryDirectory() throws -> URL {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorkoutDataTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return directory
    }
}
