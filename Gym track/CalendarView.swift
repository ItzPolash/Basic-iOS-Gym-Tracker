import SwiftUI

struct CalendarView: View {
    var body: some View {
        ContentUnavailableView(
            "Your Gym Calendar",
            systemImage: "calendar",
            description: Text("Your gym days will appear here as you complete workouts.")
        )
        .navigationTitle("Calendar")
    }
}
