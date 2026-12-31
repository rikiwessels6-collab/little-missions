import SwiftUI
import AudioToolbox
import UIKit

enum Theme {
    static let maroon = Color(red: 0.45, green: 0.08, blue: 0.25)
    static let gold = Color(red: 0.98, green: 0.74, blue: 0.13)
    static let blue = Color(red: 0.0, green: 0.33, blue: 0.64)
    static let skyBlue = Color(red: 0.25, green: 0.6, blue: 0.9)
    static let navy = Color(red: 0.05, green: 0.15, blue: 0.4)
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
    var sport: Sport = .league

    /// One of the parent's team cheers or the side's cheer, or nil if none are set.
    var randomCheer: String? { (cheers + [theme.sideCheer].compactMap { $0 }).randomElement() }

    var primary: Color { theme.primary }
    var secondary: Color { theme.secondary }
    var highlight: Color { theme.highlight }

    var isFooty: Bool { celebration == .footy }

    /// Colours for confetti in this theme.
    var confetti: [Color] { theme.confetti }

    static let standard = Palette(theme: .ocean, celebration: .stars)

    /// Colour for each kind of plan item.
    func color(for kind: PlanItemKind) -> Color {
        switch kind {
        case .activity: return secondary
        case .mission: return primary
        case .rest: return Theme.calm
        case .retired: return .gray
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
    /// Continuous, looping background motion (drifting clouds, idle bobbing,
    /// camera flashes). Only on the full setting, so Calm, Off and Reduce
    /// Motion all stop these loops and save battery.
    var ambientMotion: Bool { level == .full }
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
    /// A soft click for picking something.
    case pop
    /// Games: a kick, a goal, a friendly miss, a card reveal and the starting whistle.
    case whoosh
    case goal
    case boing
    case sparkle
    case whistle

    /// Short sounds made in code (see ToneSynth). They play as system sounds,
    /// so the iPad's silent switch and volume mute them, and only when the
    /// parent's Sounds switch is on.
    func play(_ effects: EffectsStyle) {
        guard effects.soundsOn else { return }
        if let id = SoundCueBank.shared.soundID(for: self) {
            AudioServicesPlaySystemSound(id)
        } else {
            AudioServicesPlaySystemSound(fallbackID)
        }
    }

    /// The iPad's own sounds, if a made sound could not be prepared.
    fileprivate var fallbackID: SystemSoundID {
        switch self {
        case .step: return 1057
        case .finish: return 1025
        case .pop: return 1104
        case .whoosh: return 1104
        case .goal: return 1025
        case .boing: return 1057
        case .sparkle: return 1025
        case .whistle: return 1057
        }
    }

    fileprivate var fileName: String {
        switch self {
        case .step: return "lm-tick-v1.wav"
        case .finish: return "lm-cheer-v1.wav"
        case .pop: return "lm-pop-v1.wav"
        case .whoosh: return "lm-whoosh-v1.wav"
        case .goal: return "lm-goal-v1.wav"
        case .boing: return "lm-boing-v1.wav"
        case .sparkle: return "lm-sparkle-v1.wav"
        case .whistle: return "lm-whistle-v1.wav"
        }
    }

    fileprivate func samples() -> [Float] {
        switch self {
        case .step: return ToneSynth.tick()
        case .finish: return ToneSynth.cheer()
        case .pop: return ToneSynth.pop()
        case .whoosh: return ToneSynth.whoosh()
        case .goal: return ToneSynth.goal()
        case .boing: return ToneSynth.boing()
        case .sparkle: return ToneSynth.sparkle()
        case .whistle: return ToneSynth.whistle()
        }
    }
}

/// Writes each made sound to the caches folder once and keeps its sound id.
final class SoundCueBank: @unchecked Sendable {
    static let shared = SoundCueBank()
    private var ids: [String: SystemSoundID] = [:]
    private let lock = NSLock()

    func soundID(for cue: SoundCue) -> SystemSoundID? {
        lock.lock()
        defer { lock.unlock() }
        if let id = ids[cue.fileName] { return id }
        guard let folder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let url = folder.appendingPathComponent(cue.fileName)
        if !FileManager.default.fileExists(atPath: url.path) {
            do {
                try ToneSynth.wav(samples: cue.samples()).write(to: url, options: .atomic)
            } catch {
                return nil
            }
        }
        var id: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return nil }
        ids[cue.fileName] = id
        return id
    }

    /// Makes the sounds ahead of the first tick, so it is not late.
    func warmUp() {
        DispatchQueue.global(qos: .utility).async {
            for cue in [SoundCue.step, .finish, .pop, .whoosh, .goal, .boing, .sparkle, .whistle] { _ = self.soundID(for: cue) }
        }
    }
}
