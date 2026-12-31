import SwiftUI

// Shared pieces that make the games feel lively: a ball that flies in an arc with
// a trail, bursts of stars and rings, big text that slams in, a screen shake,
// a countdown and a sunburst. All of them stay still when effects are off.

// MARK: - A ball that flies in an arc, with a trail

/// The ball's flight from the kicker to the target: up in an arc, shrinking into
/// the distance, spinning, with a short trail of puffs behind it.
/// Animate `progress` from 0 to 1.
struct ArcBall: View, Animatable {
    var progress: Double
    let ball: String
    let start: CGPoint
    let end: CGPoint
    /// How far the arc rises above the higher end, in points.
    var lift: CGFloat = 120
    var startSize: CGFloat = 80
    var endSize: CGFloat = 40
    var spinTurns: Double = 1.5
    var trailColor: Color = .white
    var showsTrail: Bool = true

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    static func point(at time: Double, start: CGPoint, end: CGPoint, lift: CGFloat) -> CGPoint {
        let t = CGFloat(max(0, min(1, time)))
        let control = CGPoint(x: (start.x + end.x) / 2, y: min(start.y, end.y) - lift)
        let a = (1 - t) * (1 - t)
        let b = 2 * (1 - t) * t
        let c = t * t
        return CGPoint(x: a * start.x + b * control.x + c * end.x,
                       y: a * start.y + b * control.y + c * end.y)
    }

    private func size(at time: Double) -> CGFloat {
        startSize + (endSize - startSize) * CGFloat(max(0, min(1, time)))
    }

    private func spot(_ time: Double) -> CGPoint {
        Self.point(at: time, start: start, end: end, lift: lift)
    }

    /// A squash as the ball leaves the boot, then round again.
    private var squash: CGFloat {
        progress < 0.12 ? 1 + CGFloat(0.12 - progress) * 2.5 : 1
    }

