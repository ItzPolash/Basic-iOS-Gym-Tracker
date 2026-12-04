import Foundation
import SwiftData
import Testing
@testable import WorkoutData

@MainActor
struct RoutineDraftTests {
    @Test
    func createsAndEditsRoutineAcrossStoreReopens() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("RoutineDraftTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")

        let routineID = try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            var draft = RoutineDraft()
            draft.name = "  Push day\n"
            draft.exercises[0].name = " Bench press "
            draft.exercises[0].targetSets = 4
            draft.exercises[0].targetReps = 8
            var press = ExerciseDraft()
            press.name = "Shoulder press"
            draft.exercises.append(press)
            let routine = try draft.save(in: context)
            return routine.id
        }

        let retainedExerciseID = try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = try #require(context.fetch(FetchDescriptor<Routine>()).first)
            #expect(routine.id == routineID)
            #expect(routine.name == "Push day")
            #expect(routine.orderedExercises.map(\.name) == ["Bench press", "Shoulder press"])
            #expect(routine.orderedExercises.map(\.targetSets) == [4, 3])
            #expect(routine.orderedExercises.map(\.targetReps) == [8, 10])
            #expect(routine.exercises.allSatisfy { $0.routine?.id == routine.id })

            routine.notes = "Keep routine notes"
            let retainedExercise = routine.orderedExercises[1]
            retainedExercise.notes = "Keep exercise notes"
            var draft = RoutineDraft(routine: routine)
            draft.name = "Upper body"
            draft.exercises.remove(at: 0)
            draft.exercises[0].name = "Overhead press"
            draft.exercises[0].targetSets = 5
            draft.exercises[0].targetReps = 6
            var row = ExerciseDraft()
            row.name = "Row"
            draft.exercises.insert(row, at: 0)
            try draft.save(routine: routine, in: context)
            return retainedExercise.id
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routines = try context.fetch(FetchDescriptor<Routine>())
            #expect(routines.count == 1)
            let routine = try #require(routines.first)
            #expect(routine.id == routineID)
            #expect(routine.name == "Upper body")
            #expect(routine.notes == "Keep routine notes")
            #expect(routine.orderedExercises.map(\.name) == ["Row", "Overhead press"])
            #expect(routine.orderedExercises.map(\.position) == [0, 1])
            let retainedExercise = routine.orderedExercises[1]
            #expect(retainedExercise.id == retainedExerciseID)
            #expect(retainedExercise.notes == "Keep exercise notes")
            #expect(retainedExercise.targetSets == 5)
            #expect(retainedExercise.targetReps == 6)
            #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 2)
        }
    }

    @Test
    func unfinishedEditsDoNotChangeStoredRoutine() throws {
        let container = try makeMemoryContainer()
        let context = ModelContext(container)
        let routine = Routine(name: "Leg day")
        routine.exercises = [Exercise(name: "Squat", targetSets: 5, targetReps: 5)]
        context.insert(routine)
        try context.save()

        var draft = RoutineDraft(routine: routine)
        draft.name = "Unfinished name"
        draft.exercises[0].name = "Unfinished exercise"
        draft.exercises[0].targetSets = 1
        draft.exercises.removeAll()
        try context.save()

        let reopenedContext = ModelContext(container)
        let savedRoutine = try #require(reopenedContext.fetch(FetchDescriptor<Routine>()).first)
        #expect(savedRoutine.name == "Leg day")
        #expect(savedRoutine.exercises.first?.name == "Squat")
        #expect(savedRoutine.exercises.first?.targetSets == 5)
        #expect(savedRoutine.exercises.first?.targetReps == 5)
    }

    @Test
    func rejectsInvalidDraftsBeforeMutatingTheStore() throws {
        let container = try makeMemoryContainer()
        let context = ModelContext(container)
        var draft = RoutineDraft()
        #expect(draft.validationMessage != nil)
        #expect(throws: RoutineDraft.ValidationError.self) { try draft.save(in: context) }
        draft.name = "Pull day"
        draft.exercises = []
        #expect(throws: RoutineDraft.ValidationError.self) { try draft.save(in: context) }
        draft.exercises = [ExerciseDraft()]
        draft.exercises[0].name = " \n "
        #expect(throws: RoutineDraft.ValidationError.self) { try draft.save(in: context) }
        draft.exercises[0].name = "Pull-up"
        for invalidSets in [0, -1, 101] {
            draft.exercises[0].targetSets = invalidSets
            #expect(throws: RoutineDraft.ValidationError.self) { try draft.save(in: context) }
        }
        draft.exercises[0].targetSets = 3
        for invalidReps in [0, -1, 1001] {
            draft.exercises[0].targetReps = invalidReps
            #expect(throws: RoutineDraft.ValidationError.self) { try draft.save(in: context) }
        }
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)

        draft.exercises[0].targetReps = 10
        #expect(draft.validationMessage == nil)
        try draft.save(in: context)
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 1)
    }

    private func makeMemoryContainer() throws -> ModelContainer {
        let schema = Schema([Routine.self, Exercise.self, WorkoutSession.self,
                             WorkoutExercise.self, WorkoutSet.self])
        return try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
    }
}
