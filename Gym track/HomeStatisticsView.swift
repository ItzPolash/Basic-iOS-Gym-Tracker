import SwiftUI

/// A small dashboard: totals, attendance, the latest session, and three exercise records.
struct HomeStatisticsView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .subheadline) private var symbolHeight = 20.0
    let statistics: WorkoutStatistics
    let onOpenWorkout: (WorkoutSession) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Training totals")
                totals
            }
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Attendance")
                consistency
            }
            if let session = statistics.mostRecentWorkout {
                latestWorkout(session)
                exerciseRecords
            } else {
                WorkoutEmptyState(title: "No workouts logged yet",
                                  message: "Finish a workout to see its summary here. Completed sets also count toward your exercise records.",
                                  symbol: "clock") { EmptyView() }
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text).font(.title3.bold()).accessibilityAddTraits(.isHeader)
    }

    private var totals: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        return layout {
            metric("Workouts", value: statistics.totalWorkoutCount, symbol: "dumbbell.fill")
            metric("Gym days", value: statistics.totalGymDayCount, symbol: "calendar")
            metric("Day streak", value: statistics.currentStreak, symbol: "flame.fill")
                .accessibilityHint("Consecutive gym days ending today or yesterday")
        }
    }

    private func metric(_ title: String, value: Int, symbol: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(WorkoutStyle.accent)
                .frame(height: symbolHeight)
                .accessibilityHidden(true)
            Text(value.formatted())
                .font(.system(.title, design: .rounded, weight: .bold).monospacedDigit())
                .contentTransition(.numericText())
            Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .workoutCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(value.formatted())
    }

    private var consistency: some View {
        VStack(alignment: .leading, spacing: 14) {
            attendanceHeading("This week", count: statistics.weeklyGymDayCount, total: statistics.week.count)
            HStack(spacing: 8) {
                ForEach(statistics.week) { day in
                    VStack(spacing: 6) {
                        Text(day.date, format: dateFormat.weekday(.narrow))
                            .font(.caption.weight(day.isToday ? .bold : .regular))
                            .foregroundStyle(day.isToday ? WorkoutStyle.accent : .secondary)
                        Group {
                            if day.isGymDay {
                                Image(systemName: "checkmark").font(.caption.bold())
                            } else {
                                Text(day.date, format: dateFormat.day())
                                    .font(.caption.weight(day.isToday ? .bold : .regular).monospacedDigit())
                            }
                        }
                        .foregroundStyle(day.isGymDay ? WorkoutStyle.accentInk : (day.isToday ? WorkoutStyle.accent : .secondary))
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: 32)
                        .background(day.isGymDay ? WorkoutStyle.accent : WorkoutStyle.inset, in: Circle())
                        .overlay {
                            if day.isToday {
                                Circle().inset(by: 2).strokeBorder(day.isGymDay ? WorkoutStyle.accentInk : WorkoutStyle.accent, lineWidth: 1.5)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(day.date.formatted(dateFormat.weekday(.wide).month(.abbreviated).day()))
                    .accessibilityValue(day.isGymDay ? "Gym day" : (day.isFuture ? "Upcoming" : "No workout"))
                }
            }
            Divider()
            VStack(spacing: 8) {
                attendanceHeading("This month", count: statistics.monthlyGymDayCount, total: statistics.month.count)
                ProgressView(value: Double(statistics.monthlyGymDayCount), total: Double(statistics.month.count))
                    .tint(WorkoutStyle.accent)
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

    private func latestWorkout(_ session: WorkoutSession) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Latest workout")
            Button { onOpenWorkout(session) } label: {
                HStack(spacing: 12) {
                    WorkoutIcon("clock")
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
                        .foregroundStyle(WorkoutStyle.accent)
                }
                .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                .padding(16)
                .workoutCard()
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Open the saved workout summary")
        }
    }

    private var exerciseRecords: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Most-used exercises")
                    .font(.subheadline.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                Text("Personal best")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            if statistics.exercises.isEmpty {
                Text("Complete a set to record your first personal best.")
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
                            .foregroundStyle(WorkoutStyle.accent)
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
