import SwiftUI
import SwiftData

@main struct MyApp: App {
    private let modelContainer: ModelContainer

    init() {
        do {
            modelContainer = try WorkoutStore.makeContainer()
        } catch {
            fatalError("Unable to open the workout database: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(modelContainer)
    }
}
