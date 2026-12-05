import Foundation
import SwiftData
import Testing

@testable import WorkoutData

@MainActor
struct CompletedWorkoutTests {
    @Test
    func finishSavesEveryDetailAndKeepsHistoryIndependentOfTheRoutine() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("CompletedWorkoutTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")
        let startedAt = Date(timeIntervalSince1970: 1_800_000_000)
        let completedAt = startedAt.addingTimeInterval(3_725)

        let sessionID = try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = Routine(name: "Push day")
            let press = Exercise(name: "Bench press", position: 0, targetSets: 2)
            let pushUp = Exercise(name: "Push-up", position: 1, targetSets: 1)
            routine.exercises = [pushUp, press]
            context.insert(routine)
            let workout = try WorkoutLogger.startOrResume(routine: routine, in: context, startedAt: startedAt)
            let exercises = workout.orderedExercises
            let firstSet = exercises[0].orderedSets[0]
            try WorkoutLogger.update(firstSet, weight: 42.5, reps: 8, in: context)
            firstSet.notes = "Paused reps"
            try WorkoutLogger.setCompleted(true, for: firstSet, in: context)
            let unweighted = exercises[1].orderedSets[0]
            try WorkoutLogger.update(unweighted, weight: 0, reps: 15, in: context)
            try WorkoutLogger.setCompleted(true, for: unweighted, in: context)
            try WorkoutLogger.updateNotes("Controlled tempo", for: exercises[0], in: context)
            try WorkoutLogger.updateNotes("Felt strong\nAdded a pause to each rep.", for: workout, in: context)
            try WorkoutLogger.finish(workout, in: context, at: completedAt)
            // A repeated finish cannot create another record or change the workout date.
            #expect(throws: WorkoutLogger.LogError.self) {
                try WorkoutLogger.finish(workout, in: context, at: completedAt.addingTimeInterval(60))
            }
            return workout.id
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let finished = try context.fetch(
                FetchDescriptor<WorkoutSession>(
                    predicate: #Predicate { $0.completedAt != nil }
                ))
            #expect(finished.count == 1)
            let workout = try #require(finished.first)
            #expect(workout.id == sessionID)
            #expect(workout.name == "Push day")
            #expect(workout.startedAt == startedAt)
            #expect(workout.completedAt == completedAt)
            #expect(workout.notes == "Felt strong\nAdded a pause to each rep.")
            #expect(workout.orderedExercises.map(\.name) == ["Bench press", "Push-up"])
            #expect(workout.orderedExercises.map { $0.orderedSets.count } == [2, 1])
            #expect(workout.orderedExercises[0].notes == "Controlled tempo")
            let sets = workout.orderedExercises.flatMap(\.orderedSets)
            #expect(sets.map(\.weight) == [42.5, 0, 0])
            #expect(sets.map(\.reps) == [8, 10, 15])
            #expect(sets.map(\.weightUnit) == [.kilograms, .kilograms, .kilograms])
            #expect(sets.map(\.isCompleted) == [true, false, true])
            #expect(sets[0].notes == "Paused reps")
            #expect(workout.completedSetCount == 2)
            #expect(workout.skippedSetCount == 1)
            #expect(workout.completedVolumeInKilograms == 340)
            #expect(workout.formattedDuration(at: completedAt.addingTimeInterval(600)) == "1:02:05")

            let routine = try #require(workout.routine)
            var edited = RoutineDraft(routine: routine)
            edited.name = "Updated plan"
            edited.exercises[0].name = "Dumbbell press"
            edited.exercises[0].sets = [RoutineSetTarget(weight: 25, reps: 12)]
            try edited.save(routine: routine, in: context)
            context.delete(routine)
            try context.save()
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let workout = try #require(context.fetch(FetchDescriptor<WorkoutSession>()).first)
            #expect(workout.id == sessionID)
            #expect(workout.routine == nil)
            #expect(workout.name == "Push day")
            #expect(workout.startedAt == startedAt)
            #expect(workout.completedAt == completedAt)
            #expect(workout.orderedExercises.map(\.name) == ["Bench press", "Push-up"])
            #expect(workout.orderedExercises.flatMap(\.orderedSets).map(\.weight) == [42.5, 0, 0])
            #expect(workout.notes == "Felt strong\nAdded a pause to each rep.")
        }
    }

    @Test
    func failedValidationLeavesTheWorkoutActiveAndCanBeRetried() throws {
        let schema = Schema([
            Routine.self, Exercise.self, WorkoutSession.self,
            WorkoutExercise.self, WorkoutSet.self,
        ])
        let container = try ModelContainer(
            for: schema,
            configurations: [
                ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
            ])
        let context = ModelContext(container)
        let routine = Routine(name: "Leg day")
        routine.exercises = [Exercise(name: "Squat", targetSets: 1)]
        context.insert(routine)
        let workout = try WorkoutLogger.startOrResume(routine: routine, in: context)
        let set = try #require(workout.exercises.first?.sets.first)
        try WorkoutLogger.setCompleted(true, for: set, in: context)
        set.reps = 0
        try context.save()

        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.finish(workout, in: context)
        }
        #expect(workout.completedAt == nil)
        #expect(
            try context.fetchCount(
                FetchDescriptor<WorkoutSession>(
                    predicate: #Predicate { $0.completedAt != nil }
                )) == 0)
        #expect(try WorkoutLogger.startOrResume(routine: routine, in: context).id == workout.id)

        try WorkoutLogger.update(set, weight: 80, reps: 5, in: context)
        try WorkoutLogger.setCompleted(true, for: set, in: context)
        try WorkoutLogger.finish(workout, in: context)
        #expect(workout.completedAt != nil)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 1)
    }
}
