import SwiftUI

struct HomeView: View {
    var body: some View {
        ContentUnavailableView(
            "Welcome to Gym Tracker",
            systemImage: "figure.strengthtraining.traditional",
            description: Text("Your workouts and progress will appear here.")
        )
        .navigationTitle("Home")
    }
}
