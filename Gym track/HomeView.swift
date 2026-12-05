import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(filter: #Predicate<WorkoutSession> { $0.completedAt == nil },
           sort: \WorkoutSession.startedAt, order: .reverse)
    private var activeWorkouts: [WorkoutSession]
    @Query(sort: \Routine.createdAt, order: .reverse) private var routines: [Routine]
    @State private var isChoosingRoutine = false
    @State private var pendingWorkout: WorkoutSession?
    @State private var selectedWorkout: WorkoutSession?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 28) {
                VStack(alignment: .leading, spacing: 12) {
                    Text(Date.now.formatted(.dateTime.weekday(.wide).month(.wide).day()).uppercased())
                        .font(.caption.weight(.semibold))
                        .tracking(1.5)
                        .foregroundStyle(.secondary)
                    Text("Ready when\nyou are.")
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    Text("Your routine. Your pace. Every set counts.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)

                if !activeWorkouts.isEmpty {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("IN PROGRESS")
                            .font(.caption.weight(.semibold))
                            .tracking(1.5)
                            .foregroundStyle(.secondary)
                        ForEach(activeWorkouts) { session in
                            Button { selectedWorkout = session } label: {
                                VStack(alignment: .leading, spacing: 18) {
                                    HStack(spacing: 14) {
                                        Image(systemName: "figure.strengthtraining.traditional")
                                            .font(.title2)
                                            .foregroundStyle(RoutineStyle.accent)
                                            .frame(width: 48, height: 48)
                                            .background(RoutineStyle.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 15))
                                        VStack(alignment: .leading, spacing: 5) {
                                            Text(session.name).font(.headline).foregroundStyle(.primary)
                                            Text("\(session.completedSetCount) of \(session.totalSetCount) sets completed")
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer(minLength: 0)
                                        Image(systemName: "arrow.up.right")
                                            .font(.body.weight(.semibold))
                                            .foregroundStyle(RoutineStyle.accent)
                                    }
                                    ProgressView(value: session.completionProgress)
                                        .tint(RoutineStyle.accent)
                                    HStack {
                                        Label("Resume Workout", systemImage: "play.fill")
                                            .font(.subheadline.weight(.semibold))
                                        Spacer()
                                        Text(session.startedAt, format: .dateTime.hour().minute())
                                            .font(.caption.monospacedDigit())
                                            .foregroundStyle(.secondary)
                                    }
                                    .foregroundStyle(RoutineStyle.accent)
                                }
                                .padding(20)
                                .workoutCard()
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Resume \(session.name), \(session.completedSetCount) of \(session.totalSetCount) sets completed")
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 22) {
                    HStack {
                        Image(systemName: "dumbbell.fill")
                            .font(.title2)
                            .foregroundStyle(RoutineStyle.accent)
                            .frame(width: 52, height: 52)
                            .background(RoutineStyle.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 16))
                        Spacer()
                        Text("LET’S TRAIN")
                            .font(.caption2.weight(.bold))
                            .tracking(1.5)
                            .foregroundStyle(RoutineStyle.accent)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(routines.isEmpty ? "A strong start." : "Make it a good session.")
                            .font(.title2.bold())
                        Text(routines.isEmpty
                             ? "Build a routine with your favorite exercises, then track your progress one set at a time."
                             : "Pick a saved routine. Your weights and reps will be ready for you.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if routines.isEmpty {
                        NavigationLink { RoutinesView() } label: {
                            Label("Create Your First Routine", systemImage: "plus")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(RoutineActionStyle(prominent: true))
                    } else {
                        Button { isChoosingRoutine = true } label: {
                            Label("Start Workout", systemImage: "play.fill")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(RoutineActionStyle(prominent: true))
                    }
                }
                .padding(24)
                .background {
                    RoundedRectangle(cornerRadius: 24)
                        .fill(LinearGradient(colors: [RoutineStyle.accent.opacity(0.12), RoutineStyle.surface],
                                             startPoint: .topTrailing, endPoint: .bottomLeading))
                        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(RoutineStyle.accent.opacity(0.18)))
                }
                Label("Your progress saves as you go.", systemImage: "checkmark.shield")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
            .padding(20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Color.black)
        .navigationTitle("Home")
        .sheet(isPresented: $isChoosingRoutine, onDismiss: {
            selectedWorkout = pendingWorkout
            pendingWorkout = nil
        }) {
            WorkoutRoutinePicker { session in
                pendingWorkout = session
                isChoosingRoutine = false
            }
        }
        .sheet(item: $selectedWorkout) { WorkoutSessionView(session: $0) }
    }
}

private struct WorkoutRoutinePicker: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Routine.createdAt, order: .reverse) private var routines: [Routine]
    @State private var saveError: String?
    let onStart: (WorkoutSession) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Choose your session")
                        .font(.largeTitle.bold())
                    Text("Start with a plan. Make it your own as you go.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 12)
                    if routines.isEmpty {
                        ContentUnavailableView("No Saved Routines", systemImage: "dumbbell",
                                               description: Text("Create a routine in the Routines tab to get started."))
                    }
                    ForEach(routines) { routine in
                        Button { start(routine) } label: {
                            HStack(spacing: 16) {
                                ExerciseIcon()
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(routine.name).font(.headline).foregroundStyle(.primary)
                                    Text("\(routine.exercises.count) exercises · \(routine.exercises.reduce(0) { $0 + $1.plannedSets.count }) sets")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    if routine.sessions.contains(where: { $0.completedAt == nil }) {
                                        Text("Resume in-progress workout")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(RoutineStyle.accent)
                                    }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "play.fill")
                                    .foregroundStyle(RoutineStyle.accent)
                            }
                            .padding(20)
                            .workoutCard()
                        }
                        .buttonStyle(.plain)
                        .disabled(routine.exercises.isEmpty)
                        .accessibilityLabel("\(routine.sessions.contains { $0.completedAt == nil } ? "Resume" : "Start") \(routine.name)")
                    }
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color.black)
            .navigationTitle("Start Workout")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .alert("Unable to Start Workout", isPresented: Binding(
                get: { saveError != nil }, set: { if !$0 { saveError = nil } }
            )) {
                Button("OK", role: .cancel) { saveError = nil }
            } message: { Text(saveError ?? "Please try again.") }
        }
        .tint(RoutineStyle.accent)
        .preferredColorScheme(.dark)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func start(_ routine: Routine) {
        do { onStart(try WorkoutLogger.startOrResume(routine: routine, in: modelContext)) }
        catch { saveError = error.localizedDescription }
    }
}
