import SwiftUI

struct HistoryView: View {
    var body: some View {
        ContentUnavailableView(
            "No Workouts Yet",
            systemImage: "clock.arrow.circlepath",
            description: Text("Your completed workout sessions will appear here.")
        )
        .navigationTitle("History")
    }
}
