import SwiftUI
import SwiftData

enum RoutineStyle {
    static let accent = Color(red: 0, green: 0.59, blue: 1)
    static let surface = Color(white: 0.11)
    static let border = Color(white: 0.19)
}

struct RoutinesView: View {
    @Query(sort: \Routine.createdAt, order: .reverse) private var routines: [Routine]
    @State private var isCreatingRoutine = false
    @State private var routineToEdit: Routine?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                HStack {
                    Text("MY ROUTINES")
                        .font(.caption.weight(.semibold))
                        .tracking(1.5)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("\(routines.count)")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                if routines.isEmpty {
                    VStack(spacing: 16) {
                        Image(systemName: "dumbbell.fill")
                            .font(.system(size: 36))
                            .foregroundStyle(RoutineStyle.accent)
                            .padding(24)
                            .background(RoutineStyle.surface, in: Circle())
                        Text("Build your next workout")
                            .font(.title2.bold())
                        Text("Keep your favorite exercises together.\nSet your targets, then make it a routine.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                }

                ForEach(routines) { routine in
                    VStack(spacing: 0) {
                        NavigationLink {
                            RoutineDetailView(routine: routine)
                        } label: {
                            VStack(alignment: .leading, spacing: 18) {
                                HStack(alignment: .top) {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(routine.name)
                                            .font(.title3.bold())
                                            .foregroundStyle(.primary)
                                        Text("\(routine.exercises.count) exercises · \(routine.exercises.reduce(0) { $0 + $1.targetSets }) sets")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.top, 5)
                                }
                                Rectangle().fill(RoutineStyle.border).frame(height: 1)
                                VStack(alignment: .leading, spacing: 9) {
                                    ForEach(routine.orderedExercises.prefix(3)) { exercise in
                                        HStack(spacing: 10) {
                                            Image(systemName: "dumbbell.fill")
                                                .font(.caption)
                                            Text(exercise.name)
                                                .lineLimit(1)
                                            Spacer(minLength: 8)
                                            Text("\(exercise.targetSets) sets")
                                                .monospacedDigit()
                                                .foregroundStyle(.secondary)
                                        }
                                        .font(.subheadline)
                                        .foregroundStyle(RoutineStyle.accent)
                                    }
                                    if routine.exercises.count > 3 {
                                        Text("+ \(routine.exercises.count - 3) more exercises")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(20)
                        }
                        .buttonStyle(.plain)
                        HStack {
                            Button {
                                routineToEdit = routine
                            } label: {
                                Label("Edit Routine", systemImage: "pencil")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(minHeight: 44)
                            }
                            .buttonStyle(.plain)
                            .foregroundStyle(RoutineStyle.accent)
                            .accessibilityLabel("Edit routine \(routine.name)")
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                    }
                    .background(RoutineStyle.surface, in: RoundedRectangle(cornerRadius: 18))
                }

                Button { isCreatingRoutine = true } label: {
                    Label("Create Routine", systemImage: "plus")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(RoutineActionStyle(prominent: true))
            }
            .padding(20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Color.black)
        .navigationTitle("Routines")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Create Routine", systemImage: "plus") { isCreatingRoutine = true }
            }
        }
        .sheet(isPresented: $isCreatingRoutine) { RoutineEditorView() }
        .sheet(item: $routineToEdit) { RoutineEditorView(routine: $0) }
    }
}

private struct RoutineDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let routine: Routine
    @State private var isEditing = false
    @State private var isConfirmingDeletion = false
    @State private var saveError: String?
    @State private var activeWorkout: WorkoutSession?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 32) {
                Text("\(routine.exercises.count) exercises · \(routine.exercises.reduce(0) { $0 + $1.targetSets }) total sets")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button(action: startWorkout) {
                    Label(routine.sessions.contains { $0.completedAt == nil } ? "Resume Workout" : "Start Workout",
                          systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(RoutineActionStyle(prominent: true))
                .disabled(routine.exercises.isEmpty)

                Button { isEditing = true } label: {
                    Label("Edit Routine", systemImage: "pencil")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(RoutineActionStyle())

                Text("KG and reps prefill from the last time you completed each set. You can finish a workout anytime.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                ForEach(routine.orderedExercises) { exercise in
                    VStack(alignment: .leading, spacing: 20) {
                        HStack(spacing: 12) {
                            ExerciseIcon()
                            Text(exercise.name)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(RoutineStyle.accent)
                        }
                        PlannedSetTable(sets: exercise.plannedSets)
                    }
                }
                Button("Delete Routine", role: .destructive) { isConfirmingDeletion = true }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            .padding(20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Color.black)
        .navigationTitle(routine.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit Routine") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) { RoutineEditorView(routine: routine) }
        .sheet(item: $activeWorkout) { WorkoutSessionView(session: $0) }
        .confirmationDialog("Delete \(routine.name)?", isPresented: $isConfirmingDeletion,
                            titleVisibility: .visible) {
            Button("Delete Routine", role: .destructive, action: deleteRoutine)
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This removes the routine and its exercises. Your workout history is kept.")
        }
        .alert("Unable to Save Changes", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            Text(saveError ?? "Please try again.")
        }
    }

    private func startWorkout() {
        do { activeWorkout = try WorkoutLogger.startOrResume(routine: routine, in: modelContext) }
        catch { saveError = error.localizedDescription }
    }

    private func deleteRoutine() {
        modelContext.delete(routine)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            saveError = error.localizedDescription
        }
    }
}

private struct RoutineEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    private let routine: Routine?
    @State private var draft: RoutineDraft
    @State private var saveError: String?

    init(routine: Routine? = nil) {
        self.routine = routine
        _draft = State(initialValue: RoutineDraft(routine: routine))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button("Cancel") { dismiss() }
                    .buttonStyle(RoutineActionStyle())
                Spacer(minLength: 0)
                Text(routine == nil ? "Create Routine" : "Edit Routine")
                    .font(.headline)
                Spacer(minLength: 0)
                Button("Save", action: saveRoutine)
                    .buttonStyle(RoutineActionStyle(prominent: true))
                    .disabled(draft.validationMessage != nil)
            }
            .padding(20)

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    HStack(spacing: 12) {
                        TextField("Routine name", text: $draft.name)
                            .font(.largeTitle.bold())
                            .accessibilityLabel("Routine name")
                        if !draft.name.isEmpty {
                            Button { draft.name = "" } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .font(.title2)
                                    .foregroundStyle(.secondary)
                                    .frame(width: 44, height: 44)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Clear routine name")
                        }
                    }
                    .padding(.vertical, 12)
                    Rectangle().fill(RoutineStyle.border).frame(height: 1)

                    ForEach($draft.exercises) { $exercise in
                        let exerciseID = exercise.id
                        ExerciseEditorCard(
                            exercise: $exercise,
                            canMoveUp: draft.exercises.first?.id != exercise.id,
                            canMoveDown: draft.exercises.last?.id != exercise.id,
                            moveUp: { moveExercise(exercise.id, by: -1) },
                            moveDown: { moveExercise(exercise.id, by: 1) },
                            remove: { draft.exercises.removeAll { $0.id == exerciseID } }
                        )
                    }

                    Button {
                        draft.exercises.append(ExerciseDraft())
                    } label: {
                        Label("Add Exercise", systemImage: "plus")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(RoutineActionStyle(prominent: true))
                    if let message = draft.validationMessage {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .textFieldStyle(.plain)
        .background(Color.black)
        .tint(RoutineStyle.accent)
        .preferredColorScheme(.dark)
        .frame(minWidth: 320, minHeight: 400)
        .presentationDragIndicator(.hidden)
        .presentationDetents([.large])
        .alert("Unable to Save Routine", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            Text(saveError ?? "Please try again.")
        }
    }

    private func moveExercise(_ id: UUID, by offset: Int) {
        guard let index = draft.exercises.firstIndex(where: { $0.id == id }),
              draft.exercises.indices.contains(index + offset) else { return }
        withAnimation { draft.exercises.swapAt(index, index + offset) }
    }

    private func saveRoutine() {
        do {
            try draft.save(routine: routine, in: modelContext)
            dismiss()
        } catch {
            saveError = error.localizedDescription
        }
    }
}

private struct ExerciseEditorCard: View {
    @Binding var exercise: ExerciseDraft
    let canMoveUp: Bool
    let canMoveDown: Bool
    let moveUp: () -> Void
    let moveDown: () -> Void
    let remove: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                ExerciseIcon()
                TextField("Exercise name", text: $exercise.name, axis: .vertical)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(RoutineStyle.accent)
                    .accessibilityLabel("Exercise name")
                Menu {
                    Button("Move Up", systemImage: "arrow.up", action: moveUp)
                        .disabled(!canMoveUp)
                    Button("Move Down", systemImage: "arrow.down", action: moveDown)
                        .disabled(!canMoveDown)
                    Button("Remove Last Set", systemImage: "minus") { exercise.targetSets -= 1 }
                        .disabled(exercise.targetSets <= 1)
                    Button("Remove Exercise", systemImage: "trash", role: .destructive, action: remove)
                } label: {
                    Image(systemName: "ellipsis")
                        .rotationEffect(.degrees(90))
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                #if os(macOS)
                .menuStyle(.borderlessButton)
                #endif
                .menuIndicator(.hidden)
                .fixedSize()
                .accessibilityLabel("Options for \(exercise.name.isEmpty ? "exercise" : exercise.name)")
            }

            SetTableHeader()
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, target in
                if let binding = binding(for: target.id) {
                    RoutineSetEditorRow(number: index + 1, target: binding)
                }
            }

            Button { exercise.targetSets += 1 } label: {
                Label("Add Set", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(RoutineActionStyle())
            .disabled(exercise.targetSets >= 100)
        }
        .padding(.bottom, 12)
    }

    private func binding(for id: UUID) -> Binding<RoutineSetTarget>? {
        guard let index = exercise.sets.firstIndex(where: { $0.id == id }) else { return nil }
        return $exercise.sets[index]
    }
}

private struct PlannedSetTable: View {
    let sets: [RoutineSetTarget]

    var body: some View {
        VStack(spacing: 10) {
            SetTableHeader()

            ForEach(Array(sets.enumerated()), id: \.element.id) { index, set in
                HStack(spacing: 12) {
                    SetNumberBadge(number: index + 1)
                    Text(set.weight.formatted(.number.precision(.fractionLength(0...2))))
                        .setValueBox()
                    Text("\(set.reps)").setValueBox()
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Set \(index + 1), \(set.weight) kilograms, \(set.reps) reps")
            }
        }
    }
}

struct ExerciseIcon: View {
    var body: some View {
        Image(systemName: "dumbbell.fill")
            .font(.system(size: 19, weight: .medium))
            .foregroundStyle(RoutineStyle.accent)
            .frame(width: 44, height: 44)
            .background(RoutineStyle.surface, in: Circle())
            .accessibilityHidden(true)
    }
}

struct RoutineActionStyle: ButtonStyle {
    var prominent = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(prominent ? Color.white : RoutineStyle.accent)
            .padding(.horizontal, 18)
            .frame(minHeight: 44)
            .background(prominent ? RoutineStyle.accent : RoutineStyle.surface,
                        in: RoundedRectangle(cornerRadius: 14))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}
