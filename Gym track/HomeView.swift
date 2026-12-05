import SwiftUI
import SwiftData

struct HomeView: View {
    @Query(filter: #Predicate<WorkoutSession> { $0.completedAt == nil },
           sort: \WorkoutSession.startedAt, order: .reverse)
    private var activeWorkouts: [WorkoutSession]
    @State private var selectedWorkout: WorkoutSession?

    var body: some View {
        Group {
            if activeWorkouts.isEmpty {
                ContentUnavailableView(
                    "Ready for Your Next Workout?",
                    systemImage: "figure.strengthtraining.traditional",
                    description: Text("Open a routine in the Routines tab and tap Start Workout to log your sets.")
                )
            } else {
                List(activeWorkouts) { session in
                    Button { selectedWorkout = session } label: {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(session.name).font(.headline)
                            Label("Resume Workout", systemImage: "play.fill")
                                .font(.subheadline)
                                .foregroundStyle(RoutineStyle.accent)
                        }
                        .padding(.vertical, 6)
                    }
                    .listRowBackground(RoutineStyle.surface)
                }
                .scrollContentBackground(.hidden)
                .background(Color.black)
            }
        }
        .navigationTitle("Home")
        .sheet(item: $selectedWorkout) { WorkoutSessionView(session: $0) }
    }
}
