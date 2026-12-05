import SwiftUI
import SwiftData

@main struct MyApp: App {
    private enum StoreState {
        case idle, opening, ready(ModelContainer), failed(WorkoutIssue)
    }

    @AppStorage(WorkoutAppearance.preferenceKey) private var appearance = WorkoutAppearance.system
    @State private var store: StoreState = .idle

    var body: some Scene {
        WindowGroup {
            Group {
                switch store {
                case .idle, .opening:
                    ProgressView("Opening your training log…")
                        .accessibilityLabel("Loading saved routines and workouts")
                case .ready(let container):
                    ContentView()
                        .modelContainer(container)
                case .failed(let issue):
                    WorkoutEmptyState(title: issue.title, message: issue.message, symbol: "externaldrive.badge.exclamationmark") {
                        Button("Try Again") { Task { await openStore() } }
                            .buttonStyle(WorkoutActionStyle(prominent: true))
                    }
                    .padding(20)
                    .frame(maxWidth: 480)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(WorkoutStyle.canvas)
            .preferredColorScheme(appearance.colorScheme)
            .task {
                if case .idle = store { await openStore() }
            }
        }
    }

    @MainActor private func openStore() async {
        if case .opening = store { return }
        store = .opening
        do {
            let container = try await Task.detached(priority: .userInitiated) {
                try WorkoutStore.makeContainer()
            }.value
            store = .ready(container)
        } catch {
            store = .failed(WorkoutIssue("Couldn’t open your training log", error: error,
                                         recovery: "Check that your device has free storage, then try opening your log again."))
        }
    }
}
