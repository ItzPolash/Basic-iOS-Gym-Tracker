import Foundation

/// A month of saved workouts, grouped by the local day the session started.
struct WorkoutCalendar {
    struct Day: Identifiable {
        let date: Date
        let number: Int
        let sessions: [WorkoutSession]

        var id: Date { date }
        var isGymDay: Bool { !sessions.isEmpty }
    }

    let month: Date
    let days: [Day]
    let weekdaySymbols: [String]
    let leadingEmptyDayCount: Int
    let totalGymDayCount: Int

    var gymDayCount: Int { days.filter(\.isGymDay).count }
    var weekCount: Int { (leadingEmptyDayCount + days.count + 6) / 7 }

    init(
        sessions: [WorkoutSession], month: Date = .now,
        now: Date = .now, calendar: Calendar = .current
    ) {
        let monthStart = calendar.dateInterval(of: .month, for: month)!.start
        self.month = monthStart
        let finished = sessions.filter { $0.completedAt != nil && $0.startedAt <= now }
            .sorted { $0.startedAt > $1.startedAt }
        let sessionsByDay = Dictionary(grouping: finished) {
            calendar.startOfDay(for: $0.startedAt)
        }
        totalGymDayCount = sessionsByDay.count

        leadingEmptyDayCount = (calendar.component(.weekday, from: monthStart) - calendar.firstWeekday + 7) % 7
        let symbols = calendar.shortStandaloneWeekdaySymbols
        weekdaySymbols = (0..<7).map { symbols[($0 + calendar.firstWeekday - 1) % 7] }

        days = calendar.range(of: .day, in: .month, for: monthStart)!.map { number in
            let date = calendar.date(byAdding: .day, value: number - 1, to: monthStart)!
            return Day(date: date, number: number, sessions: sessionsByDay[date] ?? [])
        }
    }
}
