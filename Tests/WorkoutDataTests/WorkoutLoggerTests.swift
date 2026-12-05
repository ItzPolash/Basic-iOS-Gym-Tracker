import Foundation
import SwiftData
import Testing
@testable import WorkoutData

@MainActor
struct WorkoutLoggerTests {
    @Test
    func notesSurviveRelaunchAndFinishWithoutChangingTheRoutine() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorkoutNotesTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = makeRoutine(in: context)
            routine.notes = "Routine instructions"
            routine.exercises[0].notes = "Keep your back straight"
            let workout = try WorkoutLogger.startOrResume(routine: routine, in: context)
            try WorkoutLogger.updateNotes("Feeling strong\nSlept well", for: workout, in: context)
            try WorkoutLogger.updateNotes("Use the neutral grip", for: workout.exercises[0], in: context)
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = try #require(context.fetch(FetchDescriptor<Routine>()).first)
            let resumed = try WorkoutLogger.startOrResume(routine: routine, in: context)
            #expect(resumed.notes == "Feeling strong\nSlept well")
            #expect(resumed.exercises[0].notes == "Use the neutral grip")
            #expect(routine.notes == "Routine instructions")
            #expect(routine.exercises[0].notes == "Keep your back straight")
            try WorkoutLogger.setCompleted(true, for: resumed.orderedExercises[0].orderedSets[0], in: context)
            try WorkoutLogger.finish(resumed, in: context)
            #expect(throws: WorkoutLogger.LogError.self) {
                try WorkoutLogger.updateNotes("Changed", for: resumed, in: context)
            }
            #expect(throws: WorkoutLogger.LogError.self) {
                try WorkoutLogger.updateNotes("Changed", for: resumed.exercises[0], in: context)
            }
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let workout = try #require(context.fetch(FetchDescriptor<WorkoutSession>()).first)
            #expect(workout.completedAt != nil)
            #expect(workout.notes == "Feeling strong\nSlept well")
            #expect(workout.exercises[0].notes == "Use the neutral grip")
        }
    }

    @Test
    func summaryCountsOnlyPerformedSetsAndFreezesDurationAtFinish() {
        let startedAt = Date(timeIntervalSince1970: 100)
        let workout = WorkoutSession(name: "Upper body", startedAt: startedAt)
        #expect(workout.completionProgress == 0)
        #expect(workout.completedVolumeInKilograms == 0)
        let exercise = WorkoutExercise(name: "Row")
        workout.exercises = [exercise]
        exercise.sets = [
            WorkoutSet(reps: 10, weight: 20, isCompleted: true),
            WorkoutSet(reps: 5, weight: 100, weightUnit: .pounds, isCompleted: true),
            WorkoutSet(reps: 100, weight: 1000),
            WorkoutSet(reps: 12, weight: 0, isCompleted: true)
        ]
        #expect(workout.totalSetCount == 4)
        #expect(workout.completedSetCount == 3)
        #expect(workout.completionProgress == 0.75)
        #expect(abs(workout.completedVolumeInKilograms - 426.796185) < 0.000001)
        #expect(workout.elapsedTime(at: Date(timeIntervalSince1970: 160)) == 60)
        #expect(workout.elapsedTime(at: Date(timeIntervalSince1970: 90)) == 0)
        workout.completedAt = Date(timeIntervalSince1970: 220)
        #expect(workout.elapsedTime(at: Date(timeIntervalSince1970: 500)) == 120)
    }

    @Test
    func partialWorkoutPersistsAndUpdatesOnlyPerformedSetsWithoutChangingRoutine() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("PartialWorkoutTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")

        let partialID = try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            var draft = RoutineDraft()
            draft.name = "Back day"
            draft.exercises[0].name = "Row"
            draft.exercises[0].sets = [
                RoutineSetTarget(weight: 20, reps: 12), RoutineSetTarget(weight: 25, reps: 10)
            ]
            var pulldown = ExerciseDraft()
            pulldown.name = "Pulldown"
            pulldown.sets = [RoutineSetTarget(weight: 30, reps: 8)]
            draft.exercises.append(pulldown)
            let routine = try draft.save(in: context)
            let fullWorkout = try WorkoutLogger.startOrResume(routine: routine, in: context)
            for (index, set) in fullWorkout.orderedExercises.flatMap(\.orderedSets).enumerated() {
                try WorkoutLogger.update(set, weight: Double(40 + index * 5), reps: 10 - index, in: context)
                try WorkoutLogger.setCompleted(true, for: set, in: context)
            }
            try WorkoutLogger.finish(fullWorkout, in: context, at: Date(timeIntervalSince1970: 100))

            let partial = try WorkoutLogger.startOrResume(routine: routine, in: context)
            let sets = partial.orderedExercises.flatMap(\.orderedSets)
            try WorkoutLogger.update(sets[0], weight: 60, reps: 6, in: context)
            try WorkoutLogger.setCompleted(true, for: sets[0], in: context)
            // These unchecked edits must never override earlier performed values.
            try WorkoutLogger.update(sets[1], weight: 999, reps: 99, in: context)
            try WorkoutLogger.update(sets[2], weight: 888, reps: 88, in: context)
            try WorkoutLogger.finish(partial, in: context, at: Date(timeIntervalSince1970: 200))
            return partial.id
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = try #require(context.fetch(FetchDescriptor<Routine>()).first)
            let finished = try context.fetch(FetchDescriptor<WorkoutSession>(
                predicate: #Predicate { $0.completedAt != nil }
            ))
            #expect(finished.count == 2)
            let partial = try #require(finished.first { $0.id == partialID })
            #expect(partial.completedAt == Date(timeIntervalSince1970: 200))
            #expect(partial.orderedExercises.flatMap(\.orderedSets).map(\.isCompleted) == [true, false, false])
            #expect(routine.name == "Back day")
            #expect(routine.orderedExercises.map(\.name) == ["Row", "Pulldown"])
            #expect(routine.orderedExercises.flatMap(\.plannedSets).map(\.weight) == [20, 25, 30])
            #expect(routine.orderedExercises.flatMap(\.plannedSets).map(\.reps) == [12, 10, 8])

            let next = try WorkoutLogger.startOrResume(routine: routine, in: context)
            #expect(next.id != partialID)
            let sets = next.orderedExercises.flatMap(\.orderedSets)
            #expect(sets.map(\.weight) == [60, 45, 50])
            #expect(sets.map(\.reps) == [6, 9, 8])
            #expect(sets.allSatisfy { !$0.isCompleted })
            // Skipping that same set again must still preserve its earlier values.
            try WorkoutLogger.setCompleted(true, for: sets[0], in: context)
            try WorkoutLogger.finish(next, in: context, at: Date(timeIntervalSince1970: 300))
            let afterAnotherPartial = try WorkoutLogger.startOrResume(routine: routine, in: context)
            #expect(afterAnotherPartial.orderedExercises.flatMap(\.orderedSets).map(\.weight) == [60, 45, 50])
        }
    }

    @Test(arguments: [false, true])
    func emptyWorkoutsRequireDiscardAndKeepExistingDefaults(hasPlannedSets: Bool) throws {
        let container = try memoryContainer()
        let context = ModelContext(container)
        let routine = makeRoutine(in: context)
        if !hasPlannedSets { routine.exercises[0].targetSets = 0 }
        let workout = try WorkoutLogger.startOrResume(routine: routine, in: context)
        let workoutID = workout.id
        if let set = workout.orderedExercises[0].orderedSets.first {
            try WorkoutLogger.update(set, weight: 100, reps: 1, in: context)
            try WorkoutLogger.setCompleted(true, for: set, in: context)
            try WorkoutLogger.setCompleted(false, for: set, in: context)
        }
        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.finish(workout, in: context)
        }
        #expect(workout.completedAt == nil)
        #expect(try WorkoutLogger.startOrResume(routine: routine, in: context).id == workoutID)
        try WorkoutLogger.discardEmptyWorkout(workout, in: context)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutExercise>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSet>()) == 0)
        #expect(routine.sessions.isEmpty)

        let next = try WorkoutLogger.startOrResume(routine: routine, in: context)
        #expect(next.id != workoutID)
        #expect(next.exercises.flatMap(\.sets).allSatisfy { $0.weight == 0 && $0.reps == 10 })
    }

    @Test
    func discardDeletesOnlyTheEmptySessionAndPersistsAfterReopening() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiscardWorkoutTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")

        let finishedID = try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = makeRoutine(in: context)
            let finished = try WorkoutLogger.startOrResume(routine: routine, in: context)
            let set = finished.orderedExercises[0].orderedSets[0]
            try WorkoutLogger.update(set, weight: 40, reps: 8, in: context)
            try WorkoutLogger.setCompleted(true, for: set, in: context)
            #expect(throws: WorkoutLogger.LogError.self) {
                try WorkoutLogger.discardEmptyWorkout(finished, in: context)
            }
            try WorkoutLogger.finish(finished, in: context)
            #expect(throws: WorkoutLogger.LogError.self) {
                try WorkoutLogger.discardEmptyWorkout(finished, in: context)
            }
            let empty = try WorkoutLogger.startOrResume(routine: routine, in: context)
            try WorkoutLogger.update(empty.orderedExercises[0].orderedSets[0], weight: 999, reps: 99, in: context)
            try WorkoutLogger.updateNotes("Discard this note too", for: empty, in: context)
            try WorkoutLogger.discardEmptyWorkout(empty, in: context)
            return finished.id
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let sessions = try context.fetch(FetchDescriptor<WorkoutSession>())
            #expect(sessions.map(\.id) == [finishedID])
            #expect(try context.fetchCount(FetchDescriptor<WorkoutExercise>()) == 1)
            #expect(try context.fetchCount(FetchDescriptor<WorkoutSet>()) == 3)
            let routine = try #require(context.fetch(FetchDescriptor<Routine>()).first)
            #expect(routine.sessions.map(\.id) == [finishedID])
            #expect(routine.orderedExercises[0].plannedSets.allSatisfy { $0.weight == 0 && $0.reps == 10 })
            let next = try WorkoutLogger.startOrResume(routine: routine, in: context)
            #expect(next.id != finishedID)
            #expect(next.orderedExercises[0].orderedSets[0].weight == 40)
            #expect(next.orderedExercises[0].orderedSets[0].reps == 8)
            #expect(next.notes.isEmpty)
        }
    }

    @Test
    func editingSavedRoutineKeepsHistoryAndReusesExistingExercises() throws {
        let container = try memoryContainer()
        let context = ModelContext(container)
        let routine = makeRoutine(in: context)
        let routineID = routine.id
        let exerciseID = routine.orderedExercises[0].id
        let workout = try WorkoutLogger.startOrResume(routine: routine, in: context)
        let set = workout.orderedExercises[0].orderedSets[0]
        try WorkoutLogger.update(set, weight: 70, reps: 6, in: context)
        try WorkoutLogger.setCompleted(true, for: set, in: context)
        try WorkoutLogger.finish(workout, in: context)

        var edit = RoutineDraft(routine: routine)
        edit.name = "Updated back day"
        edit.exercises[0].name = "Seated row"
        edit.exercises[0].targetSets = 2
        var added = ExerciseDraft()
        added.name = "Pulldown"
        added.sets = [RoutineSetTarget(weight: 35, reps: 12)]
        edit.exercises.append(added)
        try edit.save(routine: routine, in: context)
        #expect(routine.id == routineID)
        #expect(routine.orderedExercises[0].id == exerciseID)
        #expect(routine.name == "Updated back day")
        #expect(routine.orderedExercises.map(\.name) == ["Seated row", "Pulldown"])
        #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 1)
        #expect(workout.name == "Back day")
        #expect(workout.orderedExercises[0].name == "Row")
        #expect(workout.orderedExercises[0].sets.count == 3)
        #expect(set.weight == 70)
        #expect(set.isCompleted)
        let next = try WorkoutLogger.startOrResume(routine: routine, in: context)
        #expect(next.orderedExercises[0].sets.count == 2)
        #expect(next.orderedExercises[0].orderedSets[0].weight == 70)
        #expect(next.orderedExercises[1].orderedSets[0].weight == 35)
        #expect(next.orderedExercises[1].orderedSets[0].reps == 12)
    }

    @Test
    func savesIndependentSetTargetsAndResumesLoggedSetsAfterRelaunch() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorkoutLoggerTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")

        let sessionID = try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            var draft = RoutineDraft()
            draft.name = "Back day"
            draft.exercises[0].name = "Row"
            draft.exercises[0].sets = [
                RoutineSetTarget(weight: 40, reps: 12),
                RoutineSetTarget(weight: 45.5, reps: 10),
                RoutineSetTarget(weight: 50, reps: 8)
            ]
            let routine = try draft.save(in: context)
            let workout = try WorkoutLogger.startOrResume(routine: routine, in: context)
            #expect(workout.orderedExercises[0].orderedSets.map(\.weight) == [40, 45.5, 50])
            #expect(workout.orderedExercises[0].orderedSets.map(\.reps) == [12, 10, 8])
            let set = workout.orderedExercises[0].orderedSets[1]
            try WorkoutLogger.update(set, weight: 47.5, reps: 9, in: context)
            try WorkoutLogger.setCompleted(true, for: set, in: context)
            return workout.id
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = try #require(context.fetch(FetchDescriptor<Routine>()).first)
            #expect(routine.orderedExercises[0].setTargets.map(\.weight) == [40, 45.5, 50])
            #expect(routine.orderedExercises[0].setTargets.map(\.reps) == [12, 10, 8])
            let resumed = try WorkoutLogger.startOrResume(routine: routine, in: context)
            #expect(resumed.id == sessionID)
            #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 1)
            let sets = resumed.orderedExercises[0].orderedSets
            #expect(sets.map(\.weight) == [40, 47.5, 50])
            #expect(sets.map(\.reps) == [12, 9, 8])
            #expect(sets.map(\.isCompleted) == [false, true, false])
            for set in sets { try WorkoutLogger.setCompleted(true, for: set, in: context) }
            try WorkoutLogger.finish(resumed, in: context)
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = try #require(context.fetch(FetchDescriptor<Routine>()).first)
            let next = try WorkoutLogger.startOrResume(routine: routine, in: context)
            #expect(next.id != sessionID)
            #expect(next.orderedExercises[0].orderedSets.map(\.weight) == [40, 47.5, 50])
            #expect(next.orderedExercises[0].orderedSets.map(\.reps) == [12, 9, 8])
            #expect(next.exercises.flatMap(\.sets).allSatisfy { !$0.isCompleted })
            #expect(try context.fetchCount(FetchDescriptor<WorkoutSession>()) == 2)
        }
    }

    @Test
    func recallsLatestCompletedSameRoutineByExerciseIdentityAfterRenameAndReorder() throws {
        let container = try memoryContainer()
        let context = ModelContext(container)
        let routine = makeRoutine(in: context)
        let otherTemplate = Exercise(name: "Row", position: 1, targetSets: 1)
        routine.exercises.append(otherTemplate)
        try context.save()
        let first = try WorkoutLogger.startOrResume(routine: routine, in: context)
        for (index, exercise) in first.orderedExercises.enumerated() {
            for set in exercise.sets {
                try WorkoutLogger.update(set, weight: Double(20 + index * 10), reps: 8 + index, in: context)
                try WorkoutLogger.setCompleted(true, for: set, in: context)
            }
        }
        try WorkoutLogger.finish(first, in: context, at: Date(timeIntervalSince1970: 100))
        let second = try WorkoutLogger.startOrResume(routine: routine, in: context)
        for (index, exercise) in second.orderedExercises.enumerated() {
            for set in exercise.sets {
                try WorkoutLogger.update(set, weight: Double(40 + index * 10), reps: 10 + index, in: context)
                try WorkoutLogger.setCompleted(true, for: set, in: context)
            }
        }
        try WorkoutLogger.finish(second, in: context, at: Date(timeIntervalSince1970: 200))

        // A different routine with the same name and exercise names must not supply defaults.
        let unrelated = makeRoutine(in: context)
        let otherWorkout = try WorkoutLogger.startOrResume(routine: unrelated, in: context)
        for set in otherWorkout.exercises.flatMap(\.sets) {
            try WorkoutLogger.update(set, weight: 99, reps: 99, in: context)
            try WorkoutLogger.setCompleted(true, for: set, in: context)
        }
        try WorkoutLogger.finish(otherWorkout, in: context, at: Date(timeIntervalSince1970: 300))

        let renamed = routine.orderedExercises[0]
        renamed.name = "Renamed row"
        renamed.position = 1
        otherTemplate.position = 0
        let next = try WorkoutLogger.startOrResume(routine: routine, in: context)
        #expect(next.orderedExercises.map(\.name) == ["Row", "Renamed row"])
        #expect(next.orderedExercises.map { $0.orderedSets[0].weight } == [50, 40])
        #expect(next.orderedExercises.map { $0.orderedSets[0].reps } == [11, 10])
        #expect(first.exercises.flatMap(\.sets).allSatisfy { $0.weight < 40 })
        #expect(next.exercises.flatMap(\.sets).allSatisfy { !$0.isCompleted })
    }

    @Test
    func editsClearCompletionAndFinishedHistoryCannotChange() throws {
        let container = try memoryContainer()
        let context = ModelContext(container)
        let routine = makeRoutine(in: context)
        let workout = try WorkoutLogger.startOrResume(routine: routine, in: context)
        #expect(workout.completedAt == nil)
        let set = workout.orderedExercises[0].orderedSets[0]
        try WorkoutLogger.update(set, weight: 0, reps: 12, in: context)
        try WorkoutLogger.setCompleted(true, for: set, in: context)
        #expect(set.isCompleted)
        // Re-entering the same values must keep the performed set checked.
        try WorkoutLogger.update(set, weight: 0, reps: 12, in: context)
        #expect(set.isCompleted)
        try WorkoutLogger.update(set, weight: 2.5, reps: 11, in: context)
        #expect(!set.isCompleted)
        #expect(workout.completedAt == nil)
        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.update(set, weight: -1, reps: 10, in: context)
        }
        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.update(set, weight: .infinity, reps: 10, in: context)
        }
        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.update(set, weight: 5, reps: 0, in: context)
        }
        #expect(set.weight == 2.5)
        #expect(set.reps == 11)
        for set in workout.exercises.flatMap(\.sets) {
            try WorkoutLogger.setCompleted(true, for: set, in: context)
        }
        try WorkoutLogger.finish(workout, in: context)
        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.update(set, weight: 100, reps: 1, in: context)
        }
        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.setCompleted(false, for: set, in: context)
        }
        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.addSet(to: workout.orderedExercises[0], in: context)
        }
        #expect(set.weight == 2.5)
        #expect(set.isCompleted)
    }

    @Test
    func newExercisesAndExtraSetsUseSafeDefaultsAndConvertLegacyPounds() throws {
        let container = try memoryContainer()
        let context = ModelContext(container)
        let routine = makeRoutine(in: context)
        let legacy = WorkoutSession(routine: routine)
        legacy.completedAt = .now
        legacy.exercises[0].sourceExerciseID = nil
        legacy.exercises[0].sets = [
            WorkoutSet(position: 0, reps: 6, weight: 100, weightUnit: .pounds, isCompleted: true),
            WorkoutSet(position: 1, reps: 7, weight: 60, isCompleted: true),
            WorkoutSet(position: 2, reps: 8, weight: 70, isCompleted: true),
            WorkoutSet(position: 3, reps: 9, weight: 80, isCompleted: true)
        ]
        context.insert(legacy)
        routine.exercises.append(Exercise(name: "New exercise", position: 1, targetSets: 1, targetReps: 15))
        let workout = try WorkoutLogger.startOrResume(routine: routine, in: context)
        let exercise = workout.orderedExercises[0]
        #expect(abs(exercise.orderedSets[0].weight - 45.359237) < 0.000001)
        #expect(exercise.orderedSets[0].weightUnit == .kilograms)
        let newExercise = workout.orderedExercises[1]
        #expect(newExercise.orderedSets[0].weight == 0)
        #expect(newExercise.orderedSets[0].reps == 15)
        try WorkoutLogger.addSet(to: exercise, in: context)
        #expect(exercise.orderedSets.last?.weight == 80)
        #expect(exercise.orderedSets.last?.reps == 9)
        #expect(exercise.orderedSets.last?.isCompleted == false)
        try WorkoutLogger.addSet(to: newExercise, in: context)
        #expect(newExercise.orderedSets.last?.weight == 0)
        #expect(newExercise.orderedSets.last?.reps == 15)
        let count = try context.fetchCount(FetchDescriptor<WorkoutSet>())
        try WorkoutLogger.removeLastSet(from: newExercise, in: context)
        #expect(newExercise.sets.count == 1)
        #expect(try context.fetchCount(FetchDescriptor<WorkoutSet>()) == count - 1)
        #expect(throws: WorkoutLogger.LogError.self) {
            try WorkoutLogger.removeLastSet(from: newExercise, in: context)
        }
    }

    @Test
    func activeWorkoutCanFinishAfterItsRoutineIsDeleted() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DeletedRoutineWorkoutTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")

        let workoutID = try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = makeRoutine(in: context)
            let workout = try WorkoutLogger.startOrResume(routine: routine, in: context)
            context.delete(routine)
            try context.save()
            return workout.id
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let workout = try #require(context.fetch(FetchDescriptor<WorkoutSession>()).first)
            #expect(workout.id == workoutID)
            #expect(workout.routine == nil)
            #expect(workout.completedAt == nil)
            let set = try #require(workout.orderedExercises.first?.orderedSets.first)
            try WorkoutLogger.update(set, weight: 42.5, reps: 9, in: context)
            try WorkoutLogger.updateNotes("Finished after deleting the plan", for: workout, in: context)
            try WorkoutLogger.setCompleted(true, for: set, in: context)
            try WorkoutLogger.finish(workout, in: context)
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            #expect(try context.fetchCount(FetchDescriptor<Routine>()) == 0)
            #expect(try context.fetchCount(FetchDescriptor<Exercise>()) == 0)
            let workout = try #require(context.fetch(FetchDescriptor<WorkoutSession>()).first)
            #expect(workout.id == workoutID)
            #expect(workout.isRecordedWorkout)
            #expect(workout.name == "Back day")
            #expect(workout.orderedExercises.first?.name == "Row")
            #expect(workout.completedSetCount == 1)
            #expect(workout.skippedSetCount == 2)
            #expect(workout.completedRepCount == 9)
            #expect(workout.completedVolumeInKilograms == 382.5)
            #expect(workout.notes == "Finished after deleting the plan")
        }
    }

    @Test
    func numericEntriesRejectUnfinishedAndInvalidValues() {
        var entry = SetEntry(weight: 42.5, reps: 12)
        #expect(entry.parsedWeight == 42.5)
        #expect(entry.parsedReps == 12)
        for invalid in ["", "-1", "nan", "inf", "abc"] {
            entry.weight = invalid
            #expect(!entry.isValid)
        }
        entry.weight = "0"
        #expect(entry.isValid)
        for invalid in ["", "0", "-1", "1.5", "1001", "abc"] {
            entry.reps = invalid
            #expect(!entry.isValid)
        }
    }

    private func makeRoutine(in context: ModelContext) -> Routine {
        let routine = Routine(name: "Back day")
        routine.exercises = [Exercise(name: "Row")]
        context.insert(routine)
        return routine
    }

    private func memoryContainer() throws -> ModelContainer {
        let schema = Schema([Routine.self, Exercise.self, WorkoutSession.self,
                             WorkoutExercise.self, WorkoutSet.self])
        return try ModelContainer(for: schema, configurations: [
            ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        ])
    }
}
