import SwiftUI
import SwiftData

struct RoutinesView: View {
    @Query(sort: \Routine.createdAt, order: .reverse) private var routines: [Routine]
    @State private var isCreatingRoutine = false
    @State private var routineToEdit: Routine?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                if routines.isEmpty {
                    WorkoutEmptyState(title: "Create your first routine",
                                      message: "Choose exercises, weights, and reps for a plan you can use each time you train.",
                                      symbol: "dumbbell.fill") {
                        Button { isCreatingRoutine = true } label: {
                            Label("Create Routine", systemImage: "plus")
                        }
                        .buttonStyle(WorkoutActionStyle(prominent: true))
                    }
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
                                        Text("^[\(routine.exercises.count) exercise](inflect: true) · ^[\(routine.exercises.reduce(0) { $0 + $1.targetSets }) set](inflect: true)")
                                            .font(.subheadline)
                                            .foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.subheadline.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.top, 5)
                                }
                                Rectangle().fill(WorkoutStyle.border).frame(height: 1)
                                VStack(alignment: .leading, spacing: 9) {
                                    ForEach(routine.orderedExercises.prefix(3)) { exercise in
                                        HStack(spacing: 10) {
                                            Image(systemName: "dumbbell.fill")
                                                .font(.caption)
                                                .foregroundStyle(WorkoutStyle.accent)
                                            Text(exercise.name)
                                                .lineLimit(1)
                                            Spacer(minLength: 8)
                                            Text("\(exercise.targetSets) sets")
                                                .monospacedDigit()
                                                .foregroundStyle(.secondary)
                                        }
                                        .font(.subheadline)
                                    }
                                    if routine.exercises.count > 3 {
                                        Text("+ \(routine.exercises.count - 3) more exercises")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .padding(20)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        HStack {
                            Button {
                                routineToEdit = routine
                            } label: {
                                Label("Edit Routine", systemImage: "pencil")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .buttonStyle(WorkoutActionStyle())
                            .accessibilityLabel("Edit routine \(routine.name)")
                            Spacer()
                        }
                        .padding(.horizontal, 20)
                        .padding(.bottom, 8)
                    }
                    .workoutCard()
                }
            }
            .workoutPage()
        }
        .background(WorkoutStyle.canvas)
        .navigationTitle("Routines")
        .toolbar {
            if !routines.isEmpty {
                ToolbarItem(placement: .primaryAction) {
                    Button("Create Routine", systemImage: "plus") { isCreatingRoutine = true }
                }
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
    @State private var issue: WorkoutIssue?
    @State private var activeWorkout: WorkoutSession?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Text("^[\(routine.exercises.count) exercise](inflect: true) · ^[\(routine.exercises.reduce(0) { $0 + $1.targetSets }) total set](inflect: true)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                Button(action: startWorkout) {
                    Label(routine.sessions.contains { $0.completedAt == nil } ? "Resume Workout" : "Start Workout",
                          systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(WorkoutActionStyle(prominent: true))
                .disabled(routine.exercises.isEmpty)

                Button { isEditing = true } label: {
                    Label("Edit Routine", systemImage: "pencil")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(WorkoutActionStyle())

                Text("KG and reps prefill from the last time you completed each set. You can finish a workout anytime.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                ForEach(routine.orderedExercises) { exercise in
                    VStack(alignment: .leading, spacing: 20) {
                        HStack(spacing: 12) {
                            WorkoutIcon("dumbbell.fill")
                            Text(exercise.name)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(WorkoutStyle.accent)
                        }
                        PlannedSetTable(sets: exercise.plannedSets)
                    }
                    .padding(16)
                    .workoutCard()
                }
                Button(role: .destructive) { isConfirmingDeletion = true } label: {
                    Label("Delete Routine", systemImage: "trash")
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
                .buttonStyle(.bordered)
                .alert("Delete \(routine.name)?", isPresented: $isConfirmingDeletion) {
                    Button("Cancel", role: .cancel) {}
                    Button("Delete Routine", role: .destructive, action: deleteRoutine)
                } message: {
                    Text("This permanently deletes the plan and all its exercises. Previously logged workouts stay in History.")
                }
            }
            .workoutPage()
        }
        .background(WorkoutStyle.canvas)
        .navigationTitle(routine.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit Routine") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) { RoutineEditorView(routine: routine) }
        .sheet(item: $activeWorkout) { WorkoutSessionView(session: $0) }
        .workoutAlert($issue)
    }

    private func startWorkout() {
        do { activeWorkout = try WorkoutLogger.startOrResume(routine: routine, in: modelContext) }
        catch {
            issue = WorkoutIssue("Couldn’t start this workout", error: error, recovery: "Check your device’s free storage and try starting the workout again.")
        }
    }

    private func deleteRoutine() {
        modelContext.delete(routine)
        do {
            try modelContext.save()
            dismiss()
        } catch {
            modelContext.rollback()
            issue = WorkoutIssue("Couldn’t delete this routine", error: error, recovery: "The routine is still saved. Check your device’s free storage and try again.")
        }
    }
}

enum RoutineInput: Hashable {
    case name
    case exercise(UUID)
    case weight(UUID)
    case reps(UUID)
}

struct RoutineEditorView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    private let routine: Routine?
    @State private var draft: RoutineDraft
    @State private var issue: WorkoutIssue?
    @FocusState private var focusedInput: RoutineInput?

    init(routine: Routine? = nil) {
        self.routine = routine
        _draft = State(initialValue: RoutineDraft(routine: routine))
    }

    var body: some View {
        NavigationStack {
            editor
                #if os(iOS)
                .toolbar {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Done") { focusedInput = nil }
                    }
                }
                #endif
        }
    }

    private var editor: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Button("Cancel") { dismiss() }
                    .buttonStyle(WorkoutActionStyle())
                Spacer(minLength: 0)
                Text(routine == nil ? "Create Routine" : "Edit Routine")
                    .font(.headline)
                Spacer(minLength: 0)
                Button("Save", action: saveRoutine)
                    .buttonStyle(WorkoutActionStyle(prominent: true))
                    .disabled(draft.validationMessage != nil)
            }
            .padding(20)

            if let message = draft.validationMessage {
                Label(message, systemImage: "info.circle")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 20)
                    .padding(.bottom, 8)
            }

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    HStack(spacing: 12) {
                        TextField("Routine name", text: $draft.name)
                            .font(.largeTitle.bold())
                            .focused($focusedInput, equals: .name)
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
                    Rectangle().fill(WorkoutStyle.border).frame(height: 1)

                    ForEach($draft.exercises) { $exercise in
                        let exerciseID = exercise.id
                        ExerciseEditorCard(
                            exercise: $exercise,
                            focus: $focusedInput,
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
                    .buttonStyle(WorkoutActionStyle(prominent: true))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .textFieldStyle(.plain)
        .background(WorkoutStyle.canvas)
        .tint(WorkoutStyle.accent)
        .frame(minWidth: 320, minHeight: 400)
        .presentationDragIndicator(.hidden)
        .presentationDetents([.large])
        .workoutAlert($issue)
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
            issue = WorkoutIssue("Couldn’t save this routine", error: error, recovery: "Your edits are still open. Check your device’s free storage and tap Save again.")
        }
    }
}