    var body: some View {
        ZStack {
            if showsTrail && progress > 0.03 && progress < 0.995 {
                ForEach(1..<7, id: \.self) { k in
                    let t = progress - Double(k) * 0.04
                    if t > 0 {
                        let puff = size(at: t) * (0.62 - CGFloat(k) * 0.07)
                        Circle()
                            .fill(trailColor.opacity(0.55 - Double(k) * 0.075))
                            .frame(width: puff, height: puff)
                            .position(spot(t))
                    }
                }
            }
            Text(ball)
                .font(.system(size: size(at: progress)))
                .scaleEffect(x: squash, y: 1 / squash)
                .rotationEffect(.degrees(progress * 360 * spinTurns))
                .shadow(color: .black.opacity(0.25), radius: 6, y: 8 * CGFloat(1 - progress))
                .position(spot(progress))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - A burst of rings and stars

/// Rings and little stars that burst out from a point, once (about a second).
/// Used when a goal goes in or a card pops out of its pack.
struct ImpactBurst: View {
    let at: CGPoint
    var colors: [Color] = [.yellow, .white, .orange]
    var sparkCount: Int = 20
    var radius: CGFloat = 160
    var duration: Double = 1.0

    private struct Spark {
        let angle: Double
        let speed: CGFloat
        let size: CGFloat
        let spin: Double
        let colorIndex: Int
    }

    @State private var start = Date()
    @State private var sparks: [Spark] = []
    @State private var over = false

    var body: some View {
        TimelineView(.animation(paused: over)) { timeline in
            Canvas { context, _ in
                let t = timeline.date.timeIntervalSince(start) / duration
                guard t < 1, !colors.isEmpty else { return }
                let ease = CGFloat(1 - pow(1 - t, 3))
                // Two rings that grow and thin out.
                for (index, delay) in [0.0, 0.14].enumerated() {
                    let local = max(0, (t - delay) / (1 - delay))
                    guard local > 0 else { continue }
                    let r = radius * CGFloat(1 - pow(1 - local, 2)) * (index == 0 ? 1 : 0.65)
                    var ring = context
                    ring.opacity = 1 - local
                    ring.stroke(Path(ellipseIn: CGRect(x: at.x - r, y: at.y - r, width: r * 2, height: r * 2)),
                                with: .color(colors[index % colors.count]),
                                lineWidth: 12 * CGFloat(1 - local) + 2)
                }
                // Stars that fly out, slow down and drop a little.
                for spark in sparks {
                    let distance = radius * 1.15 * ease * spark.speed
                    let point = CGPoint(x: at.x + CGFloat(cos(spark.angle)) * distance,
                                        y: at.y + CGFloat(sin(spark.angle)) * distance + 70 * CGFloat(t * t))
                    var star = context
                    star.opacity = t < 0.6 ? 1 : max(0, 1 - (t - 0.6) / 0.4)
                    star.translateBy(x: point.x, y: point.y)
                    star.rotate(by: .degrees(spark.spin * t * 360))
                    let s = spark.size * CGFloat(1 - t * 0.4)
                    star.fill(StarPath.path(radius: s), with: .color(colors[spark.colorIndex % colors.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            start = Date()
            sparks = (0..<sparkCount).map { i in
                Spark(angle: Double(i) / Double(max(sparkCount, 1)) * 2 * .pi + Double.random(in: -0.2...0.2),
                      speed: CGFloat.random(in: 0.55...1.1),
                      size: CGFloat.random(in: 7...15),
                      spin: Double.random(in: -1.5...1.5),
                      colorIndex: Int.random(in: 0..<max(colors.count, 1)))
            }
        }
        .task {
            try? await Task.sleep(nanoseconds: UInt64((duration + 0.1) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            over = true
        }
    }
}

/// A five-pointed star centred on zero.
enum StarPath {
    static func path(radius: CGFloat, points: Int = 5) -> Path {
        var p = Path()
        let inner = radius * 0.45
        for i in 0..<(points * 2) {
            let r = i.isMultiple(of: 2) ? radius : inner
            let angle = Double(i) * .pi / Double(points) - .pi / 2
            let point = CGPoint(x: CGFloat(cos(angle)) * r, y: CGFloat(sin(angle)) * r)
            if i == 0 { p.move(to: point) } else { p.addLine(to: point) }
        }
        p.closeSubpath()
        return p
    }
}

// MARK: - Big text that slams in

private struct SlamPose {
    var scale: CGFloat = 1
    var angle: Double = 0
    var lift: CGFloat = 0
}

/// Big chunky text that zooms in, overshoots, and settles with a wobble.
struct SlamText: View {
    let text: String
    var size: CGFloat = 60
    var color: Color = .white
    var outline: Color = .black.opacity(0.3)
    @Environment(\.effects) private var effects
    @State private var go = false

    var body: some View {
        Text(text)
            .font(.system(size: size, weight: .black, design: .rounded))
            .foregroundStyle(color)
            .multilineTextAlignment(.center)
            .shadow(color: outline, radius: 0, x: 3, y: 4)
            .keyframeAnimator(initialValue: SlamPose(), trigger: go) { view, pose in
                view
                    .scaleEffect(pose.scale)
                    .rotationEffect(.degrees(pose.angle))
                    .offset(y: pose.lift)
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    MoveKeyframe(0.15)
                    CubicKeyframe(1.35, duration: 0.18)
                    CubicKeyframe(0.88, duration: 0.12)
                    SpringKeyframe(1.0, duration: 0.45, spring: .bouncy)
                }
                KeyframeTrack(\.angle) {
                    MoveKeyframe(-16)
                    CubicKeyframe(7, duration: 0.2)
                    CubicKeyframe(-4, duration: 0.14)
                    SpringKeyframe(0, duration: 0.4, spring: .bouncy)
                }
                KeyframeTrack(\.lift) {
                    MoveKeyframe(50)
                    CubicKeyframe(-14, duration: 0.2)
                    SpringKeyframe(0, duration: 0.45, spring: .bouncy)
                }
            }
            .onAppear { if effects.animates { go = true } }
    }
}

// MARK: - Points that float up

/// "+6" or "+1" that pops up from where the ball went in and floats away.
struct FloatUpText: View {
    let text: String
    var color: Color = .yellow
    @Environment(\.effects) private var effects
    @State private var up = false

    var body: some View {
        Text(text)
            .font(.system(size: 44, weight: .black, design: .rounded))
            .foregroundStyle(color)
            .shadow(color: .black.opacity(0.35), radius: 0, x: 2, y: 3)
            .scaleEffect(up ? 1.2 : 0.4)
            .offset(y: up ? -110 : 0)
            .opacity(up ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                guard effects.animates else { return }
                withAnimation(.easeOut(duration: 1.1)) { up = true }
            }
    }
}

// MARK: - Screen shake

/// Shakes a view side to side. Animate `shakes` up by one for one shake.
struct GameShakeEffect: GeometryEffect {
    var amount: CGFloat = 12
    var shakes: CGFloat

    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        let x = amount * sin(shakes * .pi * 6)
        let y = amount * 0.35 * sin(shakes * .pi * 4)
        return ProjectionTransform(CGAffineTransform(translationX: x, y: y))
    }
}

extension View {
    /// A short shake each time `count` goes up (nothing when effects are off).
    func gameShake(_ count: Int, amount: CGFloat = 12) -> some View {
        modifier(GameShakeEffect(amount: amount, shakes: CGFloat(count)))
            .animation(.linear(duration: 0.45), value: count)
    }
}

// MARK: - Countdown

/// "3, 2, 1, GO!" in big bouncy numbers, with a pop on each and a whistle on GO.
struct GameCountdown: View {
    let onDone: () -> Void
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var step = 3

    var body: some View {
        ZStack {
            Circle()
                .fill(.black.opacity(0.25))
                .frame(width: 230, height: 230)
            SlamText(text: step > 0 ? "\(step)" : "GO!", size: step > 0 ? 140 : 110,
                     color: step > 0 ? .white : palette.highlight)
                .id(step)
        }
        .accessibilityLabel(step > 0 ? "\(step)" : "Go")
        .task {
            guard effects.animates else { onDone(); return }
            for value in [3, 2, 1] {
                step = value
                SoundCue.pop.play(effects)
                try? await Task.sleep(nanoseconds: 650_000_000)
                if Task.isCancelled { return }
            }
            step = 0
            SoundCue.whistle.play(effects)
            try? await Task.sleep(nanoseconds: 500_000_000)
            if Task.isCancelled { return }
            onDone()
        }
    }
}

// MARK: - Sunburst

/// Rays of light that turn slowly behind something special, like a new card.
struct Sunburst: View {
    var rays: Int = 18
    var color: Color = .white
    @Environment(\.effects) private var effects
    @State private var turning = false

    var body: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            let reach = max(size.width, size.height)
            for i in 0..<rays {
                let a = Double(i) / Double(rays) * 2 * .pi
                let half = Double.pi / Double(rays) * 0.5
                var ray = Path()
                ray.move(to: centre)
                ray.addLine(to: CGPoint(x: centre.x + CGFloat(cos(a - half)) * reach, y: centre.y + CGFloat(sin(a - half)) * reach))
                ray.addLine(to: CGPoint(x: centre.x + CGFloat(cos(a + half)) * reach, y: centre.y + CGFloat(sin(a + half)) * reach))
                ray.closeSubpath()
                context.fill(ray, with: .radialGradient(Gradient(colors: [color.opacity(0.55), color.opacity(0)]),
                                                        center: centre, startRadius: 20, endRadius: reach * 0.55))
            }
        }
        .rotationEffect(.degrees(turning ? 360 : 0))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear {
            guard effects.ambientMotion else { return }
            withAnimation(.linear(duration: 18).repeatForever(autoreverses: false)) { turning = true }
        }
    }
}

// MARK: - Bouncing jump

/// A happy jump: up, a squash on landing, and a little bounce. Plays when `trigger` changes.
private struct JumpPose {
    var lift: CGFloat = 0
    var squash: CGFloat = 1
}

extension View {
    func happyJump<T: Equatable>(trigger: T, height: CGFloat = 60) -> some View {
        keyframeAnimator(initialValue: JumpPose(), trigger: trigger) { view, pose in
            view
                .scaleEffect(x: 2 - pose.squash, y: pose.squash, anchor: .bottom)
                .offset(y: -pose.lift)
        } keyframes: { _ in
            KeyframeTrack(\.lift) {
                CubicKeyframe(height, duration: 0.22)
                CubicKeyframe(0, duration: 0.2)
                CubicKeyframe(height * 0.35, duration: 0.14)
                CubicKeyframe(0, duration: 0.14)
            }
            KeyframeTrack(\.squash) {
                CubicKeyframe(0.85, duration: 0.06)
                CubicKeyframe(1.1, duration: 0.16)
                CubicKeyframe(1.0, duration: 0.2)
                CubicKeyframe(0.82, duration: 0.06)
                SpringKeyframe(1.0, duration: 0.3, spring: .bouncy)
            }
        }
    }
}

// MARK: - Screenshot check

/// A goal frozen mid-celebration, for the automatic screenshot check (-juiceDemo).
struct JuiceDemoView: View {
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let goalWidth = min(size.width * 0.62, 520)
            let goalHeight = goalWidth * 0.42
            let goalTop = size.height * 0.16
            let start = CGPoint(x: size.width / 2, y: size.height * 0.8)
            let target = CGPoint(x: size.width * 0.62, y: goalTop + goalHeight * 0.6)
            ZStack {
                LinearGradient(colors: [Color.green.opacity(0.4), Color.green.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                Stripes().fill(Color.white.opacity(0.08)).ignoresSafeArea()
                GoalNet(width: goalWidth, height: goalHeight)
                    .scaleEffect(x: 1.04, y: 1.1, anchor: .bottom)
                    .position(x: size.width / 2, y: goalTop + goalHeight / 2)
                // The stars of the burst, as they are a moment after the ball goes in.
                ForEach(0..<16, id: \.self) { i in
                    let angle = Double(i) / 16 * 2 * .pi
                    Canvas { context, canvas in
                        context.translateBy(x: canvas.width / 2, y: canvas.height / 2)
                        context.fill(StarPath.path(radius: 12), with: .color(i.isMultiple(of: 2) ? palette.highlight : .white))
                    }
                    .frame(width: 30, height: 30)
                    .position(x: target.x + CGFloat(cos(angle)) * 120, y: target.y + CGFloat(sin(angle)) * 120)
                }
                Circle()
                    .stroke(palette.highlight.opacity(0.6), lineWidth: 6)
                    .frame(width: 170, height: 170)
                    .position(target)
                ArcBall(progress: 0.86, ball: "⚽️", start: start, end: target, lift: goalHeight * 0.55,
                        startSize: 64, endSize: 34, spinTurns: 2.5, trailColor: .orange)
                Text("+1")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(palette.highlight)
                    .shadow(color: .black.opacity(0.35), radius: 0, x: 2, y: 3)
                    .position(x: target.x + 70, y: target.y - 90)
                VStack(spacing: 6) {
                    SlamText(text: "GOAL!", size: 64, color: palette.highlight)
                    SlamText(text: "HAT TRICK!", size: 34, color: .orange)
                }
                .position(x: size.width / 2, y: size.height * 0.52)
            }
        }
    }
}
