import SwiftUI

struct RoutinesView: View {
    var body: some View {
        ContentUnavailableView(
            "No Routines Yet",
            systemImage: "dumbbell",
            description: Text("Your saved workout routines will appear here.")
        )
        .navigationTitle("Routines")
    }
}