private struct ExerciseEditorCard: View {
    @Binding var exercise: ExerciseDraft
    let focus: FocusState<RoutineInput?>.Binding
    let canMoveUp: Bool
    let canMoveDown: Bool
    let moveUp: () -> Void
    let moveDown: () -> Void
    let remove: () -> Void
    private enum Removal { case exercise, lastSet }
    @State private var removal: Removal?

    private var exerciseName: String {
        exercise.name.isEmpty ? "this exercise" : exercise.name
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 12) {
                WorkoutIcon("dumbbell.fill")
                TextField("Exercise name", text: $exercise.name, axis: .vertical)
                    .font(.title3.weight(.semibold))
                    .focused(focus, equals: .exercise(exercise.id))
                    .foregroundStyle(WorkoutStyle.accent)
                    .accessibilityLabel("Exercise name")
                Menu {
                    Button("Move Up", systemImage: "arrow.up", action: moveUp)
                        .disabled(!canMoveUp)
                    Button("Move Down", systemImage: "arrow.down", action: moveDown)
                        .disabled(!canMoveDown)
                    Button("Remove Last Set", systemImage: "minus.circle", role: .destructive) { removal = .lastSet }
                        .disabled(exercise.targetSets <= 1)
                    Button("Remove Exercise", systemImage: "trash", role: .destructive) { removal = .exercise }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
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
                    RoutineSetEditorRow(number: index + 1, target: binding, focus: focus)
                }
            }

            Button { exercise.targetSets += 1 } label: {
                Label("Add Set", systemImage: "plus")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(WorkoutActionStyle())
            .disabled(exercise.targetSets >= 100)
        }
        .padding(16)
        .workoutCard()
        .alert(removal == .exercise ? "Remove \(exerciseName)?" : "Remove set \(exercise.sets.count) from \(exerciseName)?",
                            isPresented: Binding(get: { removal != nil }, set: { if !$0 { removal = nil } }),
                            presenting: removal) { item in
            switch item {
            case .exercise: Button("Remove Exercise", role: .destructive, action: remove)
            case .lastSet: Button("Remove Set", role: .destructive) { exercise.targetSets -= 1 }
            }
            Button("Cancel", role: .cancel) {}
        } message: { item in
            Text(item == .exercise ? "Its planned sets will also be removed when you save the routine."
                 : "The weight and rep targets for this set will be removed when you save the routine.")
        }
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
