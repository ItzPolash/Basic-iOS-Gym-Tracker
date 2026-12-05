import Foundation
import Testing
@testable import WorkoutData

@MainActor
struct WorkoutCalendarTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en_US")
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        calendar.firstWeekday = 1
        return calendar
    }

    private func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 12, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
    }

    private func session(at start: Date, duration: TimeInterval = 1_800) -> WorkoutSession {
        let workout = WorkoutSession(name: "Push day", startedAt: start, completedAt: start.addingTimeInterval(duration))
        let exercise = WorkoutExercise(name: "Push-up")
        exercise.sets = [WorkoutSet(reps: 10, isCompleted: true)]
        workout.exercises = [exercise]
        return workout
    }

    @Test
    func attendanceCountsDistinctDatesAndListsEveryFinishedWorkout() {
        let early = session(at: date(2026, 12, 5, hour: 8))
        let late = session(at: date(2026, 12, 5, hour: 16))
        let previousDay = session(at: date(2026, 12, 4))
        let previousMonth = session(at: date(2026, 11, 30))
        let active = WorkoutSession(name: "In progress", startedAt: date(2026, 12, 3))
        let future = session(at: date(2026, 12, 6))
        let month = WorkoutCalendar(
            sessions: [early, active, previousMonth, future, late, previousDay],
            month: date(2026, 12, 5), now: date(2026, 12, 5, hour: 20), calendar: calendar)

        #expect(month.gymDayCount == 2)
        #expect(month.totalGymDayCount == 3)
        #expect(month.days[4].sessions.map(\.id) == [late.id, early.id])
        #expect(month.days[3].sessions.map(\.id) == [previousDay.id])
        #expect(!month.days[2].isGymDay)
        #expect(!month.days[5].isGymDay)
        #expect(month.days[4].isGymDay)
        #expect(early.completedSetCount == 1)
    }

    @Test
    func completeMonthIncludesEmptyDaysAndCorrectWeekdayAlignment() {
        let month = WorkoutCalendar(sessions: [], month: date(2026, 8, 15), calendar: calendar)
        #expect(month.month == date(2026, 8, 1, hour: 0))
        #expect(month.days.count == 31)
        #expect(month.days.first?.number == 1)
        #expect(month.days.last?.date == date(2026, 8, 31, hour: 0))
        #expect(month.leadingEmptyDayCount == 6) // August 1 is Saturday.
        #expect(month.weekCount == 6)
        #expect(month.weekdaySymbols == ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"])
        #expect(month.days.allSatisfy { !$0.isGymDay })
        #expect(month.gymDayCount == 0)
        #expect(month.totalGymDayCount == 0)

        var mondayFirst = calendar
        mondayFirst.firstWeekday = 2
        let localized = WorkoutCalendar(sessions: [], month: month.month, calendar: mondayFirst)
        #expect(localized.leadingEmptyDayCount == 5)
        #expect(localized.weekdaySymbols == ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"])
    }

    @Test
    func shortAndLeapMonthsShowEveryDateWithoutExtraWeeks() {
        let short = WorkoutCalendar(sessions: [], month: date(2026, 2, 20), calendar: calendar)
        #expect(short.days.count == 28)
        #expect(short.leadingEmptyDayCount == 0)
        #expect(short.weekCount == 4)

        let leap = WorkoutCalendar(sessions: [], month: date(2028, 2, 20), calendar: calendar)
        #expect(leap.days.count == 29)
        #expect(leap.days.last?.date == date(2028, 2, 29, hour: 0))
        #expect(leap.weekCount == 5)
    }

    @Test
    func overnightWorkoutsUseStartDateAndRespectMonthBoundaries() {
        let overnight = session(at: date(2026, 11, 30, hour: 23, minute: 45), duration: 3_600)
        let midnight = session(at: date(2026, 12, 1, hour: 0))
        let now = date(2026, 12, 5)
        let december = WorkoutCalendar(sessions: [overnight, midnight], month: now, now: now, calendar: calendar)
        #expect(december.gymDayCount == 1)
        #expect(december.totalGymDayCount == 2)
        #expect(december.days[0].sessions.map(\.id) == [midnight.id])

        let november = WorkoutCalendar(
            sessions: [overnight, midnight], month: overnight.startedAt, now: now, calendar: calendar)
        #expect(november.days.last?.sessions.map(\.id) == [overnight.id])

        var utc = calendar
        utc.timeZone = TimeZone(secondsFromGMT: 0)!
        let utcMonth = WorkoutCalendar(sessions: [overnight, midnight], month: now, now: now, calendar: utc)
        #expect(utcMonth.gymDayCount == 1)
        #expect(utcMonth.totalGymDayCount == 1)
        #expect(utcMonth.days[0].sessions.map(\.id) == [midnight.id, overnight.id])
    }

    @Test
    func monthDaysStayAtLocalMidnightAcrossBothDaylightSavingChanges() {
        let now = date(2026, 12, 5)
        let spring = WorkoutCalendar(
            sessions: [session(at: date(2026, 3, 8)), session(at: date(2026, 3, 9))],
            month: date(2026, 3, 1), now: now, calendar: calendar)
        #expect(spring.days.count == 31)
        #expect(spring.days[8].date.timeIntervalSince(spring.days[7].date) == 23 * 3_600)
        #expect(spring.days[7].isGymDay && spring.days[8].isGymDay)
        #expect(spring.days.allSatisfy { calendar.component(.hour, from: $0.date) == 0 })

        let fall = WorkoutCalendar(
            sessions: [session(at: date(2026, 11, 1)), session(at: date(2026, 11, 2))],
            month: date(2026, 11, 1), now: now, calendar: calendar)
        #expect(fall.days.count == 30)
        #expect(fall.days[1].date.timeIntervalSince(fall.days[0].date) == 25 * 3_600)
        #expect(fall.days[0].isGymDay && fall.days[1].isGymDay)
        #expect(fall.days.allSatisfy { calendar.component(.hour, from: $0.date) == 0 })
    }

    @Test
    func emptyMonthKeepsAllTimeAttendanceAndYearTransitionsCorrect() {
        let workout = session(at: date(2026, 12, 31))
        let nextYear = WorkoutCalendar(
            sessions: [workout], month: date(2027, 1, 15),
            now: date(2027, 1, 15), calendar: calendar)
        #expect(nextYear.month == date(2027, 1, 1, hour: 0))
        #expect(nextYear.gymDayCount == 0)
        #expect(nextYear.totalGymDayCount == 1)
        #expect(nextYear.days.count == 31)
        #expect(nextYear.leadingEmptyDayCount == 5)
    }
}
