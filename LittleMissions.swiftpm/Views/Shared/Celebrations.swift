import SwiftUI

// MARK: - Confetti

/// A short burst of confetti that falls once and stops (about 2 seconds).
/// No flashing: pieces drift down and fade out.
struct ConfettiBurst: View {
    var pieceCount: Int = 70
    var duration: Double = 2.2

    private struct Piece {
        let x: Double
        let delay: Double
        let speed: Double
        let drift: Double
        let spin: Double
        let size: Double
        let color: Color
        let isCircle: Bool
    }

    @State private var start = Date()
    @State private var pieces: [Piece] = []
    @Environment(\.palette) private var palette

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                for piece in pieces {
                    let local = t - piece.delay
                    guard local > 0, local < duration else { continue }
                    let progress = local / duration
                    let y = -20 + piece.speed * size.height * progress * (0.6 + 0.4 * progress)
                    let x = piece.x * size.width + sin(local * 3 + piece.drift) * 24 * piece.drift
                    let opacity = progress < 0.7 ? 1 : max(0, 1 - (progress - 0.7) / 0.3)
                    var c = context
                    c.opacity = opacity
                    c.translateBy(x: x, y: y)
                    c.rotate(by: .degrees(piece.spin * local * 120))
                    let rect = CGRect(x: -piece.size / 2, y: -piece.size / 3, width: piece.size, height: piece.size * 0.6)
                    let path = piece.isCircle ? Path(ellipseIn: rect) : Path(roundedRect: rect, cornerRadius: 2)
                    c.fill(path, with: .color(piece.color))
                }
            }
        }
        .allowsHitTesting(false)
        .onAppear {
            start = Date()
            pieces = (0..<pieceCount).map { _ in
                Piece(
                    x: Double.random(in: 0...1),
                    delay: Double.random(in: 0...0.35),
                    speed: Double.random(in: 0.7...1.2),
                    drift: Double.random(in: 0.3...1.5),
                    spin: Double.random(in: -2...2),
                    size: Double.random(in: 8...14),
                    color: palette.confetti.randomElement() ?? .yellow,
                    isCircle: Bool.random()
                )
            }
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Big bouncy tick

/// A tick that pops in with a spring and a ring that grows outward.
struct BouncyCheck: View {
    var size: CGFloat = 120
    var color: Color = .green
    @Environment(\.effects) private var effects
    @State private var shown = false

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.35), lineWidth: 6)
                .scaleEffect(shown ? 1.35 : 0.6)
                .opacity(shown ? 0 : 1)
            Circle()
                .fill(color)
                .scaleEffect(shown ? 1 : 0.3)
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.45, weight: .heavy))
                .foregroundStyle(.white)
                .scaleEffect(shown ? 1 : 0.1)
                .rotationEffect(.degrees(shown ? 0 : -30))
        }
        .frame(width: size, height: size)
        .onAppear {
            guard effects.animates else { shown = true; return }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.5)) { shown = true }
        }
        .accessibilityLabel("Done")
    }
}

// MARK: - Star that flies up into the star jar

/// A star that grows, spins and floats up, then fades. Used when a star is earned.
struct FlyingStar: View {
    var size: CGFloat = 70
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var phase = 0

    var body: some View {
        Image(systemName: "star.fill")
            .font(.system(size: size))
            .foregroundStyle(palette.highlight)
            .shadow(color: palette.highlight.opacity(0.6), radius: 10)
            .scaleEffect(phase == 0 ? 0.2 : (phase == 1 ? 1.2 : 0.5))
            .rotationEffect(.degrees(phase == 0 ? 0 : (phase == 1 ? 20 : 200)))
            .offset(y: phase == 2 ? -260 : 0)
            .opacity(phase == 2 ? 0 : 1)
            .onAppear {
                guard effects.animates else { phase = 2; return }
                withAnimation(.spring(response: 0.4, dampingFraction: 0.5)) { phase = 1 }
                withAnimation(.easeIn(duration: 0.7).delay(0.6)) { phase = 2 }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Celebration overlay

/// Confetti plus a flying star, shown over a screen for a moment.
/// Change `trigger` to play it again.
struct CelebrationOverlay: ViewModifier {
    let trigger: Int
    var withConfetti: Bool = true
    var withStar: Bool = true
    @Environment(\.effects) private var effects
    @State private var shownTrigger: Int?

    func body(content: Content) -> some View {
        content
            .overlay {
                if let shownTrigger, shownTrigger == trigger, effects.animates {
                    ZStack {
                        if withConfetti && effects.showsConfetti {
                            ConfettiBurst()
                        }
                        if withStar {
                            FlyingStar()
                        }
                    }
                    .id(shownTrigger)
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
                }
            }
            .onChange(of: trigger) { _, newValue in
                shownTrigger = newValue
                let current = newValue
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                    if shownTrigger == current { shownTrigger = nil }
                }
            }
    }
}

extension View {
    func celebration(trigger: Int, confetti: Bool = true, star: Bool = true) -> some View {
        modifier(CelebrationOverlay(trigger: trigger, withConfetti: confetti, withStar: star))
    }

    /// Haptic feedback that follows the parent's setting.
    func softHaptic<T: Equatable>(_ feedback: SensoryFeedback, trigger: T, enabled: Bool) -> some View {
        sensoryFeedback(trigger: trigger) { _, _ in enabled ? feedback : nil }
    }
}

// MARK: - Gentle wobble for things that want a tap

struct GentleWobble: ViewModifier {
    var active: Bool
    @Environment(\.effects) private var effects

    func body(content: Content) -> some View {
        if active && effects.level == .full {
            content.phaseAnimator([0.0, 1.0]) { view, phase in
                view.scaleEffect(1 + phase * 0.03)
            } animation: { _ in
                .easeInOut(duration: 1.4)
            }
        } else {
            content
        }
    }
}

extension View {
    func gentleWobble(_ active: Bool = true) -> some View {
        modifier(GentleWobble(active: active))
    }
}

// MARK: - Footy celebrations (original art: simple posts and a ball)

/// Moves a view along a kick's arc as `progress` goes from 0 to 1.
private struct KickArc: ViewModifier, Animatable {
    var progress: Double
    var width: CGFloat
    var height: CGFloat

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let x = (progress - 0.5) * width * 0.35
        let y = height * 0.42 - progress * height * 0.95 + 4 * progress * (1 - progress) * -height * 0.15
        return content
            .offset(x: x, y: y)
            .scaleEffect(1.2 - progress * 0.55)
            .rotationEffect(.degrees(progress * 540))
    }
}

/// Goalposts with a ball kicked through them, then the crowd cheers.
struct FootyGoal: View {
    var size: CGFloat = 280
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var kick = 0.0
    @State private var cheer = false
    @State private var cheerText: String?

