import Foundation

enum WorkoutHistoryPeriod: String, CaseIterable, Identifiable {
    case week = "7 days"
    case month = "30 days"
    case allTime = "All time"

    var id: Self { self }

    var dayCount: Int? {
        switch self {
        case .week: 7
        case .month: 30
        case .allTime: nil
        }
    }
}

/// Reads saved snapshots only. Calendar arithmetic keeps day boundaries correct across DST.
struct WorkoutHistory {
    struct Day: Identifiable {
        let date: Date
        let sessions: [WorkoutSession]
        var id: Date { date }
    }

    struct Week: Identifiable {
        let date: Date
        let sessionCount: Int
        var id: Date { date }
    }

    let sessions: [WorkoutSession]
    let days: [Day]
    let weeks: [Week]
    let previousSessionCount: Int?
    let completedSetCount: Int
    let completedRepCount: Int
    let volumeInKilograms: Double
    let trainingTime: TimeInterval

    init(
        sessions: [WorkoutSession], period: WorkoutHistoryPeriod,
        now: Date = .now, calendar: Calendar = .current
    ) {
        let finished = sessions.filter { $0.completedAt != nil && $0.startedAt <= now }
            .sorted { $0.startedAt > $1.startedAt }

        if let dayCount = period.dayCount {
            let today = calendar.startOfDay(for: now)
            let start = calendar.date(byAdding: .day, value: 1 - dayCount, to: today)!
            let previousStart = calendar.date(byAdding: .day, value: -dayCount, to: start)!
            self.sessions = finished.filter { $0.startedAt >= start }
            previousSessionCount = finished.filter {
                $0.startedAt >= previousStart && $0.startedAt < start
            }.count
        } else {
            self.sessions = finished
            previousSessionCount = nil
        }

        days = Dictionary(grouping: self.sessions) { calendar.startOfDay(for: $0.startedAt) }
            .map { Day(date: $0.key, sessions: $0.value) }
            .sorted { $0.date > $1.date }
        completedSetCount = self.sessions.reduce(0) { $0 + $1.completedSetCount }
        completedRepCount = self.sessions.reduce(0) { $0 + $1.completedRepCount }
        volumeInKilograms = self.sessions.reduce(0) { $0 + $1.completedVolumeInKilograms }
        trainingTime = self.sessions.reduce(0) { $0 + $1.elapsedTime(at: now) }

        // The activity chart always shows six calendar weeks, including empty weeks.
        let currentWeek = calendar.dateInterval(of: .weekOfYear, for: now)!.start
        weeks = (-5...0).map { offset in
            let start = calendar.date(byAdding: .weekOfYear, value: offset, to: currentWeek)!
            let end = calendar.date(byAdding: .weekOfYear, value: 1, to: start)!
            return Week(date: start, sessionCount: finished.filter {
                $0.startedAt >= start && $0.startedAt < end
            }.count)
        }
    }
}

extension WorkoutSession {
    /// Surface the first saved note while keeping its exercise or set context.
    var historyNotePreview: String? {
        let note = notes.trimmingCharacters(in: .whitespacesAndNewlines)
        if !note.isEmpty { return note }
        for exercise in orderedExercises {
            let exerciseNote = exercise.notes.trimmingCharacters(in: .whitespacesAndNewlines)
            if !exerciseNote.isEmpty { return "\(exercise.name): \(exerciseNote)" }
            for (index, set) in exercise.orderedSets.enumerated() {
                let setNote = set.notes.trimmingCharacters(in: .whitespacesAndNewlines)
                if !setNote.isEmpty { return "\(exercise.name), set \(index + 1): \(setNote)" }
            }
        }
        return nil
    }
}
