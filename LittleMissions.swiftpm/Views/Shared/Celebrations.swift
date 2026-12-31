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
    /// Set once every piece has fallen, so the timeline stops redrawing.
    @State private var over = false
    @Environment(\.palette) private var palette

    var body: some View {
        TimelineView(.animation(paused: over)) { timeline in
            if !over {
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
        }
        .allowsHitTesting(false)
        .task {
            // The last piece starts at most 0.35 s late, then falls for `duration`.
            over = false
            try? await Task.sleep(nanoseconds: UInt64((duration + 0.4) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            over = true
        }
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
            .scaleEffect(phase == 0 ? 0.2 : (phase == 1 ? 1.45 : 0.5))
            .rotationEffect(.degrees(phase == 0 ? -40 : (phase == 1 ? 15 : 220)))
            .offset(y: phase == 2 ? -260 : 0)
            .opacity(phase == 2 ? 0 : 1)
            .onAppear {
                guard effects.animates else { phase = 2; return }
                withAnimation(.spring(response: 0.4, dampingFraction: 0.38)) { phase = 1 }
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
    @Environment(\.palette) private var palette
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
                            if effects.showsConfetti {
                                // A pop of rings and little stars behind the big star.
                                GeometryReader { geo in
                                    ImpactBurst(at: CGPoint(x: geo.size.width / 2, y: geo.size.height / 2),
                                                colors: [palette.highlight] + palette.confetti, sparkCount: 16, radius: 150)
                                }
                            }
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
            GoalPosts(sport: palette.sport, size: size)
            Text(palette.sport.ball)
                .font(.system(size: size * 0.2))
                .modifier(KickArc(progress: kick, width: size, height: size))

            if cheer {
                VStack(spacing: 4) {
                    Text(palette.sport == .league ? "TRY!" : "GOAL!")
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
                if let badge = PhotoStore.image(palette.badgePhotoID, maxPoints: size * 0.5) {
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
        .accessibilityLabel(palette.sport == .league ? "Try" : "Goal")
    }
}

/// A row of clapping hands that bounce like a cheering crowd.
struct CrowdCheer: View {
    @Environment(\.effects) private var effects
    private let crowd = ["👏", "🙌", "👏", "📣", "👏", "🙌", "👏"]

    var body: some View {
        HStack(spacing: 6) {
            ForEach(crowd.indices, id: \.self) { i in
                // An endless bounce, so only on the Full effects setting.
                if effects.ambientMotion {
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
                Text(palette.sport.ball)
                    .font(.system(size: size * 0.45))
                    .rotationEffect(.degrees(dive ? 90 : 20))
                    .offset(x: dive ? 0 : -size * 0.6, y: dive ? -4 : -size * 0.45)
            }
            .frame(height: size * 0.8)
            Text(palette.sport == .league ? "TRY!" : (palette.sport == .cricket ? "SIX!" : (WorldWords.words(for: palette.sport)?.title ?? "GOAL!")))
                .font(.system(size: size * 0.28, weight: .black, design: .rounded))
                .foregroundStyle(palette.primary)
                .scaleEffect(dive ? 1 : 0.2)
                .opacity(dive ? 1 : 0)
            if let cheer = palette.cheers.first ?? palette.theme.sideCheer {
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

// MARK: - More celebrations, unlocked on the season ladder

/// Picks the celebration the child chose.
struct CelebrationArt: View {
    var size: CGFloat = 240
    @Environment(\.palette) private var palette

    var body: some View {
        switch palette.celebration {
        case .stars: StarBurstArt(size: size)
        case .footy: FootyGoal(size: size)
        case .fireworks: FireworksArt(size: size)
        case .trophy: TrophyLift(size: size)
        case .rocket: RocketLaunch(size: size)
        }
    }
}

/// A big star that spins in, with small stars spreading out.
struct StarBurstArt: View {
    var size: CGFloat = 240
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var pop = false

    var body: some View {
        ZStack {
            ForEach(0..<5, id: \.self) { i in
                Image(systemName: "star.fill")
                    .font(.system(size: size * 0.14))
                    .foregroundStyle(palette.highlight)
                    .offset(y: pop ? -size * 0.46 : 0)
                    .rotationEffect(.degrees(Double(i) * 72))
                    .opacity(pop ? 1 : 0)
            }
            Image(systemName: "star.fill")
                .font(.system(size: size * 0.54))
                .foregroundStyle(palette.highlight)
                .shadow(color: palette.highlight.opacity(0.5), radius: 16)
                .scaleEffect(pop ? 1 : 0.2)
                .rotationEffect(.degrees(pop ? 0 : -90))
        }
        .frame(width: size, height: size * 1.15)
        .onAppear {
            guard effects.animates else { pop = true; return }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.5)) { pop = true }
        }
    }
}

/// Soft fireworks: dots spread out slowly and fade. No flashing.
struct FireworksArt: View {
    var size: CGFloat = 240
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var start = Date()

    private struct Burst { let x: Double; let y: Double; let delay: Double; let color: Color }
    @State private var bursts: [Burst] = []
    /// Set once the last burst has faded, so the timeline stops redrawing.
    @State private var over = false

    /// Five bursts, 0.35 s apart, each lasting 1.8 s.
    private static let totalDuration: Double = 4 * 0.35 + 1.8

    var body: some View {
        TimelineView(.animation(paused: !effects.animates || over)) { timeline in
            if !over {
                Canvas { context, canvasSize in
                    let t = effects.animates ? timeline.date.timeIntervalSince(start) : 1.0
                    for burst in bursts {
                        let local = t - burst.delay
                        guard local > 0, local < 1.8 else { continue }
                        let progress = local / 1.8
                        let radius = (1 - pow(1 - progress, 3)) * canvasSize.width * 0.28
                        var c = context
                        c.opacity = progress < 0.6 ? 1 : max(0, 1 - (progress - 0.6) / 0.4)
                        let centre = CGPoint(x: burst.x * canvasSize.width, y: burst.y * canvasSize.height)
                        for k in 0..<14 {
                            let angle = Double(k) / 14 * 2 * .pi
                            let p = CGPoint(x: centre.x + cos(angle) * radius,
                                            y: centre.y + sin(angle) * radius + progress * 12)
                            c.fill(Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8)),
                                   with: .color(burst.color))
                        }
                    }
                }
            }
        }
        .frame(width: size, height: size * 1.15)
        .overlay(Text("🎆").font(.system(size: size * 0.3)))
        .task {
            // With motion off a still frame shows instead, so keep it.
            guard effects.animates else { return }
            over = false
            try? await Task.sleep(nanoseconds: UInt64((Self.totalDuration + 0.4) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            over = true
        }
        .onAppear {
            start = Date()
            bursts = (0..<5).map { i in
                Burst(x: Double.random(in: 0.25...0.75), y: Double.random(in: 0.2...0.6),
                      delay: Double(i) * 0.35, color: palette.confetti[i % palette.confetti.count])
            }
        }
        .accessibilityLabel("Fireworks")
    }
}

/// A trophy rises up and gives a little shake.
struct TrophyLift: View {
    var size: CGFloat = 240
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var up = false
    @State private var shake = false

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: "trophy.fill")
                .font(.system(size: size * 0.5))
                .foregroundStyle(palette.highlight)
                .shadow(color: palette.highlight.opacity(0.5), radius: 14)
                .rotationEffect(.degrees(shake ? 8 : -8))
                .offset(y: up ? 0 : size * 0.4)
                .opacity(up ? 1 : 0)
            HStack(spacing: size * 0.18) {
                Text("🙌").font(.system(size: size * 0.18))
                Text("🙌").font(.system(size: size * 0.18))
            }
            .offset(y: up ? -size * 0.02 : size * 0.2)
        }
        .frame(width: size, height: size * 1.15)
        .onAppear {
            guard effects.animates else { up = true; return }
            withAnimation(.spring(response: 0.7, dampingFraction: 0.6)) { up = true }
            withAnimation(.easeInOut(duration: 0.25).repeatCount(5, autoreverses: true).delay(0.6)) { shake = true }
        }
        .accessibilityLabel("Trophy")
    }
}

/// A rocket takes off, leaving soft puffs of smoke.
struct RocketLaunch: View {
    var size: CGFloat = 240
    @Environment(\.effects) private var effects
    @State private var launched = false

    var body: some View {
        ZStack(alignment: .bottom) {
            ForEach(0..<6, id: \.self) { i in
                Circle()
                    .fill(Color.gray.opacity(0.25))
                    .frame(width: size * 0.16, height: size * 0.16)
                    .offset(x: CGFloat(i - 3) * size * 0.06,
                            y: launched ? -CGFloat(i) * size * 0.1 : 0)
                    .scaleEffect(launched ? 1.4 : 0.3)
                    .opacity(launched ? 0 : 0.9)
            }
            Text("🚀")
                .font(.system(size: size * 0.4))
                .rotationEffect(.degrees(-45))
                .offset(y: launched ? -size * 0.75 : 0)
        }
        .frame(width: size, height: size * 1.15, alignment: .bottom)
        .onAppear {
            guard effects.animates else { launched = true; return }
            withAnimation(.easeIn(duration: 1.3).delay(0.2)) { launched = true }
        }
        .accessibilityLabel("Rocket launch")
    }
}

/// Original, simple goal shapes for each sport.
struct GoalPosts: View {
    let sport: Sport
    var size: CGFloat = 240
    /// Post height base when the posts are drawn wider than they are tall.
    var height: CGFloat? = nil
    @Environment(\.palette) private var palette

    var body: some View {
        switch sport {
        case .afl:
            // Two tall goal posts with a shorter post on each side.
            HStack(alignment: .bottom, spacing: size * 0.12) {
                post(height: (height ?? size) * 0.6)
                post(height: (height ?? size) * 0.9)
                post(height: (height ?? size) * 0.9)
                post(height: (height ?? size) * 0.6)
            }
            .offset(y: (height ?? size) * 0.05)
        case .league:
            // H-shaped posts with a crossbar.
            ZStack {
                HStack(spacing: size * 0.38) {
                    post(height: size * 0.9)
                    post(height: size * 0.9)
                }
                RoundedRectangle(cornerRadius: 4).fill(palette.highlight)
                    .frame(width: size * 0.38 + 20, height: 10)
                    .offset(y: size * 0.12)
            }
        case .soccer:
            // A goal frame with a net.
            ZStack {
                NetPattern()
                    .stroke(Color.secondary.opacity(0.4), lineWidth: 1.5)
                    .frame(width: size * 0.8, height: size * 0.42)
                Rectangle()
                    .stroke(Color.white, lineWidth: 10)
                    .frame(width: size * 0.8, height: size * 0.42)
                    .shadow(color: .black.opacity(0.2), radius: 2)
            }
            .offset(y: size * 0.02)
        case .cricket:
            StumpsView(height: (height ?? size) * 0.55)
        default:
            Text(WorldWords.words(for: sport)?.target ?? "⭐️")
                .font(.system(size: (height ?? size) * 0.55))
                .shadow(color: .black.opacity(0.2), radius: 4, y: 3)
        }
    }

    private func post(height: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: 4).fill(palette.highlight)
            .frame(width: 10, height: height)
    }
}

struct NetPattern: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let step = rect.width / 12
        var x = rect.minX
        while x <= rect.maxX {
            p.move(to: CGPoint(x: x, y: rect.minY)); p.addLine(to: CGPoint(x: x, y: rect.maxY)); x += step
        }
        var y = rect.minY
        while y <= rect.maxY {
            p.move(to: CGPoint(x: rect.minX, y: y)); p.addLine(to: CGPoint(x: rect.maxX, y: y)); y += step
        }
        return p
    }
}
