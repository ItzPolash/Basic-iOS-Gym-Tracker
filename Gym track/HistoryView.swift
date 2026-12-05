import Charts
import SwiftData
import SwiftUI

struct HistoryView: View {
    @Query(
        filter: #Predicate<WorkoutSession> { $0.completedAt != nil },
        sort: \WorkoutSession.startedAt, order: .reverse)
    private var sessions: [WorkoutSession]
    @State private var selectedWorkout: WorkoutSession?
    @State private var period: WorkoutHistoryPeriod = .month

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let history = WorkoutHistory(sessions: sessions, period: period, now: timeline.date)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
                    if sessions.isEmpty {
                        emptyHistory
                    } else {
                        introduction
                        overview(history)
                        activity(history)
                        sessionLog(history)
                    }
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
        }
        .background(Color.black)
        .navigationTitle("History")
        .sheet(item: $selectedWorkout) { CompletedWorkoutView(session: $0) }
    }

    private var introduction: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("EVERY SESSION ADDS UP")
                .font(.caption.weight(.semibold))
                .tracking(1.5)
                .foregroundStyle(RoutineStyle.accent)
            Text("See the work you’ve put in.")
                .font(.title2.bold())
            Text("Your training, from the bigger picture to every rep.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 8)
    }

    private func overview(_ history: WorkoutHistory) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Picker("History period", selection: $period) {
                ForEach(WorkoutHistoryPeriod.allCases) { period in
                    Text(period.rawValue).tag(period)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                historyMetric("Sessions", value: history.sessions.count.formatted(), symbol: "dumbbell.fill")
                historyMetric("Completed sets", value: history.completedSetCount.formatted(), symbol: "checkmark.circle")
                historyMetric("Volume · kg", value: history.volumeInKilograms.formatted(.number.precision(.fractionLength(0))), symbol: "scalemass")
                historyMetric("Training time", value: trainingTime(history.trainingTime), symbol: "timer")
            }

            if let previous = history.previousSessionCount, let days = period.dayCount {
                let difference = history.sessions.count - previous
                Label {
                    Text(comparison(difference, days: days))
                } icon: {
                    Image(systemName: difference > 0 ? "arrow.up.right" : "calendar")
                }
                .font(.footnote)
                .foregroundStyle(difference > 0 ? RoutineStyle.accent : .secondary)
            }
            Text("\(history.completedRepCount.formatted()) completed reps. Volume = reps × weight, converted to kg. Skipped sets are excluded.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func historyMetric(_ title: String, value: String, symbol: String) -> some View {
        WorkoutMetric(title: title, value: value, symbol: symbol)
            .padding(18)
            .workoutCard()
    }

    private func activity(_ history: WorkoutHistory) -> some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(alignment: .firstTextBaseline) {
                Text("Showing up")
                    .font(.headline)
                Spacer()
                Text("LAST 6 WEEKS")
                    .font(.caption2.weight(.semibold))
                    .tracking(1)
                    .foregroundStyle(.secondary)
            }
            Chart(Array(history.weeks.enumerated()), id: \.element.id) { index, week in
                BarMark(
                    x: .value("Week starting", week.date.formatted(.dateTime.month(.abbreviated).day())),
                    y: .value("Sessions", week.sessionCount), width: .ratio(0.45)
                )
                .cornerRadius(5)
                .foregroundStyle(index == history.weeks.count - 1 ? RoutineStyle.accent : RoutineStyle.accent.opacity(0.45))
                .annotation(position: .top) {
                    Text(week.sessionCount.formatted())
                        .font(.caption.weight(.semibold).monospacedDigit())
                        .foregroundStyle(week.sessionCount == 0 ? .secondary : .primary)
                }
                .accessibilityLabel("Week starting \(week.date.formatted(date: .abbreviated, time: .omitted))")
                .accessibilityValue("\(week.sessionCount) sessions")
            }
            .chartYAxis(.hidden)
            .chartYScale(domain: 0...max(2, (history.weeks.map(\.sessionCount).max() ?? 0) + 1))
            .chartXAxis {
                AxisMarks(values: .automatic) { _ in
                    AxisValueLabel().font(.system(size: 10))
                }
            }
            .frame(height: 140)
            Text("Sessions per calendar week · all history. The current week is still in progress.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .workoutCard()
    }

    @ViewBuilder
    private func sessionLog(_ history: WorkoutHistory) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text("Session log").font(.title3.weight(.semibold))
            Spacer()
            Text(period.rawValue)
                .font(.caption)
                .foregroundStyle(.secondary)
        }

        if history.sessions.isEmpty {
            ContentUnavailableView {
                Label("No Sessions in This Period", systemImage: "calendar")
            } description: {
                Text("Choose All time to revisit your earlier workouts.")
            } actions: {
                Button("Show All History") { period = .allTime }
                    .buttonStyle(.bordered)
            }
        } else {
            ForEach(history.days) { day in
                VStack(alignment: .leading, spacing: 12) {
                    Text(day.date.formatted(.dateTime.weekday(.wide).day().month(.wide).year()))
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(day.sessions) { session in
                        Button { selectedWorkout = session } label: {
                            HistorySessionCard(session: session)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("View exercises, sets, reps, weights, and notes")
                    }
                }
            }
        }
    }

    private var emptyHistory: some View {
        ContentUnavailableView {
            Label("Your Progress Starts Here", systemImage: "chart.bar.xaxis")
        } description: {
            Text("Finish a workout to see your activity, training totals, and every saved set here.")
        } actions: {
            NavigationLink("Explore Routines") { RoutinesView() }
                .buttonStyle(.borderedProminent)
        }
        .padding(.vertical, 32)
    }

    private func comparison(_ difference: Int, days: Int) -> String {
        if difference == 0 { return "Same session count as the previous \(days) days" }
        let count = abs(difference)
        return "\(count) \(count == 1 ? "session" : "sessions") \(difference > 0 ? "more" : "fewer") than the previous \(days) days"
    }

    private func trainingTime(_ seconds: TimeInterval) -> String {
        let minutes = Int(seconds / 60)
        if minutes == 0 && seconds > 0 { return "<1 min" }
        return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes) min"
    }
}

