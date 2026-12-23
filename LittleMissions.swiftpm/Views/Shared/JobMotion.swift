import SwiftUI

/// The little movement a job's picture makes while its timer runs:
/// a toothbrush scrubbing side to side, soapy hands, a shirt going on.
/// Drawn from the job's own picture plus simple shapes (bubbles, sparkles).
enum JobMotion {
    case brushing, washing, dressing, shoes, eating, tidying, packing, hair, bouncing

    /// Works out the motion from the job's name and picture.
    static func forJob(title: String, icon: String) -> JobMotion {
        let t = title.lowercased()
        func has(_ words: [String]) -> Bool { words.contains { t.contains($0) } }
        if has(["teeth", "tooth", "brush teeth"]) || icon == "\u{1FAA5}" { return .brushing }
        if has(["wash", "shower", "bath", "hands", "face", "soap"]) || icon == "\u{1F9FC}" || icon == "\u{1F6BF}" { return .washing }
        if has(["hair", "comb"]) { return .hair }
        if has(["shoe", "sock", "boots"]) || icon == "\u{1F45F}" { return .shoes }
        if has(["dress", "uniform", "clothes", "pyjama", "pajama", "jumper", "shirt"]) || icon == "\u{1F455}" { return .dressing }
        if has(["eat", "breakfast", "lunch", "dinner", "drink", "snack"]) { return .eating }
        if has(["bed", "tidy", "clean", "toys", "room"]) { return .tidying }
        if has(["bag", "pack", "lunchbox", "kit"]) || icon == "\u{1F392}" { return .packing }
        return .bouncing
    }

    /// Bubbles for the soapy jobs, sparkles for the rest.
    var bubbles: Bool { self == .brushing || self == .washing }
}

/// Moves `content` with the job's motion while `active`. Still otherwise,
/// and still on Calm, Off or Reduce Motion, so it costs nothing when idle.
struct JobMotionView<Content: View>: View {
    let motion: JobMotion
    let active: Bool
    let size: CGFloat
    @ViewBuilder let content: () -> Content

    @Environment(\.effects) private var effects
    @Environment(\.scenePhase) private var scenePhase

    private var moving: Bool { active && effects.ambientMotion && scenePhase == .active }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 24.0, paused: !moving)) { context in
            let t = moving ? context.date.timeIntervalSinceReferenceDate : 0
            ZStack {
                if moving { extras(t: t) }
                content()
                    .rotationEffect(.degrees(rotation(t)))
                    .scaleEffect(x: scaleX(t), y: scaleY(t))
                    .offset(x: offsetX(t), y: offsetY(t))
            }
            .frame(width: size * 1.6, height: size * 1.3)
        }
        .accessibilityHidden(true)
    }

    // MARK: The moves

    private func offsetX(_ t: Double) -> CGFloat {
        switch motion {
        case .brushing: return CGFloat(sin(t * 9)) * size * 0.16
        case .shoes: return CGFloat(sin(t * 3)) * size * 0.08
        case .hair: return CGFloat(sin(t * 4)) * size * 0.06
        default: return 0
        }
    }

    private func offsetY(_ t: Double) -> CGFloat {
        switch motion {
        case .shoes: return -CGFloat(abs(sin(t * 6))) * size * 0.1
        case .dressing: return CGFloat(sin(t * 3)) * size * 0.05
        case .eating: return CGFloat(sin(t * 5)) * size * 0.05
        case .packing, .bouncing: return -CGFloat(abs(sin(t * 3))) * size * 0.12
        case .hair: return CGFloat(sin(t * 8)) * size * 0.04
        default: return 0
        }
    }

    private func rotation(_ t: Double) -> Double {
        switch motion {
        case .brushing: return sin(t * 9) * 8
        case .washing: return sin(t * 6) * 12
        case .tidying: return sin(t * 2.5) * 5
        case .shoes: return sin(t * 6) * 6
        default: return 0
        }
    }

    private func scaleX(_ t: Double) -> CGFloat {
        switch motion {
        case .tidying: return 1 + CGFloat(sin(t * 2.5)) * 0.06
        case .washing: return 1 + CGFloat(sin(t * 6)) * 0.03
        default: return 1
        }
    }

    private func scaleY(_ t: Double) -> CGFloat {
        switch motion {
        case .dressing: return 1 + CGFloat(sin(t * 3)) * 0.06
        case .eating: return 1 - CGFloat(abs(sin(t * 5))) * 0.04
        default: return 1
        }
    }

    // MARK: Bubbles and sparkles

    private func extras(t: Double) -> some View {
        ZStack {
            ForEach(0..<6, id: \.self) { i in
                let phase = (t * 0.55 + Double(i) / 6).truncatingRemainder(dividingBy: 1)
                let x = CGFloat(sin(Double(i) * 2.3 + t * 0.7)) * size * 0.55
                let y = size * 0.35 - CGFloat(phase) * size * 0.9
                if motion.bubbles {
                    Circle()
                        .strokeBorder(Color.white.opacity(0.9), lineWidth: 2)
                        .background(Circle().fill(Color.cyan.opacity(0.25)))
                        .frame(width: size * (0.1 + 0.05 * CGFloat(i % 3)), height: size * (0.1 + 0.05 * CGFloat(i % 3)))
                        .offset(x: x, y: y)
                        .opacity(1 - phase)
                } else {
                    Image(systemName: "sparkle")
                        .font(.system(size: size * (0.12 + 0.04 * CGFloat(i % 3)), weight: .bold))
                        .foregroundStyle(Color.yellow)
                        .offset(x: x, y: y)
                        .opacity(phase < 0.5 ? phase * 2 : (1 - phase) * 2)
                        .scaleEffect(0.6 + CGFloat(phase) * 0.6)
                }
            }
        }
    }
}
