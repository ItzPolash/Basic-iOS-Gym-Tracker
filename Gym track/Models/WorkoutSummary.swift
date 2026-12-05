import Foundation

extension WorkoutSession {
    var totalSetCount: Int { exercises.reduce(0) { $0 + $1.sets.count } }

    var completedSetCount: Int {
        exercises.reduce(0) { $0 + $1.sets.filter(\.isCompleted).count }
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
