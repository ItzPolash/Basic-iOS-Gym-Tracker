import Foundation

/// A live overview of saved sessions, using the local date each workout started.
struct WorkoutStatistics {
    struct Day: Identifiable {
        let date: Date
        let isGymDay: Bool
        let isToday: Bool
        let isFuture: Bool
        var id: Date { date }
    }

    struct BestSet {
        let weight: Double
        let weightUnit: WeightUnit
        let reps: Int

        var kilograms: Double {
            weightUnit == .pounds ? weight * 0.45359237 : weight
        }

        init(_ set: WorkoutSet) {
            weight = set.weight
            weightUnit = set.weightUnit
            reps = set.reps
        }

        func improves(on previous: BestSet) -> Bool {
            kilograms > previous.kilograms || (kilograms == previous.kilograms && reps > previous.reps)
        }
    }

    struct ExerciseUsage: Identifiable {
        let id: String
        let name: String
        var workoutCount: Int
        var bestSet: BestSet
    }

    let totalWorkoutCount: Int
    let totalGymDayCount: Int
    let currentStreak: Int
    let mostRecentWorkout: WorkoutSession?
    let exercises: [ExerciseUsage]
    let week: [Day]
    let month: [Day]

    var weeklyGymDayCount: Int { week.filter(\.isGymDay).count }
    var monthlyGymDayCount: Int { month.filter(\.isGymDay).count }

    init(sessions: [WorkoutSession], now: Date = .now, calendar: Calendar = .current) {
        let finished = sessions.filter { $0.completedAt != nil && $0.startedAt <= now }
            .sorted {
                if $0.startedAt != $1.startedAt { return $0.startedAt > $1.startedAt }
                return $0.id.uuidString < $1.id.uuidString
            }
        let gymDays = Set(finished.map { calendar.startOfDay(for: $0.startedAt) })
        let today = calendar.startOfDay(for: now)
        totalWorkoutCount = finished.count
        totalGymDayCount = gymDays.count
        mostRecentWorkout = finished.first

        // Yesterday's streak stays current until the user has all of today to train.
        var cursor = gymDays.contains(today) ? today : calendar.date(byAdding: .day, value: -1, to: today)!
        var streak = 0
        while gymDays.contains(cursor) {
            streak += 1
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor)!
        }
        currentStreak = streak

        func days(in component: Calendar.Component) -> [Day] {
            let interval = calendar.dateInterval(of: component, for: now)!
            let count = calendar.dateComponents([.day], from: interval.start, to: interval.end).day!
            return (0..<count).map { offset in
                let date = calendar.date(byAdding: .day, value: offset, to: interval.start)!
                return Day(date: date, isGymDay: gymDays.contains(date), isToday: date == today, isFuture: date > today)
            }
        }
        week = days(in: .weekOfYear)
        month = days(in: .month)

        var usage: [String: ExerciseUsage] = [:]
        for session in finished {
            var usedInSession: Set<String> = []
            for exercise in session.orderedExercises {
                let name = exercise.name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
                guard !name.isEmpty else { continue }
                // Same-named exercises across routines share a record; skipped exercises don't count.
                let key = name.folding(options: .caseInsensitive, locale: Locale(identifier: "en_US_POSIX"))
                for set in exercise.orderedSets where set.isCompleted {
                    let best = BestSet(set)
                    if var record = usage[key] {
                        if usedInSession.insert(key).inserted { record.workoutCount += 1 }
                        if best.improves(on: record.bestSet) { record.bestSet = best }
                        usage[key] = record
                    } else {
                        usedInSession.insert(key)
                        usage[key] = ExerciseUsage(id: key, name: name, workoutCount: 1, bestSet: best)
                    }
                }
            }
        }
        exercises = usage.values.sorted {
            if $0.workoutCount != $1.workoutCount { return $0.workoutCount > $1.workoutCount }
            return $0.id < $1.id
        }
    }
}
