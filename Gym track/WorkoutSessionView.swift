import SwiftData
import SwiftUI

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
        Group {
            if isFinished {
                CompletedWorkoutView(session: session)
            } else {
                trackingView
            }
        }
        .background(Color.black)
        .preferredColorScheme(.dark)
        .tint(RoutineStyle.accent)
        .frame(minWidth: 320, minHeight: 400)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .sensoryFeedback(.success, trigger: didFinish)
        .confirmationDialog(
            "Finish with \(session.completedSetCount) of \(session.totalSetCount) sets completed?",
            isPresented: $isConfirmingFinish, titleVisibility: .visible
        ) {
            Button("Finish Workout", action: finishWorkout)
            Button("Keep Working Out", role: .cancel) {}
        } message: {
            Text("Your workout and notes will be saved in History. Unfinished sets will be marked as skipped.")
        }
        .alert(
            "Unable to Save Workout",
            isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )
        ) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            Text(saveError ?? "Please try again.")
        }
    }

    private var trackingView: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    progressCard
                    HStack {
                        Text("YOUR EXERCISES")
                            .font(.caption.weight(.semibold))
                            .tracking(1.5)
                        Spacer()
                        Text("\(session.exercises.count) \(session.exercises.count == 1 ? "exercise" : "exercises")")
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
            .navigationTitle("Workout")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") {
                        focusedInput = nil
                        dismiss()
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Label("Auto-saved", systemImage: "checkmark.circle")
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
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("IN PROGRESS", systemImage: "record.circle")
                .font(.caption.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(RoutineStyle.accent)
            Text(session.name)
                .font(.largeTitle.bold())
                .fixedSize(horizontal: false, vertical: true)
            Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.subheadline)
                .foregroundStyle(.secondary)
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
                    .foregroundStyle(RoutineStyle.accent)
            }
            ProgressView(value: session.completionProgress)
                .tint(RoutineStyle.accent)
                .accessibilityLabel("Workout progress")
            HStack(alignment: .top, spacing: 16) {
                TimelineView(.periodic(from: .now, by: 1)) { timeline in
                    WorkoutMetric(
                        title: "Duration", value: session.formattedDuration(at: timeline.date), symbol: "timer")
                }
                WorkoutMetric(
                    title: "Volume (kg)",
                    value: session.completedVolumeInKilograms.formatted(.number.precision(.fractionLength(0...1))),
                    symbol: "scalemass")
            }
        }
        .padding(20)
        .workoutCard()
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: session.completedSetCount)
    }

    private var notesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Workout notes", systemImage: "square.and.pencil")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            TextField(
                "How are you feeling? Add a note…",
                text: Binding(
                    get: { session.notes },
                    set: { notes in perform { try WorkoutLogger.updateNotes(notes, for: session, in: modelContext) } }
                ), axis: .vertical
            )
            .font(.subheadline)
            .lineLimit(2...6)
            .focused($focusedInput, equals: .notes(session.id))
            .accessibilityLabel("Workout notes")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .workoutCard()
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
            SetTableHeader(showsCompletion: true)
            ForEach(Array(exercise.orderedSets.enumerated()), id: \.element.id) { index, set in
                WorkoutSetRow(
                    number: index + 1, exerciseName: exercise.name, set: set,
                    focus: $focusedInput
                ) { saveError = $0 }
            }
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
            TextField(
                "Add an exercise note…",
                text: Binding(
                    get: { exercise.notes },
                    set: { notes in perform { try WorkoutLogger.updateNotes(notes, for: exercise, in: modelContext) } }
                ), axis: .vertical
            )
            .font(.footnote)
            .lineLimit(1...5)
            .focused($focusedInput, equals: .notes(exercise.id))
            .accessibilityLabel("Notes for \(exercise.name)")
        }
        .padding(18)
        .workoutCard()
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Button {
                focusedInput = nil
                if session.completedSetCount < session.totalSetCount {
                    isConfirmingFinish = true
                } else {
                    finishWorkout()
                }
            } label: {
                Label("Finish Workout", systemImage: "checkmark.flag.fill")
                    .frame(maxWidth: .infinity, minHeight: 10)
                    .padding(.vertical, 5)
            }
            .buttonStyle(RoutineActionStyle(prominent: true))
            .disabled(session.totalSetCount == 0)
            Text("Tap ✓ after each set. Close anytime to resume later.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 20)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .background(.ultraThinMaterial)
    }

    private func perform(_ action: () throws -> Void) {
        do { try action() } catch { saveError = error.localizedDescription }
    }

    private func finishWorkout() {
        perform {
            try WorkoutLogger.finish(session, in: modelContext)
            didFinish = true
        }
    }
}

private enum WorkoutInput: Hashable {
    case weight(UUID)
    case reps(UUID)
    case notes(UUID)
}

private struct WorkoutSetRow: View {
    @Environment(\.modelContext) private var modelContext
    let number: Int
    let exerciseName: String
    let set: WorkoutSet
    let focus: FocusState<WorkoutInput?>.Binding
    let reportError: (String) -> Void
    @State private var entry: SetEntry
    @State private var completionFeedback = false

    init(
        number: Int, exerciseName: String, set: WorkoutSet,
        focus: FocusState<WorkoutInput?>.Binding, reportError: @escaping (String) -> Void
    ) {
        self.number = number
        self.exerciseName = exerciseName
        self.set = set
        self.focus = focus
        self.reportError = reportError
        let kilograms = set.weightUnit == .pounds ? set.weight * 0.45359237 : set.weight
        _entry = State(initialValue: SetEntry(weight: kilograms, reps: set.reps))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                SetNumberBadge(number: number)
                SetNumberField(
                    text: $entry.weight, label: "\(exerciseName), set \(number) weight in kilograms",
                    isWeight: true, isCompleted: set.isCompleted
                )
                .focused(focus, equals: .weight(set.id))
                SetNumberField(
                    text: $entry.reps, label: "\(exerciseName), set \(number) reps", isCompleted: set.isCompleted
                )
                .focused(focus, equals: .reps(set.id))
                Button(action: toggleCompletion) {
                    Image(systemName: "checkmark")
                        .font(.body.bold())
                        .frame(width: 44, height: 44)
                        .foregroundStyle(set.isCompleted ? Color.white : Color.secondary)
                        .background(
                            set.isCompleted ? Color.green : Color.white.opacity(0.05),
                            in: RoundedRectangle(cornerRadius: 10))
                }
                .buttonStyle(.plain)
                .disabled(!entry.isValid)
                .accessibilityLabel(
                    "\(set.isCompleted ? "Undo completion of" : "Complete") \(exerciseName), set \(number)"
                )
                .accessibilityValue(set.isCompleted ? "Completed" : "Not completed")
            }
            if !entry.isValid {
                Text("Enter KG ≥ 0 and 1–1,000 reps.")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .onChange(of: entry) { saveEntry() }
        .sensoryFeedback(.success, trigger: completionFeedback)
    }

    private func saveEntry() {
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
