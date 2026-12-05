import SwiftUI
import SwiftData

struct WorkoutSessionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let session: WorkoutSession
    @State private var saveError: String?
    @State private var isConfirmingFinish = false

    private var sets: [WorkoutSet] { session.orderedExercises.flatMap(\.orderedSets) }
    private var isFinished: Bool { session.completedAt != nil }
    private var completedCount: Int { sets.filter(\.isCompleted).count }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button(isFinished ? "Done" : "Close") { dismiss() }
                    .buttonStyle(RoutineActionStyle())
                Spacer()
                Text(isFinished ? "Workout Summary" : "Log Workout")
                    .font(.headline)
                Spacer()
                if !isFinished {
                    Button("Finish") {
                        if completedCount < sets.count { isConfirmingFinish = true }
                        else { finishWorkout() }
                    }
                        .buttonStyle(RoutineActionStyle(prominent: true))
                        .disabled(sets.isEmpty)
                }
            }
            .padding(20)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(session.name).font(.largeTitle.bold())
                        Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("\(completedCount) / \(sets.count) sets completed")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(isFinished ? .green : RoutineStyle.accent)
                        if isFinished && completedCount < sets.count {
                            Text("\(sets.count - completedCount) sets skipped")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        if !isFinished {
                            Text("Tap ✓ after each set. You can finish anytime; only completed sets update next time’s defaults.")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Rectangle().fill(RoutineStyle.border).frame(height: 1)

                    ForEach(session.orderedExercises) { exercise in
                        VStack(alignment: .leading, spacing: 14) {
                            HStack(spacing: 12) {
                                ExerciseIcon()
                                Text(exercise.name)
                                    .font(.title3.weight(.semibold))
                                    .foregroundStyle(RoutineStyle.accent)
                                Spacer(minLength: 0)
                                if !isFinished {
                                    Menu {
                                        Button("Remove Last Set", systemImage: "minus") {
                                            do { try WorkoutLogger.removeLastSet(from: exercise, in: modelContext) }
                                            catch { saveError = error.localizedDescription }
                                        }
                                        .disabled(exercise.sets.count <= 1)
                                    } label: {
                                        Image(systemName: "ellipsis")
                                            .frame(width: 44, height: 44)
                                    }
                                    .menuIndicator(.hidden)
                                    .fixedSize()
                                    .accessibilityLabel("Set options for \(exercise.name)")
                                }
                            }
                            SetTableHeader(showsCompletion: true)
                            ForEach(Array(exercise.orderedSets.enumerated()), id: \.element.id) { index, set in
                                WorkoutSetRow(number: index + 1, set: set, readOnly: isFinished) {
                                    saveError = $0
                                }
                            }
                            if !isFinished {
                                Button {
                                    do { try WorkoutLogger.addSet(to: exercise, in: modelContext) }
                                    catch { saveError = error.localizedDescription }
                                } label: {
                                    Label("Add Set", systemImage: "plus")
                                        .frame(maxWidth: .infinity)
                                }
                                .buttonStyle(RoutineActionStyle())
                                .disabled(exercise.sets.count >= 100)
                            }
                        }
                        .padding(.bottom, 12)
                    }
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .tint(RoutineStyle.accent)
        .frame(minWidth: 320, minHeight: 400)
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .confirmationDialog("Finish with \(completedCount) of \(sets.count) sets completed?",
                            isPresented: $isConfirmingFinish, titleVisibility: .visible) {
            Button("Finish Workout", action: finishWorkout)
            Button("Keep Working Out", role: .cancel) { }
        } message: {
            Text("Completed sets will be saved in History. Unfinished sets will be marked as skipped. Your saved routine stays the same.")
        }
        .alert("Unable to Save Workout", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            Text(saveError ?? "Please try again.")
        }
    }

    private func finishWorkout() {
        do {
            try WorkoutLogger.finish(session, in: modelContext)
            dismiss()
        } catch { saveError = error.localizedDescription }
    }
}

private struct WorkoutSetRow: View {
    @Environment(\.modelContext) private var modelContext
    let number: Int
    let set: WorkoutSet
    let readOnly: Bool
    let reportError: (String) -> Void
    @State private var entry: SetEntry

    init(number: Int, set: WorkoutSet, readOnly: Bool, reportError: @escaping (String) -> Void) {
        self.number = number
        self.set = set
        self.readOnly = readOnly
        self.reportError = reportError
        let kilograms = set.weightUnit == .pounds ? set.weight * 0.45359237 : set.weight
        _entry = State(initialValue: SetEntry(weight: kilograms, reps: set.reps))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                SetNumberBadge(number: number)
                if readOnly {
                    Text(set.isCompleted ? entry.weight : "—").setValueBox(completed: set.isCompleted)
                    Text(set.isCompleted ? entry.reps : "—").setValueBox(completed: set.isCompleted)
                    Image(systemName: set.isCompleted ? "checkmark.circle.fill" : "minus.circle")
                        .foregroundStyle(set.isCompleted ? .green : .secondary)
                        .frame(width: 44, height: 44)
                        .accessibilityLabel(set.isCompleted ? "Set \(number) completed" : "Set \(number) skipped")
                } else {
                    SetNumberField(text: $entry.weight, label: "Set \(number) weight in kilograms",
                                   isWeight: true, isCompleted: set.isCompleted)
                    SetNumberField(text: $entry.reps, label: "Set \(number) reps", isCompleted: set.isCompleted)
                    Button(action: toggleCompletion) {
                        Image(systemName: "checkmark")
                            .font(.body.bold())
                            .frame(width: 44, height: 44)
                            .foregroundStyle(set.isCompleted ? Color.white : Color.secondary)
                            .background(set.isCompleted ? Color.green : RoutineStyle.surface,
                                        in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .disabled(!entry.isValid)
                    .accessibilityLabel(set.isCompleted ? "Undo completion of set \(number)" : "Complete set \(number)")
                    .accessibilityValue(set.isCompleted ? "Completed" : "Not completed")
                }
            }
            if !entry.isValid && !readOnly {
                Text("Enter KG ≥ 0 and 1–1,000 reps.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .onChange(of: entry) { saveEntry() }
    }

    private func saveEntry() {
        guard !readOnly else { return }
        do {
            if let weight = entry.parsedWeight, let reps = entry.parsedReps {
                try WorkoutLogger.update(set, weight: weight, reps: reps, in: modelContext)
            } else if set.isCompleted {
                try WorkoutLogger.setCompleted(false, for: set, in: modelContext)
            }
        } catch { reportError(error.localizedDescription) }
    }

    private func toggleCompletion() {
        guard let weight = entry.parsedWeight, let reps = entry.parsedReps else { return }
        let shouldComplete = !set.isCompleted
        do {
            try WorkoutLogger.update(set, weight: weight, reps: reps, in: modelContext)
            try WorkoutLogger.setCompleted(shouldComplete, for: set, in: modelContext)
        } catch { reportError(error.localizedDescription) }
    }
}
