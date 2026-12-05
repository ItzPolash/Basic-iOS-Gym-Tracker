import Foundation
import Testing
@testable import WorkoutData

@MainActor
struct WorkoutHistoryTests {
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

    private func session(at date: Date, duration: TimeInterval = 1_800) -> WorkoutSession {
        let workout = WorkoutSession(name: "Push day", startedAt: date, completedAt: date.addingTimeInterval(duration))
        let exercise = WorkoutExercise(name: "Push-up")
        exercise.sets = [WorkoutSet(reps: 10, isCompleted: true)]
        workout.exercises = [exercise]
        return workout
    }

    @Test
    func periodBoundariesUseLocalCalendarDaysAcrossDaylightSaving() {
        let now = date(2026, 3, 10, hour: 18)
        let firstDay = session(at: date(2026, 3, 4, hour: 0))
        let beforeFirstDay = session(at: firstDay.startedAt.addingTimeInterval(-1))
        let previousStart = session(at: date(2026, 2, 25, hour: 0))
        let older = session(at: previousStart.startedAt.addingTimeInterval(-1))
        let latest = session(at: date(2026, 3, 10))
        let active = WorkoutSession(name: "Still training", startedAt: date(2026, 3, 9))
        let future = session(at: date(2026, 3, 11))

        let history = WorkoutHistory(
            sessions: [older, latest, active, beforeFirstDay, future, firstDay, previousStart],
            period: .week, now: now, calendar: calendar)

        #expect(history.sessions.map(\.id) == [latest.id, firstDay.id])
        #expect(history.previousSessionCount == 2)
        #expect(history.days.map(\.date) == [date(2026, 3, 10, hour: 0), date(2026, 3, 4, hour: 0)])
    }

    @Test
    func totalsCountOnlyPerformedSetsAndConvertPounds() {
        let workout = session(at: date(2026, 12, 5), duration: 3_600)
        let exercise = WorkoutExercise(name: "Bench press")
        exercise.sets = [
            WorkoutSet(reps: 8, weight: 50, isCompleted: true),
            WorkoutSet(reps: 10, weight: 100, weightUnit: .pounds, isCompleted: true),
            WorkoutSet(reps: 50, weight: 900, isCompleted: false),
            WorkoutSet(reps: 15, weight: 0, isCompleted: true),
        ]
        workout.exercises = [exercise]
        let zeroSetWorkout = session(at: date(2026, 12, 4), duration: 90)
        zeroSetWorkout.exercises = []
        let active = WorkoutSession(name: "Active")
        let history = WorkoutHistory(
            sessions: [workout, zeroSetWorkout, active], period: .month,
            now: date(2026, 12, 5, hour: 18), calendar: calendar)

        #expect(history.sessions.count == 1)
        #expect(history.completedSetCount == 3)
        #expect(history.completedRepCount == 33)
        #expect(abs(history.volumeInKilograms - 853.59237) < 0.00001)
        #expect(history.trainingTime == 3_600)
        #expect(workout.skippedSetCount == 1)
    }

    @Test
    func activityIncludesEmptyCalendarWeeksAndGroupsSessionsOnTheSameDay() {
        let now = date(2026, 12, 5, hour: 18)
        let early = session(at: date(2026, 12, 5, hour: 8))
        let late = session(at: date(2026, 12, 5, hour: 16))
        let firstWeek = session(at: date(2026, 10, 26, hour: 0))
        let outsideChart = session(at: firstWeek.startedAt.addingTimeInterval(-1))
        let history = WorkoutHistory(
            sessions: [early, firstWeek, late, outsideChart], period: .allTime,
            now: now, calendar: calendar)

        #expect(history.weeks.map(\.sessionCount) == [1, 0, 0, 0, 0, 2])
        #expect(history.weeks.first?.date == firstWeek.startedAt)
        #expect(history.days.first?.sessions.map(\.id) == [late.id, early.id])
        #expect(history.sessions.count == 4)
        #expect(history.previousSessionCount == nil)
        // Activity remains six weeks even when the log is narrowed to seven days.
        let recent = WorkoutHistory(sessions: history.sessions, period: .week, now: now, calendar: calendar)
        #expect(recent.sessions.count == 2)
        #expect(recent.weeks.map(\.sessionCount) == history.weeks.map(\.sessionCount))
    }

    @Test
    func monthMeansThirtyDaysAndOlderSessionsRemainAvailableInAllTime() {
        let now = date(2026, 12, 5, hour: 18)
        let start = session(at: date(2026, 11, 6, hour: 0))
        let previous = session(at: start.startedAt.addingTimeInterval(-1))
        let month = WorkoutHistory(sessions: [start, previous], period: .month, now: now, calendar: calendar)
        #expect(month.sessions.map(\.id) == [start.id])
        #expect(month.previousSessionCount == 1)
        let all = WorkoutHistory(sessions: [start, previous], period: .allTime, now: now, calendar: calendar)
        #expect(all.sessions.count == 2)

        let empty = WorkoutHistory(sessions: [], period: .month, now: now, calendar: calendar)
        #expect(empty.sessions.isEmpty)
        #expect(empty.days.isEmpty)
        #expect(empty.completedSetCount == 0)
        #expect(empty.volumeInKilograms == 0)
        #expect(empty.trainingTime == 0)
        #expect(empty.weeks.map(\.sessionCount) == [0, 0, 0, 0, 0, 0])
    }

    @Test
    func notePreviewsPreserveExerciseAndSetContext() {
        let workout = session(at: date(2026, 12, 5))
        let exercise = WorkoutExercise(name: "Bench press", notes: " \n")
        exercise.sets = [WorkoutSet(position: 1, notes: " Paused reps "), WorkoutSet(position: 0)]
        workout.exercises = [exercise]
        #expect(workout.historyNotePreview == "Bench press, set 2: Paused reps")
        exercise.notes = " Slow tempo "
        #expect(workout.historyNotePreview == "Bench press: Slow tempo")
        workout.notes = " Felt strong\nAdded a pause. "
        #expect(workout.historyNotePreview == "Felt strong\nAdded a pause.")
        workout.notes = " "
        exercise.notes = ""
        exercise.sets[0].notes = ""
        #expect(workout.historyNotePreview == nil)
    }
}
