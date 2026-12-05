import SwiftUI

/// A saved session reads directly from its snapshots, never from the routine.
struct CompletedWorkoutView: View {
    @Environment(\.dismiss) private var dismiss
    let session: WorkoutSession

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 24) {
                        metric("Completed sets", value: "\(session.completedSetCount)")
                        metric("Duration", value: session.formattedDuration)
                        metric("Completed reps", value: session.completedRepCount.formatted())
                        metric("Volume · kg", value: session.completedVolumeInKilograms.formatted(.number.precision(.fractionLength(0...1))))
                    }
                    .padding(20)
                    .workoutCard()

                    VStack(alignment: .leading, spacing: 16) {
                        Text("Exercises")
                            .font(.title3.weight(.semibold))
                        ForEach(session.orderedExercises) { exercise in
                            exerciseDetails(exercise)
                        }
                    }

                    if !session.notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Workout notes")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Text(session.notes)
                                .font(.body)
                                .textSelection(.enabled)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(20)
                        .workoutCard()
                    }
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color.black)
            .navigationTitle("Workout Summary")
            #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .tint(RoutineStyle.accent)
        .preferredColorScheme(.dark)
        .frame(minWidth: 320, minHeight: 400)
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Saved to History", systemImage: "checkmark.circle")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(session.name)
                .font(.largeTitle.bold())
                .fixedSize(horizontal: false, vertical: true)
            Text(session.startedAt.formatted(date: .abbreviated, time: .shortened))
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .padding(.top, 4)
    }

    private func metric(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.title2.weight(.semibold).monospacedDigit())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func exerciseDetails(_ exercise: WorkoutExercise) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(exercise.name)
                .font(.headline)
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 12) {
                Text("SET").frame(width: 40, alignment: .leading)
                Text("WEIGHT").frame(maxWidth: .infinity, alignment: .trailing)
                Text("REPS").frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            ForEach(Array(exercise.orderedSets.enumerated()), id: \.element.id) { index, set in
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 12) {
                        Text("\(index + 1)")
                            .foregroundStyle(.secondary)
                            .frame(width: 40, alignment: .leading)
                        Text(
                            set.isCompleted
                                ? "\(set.weight.formatted(.number.precision(.fractionLength(0...6)))) \(set.weightUnit.rawValue)"
                                : "Skipped"
                        )
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        Text(set.isCompleted ? "\(set.reps)" : "—")
                            .frame(maxWidth: .infinity, alignment: .trailing)
                    }
                    .font(.subheadline.monospacedDigit())
                    .foregroundStyle(set.isCompleted ? .primary : .secondary)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(
                        set.isCompleted
                            ? "\(exercise.name), set \(index + 1), \(set.weight.formatted()) \(set.weightUnit.rawValue), \(set.reps) reps"
                            : "\(exercise.name), set \(index + 1), skipped")
                    if !set.notes.isEmpty {
                        Text(set.notes)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                if index < exercise.sets.count - 1 { Divider().overlay(.white.opacity(0.03)) }
            }
            if !exercise.notes.isEmpty {
                Text(exercise.notes)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .padding(20)
        .workoutCard()
    }
}
