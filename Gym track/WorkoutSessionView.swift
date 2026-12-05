import SwiftUI
import SwiftData

struct WorkoutSessionView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let session: WorkoutSession
    @State private var saveError: String?
    @State private var isConfirmingFinish = false
    @State private var didFinish = false
    @FocusState private var focusedInput: WorkoutInput?

    private var isFinished: Bool { session.completedAt != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    progressCard
                    HStack {
                        Text(isFinished ? "SESSION DETAILS" : "YOUR EXERCISES")
                            .font(.caption.weight(.semibold))
                            .tracking(1.5)
                        Spacer()
                        Text("\(session.exercises.count) exercises")
                            .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                    ForEach(session.orderedExercises) { exercise in
                        exerciseCard(exercise)
                    }
                    notesSection
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(Color.black)
            .navigationTitle(isFinished ? "Workout Summary" : "Workout")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isFinished ? "Done" : "Close") {
                        focusedInput = nil
                        dismiss()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Label(isFinished ? "Saved" : "Auto-saved", systemImage: "checkmark.circle")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                #if os(iOS)
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { focusedInput = nil }
                }
                #endif
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if focusedInput == nil { footer }
            }
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .tint(RoutineStyle.accent)
        .frame(minWidth: 320, minHeight: 400)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: didFinish)
        .confirmationDialog("Finish with \(session.completedSetCount) of \(session.totalSetCount) sets completed?",
                            isPresented: $isConfirmingFinish, titleVisibility: .visible) {
            Button("Finish Workout", action: finishWorkout)
            Button("Keep Working Out", role: .cancel) { }
        } message: {
            Text("Your completed sets and notes will be saved in History. Unfinished sets will be marked as skipped.")
        }
        .alert("Unable to Save Workout", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: { Text(saveError ?? "Please try again.") }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(isFinished ? "WORKOUT COMPLETE" : "IN PROGRESS",
                  systemImage: isFinished ? "checkmark.seal.fill" : "record.circle")
                .font(.caption.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(isFinished ? Color.green : RoutineStyle.accent)
            Text(session.name)
                .font(.largeTitle.bold())
                .fixedSize(horizontal: false, vertical: true)
            Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if isFinished {
                Text(session.completedSetCount > 0 ? "Good work. Every set is a step forward." : "Session saved. Come back stronger next time.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var progressCard: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(session.completedSetCount)")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .contentTransition(.numericText())
                Text("/ \(session.totalSetCount) sets")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(session.completionProgress, format: .percent.precision(.fractionLength(0)))
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(isFinished ? Color.green : RoutineStyle.accent)
            }
            ProgressView(value: session.completionProgress)
                .tint(isFinished ? .green : RoutineStyle.accent)
                .accessibilityLabel("Workout progress")
            HStack(alignment: .top, spacing: 16) {
                TimelineView(.periodic(from: .now, by: 1)) { timeline in
                    WorkoutMetric(title: "Duration", value: duration(at: timeline.date), symbol: "timer")
                }
                WorkoutMetric(title: "Volume (kg)",
                              value: session.completedVolumeInKilograms.formatted(.number.precision(.fractionLength(0...1))),
                              symbol: "scalemass")
            }
            if isFinished && session.completedSetCount < session.totalSetCount {
                Text("\(session.totalSetCount - session.completedSetCount) sets skipped")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .workoutCard()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: session.completedSetCount)
    }

    @ViewBuilder
    private var notesSection: some View {
        if !isFinished || !session.notes.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                Label("Workout notes", systemImage: "square.and.pencil")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                if isFinished {
                    Text(session.notes).font(.subheadline)
                } else {
                    TextField("How are you feeling? Add a note…", text: Binding(
                        get: { session.notes },
                        set: { notes in perform { try WorkoutLogger.updateNotes(notes, for: session, in: modelContext) } }
                    ), axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(2...6)
                    .focused($focusedInput, equals: .notes(session.id))
                    .accessibilityLabel("Workout notes")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(18)
            .workoutCard()
        }
    }

    private func exerciseCard(_ exercise: WorkoutExercise) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(RoutineStyle.accent)
                    .frame(width: 40, height: 40)
                    .background(RoutineStyle.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(exercise.name).font(.headline)
                    Text("\(exercise.sets.filter(\.isCompleted).count) of \(exercise.sets.count) sets completed")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                if !isFinished {
                    Menu {
                        Button("Remove Last Set", systemImage: "minus") {
                            focusedInput = nil
                            perform { try WorkoutLogger.removeLastSet(from: exercise, in: modelContext) }
                        }
                        .disabled(exercise.sets.count <= 1)
                    } label: {
                        Image(systemName: "ellipsis")
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .accessibilityLabel("Set options for \(exercise.name)")
                }
            }
            SetTableHeader(showsCompletion: true)
            ForEach(Array(exercise.orderedSets.enumerated()), id: \.element.id) { index, set in
                WorkoutSetRow(number: index + 1, exerciseName: exercise.name, set: set,
                              readOnly: isFinished, focus: $focusedInput) { saveError = $0 }
            }
            if !isFinished {
                Button {
                    perform { try WorkoutLogger.addSet(to: exercise, in: modelContext) }
                } label: {
                    Label("Add Set", systemImage: "plus")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
                }
                .buttonStyle(.plain)
                .foregroundStyle(RoutineStyle.accent)
                .disabled(exercise.sets.count >= 100)
                .accessibilityLabel("Add set to \(exercise.name)")
                TextField("Add an exercise note…", text: Binding(
                    get: { exercise.notes },
                    set: { notes in perform { try WorkoutLogger.updateNotes(notes, for: exercise, in: modelContext) } }
                ), axis: .vertical)
                .font(.footnote)
                .lineLimit(1...5)
                .focused($focusedInput, equals: .notes(exercise.id))
                .accessibilityLabel("Notes for \(exercise.name)")
            } else if !exercise.notes.isEmpty {
                Label { Text(exercise.notes) } icon: { Image(systemName: "text.alignleft") }
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .workoutCard()
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                focusedInput = nil
                if isFinished { dismiss() }
                else if session.completedSetCount < session.totalSetCount { isConfirmingFinish = true }
                else { finishWorkout() }
            } label: {
                Label(isFinished ? "Done" : "Finish Workout", systemImage: isFinished ? "checkmark" : "checkmark.flag.fill")
                    .frame(maxWidth: .infinity, minHeight: 10)
                    .padding(.vertical, 5)
            }
            .buttonStyle(RoutineActionStyle(prominent: true))
            .disabled(!isFinished && session.totalSetCount == 0)
            if !isFinished {
                Text("Tap ✓ after each set. Close anytime to resume later.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    private func duration(at date: Date) -> String {
        let seconds = Int(session.elapsedTime(at: date))
        if seconds >= 3600 {
            return String(format: "%d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
        }
        return String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func perform(_ action: () throws -> Void) {
        do { try action() }
        catch { saveError = error.localizedDescription }
    }

    private func finishWorkout() {
        perform {
            try WorkoutLogger.finish(session, in: modelContext)
            didFinish = true
        }
    }
}

private enum WorkoutInput: Hashable {
    case weight(UUID), reps(UUID), notes(UUID)
}

private struct WorkoutSetRow: View {
    @Environment(\.modelContext) private var modelContext
    let number: Int
    let exerciseName: String
    let set: WorkoutSet
    let readOnly: Bool
    let focus: FocusState<WorkoutInput?>.Binding
    let reportError: (String) -> Void
    @State private var entry: SetEntry
    @State private var completionFeedback = false

    init(number: Int, exerciseName: String, set: WorkoutSet, readOnly: Bool,
         focus: FocusState<WorkoutInput?>.Binding, reportError: @escaping (String) -> Void) {
        self.number = number
        self.exerciseName = exerciseName
        self.set = set
        self.readOnly = readOnly
        self.focus = focus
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
                    SetNumberField(text: $entry.weight, label: "\(exerciseName), set \(number) weight in kilograms",
                                   isWeight: true, isCompleted: set.isCompleted)
                        .focused(focus, equals: .weight(set.id))
                    SetNumberField(text: $entry.reps, label: "\(exerciseName), set \(number) reps", isCompleted: set.isCompleted)
                        .focused(focus, equals: .reps(set.id))
                    Button(action: toggleCompletion) {
                        Image(systemName: "checkmark")
                            .font(.body.bold())
                            .frame(width: 44, height: 44)
                            .foregroundStyle(set.isCompleted ? Color.white : Color.secondary)
                            .background(set.isCompleted ? Color.green : Color.white.opacity(0.05),
                                        in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                    .disabled(!entry.isValid)
                    .accessibilityLabel("\(set.isCompleted ? "Undo completion of" : "Complete") \(exerciseName), set \(number)")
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
        .sensoryFeedback(.success, trigger: completionFeedback)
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
            focus.wrappedValue = nil
            if shouldComplete { completionFeedback.toggle() }
        } catch { reportError(error.localizedDescription) }
    }
}
