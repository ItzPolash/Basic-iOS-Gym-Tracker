import Foundation

extension WorkoutSession {
    var isRecordedWorkout: Bool { completedAt != nil && completedSetCount > 0 }

    var totalSetCount: Int { exercises.reduce(0) { $0 + $1.sets.count } }

    var completedSetCount: Int {
        exercises.reduce(0) { $0 + $1.sets.filter(\.isCompleted).count }
    }

    var skippedSetCount: Int { totalSetCount - completedSetCount }

    var completedRepCount: Int {
        exercises.flatMap(\.sets).filter(\.isCompleted).reduce(0) { $0 + $1.reps }
    }

    var formattedDuration: String { formattedDuration(at: .now) }

    func formattedDuration(at date: Date) -> String {
        let seconds = Int(elapsedTime(at: date))
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    var completionProgress: Double {
        totalSetCount == 0 ? 0 : Double(completedSetCount) / Double(totalSetCount)
    }

    /// Volume includes performed sets only, normalized for older pound-based logs.
    var completedVolumeInKilograms: Double {
        exercises.flatMap(\.sets).filter(\.isCompleted).reduce(0) { total, set in
            let kilograms = set.weightUnit == .pounds ? set.weight * 0.45359237 : set.weight
            return total + kilograms * Double(set.reps)
        }
    }

    func elapsedTime(at date: Date = .now) -> TimeInterval {
        max(0, (completedAt ?? date).timeIntervalSince(startedAt))
    }
}
