import Foundation
import SwiftData
import Testing
@testable import WorkoutData

@MainActor
struct WorkoutStatisticsTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    private func session(at start: Date, exercises: [WorkoutExercise]? = nil) -> WorkoutSession {
        let workout = WorkoutSession(name: "Training", startedAt: start, completedAt: start.addingTimeInterval(1_800))
        workout.exercises = exercises ?? [exercise("Row", sets: [WorkoutSet(reps: 10, isCompleted: true)])]
        return workout
    }

    private func exercise(_ name: String, sets: [WorkoutSet]) -> WorkoutExercise {
        let exercise = WorkoutExercise(name: name)
        exercise.sets = sets
        return exercise
    }

    @Test
    func emptyDashboardHasZeroTotalsAndCompleteAttendancePeriods() {
        let stats = WorkoutStatistics(sessions: [], now: date(2026, 12, 5), calendar: calendar)
        #expect(stats.totalWorkoutCount == 0)
        #expect(stats.totalGymDayCount == 0)
        #expect(stats.currentStreak == 0)
        #expect(stats.mostRecentWorkout == nil)
        #expect(stats.exercises.isEmpty)
        #expect(stats.week.count == 7)
        #expect(stats.month.count == 31)
        #expect(stats.weeklyGymDayCount == 0)
        #expect(stats.monthlyGymDayCount == 0)
        #expect(stats.week.filter(\.isToday).count == 1)
        #expect(stats.week.filter(\.isFuture).count == 1)
    }

    @Test
    func olderEmptySessionsAreExcludedFromHistoryCalendarAndEveryStatistic() {
        let valid = session(at: date(2026, 12, 3))
        let skipped = session(at: date(2026, 12, 4), exercises: [
            exercise("Skipped", sets: [WorkoutSet(reps: 99, weight: 999)])
        ])
        let empty = session(at: date(2026, 12, 5), exercises: [])
        let previousPeriod = session(at: date(2026, 11, 25), exercises: [])
        let now = date(2026, 12, 5, hour: 20)

        for recorded in [[], [valid]] {
            let sessions = recorded + [skipped, empty, previousPeriod]
            let statistics = WorkoutStatistics(sessions: sessions, now: now, calendar: calendar)
            #expect(statistics.totalWorkoutCount == recorded.count)
            #expect(statistics.totalGymDayCount == recorded.count)
            #expect(statistics.weeklyGymDayCount == recorded.count)
            #expect(statistics.monthlyGymDayCount == recorded.count)
            #expect(statistics.currentStreak == 0)
            #expect(statistics.mostRecentWorkout?.id == recorded.first?.id)
            #expect(statistics.exercises.count == recorded.count)

            for period in WorkoutHistoryPeriod.allCases {
                let history = WorkoutHistory(sessions: sessions, period: period, now: now, calendar: calendar)
                #expect(history.sessions.map(\.id) == recorded.map(\.id))
                #expect(history.days.count == recorded.count)
                #expect(history.weeks.map(\.sessionCount).reduce(0, +) == recorded.count)
                #expect(history.previousSessionCount == (period == .allTime ? nil : 0))
                #expect(history.trainingTime == Double(recorded.count) * 1_800)
                #expect(history.completedSetCount == recorded.count)
                #expect(history.completedRepCount == recorded.count * 10)
                #expect(history.volumeInKilograms == 0)
            }

            let month = WorkoutCalendar(sessions: sessions, month: now, now: now, calendar: calendar)
            #expect(month.gymDayCount == recorded.count)
            #expect(month.totalGymDayCount == recorded.count)
            #expect(month.days.flatMap(\.sessions).map(\.id) == recorded.map(\.id))
            #expect(month.days[3].sessions.isEmpty)
            #expect(month.days[4].sessions.isEmpty)
        }
    }

    @Test
    func totalsCountSavedSessionsAndDistinctLocalStartDates() {
        let early = session(at: date(2026, 12, 5, hour: 8))
        let late = session(at: date(2026, 12, 5, hour: 16))
        let overnight = session(at: date(2026, 12, 4, hour: 23))
        overnight.completedAt = date(2026, 12, 5, hour: 1)
        let old = session(at: date(2026, 11, 1))
        let active = WorkoutSession(name: "In progress", startedAt: date(2026, 12, 3))
        let future = session(at: date(2026, 12, 6))
        let stats = WorkoutStatistics(
            sessions: [early, old, active, future, late, overnight],
            now: date(2026, 12, 5, hour: 20), calendar: calendar)

        #expect(stats.totalWorkoutCount == 4)
        #expect(stats.totalGymDayCount == 3)
        #expect(stats.mostRecentWorkout?.id == late.id)
        #expect(stats.currentStreak == 2)
        #expect(stats.weeklyGymDayCount == 2)
        #expect(stats.monthlyGymDayCount == 2)
        #expect(stats.exercises.first?.workoutCount == 4)

        var utc = calendar
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let utcStats = WorkoutStatistics(
            sessions: [early, late, overnight], now: date(2026, 12, 5, hour: 20), calendar: utc)
        #expect(utcStats.totalGymDayCount == 1)
    }

    @Test
    func streakSurvivesUntilTodayEndsThenResetsAfterAMissedDay() {
        let sessions = (6...9).map { session(at: date(2026, 3, $0)) }
        let today = WorkoutStatistics(sessions: sessions, now: date(2026, 3, 9, hour: 20), calendar: calendar)
        let yesterday = WorkoutStatistics(sessions: sessions, now: date(2026, 3, 10, hour: 23), calendar: calendar)
        let missed = WorkoutStatistics(sessions: sessions, now: date(2026, 3, 11, hour: 0), calendar: calendar)
        #expect(today.currentStreak == 4)
        #expect(yesterday.currentStreak == 4)
        #expect(missed.currentStreak == 0)
        let restarted = WorkoutStatistics(
            sessions: sessions + [session(at: date(2026, 3, 11))],
            now: date(2026, 3, 11, hour: 20), calendar: calendar)
        #expect(restarted.currentStreak == 1)

        // Calendar days, rather than 24-hour intervals, also span the fall DST change.
        let fall = WorkoutStatistics(
            sessions: [session(at: date(2026, 10, 31)), session(at: date(2026, 11, 1)), session(at: date(2026, 11, 2))],
            now: date(2026, 11, 3), calendar: calendar)
        #expect(fall.currentStreak == 3)
    }

    @Test
    func attendanceUsesCalendarWeeksAndMonthsAcrossYearAndLeapBoundaries() {
        let sessions = [27, 28, 31].map { session(at: date(2026, 12, $0)) }
            + [session(at: date(2027, 1, 1)), session(at: date(2027, 1, 2))]
        let stats = WorkoutStatistics(sessions: sessions, now: date(2027, 1, 2, hour: 20), calendar: calendar)
        #expect(stats.week.first?.date == date(2026, 12, 28, hour: 0))
        #expect(stats.week.map(\.isGymDay) == [true, false, false, true, true, true, false])
        #expect(stats.weeklyGymDayCount == 4)
        #expect(stats.monthlyGymDayCount == 2)
        #expect(stats.month.first?.date == date(2027, 1, 1, hour: 0))
        #expect(stats.month.last?.date == date(2027, 1, 31, hour: 0))

        var sundayFirst = calendar
        sundayFirst.firstWeekday = 1
        let localized = WorkoutStatistics(sessions: sessions, now: date(2027, 1, 2, hour: 20), calendar: sundayFirst)
        #expect(localized.week.first?.date == date(2026, 12, 27, hour: 0))
        #expect(localized.weeklyGymDayCount == 5)

        let leap = WorkoutStatistics(
            sessions: [session(at: date(2028, 2, 29))], now: date(2028, 2, 29, hour: 20), calendar: calendar)
        #expect(leap.month.count == 29)
        #expect(leap.monthlyGymDayCount == 1)
        #expect(leap.month.last?.isGymDay == true)
    }

    @Test
    func exercisePopularityCountsWorkoutsOnceAndIgnoresSkippedAndActiveSets() {
        let older = session(at: date(2026, 12, 4), exercises: [
            exercise("Bench Press", sets: [WorkoutSet(reps: 8, weight: 50, isCompleted: true)]),
            exercise("Squat", sets: [WorkoutSet(reps: 5, weight: 80, isCompleted: true)]),
        ])
        let recent = session(at: date(2026, 12, 5), exercises: [
            exercise("  bench   press \n", sets: [
                WorkoutSet(reps: 8, weight: 55, isCompleted: true),
                WorkoutSet(reps: 8, weight: 55, isCompleted: true),
                WorkoutSet(reps: 50, weight: 900, isCompleted: false),
            ]),
            exercise("BENCH PRESS", sets: [WorkoutSet(reps: 6, weight: 60, isCompleted: true)]),
            exercise("Skipped", sets: [WorkoutSet(reps: 100, weight: 1_000)]),
            exercise("Curl", sets: [WorkoutSet(reps: 10, weight: 15, isCompleted: true)]),
        ])
        let active = session(at: date(2026, 12, 3), exercises: [
            exercise("Active", sets: [WorkoutSet(reps: 100, weight: 1_000, isCompleted: true)])
        ])
        active.completedAt = nil
        let stats = WorkoutStatistics(
            sessions: [older, active, recent], now: date(2026, 12, 5, hour: 20), calendar: calendar)

        #expect(stats.exercises.map(\.id) == ["bench press", "curl", "squat"])
        #expect(stats.exercises.map(\.workoutCount) == [2, 1, 1])
        #expect(stats.exercises.first?.name == "bench press")
        #expect(stats.exercises.first?.bestSet.weight == 60)
        #expect(stats.exercises.first?.bestSet.reps == 6)
    }

    @Test
    func personalBestsCompareConvertedWeightsKeepOriginalUnitsAndBreakTiesWithReps() throws {
        let workout = session(at: date(2026, 12, 5), exercises: [
            exercise("Press", sets: [
                WorkoutSet(position: 0, reps: 20, weight: 40, isCompleted: true),
                WorkoutSet(position: 1, reps: 8, weight: 100, weightUnit: .pounds, isCompleted: true),
                WorkoutSet(position: 2, reps: 10, weight: 100, weightUnit: .pounds, isCompleted: true),
                WorkoutSet(position: 3, reps: 5, weight: 44, isCompleted: true),
                WorkoutSet(position: 4, reps: 100, weight: 1_000),
            ]),
            exercise("Push-up", sets: [
                WorkoutSet(reps: 12, isCompleted: true), WorkoutSet(reps: 20, isCompleted: true),
                WorkoutSet(reps: 100),
            ]),
        ])
        let stats = WorkoutStatistics(sessions: [workout], now: date(2026, 12, 5, hour: 20), calendar: calendar)
        let press = try #require(stats.exercises.first { $0.id == "press" })
        #expect(press.bestSet.weight == 100)
        #expect(press.bestSet.weightUnit == .pounds)
        #expect(press.bestSet.reps == 10)
        #expect(abs(press.bestSet.kilograms - 45.359237) < 0.000001)
        let pushUp = try #require(stats.exercises.first { $0.id == "push-up" })
        #expect(pushUp.bestSet.weight == 0)
        #expect(pushUp.bestSet.reps == 20)
    }

    @Test
    func finishingUpdatesStatisticsAndTheySurviveReopeningAndRoutineDeletion() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("WorkoutStatisticsTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let url = directory.appendingPathComponent("Workouts.store")
        let now = date(2026, 12, 5, hour: 20)

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let routine = Routine(name: "Push day")
            routine.exercises = [Exercise(name: "Bench press", targetSets: 1)]
            context.insert(routine)
            let workout = try WorkoutLogger.startOrResume(routine: routine, in: context, startedAt: date(2026, 12, 5))
            let set = try #require(workout.exercises.first?.sets.first)
            try WorkoutLogger.update(set, weight: 75, reps: 8, in: context)
            try WorkoutLogger.setCompleted(true, for: set, in: context)
            let before = WorkoutStatistics(sessions: try context.fetch(FetchDescriptor<WorkoutSession>()), now: now, calendar: calendar)
            #expect(before.totalWorkoutCount == 0)
            #expect(before.exercises.isEmpty)

            try WorkoutLogger.finish(workout, in: context, at: date(2026, 12, 5, hour: 13))
            let after = WorkoutStatistics(sessions: try context.fetch(FetchDescriptor<WorkoutSession>()), now: now, calendar: calendar)
            #expect(after.totalWorkoutCount == 1)
            #expect(after.currentStreak == 1)
            #expect(after.exercises.first?.bestSet.weight == 75)

            routine.exercises[0].name = "Changed template"
            context.delete(routine)
            try context.save()
        }

        try autoreleasepool {
            let container = try WorkoutStore.makeContainer(storeURL: url)
            let context = ModelContext(container)
            let saved = try context.fetch(FetchDescriptor<WorkoutSession>())
            let stats = WorkoutStatistics(sessions: saved, now: now, calendar: calendar)
            #expect(stats.totalWorkoutCount == 1)
            #expect(stats.totalGymDayCount == 1)
            #expect(stats.mostRecentWorkout?.name == "Push day")
            #expect(stats.exercises.first?.name == "Bench press")
            #expect(stats.exercises.first?.bestSet.weight == 75)
            #expect(stats.weeklyGymDayCount == 1)
            #expect(stats.monthlyGymDayCount == 1)

            context.delete(try #require(saved.first))
            try context.save()
            let deleted = WorkoutStatistics(sessions: try context.fetch(FetchDescriptor<WorkoutSession>()), now: now, calendar: calendar)
            #expect(deleted.totalWorkoutCount == 0)
            #expect(deleted.currentStreak == 0)
            #expect(deleted.exercises.isEmpty)
        }
    }
}
