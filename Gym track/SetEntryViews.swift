import SwiftUI

struct SetTableHeader: View {
    var showsCompletion = false

    var body: some View {
        HStack(spacing: 12) {
            Text("SET").frame(width: 40)
            Text("KG").frame(maxWidth: .infinity)
            Text("REPS").frame(maxWidth: .infinity)
            if showsCompletion {
                Image(systemName: "checkmark").frame(width: 44)
                    .accessibilityLabel("Complete set")
            }
        }
        .font(.caption.weight(.medium))
        .tracking(1)
        .foregroundStyle(.secondary)
    }
}

struct SetNumberField: View {
    @Binding var text: String
    let label: String
    var isWeight = false
    var isCompleted = false

    var body: some View {
        TextField("—", text: $text)
            .textFieldStyle(.plain)
            .multilineTextAlignment(.center)
            .setValueBox(completed: isCompleted)
            .accessibilityLabel(label)
            #if os(iOS)
            .keyboardType(isWeight ? .decimalPad : .numberPad)
            #endif
    }
}

struct RoutineSetEditorRow: View {
    let number: Int
    @Binding var target: RoutineSetTarget
    let focus: FocusState<RoutineInput?>.Binding
    @State private var entry: SetEntry

    init(number: Int, target: Binding<RoutineSetTarget>, focus: FocusState<RoutineInput?>.Binding) {
        self.number = number
        _target = target
        self.focus = focus
        _entry = State(initialValue: SetEntry(weight: target.wrappedValue.weight, reps: target.wrappedValue.reps))
    }

    var body: some View {
        HStack(spacing: 12) {
            SetNumberBadge(number: number)
            SetNumberField(text: $entry.weight, label: "Set \(number) weight in kilograms", isWeight: true)
                .focused(focus, equals: .weight(target.id))
            SetNumberField(text: $entry.reps, label: "Set \(number) reps")
                .focused(focus, equals: .reps(target.id))
        }
        .onChange(of: entry) {
            target.weight = entry.parsedWeight ?? -1
            target.reps = entry.parsedReps ?? 0
        }
    }
}

struct SetNumberBadge: View {
    let number: Int
    var body: some View {
        Text("\(number)")
            .font(.body.weight(.semibold).monospacedDigit())
            .frame(width: 40, height: 44)
            .background(WorkoutStyle.inset, in: RoundedRectangle(cornerRadius: 10))
    }
}

extension View {
    func setValueBox(completed: Bool = false) -> some View {
        self.font(.body.weight(.medium).monospacedDigit())
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(completed ? WorkoutStyle.accent.opacity(0.1) : WorkoutStyle.surface,
                        in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .stroke(completed ? WorkoutStyle.accent : WorkoutStyle.border))
    }
}
