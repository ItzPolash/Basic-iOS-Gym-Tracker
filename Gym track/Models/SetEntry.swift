import Foundation

/// Keeps empty or unfinished numeric input separate from saved workout values.
struct SetEntry: Equatable {
    var weight: String
    var reps: String

    init(weight: Double, reps: Int) {
        self.weight = weight.formatted(.number.grouping(.never).precision(.fractionLength(0...6)))
        self.reps = String(reps)
    }

    var parsedWeight: Double? {
        let normalized = weight.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: Locale.current.decimalSeparator ?? ".", with: ".")
        guard let value = Double(normalized), value.isFinite, value >= 0 else { return nil }
        return value
    }

    var parsedReps: Int? {
        guard let value = Int(reps.trimmingCharacters(in: .whitespacesAndNewlines)),
              (1...1000).contains(value) else { return nil }
        return value
    }

    var isValid: Bool { parsedWeight != nil && parsedReps != nil }
}
