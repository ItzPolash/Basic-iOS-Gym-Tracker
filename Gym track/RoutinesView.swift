import SwiftUI
import SwiftData

struct RoutinesView: View {
    @Query(sort: \Routine.createdAt, order: .reverse) private var routines: [Routine]
    @State private var isCreatingRoutine = false

    var body: some View {
        Group {
            if routines.isEmpty {
                ContentUnavailableView {
                    Label("No Routines Yet", systemImage: "dumbbell")
                } description: {
                    Text("Create a routine with exercises and targets for your next workout.")
                } actions: {
                    Button("Create Routine", systemImage: "plus") {
                        isCreatingRoutine = true
                    }
                    .buttonStyle(.borderedProminent)
                }
            } else {
                List(routines) { routine in
                    NavigationLink {
                        RoutineDetailView(routine: routine)
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(routine.name)
                                .font(.headline)
                            Text("\(routine.exercises.count) exercises")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
        .navigationTitle("Routines")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Create Routine", systemImage: "plus") {
                    isCreatingRoutine = true
                }
            }
        }
        .sheet(isPresented: $isCreatingRoutine) {
            RoutineEditorView()
        }
    }
}

private struct RoutineDetailView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    let routine: Routine
    @State private var isEditing = false
    @State private var isConfirmingDeletion = false
    @State private var saveError: String?

    var body: some View {
        List {
            Section("Exercises") {
                ForEach(routine.orderedExercises) { exercise in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(exercise.name)
                            .font(.headline)
                        Text("\(exercise.targetSets) sets × \(exercise.targetReps) reps")
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            Section {
                Button("Delete Routine", role: .destructive) {
                    isConfirmingDeletion = true
                }
            }
        }
        .navigationTitle(routine.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") { isEditing = true }
            }
        }
        .sheet(isPresented: $isEditing) {
            RoutineEditorView(routine: routine)
        }
        .confirmationDialog("Delete \(routine.name)?", isPresented: $isConfirmingDeletion,
                            titleVisibility: .visible) {
            Button("Delete Routine", role: .destructive, action: deleteRoutine)
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("This removes the routine and its exercises. Your workout history is kept.")
        }
        .alert("Unable to Delete Routine", isPresented: Binding(
            get: { saveError != nil }, set: { if !$0 { saveError = nil } }
        )) {
            Button("OK", role: .cancel) { saveError = nil }
        } message: {
            Text(saveError ?? "Please try again.")
        }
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
        NavigationStack {
            Form {
                Section("Routine Name") {
                    TextField("Routine name", text: $draft.name)
                        .accessibilityLabel("Routine name")
                }
                Section {
                    ForEach($draft.exercises) { $exercise in
                        VStack(alignment: .leading, spacing: 12) {
                            TextField("Exercise name", text: $exercise.name)
                                .accessibilityLabel("Exercise name")
                            Stepper(value: $exercise.targetSets, in: 1...100) {
                                Text("Target sets: \(exercise.targetSets)")
                            }
                            Stepper(value: $exercise.targetReps, in: 1...1000) {
                                Text("Target reps: \(exercise.targetReps)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .onDelete { draft.exercises.remove(atOffsets: $0) }
                    .onMove { draft.exercises.move(fromOffsets: $0, toOffset: $1) }

                    Button("Add Exercise", systemImage: "plus") {
                        draft.exercises.append(ExerciseDraft())
                    }
                    .moveDisabled(true)
                    .deleteDisabled(true)
                } header: {
                    Text("Exercises")
                } footer: {
                    Text("Set a target for each exercise. You can remove or reorder exercises.")
                }
                if let message = draft.validationMessage {
                    Section {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(routine == nil ? "New Routine" : "Edit Routine")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: saveRoutine)
                        .disabled(draft.validationMessage != nil)
                }
                #if os(iOS)
                ToolbarItem(placement: .secondaryAction) {
                    EditButton()
                }
                #endif
            }
            .alert("Unable to Save Routine", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) {
                Button("OK", role: .cancel) { saveError = nil }
            } message: {
                Text(saveError ?? "Please try again.")
            }
        }
        .frame(minWidth: 320, minHeight: 400)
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