private struct HistorySessionCard: View {
    let session: WorkoutSession

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(session.name)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.primary)
                        .fixedSize(horizontal: false, vertical: true)
                    Text("\(session.startedAt.formatted(.dateTime.hour().minute())) · \(session.formattedDuration) duration")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(RoutineStyle.accent)
                    .accessibilityHidden(true)
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 16) { sessionMetrics }
                VStack(alignment: .leading, spacing: 8) { sessionMetrics }
            }
            .font(.subheadline.weight(.medium).monospacedDigit())
            .foregroundStyle(RoutineStyle.accent)

            Divider().overlay(.white.opacity(0.03))

            VStack(alignment: .leading, spacing: 8) {
                ForEach(session.orderedExercises.prefix(3)) { exercise in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(exercise.name)
                            .lineLimit(1)
                        Spacer(minLength: 0)
                        Text("\(exercise.sets.filter(\.isCompleted).count)/\(exercise.sets.count) sets")
                            .font(.caption.monospacedDigit())
                    }
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
                if session.exercises.count > 3 {
                    Text("+\(session.exercises.count - 3) more exercises")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if session.skippedSetCount > 0 {
                Text("\(session.skippedSetCount) \(session.skippedSetCount == 1 ? "set" : "sets") skipped")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if let note = session.historyNotePreview {
                Label(note, systemImage: "text.bubble")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(20)
        .workoutCard()
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var sessionMetrics: some View {
        Label("\(session.completedSetCount) sets", systemImage: "checkmark.circle")
        Label("\(session.completedVolumeInKilograms.formatted(.number.precision(.fractionLength(0...1)))) kg volume", systemImage: "scalemass")
    }
}
