import SwiftUI
import SwiftData

struct HistoryView: View {
    @Query(filter: #Predicate<WorkoutSession> { $0.completedAt != nil },
           sort: \WorkoutSession.startedAt, order: .reverse)
    private var sessions: [WorkoutSession]
    @State private var selectedWorkout: WorkoutSession?

    var body: some View {
        Group {
            if sessions.isEmpty {
                ContentUnavailableView(
                    "No Workouts Yet", systemImage: "clock.arrow.circlepath",
                    description: Text("Finish a routine workout to see your logged weights, reps, and completed sets here.")
                )
            } else {
                List(sessions) { session in
                    Button { selectedWorkout = session } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(session.name).font(.headline).foregroundStyle(.primary)
                            Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.subheadline).foregroundStyle(.secondary)
                            Text("\(session.exercises.flatMap(\.sets).filter(\.isCompleted).count) sets completed")
                                .font(.caption).foregroundStyle(RoutineStyle.accent)
                            if session.exercises.flatMap(\.sets).contains(where: { !$0.isCompleted }) {
                                Text("\(session.exercises.flatMap(\.sets).filter { !$0.isCompleted }.count) sets skipped")
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .padding(.vertical, 6)
                    }
                    .listRowBackground(RoutineStyle.surface)
                }
                .scrollContentBackground(.hidden)
                .background(Color.black)
            }
        }
        .navigationTitle("History")
        .sheet(item: $selectedWorkout) { WorkoutSessionView(session: $0) }
    }
}
