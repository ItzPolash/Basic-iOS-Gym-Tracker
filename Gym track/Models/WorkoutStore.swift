import Foundation
import SwiftData

enum WorkoutStore {
    /// The app uses a local, on-disk store. Tests can supply an isolated URL.
    nonisolated static func makeContainer(storeURL: URL? = nil) throws -> ModelContainer {
        let schema = Schema([
            Routine.self,
            Exercise.self,
            WorkoutSession.self,
            WorkoutExercise.self,
            WorkoutSet.self
        ])

        let configuration: ModelConfiguration
        if let storeURL {
            configuration = ModelConfiguration(
                "Workouts", schema: schema, url: storeURL, cloudKitDatabase: .none
            )
        } else {
            configuration = ModelConfiguration(
                "Workouts", schema: schema, isStoredInMemoryOnly: false,
                cloudKitDatabase: .none
            )
        }

        return try ModelContainer(for: schema, configurations: [configuration])
    }
}
