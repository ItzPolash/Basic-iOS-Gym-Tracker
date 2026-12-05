import SwiftData
import SwiftUI

struct CalendarView: View {
    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @Query(
        filter: #Predicate<WorkoutSession> { $0.completedAt != nil },
        sort: \WorkoutSession.startedAt, order: .reverse)
    private var sessions: [WorkoutSession]
    @State private var displayedMonth = Date.now
    @State private var selectedDate = Date.now
    @State private var selectedWorkout: WorkoutSession?

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 4), count: 7)

    init(initialDate: Date = .now) {
        _displayedMonth = State(initialValue: initialDate)
        _selectedDate = State(initialValue: initialDate)
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { timeline in
            let month = WorkoutCalendar(sessions: sessions, month: displayedMonth, now: timeline.date, calendar: calendar)
            GeometryReader { geometry in
                // Keep all four to six weeks on screen; only the day's details scroll.
                let rowHeight = min(44, max(24, (geometry.size.height - 260) / CGFloat(month.weekCount)))
                if verticalSizeClass == .compact && geometry.size.width > 600 {
                    HStack(alignment: .top, spacing: 20) {
                        monthOverview(
                            month, now: timeline.date,
                            rowHeight: min(30, max(18, (geometry.size.height - 112) / CGFloat(month.weekCount))),
                            compact: true)
                            .frame(maxWidth: .infinity)
                        dayDetails(month)
                            .frame(maxWidth: .infinity)
                    }
                    .padding(.horizontal, 16)
                } else {
                    VStack(spacing: 16) {
                        monthOverview(month, now: timeline.date, rowHeight: rowHeight)
                        dayDetails(month)
                    }
                    .padding(.horizontal, 20)
                    .frame(maxWidth: 680)
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .background(WorkoutStyle.canvas)
        .navigationTitle("Calendar")
        #if os(iOS)
        .navigationBarTitleDisplayMode(.inline)
        #endif
        .sheet(item: $selectedWorkout) { CompletedWorkoutView(session: $0) }
    }

    private var dateFormat: Date.FormatStyle {
        Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
    }

    private func monthOverview(_ month: WorkoutCalendar, now: Date, rowHeight: CGFloat, compact: Bool = false) -> some View {
        VStack(spacing: compact ? 6 : 12) {
            HStack(spacing: 8) {
                Text(month.month, format: dateFormat.month(.wide).year())
                    .font(.title3.bold())
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button("Today") { showToday(now) }
                    .font(.caption.weight(.semibold))
                    .padding(.horizontal, 10)
                    .frame(minHeight: compact ? 28 : 44)
                    .accessibilityHint("Show the current month and select today")
                monthButton("Previous month", symbol: "chevron.left", offset: -1, month: month, now: now, compact: compact)
                monthButton("Next month", symbol: "chevron.right", offset: 1, month: month, now: now, compact: compact)
            }

            if compact {
                HStack {
                    Text("\(month.gymDayCount) gym days this month")
                    Spacer()
                    Text("\(month.totalGymDayCount) total")
                        .accessibilityLabel("\(month.totalGymDayCount) total gym days")
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(WorkoutStyle.accent)
            } else {
                HStack(spacing: 16) {
                    attendanceMetric(month.gymDayCount, title: "Gym days this month")
                    Rectangle().fill(WorkoutStyle.border).frame(width: 1, height: 32)
                    attendanceMetric(month.totalGymDayCount, title: "Total gym days")
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
                .workoutCard()
            }

            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(Array(month.weekdaySymbols.enumerated()), id: \.offset) { _, symbol in
                        Text(symbol)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
                .padding(.bottom, compact ? 0 : 4)

                LazyVGrid(columns: columns, spacing: compact ? 2 : 4) {
                    ForEach(0..<(month.weekCount * 7), id: \.self) { index in
                        let dayIndex = index - month.leadingEmptyDayCount
                        if month.days.indices.contains(dayIndex) {
                            dayButton(month.days[dayIndex], now: now, height: rowHeight)
                        } else {
                            Color.clear.frame(height: rowHeight).accessibilityHidden(true)
                        }
                    }
                }
            }

            HStack(spacing: 14) {
                Label("Gym day", systemImage: "circle.fill")
                    .foregroundStyle(WorkoutStyle.accent)
                Label("Today", systemImage: "circle")
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
            }
            .font(.caption2)
        }
        .padding(.top, 4)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func attendanceMetric(_ count: Int, title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(count.formatted())
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(WorkoutStyle.accent)
                .contentTransition(.numericText())
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func monthButton(_ label: String, symbol: String, offset: Int, month: WorkoutCalendar, now: Date, compact: Bool) -> some View {
        Button {
            guard let date = calendar.date(byAdding: .month, value: offset, to: month.month) else { return }
            displayedMonth = date
            selectedDate = calendar.isDate(date, equalTo: now, toGranularity: .month) ? now : date
        } label: {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .frame(width: compact ? 36 : 44, height: compact ? 28 : 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(WorkoutStyle.accent)
        .accessibilityLabel(label)
    }

    private func dayButton(_ day: WorkoutCalendar.Day, now: Date, height: CGFloat) -> some View {
        let isSelected = calendar.isDate(day.date, inSameDayAs: selectedDate)
        let isToday = calendar.isDate(day.date, inSameDayAs: now)
        let shape = Circle()
        return Button { selectedDate = day.date } label: {
            Text(day.number.formatted())
                .font(.system(size: 15, weight: isSelected || day.isGymDay ? .bold : .medium, design: .rounded))
                .monospacedDigit()
            .foregroundStyle(isSelected ? WorkoutStyle.accentInk : (day.isGymDay ? WorkoutStyle.accent : Color.primary))
            .frame(maxWidth: .infinity)
            .frame(height: height)
            .background(isSelected ? WorkoutStyle.accent : (day.isGymDay ? WorkoutStyle.accent.opacity(0.14) : .clear), in: shape)
            .overlay {
                if isToday { shape.strokeBorder(isSelected ? WorkoutStyle.accentInk : WorkoutStyle.accent, lineWidth: 1.5) }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(day.date.formatted(dateFormat.weekday(.wide).month(.wide).day().year()))
        .accessibilityValue("\(isToday ? "Today. " : "")\(day.sessions.isEmpty ? "No saved workouts" : "Gym day, \(day.sessions.count) \(day.sessions.count == 1 ? "workout" : "workouts")")")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityHint("Show workouts for this day")
    }

    private func dayDetails(_ month: WorkoutCalendar) -> some View {
        let workouts = month.days.first { calendar.isDate($0.date, inSameDayAs: selectedDate) }?.sessions ?? []
        return ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(selectedDate, format: dateFormat.weekday(.wide).month(.abbreviated).day())
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 8)
                    if !workouts.isEmpty {
                        Text("\(workouts.count) \(workouts.count == 1 ? "workout" : "workouts")")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                if workouts.isEmpty {
                    WorkoutEmptyState(title: "No workouts for this day",
                                      message: month.totalGymDayCount == 0 ? "Finish a workout to mark your first gym day."
                                          : "Select a marked date to see the workouts you started that day.",
                                      symbol: "calendar") {
                        if month.totalGymDayCount == 0 {
                            NavigationLink("Explore Routines") { RoutinesView() }
                                .buttonStyle(WorkoutActionStyle())
                        }
                    }
                } else {
                    ForEach(workouts) { session in
                        Button { selectedWorkout = session } label: {
                            CalendarWorkoutCard(session: session)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("View all exercises, sets, reps, weights, and notes")
                    }
                }
            }
            .padding(.bottom, 20)
        }
        .id(calendar.startOfDay(for: selectedDate))
        .scrollIndicators(.hidden)
    }

    private func showToday(_ now: Date) {
        displayedMonth = now
        selectedDate = now
    }
}

private struct CalendarWorkoutCard: View {
    let session: WorkoutSession

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(session.name)
                        .font(.headline)
                        .foregroundStyle(.primary)
                    Text("\(session.startedAt.formatted(.dateTime.hour().minute())) · \(session.formattedDuration) duration")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Image(systemName: "arrow.up.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(WorkoutStyle.accent)
                    .accessibilityHidden(true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 14) { metrics }
                VStack(alignment: .leading, spacing: 6) { metrics }
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(WorkoutStyle.accent)
            Text(session.orderedExercises.map(\.name).joined(separator: " · "))
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
            if let note = session.historyNotePreview {
                Label(note, systemImage: "text.bubble")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
        .padding(16)
        .workoutCard()
        .contentShape(RoundedRectangle(cornerRadius: 22))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var metrics: some View {
        Label("\(session.completedSetCount) sets", systemImage: "checkmark.circle")
        Label("\(session.completedRepCount) reps", systemImage: "repeat")
        Label("\(session.completedVolumeInKilograms.formatted(.number.precision(.fractionLength(0...1)))) kg", systemImage: "scalemass")
    }
}
