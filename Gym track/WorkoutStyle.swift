import OSLog
import SwiftUI

enum WorkoutAppearance: String, CaseIterable {
    case system = "System"
    case light = "Light"
    case dark = "Dark"

    static let preferenceKey = "workoutAppearance"

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum WorkoutStyle {
    static let canvas = Color("WorkoutCanvas")
    static let surface = Color("WorkoutSurface")
    static let accent = Color("AccentColor")
    static let accentInk = Color("AccentInk")
    static let border = Color.primary.opacity(0.13)
    static let inset = Color.primary.opacity(0.055)
    static let heroInk = Color(red: 0.06, green: 0.14, blue: 0.22)
    static let ice = Color(red: 0.75, green: 0.90, blue: 1.0)
}

extension View {
    func workoutCard() -> some View {
        let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)
        return background(WorkoutStyle.surface, in: shape)
            .overlay { shape.strokeBorder(WorkoutStyle.border, lineWidth: 0.75).allowsHitTesting(false) }
    }

    func workoutPage() -> some View {
        padding(20)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
    }

    func workoutAlert(_ issue: Binding<WorkoutIssue?>) -> some View {
        alert(item: issue) { issue in
            Alert(title: Text(issue.title), message: Text(issue.message), dismissButton: .default(Text("OK")))
        }
    }
}

struct WorkoutIssue: Identifiable {
    let id = UUID()
    let title: String
    let message: String

    init(_ title: String, error: Error, recovery: String) {
        self.title = title
        if error is RoutineDraft.ValidationError || error is WorkoutLogger.LogError {
            message = error.localizedDescription
        } else {
            message = recovery
            Logger(subsystem: Bundle.main.bundleIdentifier ?? "GymTrack", category: "Storage")
                .error("\(title, privacy: .public): \(error.localizedDescription, privacy: .private)")
        }
    }
}

struct WorkoutActionStyle: ButtonStyle {
    var prominent = false
    var onHero = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
        let fill = onHero ? WorkoutStyle.ice : (prominent ? WorkoutStyle.accent : WorkoutStyle.accent.opacity(0.1))
        let ink = onHero ? WorkoutStyle.heroInk : (prominent ? WorkoutStyle.accentInk : WorkoutStyle.accent)
        configuration.label
            .font(.subheadline.weight(.semibold))
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .frame(minHeight: 46)
            .foregroundStyle(isEnabled ? ink : .secondary)
            .background(isEnabled ? fill : WorkoutStyle.inset, in: shape)
            .contentShape(shape)
            .opacity(configuration.isPressed ? 0.74 : 1)
    }
}

struct WorkoutIcon: View {
    let symbol: String

    init(_ symbol: String) {
        self.symbol = symbol
    }

    var body: some View {
        Image(systemName: symbol)
            .font(.headline)
            .foregroundStyle(WorkoutStyle.accent)
            .frame(width: 40, height: 40)
            .background(WorkoutStyle.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
            .accessibilityHidden(true)
    }
}

struct WorkoutEmptyState<Action: View>: View {
    let title: String
    let message: String
    let symbol: String
    @ViewBuilder var action: () -> Action

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            WorkoutIcon(symbol)
            VStack(alignment: .leading, spacing: 6) {
                Text(title).font(.headline).accessibilityAddTraits(.isHeader)
                Text(message).font(.subheadline).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            action()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .workoutCard()
    }
}

struct WorkoutMetric: View {
    let title: String
    let value: String
    let symbol: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol).foregroundStyle(WorkoutStyle.accent)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            Text(value)
                .font(.title3.weight(.semibold).monospacedDigit())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
