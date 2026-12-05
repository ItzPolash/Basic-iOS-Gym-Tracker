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
    @AppStorage(WorkoutAppearance.preferenceKey) private var appearance = WorkoutAppearance.system
    @State private var isCreatingRoutine = false
    @State private var isChoosingRoutine = false
    @State private var pendingWorkout: WorkoutSession?
    @State private var selectedWorkout: WorkoutSession?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let statistics = WorkoutStatistics(sessions: finishedWorkouts, now: timeline.date, calendar: calendar)
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    sessionCard(date: timeline.date)
                    if activeWorkouts.count > 1 { otherWorkouts }
                    HomeStatisticsView(statistics: statistics) { selectedWorkout = $0 }
                }
                .workoutPage()
            }
        }
        .background(WorkoutStyle.canvas)
        .navigationTitle("Home")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(WorkoutAppearance.allCases, id: \.self) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                    .pickerStyle(.inline)
                } label: {
                    Label("Appearance", systemImage: "circle.lefthalf.filled")
                }
                .accessibilityValue(appearance.rawValue)
            }
        }
        .sheet(isPresented: $isCreatingRoutine) { RoutineEditorView() }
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

    private var sessionTitle: String {
        if let active = activeWorkouts.first { return active.name }
        if routines.isEmpty {
            return finishedWorkouts.contains(where: \.isRecordedWorkout) ? "Plan your next workout" : "Plan your first workout"
        }
        return "Your next workout"
    }

    private func sessionCard(date: Date) -> some View {
        let active = activeWorkouts.first
        return VStack(alignment: .leading, spacing: 18) {
            Label {
                Text(date, format: .dateTime.weekday(.wide).month(.abbreviated).day())
            } icon: {
                Image(systemName: "calendar")
            }
            .font(.subheadline.weight(.medium))
            .foregroundStyle(WorkoutStyle.ice)

            VStack(alignment: .leading, spacing: 6) {
                Text(sessionTitle)
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                if let active {
                    Text("\(active.completedSetCount) of \(active.totalSetCount) sets completed")
                    ProgressView(value: active.completionProgress)
                        .tint(WorkoutStyle.ice)
                        .accessibilityLabel("Active workout progress")
                } else {
                    Text(routines.isEmpty ? "Choose your exercises and set your targets."
                         : "Choose a saved routine to start logging sets.")
                }
            }
            .font(.subheadline)
            .foregroundStyle(WorkoutStyle.ice)

            if let active {
                Button { selectedWorkout = active } label: {
                    Label("Resume Workout", systemImage: "play.fill")
                }
                .buttonStyle(WorkoutActionStyle(onHero: true))
                if routines.contains(where: { $0.id != active.routine?.id }) {
                    Button { isChoosingRoutine = true } label: {
                        Text("Choose Another Routine").frame(minHeight: 44)
                    }
                    .buttonStyle(.plain)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                }
            } else if routines.isEmpty {
                Button { isCreatingRoutine = true } label: {
                    Label("Create Routine", systemImage: "plus")
                }
                .buttonStyle(WorkoutActionStyle(onHero: true))
            } else {
                Button { isChoosingRoutine = true } label: {
                    Label("Start Workout", systemImage: "play.fill")
                }
                .buttonStyle(WorkoutActionStyle(onHero: true))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(22)
        .background(alignment: .topTrailing) {
            // The line art stays behind the content and scales independently of text.
            ZStack {
                ForEach([130, 108, 38, 22], id: \.self) { diameter in
                    Circle().stroke(lineWidth: 2)
                        .frame(width: CGFloat(diameter), height: CGFloat(diameter))
                }
                ForEach(0..<3) { grip in
                    Circle().trim(from: 0.05, to: 0.22)
                        .stroke(style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .frame(width: 78, height: 78)
                        .rotationEffect(.degrees(Double(grip) * 120))
                }
            }
            .foregroundStyle(WorkoutStyle.ice.opacity(0.18))
            .offset(x: 36, y: -30)
            .accessibilityHidden(true)
        }
        .background(LinearGradient(colors: [WorkoutStyle.heroInk, Color(red: 0.11, green: 0.26, blue: 0.42)],
                                   startPoint: .bottomLeading, endPoint: .topTrailing))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }

    private var otherWorkouts: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Also in progress").font(.headline).accessibilityAddTraits(.isHeader)
            ForEach(activeWorkouts.dropFirst()) { session in
                Button { selectedWorkout = session } label: {
                    HStack(spacing: 12) {
                        Image(systemName: "play.circle.fill")
                            .font(.title2)
                            .foregroundStyle(WorkoutStyle.accent)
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
                            .foregroundStyle(WorkoutStyle.accent)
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
    @State private var issue: WorkoutIssue?
    let onStart: (WorkoutSession) -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if routines.isEmpty {
                        WorkoutEmptyState(title: "No saved routines", message: "Create a routine in the Routines tab to start a workout.", symbol: "dumbbell") {
                            Button("Back to Home") { dismiss() }.buttonStyle(WorkoutActionStyle())
                        }
                    } else {
                        Text("Choose a routine").font(.title2.bold())
                    }
                    ForEach(routines) { routine in
                        Button { start(routine) } label: {
                            HStack(spacing: 16) {
                                WorkoutIcon("dumbbell.fill")
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(routine.name).font(.headline).foregroundStyle(.primary)
                                    Text("^[\(routine.exercises.count) exercise](inflect: true) · ^[\(routine.exercises.reduce(0) { $0 + $1.plannedSets.count }) set](inflect: true)")
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                    if routine.sessions.contains(where: { $0.completedAt == nil }) {
                                        Text("Resume in-progress workout")
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(WorkoutStyle.accent)
                                    }
                                }
                                Spacer(minLength: 0)
                                Image(systemName: "play.fill")
                                    .foregroundStyle(WorkoutStyle.accent)
                            }
                            .padding(20)
                            .workoutCard()
                        }
                        .buttonStyle(.plain)
                        .disabled(routine.exercises.isEmpty)
                        .accessibilityLabel("\(routine.sessions.contains { $0.completedAt == nil } ? "Resume" : "Start") \(routine.name)")
                    }
                }
                .workoutPage()
            }
            .background(WorkoutStyle.canvas)
            .navigationTitle("Start Workout")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
            .workoutAlert($issue)
        }
        .tint(WorkoutStyle.accent)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private func start(_ routine: Routine) {
        do { onStart(try WorkoutLogger.startOrResume(routine: routine, in: modelContext)) }
        catch {
            issue = WorkoutIssue("Couldn’t start this workout", error: error,
                                 recovery: "Try selecting the routine again. If it still won’t open, check your device’s free storage.")
        }
    }
}