    var body: some View {
        ZStack {
            // Two uprights and a crossbar.
            HStack(spacing: size * 0.38) {
                RoundedRectangle(cornerRadius: 4).fill(palette.highlight)
                    .frame(width: 10, height: size * 0.9)
                RoundedRectangle(cornerRadius: 4).fill(palette.highlight)
                    .frame(width: 10, height: size * 0.9)
            }
            RoundedRectangle(cornerRadius: 4).fill(palette.highlight)
                .frame(width: size * 0.38 + 20, height: 10)
                .offset(y: size * 0.12)
            Text("🏉")
                .font(.system(size: size * 0.2))
                .modifier(KickArc(progress: kick, width: size, height: size))

            if cheer {
                VStack(spacing: 4) {
                    Text("GOAL!")
                        .font(.system(size: size * 0.2, weight: .black, design: .rounded))
                        .foregroundStyle(palette.primary)
                        .shadow(color: palette.highlight, radius: 0, x: 3, y: 3)
                    if let cheerText {
                        Text(cheerText)
                            .font(.system(size: size * 0.11, weight: .heavy, design: .rounded))
                            .foregroundStyle(palette.secondary)
                    }
                }
                .offset(y: -size * 0.62)
                .transition(.scale(scale: 0.2).combined(with: .opacity))
                if let badge = PhotoStore.image(palette.badgePhotoID) {
                    Image(uiImage: badge)
                        .resizable()
                        .scaledToFill()
                        .frame(width: size * 0.26, height: size * 0.26)
                        .clipShape(Circle())
                        .overlay(Circle().stroke(palette.highlight, lineWidth: 3))
                        .offset(y: size * 0.12 - size * 0.2)
                        .transition(.scale.combined(with: .opacity))
                }
                CrowdCheer()
                    .offset(y: size * 0.62)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: size, height: size * 1.5)
        .onAppear {
            cheerText = palette.randomCheer
            guard effects.animates else { kick = 1; cheer = true; return }
            withAnimation(.easeOut(duration: 1.0)) { kick = 1 }
            withAnimation(.spring(response: 0.45, dampingFraction: 0.55).delay(0.9)) { cheer = true }
        }
        .accessibilityLabel("Goal")
    }
}

/// A row of clapping hands that bounce like a cheering crowd.
struct CrowdCheer: View {
    @Environment(\.effects) private var effects
    private let crowd = ["👏", "🙌", "👏", "📣", "👏", "🙌", "👏"]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(crowd.indices, id: \.self) { i in
                if effects.animates {
                    Text(crowd[i])
                        .font(.system(size: 34))
                        .phaseAnimator([0.0, 1.0]) { view, phase in
                            view.offset(y: -10 * phase)
                        } animation: { _ in
                            .easeInOut(duration: 0.3 + Double(i % 3) * 0.08)
                        }
                } else {
                    Text(crowd[i]).font(.system(size: 34))
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A ball that dives over a try line. Used for smaller wins, like a block done.
struct FootyTry: View {
    var size: CGFloat = 150
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var dive = false

    var body: some View {
        VStack(spacing: 8) {
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(palette.highlight)
                    .frame(width: size * 1.4, height: 6)
                Text("🏉")
                    .font(.system(size: size * 0.45))
                    .rotationEffect(.degrees(dive ? 90 : 20))
                    .offset(x: dive ? 0 : -size * 0.6, y: dive ? -4 : -size * 0.45)
            }
            .frame(height: size * 0.8)
            Text("TRY!")
                .font(.system(size: size * 0.28, weight: .black, design: .rounded))
                .foregroundStyle(palette.primary)
                .scaleEffect(dive ? 1 : 0.2)
                .opacity(dive ? 1 : 0)
            if let cheer = palette.cheers.first {
                Text(cheer)
                    .font(.title2.weight(.heavy))
                    .foregroundStyle(palette.secondary)
                    .opacity(dive ? 1 : 0)
            }
        }
        .onAppear {
            guard effects.animates else { dive = true; return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.6)) { dive = true }
        }
        .accessibilityLabel("Try")
    }
}
