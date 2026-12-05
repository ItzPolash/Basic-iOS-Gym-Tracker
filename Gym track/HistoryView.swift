import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(
        filter: #Predicate<WorkoutSession> { $0.completedAt != nil },
        sort: \WorkoutSession.startedAt, order: .reverse)
    private var sessions: [WorkoutSession]
    @State private var selectedWorkout: WorkoutSession?

    private var workoutDays: [WorkoutDay] {
        Dictionary(grouping: sessions) { Calendar.current.startOfDay(for: $0.startedAt) }
            .map { WorkoutDay(date: $0.key, sessions: $0.value) }
            .sorted { $0.date > $1.date }
    }

    var body: some View {
        Group {
            if sessions.isEmpty {
                ContentUnavailableView(
                    "No Workouts Yet", systemImage: "clock.arrow.circlepath",
                    description: Text("Your completed workouts, sets, and notes will be saved here.")
                )
            } else {
                List {
                    ForEach(workoutDays) { day in
                        Section {
                            ForEach(day.sessions) { session in
                                Button {
                                    selectedWorkout = session
                                } label: {
                                    sessionRow(session)
                                }
                                .buttonStyle(.plain)
                                .listRowBackground(RoutineStyle.surface)
                            }
                        } header: {
                            Text(day.date.formatted(.dateTime.day().month(.wide).year()))
                                .textCase(nil)
                        }
                    }
                }
                #if os(iOS)
                    .listStyle(.insetGrouped)
                #else
                    .listStyle(.inset)
                #endif
                .scrollContentBackground(.hidden)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Color.black)
        .navigationTitle("History")
        .sheet(item: $selectedWorkout) { CompletedWorkoutView(session: $0) }
    }

    private func sessionRow(_ session: WorkoutSession) -> some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                Text(session.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                Text(
                    "\(session.exercises.count) \(session.exercises.count == 1 ? "exercise" : "exercises") · \(session.completedSetCount) \(session.completedSetCount == 1 ? "set" : "sets") completed"
                )
                .font(.subheadline)
                .foregroundStyle(.secondary)
                if session.skippedSetCount > 0 {
                    Text("\(session.skippedSetCount) \(session.skippedSetCount == 1 ? "set" : "sets") skipped")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(session.startedAt, format: .dateTime.hour().minute())
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityHint("View saved workout")
    }
}

private struct WorkoutDay: Identifiable {
    let date: Date
    let sessions: [WorkoutSession]
    var id: Date { date }
}
