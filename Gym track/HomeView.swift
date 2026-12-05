import SwiftUI
import SwiftData

struct HomeView: View {
    @Environment(\.calendar) private var calendar
    @Query(filter: #Predicate<WorkoutSession> { $0.completedAt == nil },
           sort: \WorkoutSession.startedAt, order: .reverse)
    private var activeWorkouts: [WorkoutSession]
    @Query(filter: #Predicate<WorkoutSession> { $0.completedAt != nil },
           sort: \WorkoutSession.startedAt, order: .reverse)
    private var finishedWorkouts: [WorkoutSession]
    @Query(sort: \Routine.createdAt, order: .reverse) private var routines: [Routine]
    @State private var isChoosingRoutine = false
    @State private var pendingWorkout: WorkoutSession?
    @State private var selectedWorkout: WorkoutSession?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let statistics = WorkoutStatistics(sessions: finishedWorkouts, now: timeline.date, calendar: calendar)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    startAction
                    if !activeWorkouts.isEmpty { inProgress }
                    HomeStatisticsView(statistics: statistics) { selectedWorkout = $0 }
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Color.black)
        .navigationTitle("Home")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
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

    @ViewBuilder
    private var startAction: some View {
        if routines.isEmpty {
            NavigationLink { RoutinesView() } label: {
                Label("Create Routine", systemImage: "plus")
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

    private var inProgress: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(activeWorkouts) { session in
                Button { selectedWorkout = session } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.circle.fill")
                            .font(.title2)
                            .foregroundStyle(RoutineStyle.accent)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(session.name).font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("\(session.completedSetCount) of \(session.totalSetCount) sets · Resume workout")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(RoutineStyle.accent)
                    }
                    .padding(16)
                    .workoutCard()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Resume \(session.name), \(session.completedSetCount) of \(session.totalSetCount) sets completed")
            }
        }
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
