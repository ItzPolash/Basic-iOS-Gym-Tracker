import SwiftUI

/// A small dashboard: totals, attendance, the latest session, and three exercise records.
struct HomeStatisticsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    let statistics: WorkoutStatistics
    let onOpenWorkout: (WorkoutSession) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            totals
            consistency
            latestWorkout
            exerciseRecords
        }
    }

    private var totals: some View {
        HStack(alignment: .top, spacing: 12) {
            metric("Workouts", value: statistics.totalWorkoutCount, symbol: "dumbbell.fill")
            metric("Gym days", value: statistics.totalGymDayCount, symbol: "calendar")
            metric("Day streak", value: statistics.currentStreak, symbol: "flame.fill")
                .accessibilityHint("Consecutive gym days ending today or yesterday")
        }
        .padding(16)
        .workoutCard()
    }

    private func metric(_ title: String, value: Int, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value.formatted())
                .font(.system(.title, design: .rounded, weight: .bold).monospacedDigit())
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private var consistency: some View {
        VStack(alignment: .leading, spacing: 14) {
            attendanceHeading("This week", count: statistics.weeklyGymDayCount, total: statistics.week.count)
            HStack(spacing: 8) {
                ForEach(statistics.week) { day in
                    VStack(spacing: 6) {
                        Image(systemName: day.isGymDay ? "checkmark" : "minus")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(day.isGymDay ? Color.white : Color.secondary.opacity(day.isFuture ? 0.3 : 0.8))
                            .frame(maxWidth: .infinity)
                            .frame(height: 28)
                            .background(day.isGymDay ? RoutineStyle.accent : Color.white.opacity(0.04), in: Capsule())
                            .overlay(Capsule().strokeBorder(day.isToday ? RoutineStyle.accent : .clear, lineWidth: 1))
                        Text(day.date, format: dateFormat.weekday(.narrow))
                            .font(.caption2.weight(day.isToday ? .bold : .regular))
                            .foregroundStyle(day.isToday ? RoutineStyle.accent : .secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(day.date.formatted(dateFormat.weekday(.wide).month(.abbreviated).day()))
                    .accessibilityValue(day.isGymDay ? "Gym day" : (day.isFuture ? "Upcoming" : "No workout"))
                }
            }
            Divider().overlay(.white.opacity(0.04))
            VStack(spacing: 8) {
                attendanceHeading("This month", count: statistics.monthlyGymDayCount, total: statistics.month.count)
                ProgressView(value: Double(statistics.monthlyGymDayCount), total: Double(statistics.month.count))
                    .tint(RoutineStyle.accent)
                    .accessibilityLabel("Monthly workout consistency")
                    .accessibilityValue("\(statistics.monthlyGymDayCount) of \(statistics.month.count) gym days")
            }
        }
        .padding(16)
        .workoutCard()
    }

    private func attendanceHeading(_ title: String, count: Int, total: Int) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.subheadline.weight(.semibold))
            Spacer(minLength: 8)
            Text("\(count) / \(total) days")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(title), \(count) gym days out of \(total) calendar days")
    }

    private var latestWorkout: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Most recent workout")
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            if let session = statistics.mostRecentWorkout {
                Button { onOpenWorkout(session) } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text(session.name)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.primary)
                                .lineLimit(2)
                            Text("\(session.startedAt.formatted(dateFormat.month(.abbreviated).day().year())) · \(session.formattedDuration) · \(session.completedSetCount) \(session.completedSetCount == 1 ? "set" : "sets")")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "arrow.up.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(RoutineStyle.accent)
                    }
                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Open the saved workout summary")
            } else {
                Text("Finish your first workout to bring these stats to life.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .workoutCard()
    }

    private var exerciseRecords: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Most-used exercises")
                    .font(.subheadline.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text("PERSONAL BEST")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if statistics.exercises.isEmpty {
                Text("Your completed sets will show your favorites and bests here.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(statistics.exercises.prefix(3))) { exercise in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(exercise.name).font(.subheadline)
                            Text("\(exercise.workoutCount) \(exercise.workoutCount == 1 ? "workout" : "workouts")")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Text(bestLabel(exercise.bestSet))
                            .font(.caption.weight(.semibold).monospacedDigit())
                            .foregroundStyle(RoutineStyle.accent)
                            .multilineTextAlignment(.trailing)
                            .accessibilityLabel("Personal best, \(bestLabel(exercise.bestSet))")
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityHint("Best is the heaviest completed set, using reps to break ties")
                }
            }
        }
        .padding(16)
        .workoutCard()
    }

    private var dateFormat: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }

    private func bestLabel(_ set: WorkoutStatistics.BestSet) -> String {
        if set.weight == 0 { return "\(set.reps) reps" }
        let weight = set.weight.formatted(.number.precision(.fractionLength(0...2)))
        return "\(weight) \(set.weightUnit.rawValue) × \(set.reps)"
    }
}
