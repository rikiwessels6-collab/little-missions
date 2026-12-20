import SwiftUI
import AudioToolbox
import UIKit

enum Theme {
    static let maroon = Color(red: 0.45, green: 0.08, blue: 0.25)
    static let gold = Color(red: 0.98, green: 0.74, blue: 0.13)
    static let blue = Color(red: 0.0, green: 0.33, blue: 0.64)
    static let star = Color(red: 1.0, green: 0.78, blue: 0.18)
    static let calm = Color(red: 0.55, green: 0.78, blue: 0.68)
    static let change = Color.orange
    static let cardBackground = Color(.secondarySystemGroupedBackground)
    static let pageBackground = Color(.systemGroupedBackground)
}

// MARK: - Colour themes the child can pick

/// The colours for the chosen theme. Original colours only, no club art.
struct Palette {
    var theme: ColorTheme
    var celebration: CelebrationStyle
    var cheers: [String] = []
    var badgePhotoID: String? = nil
    var sport: Sport = .afl

    /// One of the parent's team cheers, or nil if none are set.
    var randomCheer: String? { cheers.randomElement() }

    var primary: Color {
        switch theme {
        case .ocean: return .teal
        case .maroonGold, .maroonGoldBlue: return Theme.maroon
        }
    }

    var secondary: Color {
        switch theme {
        case .ocean: return .blue
        case .maroonGold: return Theme.gold
        case .maroonGoldBlue: return Theme.blue
        }
    }

    var highlight: Color {
        switch theme {
        case .ocean: return Theme.star
        case .maroonGold, .maroonGoldBlue: return Theme.gold
        }
    }

    var isFooty: Bool { celebration == .footy }

    /// Colours for confetti in this theme.
    var confetti: [Color] {
        switch theme {
        case .ocean: return [.pink, .orange, .yellow, .green, .teal, .blue, .purple]
        case .maroonGold: return [Theme.maroon, Theme.gold, .white, Theme.maroon, Theme.gold]
        case .maroonGoldBlue: return [Theme.maroon, Theme.gold, Theme.blue, .white]
        }
    }

    static let standard = Palette(theme: .ocean, celebration: .stars)

    /// Colour for each kind of plan item.
    func color(for kind: PlanItemKind) -> Color {
        switch kind {
        case .activity: return secondary
        case .mission: return primary
        case .rest: return Theme.calm
        case .spoonCheck: return .purple
        case .jobs: return highlight
        }
    }
}

private struct PaletteKey: EnvironmentKey {
    static let defaultValue = Palette.standard
}

extension EnvironmentValues {
    var palette: Palette {
        get { self[PaletteKey.self] }
        set { self[PaletteKey.self] = newValue }
    }
}

/// Shows an SF Symbol name, or an emoji if the text is not a symbol name.
struct IconView: View {
    let icon: String
    var size: CGFloat = 32
    var color: Color? = nil
    @Environment(\.palette) private var palette

    var body: some View {
        if Self.isSymbol(icon) {
            Image(systemName: icon)
                .font(.system(size: size, weight: .semibold))
                .foregroundStyle(color ?? palette.primary)
                .symbolRenderingMode(.hierarchical)
        } else {
            Text(icon.isEmpty ? "⭐️" : icon)
                .font(.system(size: size))
        }
    }

    static func isSymbol(_ name: String) -> Bool {
        !name.isEmpty && UIImage(systemName: name) != nil
    }
}

/// A row of spoons: full spoons for what is left, faded spoons for the rest.
struct SpoonRow: View {
    let filled: Int
    let total: Int
    var size: CGFloat = 28

    var body: some View {
        HStack(spacing: size * 0.15) {
            ForEach(0..<max(total, 0), id: \.self) { index in
                Text("🥄")
                    .font(.system(size: size))
                    .opacity(index < filled ? 1 : 0.18)
                    .scaleEffect(index < filled ? 1 : 0.85)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.6), value: filled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(filled) of \(total) spoons")
    }
}

/// Small spoon icons that show how much energy an item uses.
struct SpoonCostBadge: View {
    let cost: Int

    var body: some View {
        if cost > 0 {
            HStack(spacing: 1) {
                ForEach(0..<cost, id: \.self) { _ in
                    Text("🥄").font(.caption)
                }
            }
            .accessibilityLabel("Uses \(cost) spoon\(cost == 1 ? "" : "s")")
        }
    }
}

/// A big, friendly button style for the child screens.
struct BigButtonStyle: ButtonStyle {
    var color: Color? = nil
    var height: CGFloat = 76
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects

    func makeBody(configuration: Configuration) -> some View {
        let color = self.color ?? palette.primary
        return configuration.label
            .font(.title.bold())
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity, minHeight: height)
            .background(color, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: color.opacity(0.35), radius: configuration.isPressed ? 2 : 8, y: configuration.isPressed ? 1 : 5)
            .scaleEffect(configuration.isPressed ? 0.95 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.55), value: configuration.isPressed)
            .sensoryFeedback(trigger: configuration.isPressed) { _, pressed in
                pressed && effects.hapticsOn ? .impact(weight: .light) : nil
            }
    }
}

/// Makes any card feel squishy when pressed.
struct SquishyButtonStyle: ButtonStyle {
    @Environment(\.effects) private var effects

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .brightness(configuration.isPressed ? -0.03 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.5), value: configuration.isPressed)
            .sensoryFeedback(trigger: configuration.isPressed) { _, pressed in
                pressed && effects.hapticsOn ? .impact(weight: .light) : nil
            }
    }
}

// MARK: - Effects settings in the environment

/// How lively the animations are: the parent's setting, toned down if the
/// device asks for reduced motion.
struct EffectsStyle {
    var level: EffectsLevel
    var soundsOn: Bool
    var hapticsOn: Bool

    var showsConfetti: Bool { level == .full }
    var animates: Bool { level != .off }
}

private struct EffectsStyleKey: EnvironmentKey {
    static let defaultValue = EffectsStyle(level: .full, soundsOn: false, hapticsOn: true)
}

extension EnvironmentValues {
    var effects: EffectsStyle {
        get { self[EffectsStyleKey.self] }
        set { self[EffectsStyleKey.self] = newValue }
    }
}

enum SoundCue {
    case step
    case finish

    /// Short, soft system sounds. Only played when the parent turns sounds on.
    func play(_ effects: EffectsStyle) {
        guard effects.soundsOn else { return }
        switch self {
        case .step: AudioServicesPlaySystemSound(1057)
        case .finish: AudioServicesPlaySystemSound(1025)
        }
    }
}
