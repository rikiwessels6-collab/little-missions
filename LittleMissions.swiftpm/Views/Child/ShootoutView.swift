import SwiftUI

/// The penalty shootout: a 20-second game that opens once every job today is done.
/// Swipe the ball up past the keeper. Every goal counts; nothing is lost.
struct ShootoutView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    static let gameSeconds = 20.0

    enum Phase: Equatable { case ready, countdown, playing, over }
    enum Shot: Equatable { case none, flying, goal, saved, wide }

    @State private var phase: Phase = .ready
    @State private var timeLeft = ShootoutView.gameSeconds
    @State private var goals = 0
    @State private var shot: Shot = .none
    @State private var ball: CGPoint = .zero
    @State private var drag: CGSize = .zero
    @State private var spin: Double = 0
    @State private var keeperPhase: Double = 0
    @State private var keeperDive = false
    @State private var cheer = 0
    @State private var newBest = false
    @State private var lastTick = Date()
    // The ball's arc and the fun around a goal.
    @State private var flightProgress: Double = 0
    @State private var shotStart: CGPoint = .zero
    @State private var shotTarget: CGPoint = .zero
    @State private var streak = 0
    @State private var shakes = 0
    @State private var jumps = 0
    @State private var bursts = 0

    private let ticker = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let goalWidth = min(size.width * 0.62, 520)
            let goalHeight = goalWidth * 0.42
            let goalTop = size.height * 0.16
            let goalLine = goalTop + goalHeight
            let start = CGPoint(x: size.width / 2, y: size.height * 0.8)
            let keeperX = size.width / 2 + keeperOffset(goalWidth: goalWidth)

            ZStack {
                LinearGradient(colors: [Color.green.opacity(0.4), Color.green.opacity(0.65)], startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                Stripes().fill(Color.white.opacity(0.08)).ignoresSafeArea()

                GoalNet(width: goalWidth, height: goalHeight)
                    .netBulge(trigger: bursts, enabled: effects.animates)
                    .position(x: size.width / 2, y: goalTop + goalHeight / 2)

                // The keeper slides along the goal line and dives to save.
                GameKidView(character: .neutral, outfit: keeperKit, size: goalHeight * 1.05,
                            pose: keeperDive ? .dive : .idle, animated: effects.animates)
                    .position(x: keeperX, y: goalLine - goalHeight * 0.42)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)

                if phase != .over {
                    PlayerFigure(mood: shot == .goal ? .cheer : (shot == .flying ? .kick : .idle), size: 120)
                        .happyJump(trigger: jumps, height: 60)
                        .position(x: start.x - 90, y: start.y + 8)
                        .allowsHitTesting(false)

                    if shot == .none {
                        Text("⚽️")
                            .font(.system(size: ballSize(at: ball == .zero ? start : ball, start: start, goalLine: goalLine)))
                            .rotationEffect(.degrees(spin))
                            .position(ball == .zero ? start : ball)
                            .offset(drag)
                            .gesture(shootGesture(start: start, goalLine: goalLine, goalWidth: goalWidth, keeperX: keeperX, size: size))
                            .accessibilityLabel("Ball. Swipe up to shoot.")
                    } else {
                        // Three in a row and the ball catches fire.
                        ArcBall(progress: flightProgress, ball: "⚽️", start: shotStart, end: shotTarget,
                                lift: goalHeight * 0.55, startSize: 64, endSize: 34, spinTurns: 2.5,
                                trailColor: streak >= 2 ? .orange : .white, showsTrail: effects.animates)
                    }
                }

                if bursts > 0 && effects.animates {
                    ImpactBurst(at: shotTarget, colors: [palette.highlight, .white, .orange], radius: goalWidth * 0.32)
                        .id(bursts)
                    FloatUpText(text: "+1", color: palette.highlight)
                        .position(shotTarget)
                        .id("float-\(bursts)")
                }

                VStack {
                    header
                    Spacer()
                    if phase == .playing, let banner = bannerText {
                        VStack(spacing: 6) {
                            SlamText(text: banner, size: shot == .goal ? 64 : 48,
                                     color: shot == .goal ? palette.highlight : .white)
                            if shot == .goal, let combo = comboText {
                                SlamText(text: combo, size: 34, color: .orange)
                            }
                        }
                        .id("banner-\(goals)-\(shot == .goal)")
                        .transition(.scale.combined(with: .opacity))
                    }
                    Spacer()
                    Text(phase == .playing ? "Swipe the ball up to shoot" : " ")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white)
                }
                .padding()

                if phase == .ready { readyCard }
                if phase == .countdown { GameCountdown { begin() } }
                if phase == .over { overCard }
            }
            .onAppear { ball = start }
            .onReceive(ticker) { now in tick(now) }
        }
        .gameShake(shakes, amount: 10)
        .celebration(trigger: cheer, confetti: true, star: false)
        .softHaptic(.success, trigger: cheer, enabled: effects.hapticsOn)
        .animation(.spring(response: 0.35, dampingFraction: 0.7), value: shot)
        .animation(.spring(response: 0.45, dampingFraction: 0.8), value: phase)
    }

    private var keeperKit: GameOutfit {
        GameOutfit(top: .kitOrange)
    }

    private var bannerText: String? {
        switch shot {
        case .goal: return "GOAL!"
        case .saved: return "What a save!"
        case .wide: return "Just wide!"
        default: return nil
        }
    }

    /// A cheer for goals in a row.
    private var comboText: String? {
        switch streak {
        case 2: return "2 in a row!"
        case 3: return "HAT TRICK!"
        case 4: return "4 in a row!"
        case 5...: return "ON FIRE! \(streak) in a row"
        default: return nil
        }
    }

    // MARK: Pieces

    private var header: some View {
        HStack(spacing: 14) {
            Label("\(goals)", systemImage: "soccerball")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.black.opacity(0.25), in: Capsule())
                .accessibilityLabel("\(goals) goals")
            Spacer()
            Text("\(Int(timeLeft.rounded(.up)))")
                .font(.system(size: 34, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(timeLeft <= 5 ? .yellow : .white)
                .contentTransition(.numericText(countsDown: true))
                .scaleEffect(timeLeft <= 5 && phase == .playing && effects.animates ? 1.25 : 1)
                .animation(.spring(response: 0.3, dampingFraction: 0.4), value: Int(timeLeft.rounded(.up)))
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(.black.opacity(0.25), in: Capsule())
                .accessibilityLabel("\(Int(timeLeft.rounded(.up))) seconds left")
            Button("Close") { dismiss() }
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.thinMaterial, in: Capsule())
        }
    }

    private var readyCard: some View {
        VStack(spacing: 16) {
            Text("Penalty shootout!")
                .font(.system(size: 40, weight: .black, design: .rounded))
            Text("All your jobs are done. You have 20 seconds. How many goals can you score?")
                .font(.title3)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
            if store.data.shootoutBest > 0 {
                Text("Your best: \(store.data.shootoutBest)")
                    .font(.headline)
            }
            Button("Start") { kickOff() }
                .buttonStyle(BigButtonStyle(color: palette.primary, height: 64))
        }
        .padding(28)
        .frame(maxWidth: 460)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .padding()
    }

    private var overCard: some View {
        VStack(spacing: 16) {
            SlamText(text: goals == 1 ? "You scored 1 goal!" : "You scored \(goals) goals!",
                     size: 38, color: palette.primary, outline: palette.highlight.opacity(0.7))
            if newBest {
                SlamText(text: "NEW BEST!", size: 30, color: palette.highlight, outline: .black.opacity(0.2))
            } else {
                Text("Your best: \(store.data.shootoutBest)")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 12) {
                Button("Play again") { kickOff() }
                    .buttonStyle(BigButtonStyle(color: palette.primary, height: 60))
                Button("Done") { dismiss() }
                    .buttonStyle(BigButtonStyle(color: palette.secondary, height: 60))
            }
        }
        .padding(28)
        .frame(maxWidth: 480)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .padding()
    }

    // MARK: Game

    /// "3, 2, 1, GO!" first, unless effects are off.
    private func kickOff() {
        if effects.animates {
            phase = .countdown
        } else {
            begin()
        }
    }

    private func begin() {
        goals = 0
        streak = 0
        timeLeft = Self.gameSeconds
        shot = .none
        ball = .zero
        newBest = false
        lastTick = Date()
        phase = .playing
    }

    private func tick(_ now: Date) {
        // Nothing moves (and nothing redraws) until the game starts.
        guard phase == .playing else { return }
        let step = min(0.1, now.timeIntervalSince(lastTick))
        lastTick = now
        // The keeper speeds up a little as goals go in; slower on the Calm setting.
        let pace = (effects.ambientMotion ? 1.3 : 0.8) + Double(min(goals, 8)) * 0.08
        if shot == .none || shot == .flying { keeperPhase += step * pace }
        timeLeft = max(0, timeLeft - step)
        if timeLeft == 0 && shot != .flying { finish() }
    }

    private func finish() {
        guard phase == .playing else { return }
        phase = .over
        newBest = store.recordShootout(goals)
        if newBest || goals > 0 { cheer += 1 }
        (newBest ? SoundCue.goal : SoundCue.finish).play(effects)
    }

    /// Where the keeper is, from the centre of the goal.
    private func keeperOffset(goalWidth: CGFloat) -> CGFloat {
        CGFloat(sin(keeperPhase * 2)) * goalWidth * 0.36
    }

    private func shootGesture(start: CGPoint, goalLine: CGFloat, goalWidth: CGFloat, keeperX: CGFloat, size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                guard phase == .playing, shot == .none else { return }
                drag = CGSize(width: value.translation.width * 0.3, height: min(0, value.translation.height) * 0.3)
            }
            .onEnded { value in
                guard phase == .playing, shot == .none else { return }
                drag = .zero
                let dy = value.predictedEndTranslation.height
                guard dy < -40 else { return }
                let dx = value.predictedEndTranslation.width
                let travel = start.y - goalLine
                let x = start.x + dx * travel / max(-dy, 1)
                shoot(from: start, to: CGPoint(x: x, y: goalLine - goalWidth * 0.12), goalWidth: goalWidth, centre: size.width / 2)
            }
    }

    private func shoot(from start: CGPoint, to target: CGPoint, goalWidth: CGFloat, centre: CGFloat) {
        shotStart = start
        shotTarget = target
        flightProgress = 0
        shot = .flying
        SoundCue.whoosh.play(effects)
        if effects.animates {
            // A moment after the ball's arc is on screen, so the flight is seen.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
                withAnimation(.timingCurve(0.2, 0.8, 0.4, 1, duration: 0.45)) { flightProgress = 1 }
            }
        } else {
            flightProgress = 1
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.48) {
            guard phase == .playing else { return }
            let keeperX = centre + keeperOffset(goalWidth: goalWidth)
            let inGoal = abs(target.x - centre) < goalWidth * 0.48
            let reach = goalWidth * 0.13
            if !inGoal {
                shot = .wide
                streak = 0
                SoundCue.boing.play(effects)
            } else if abs(target.x - keeperX) < reach {
                shot = .saved
                keeperDive = true
                streak = 0
                SoundCue.boing.play(effects)
            } else {
                shot = .goal
                streak += 1
                goals += 1
                cheer += 1
                SoundCue.goal.play(effects)
                if effects.animates {
                    bursts += 1
                    jumps += 1
                    shakes += 1
                }
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                keeperDive = false
                withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) {
                    ball = .zero
                    shot = .none
                }
                if timeLeft == 0 { finish() }
            }
        }
    }

    private func ballSize(at point: CGPoint, start: CGPoint, goalLine: CGFloat) -> CGFloat {
        let total = max(start.y - goalLine, 1)
        let progress = min(1, max(0, (start.y - point.y) / total))
        return 64 - 30 * progress
    }
}

private struct NetPose {
    var stretch: CGFloat = 1
}

extension View {
    /// The net balloons back when the ball goes in, then springs into place.
    func netBulge(trigger: Int, enabled: Bool) -> some View {
        keyframeAnimator(initialValue: NetPose(), trigger: trigger) { view, pose in
            view.scaleEffect(x: 1 + (pose.stretch - 1) * 0.4, y: pose.stretch, anchor: .bottom)
        } keyframes: { _ in
            KeyframeTrack(\.stretch) {
                CubicKeyframe(enabled ? 1.14 : 1, duration: 0.12)
                CubicKeyframe(enabled ? 0.95 : 1, duration: 0.14)
                SpringKeyframe(1.0, duration: 0.5, spring: .bouncy)
            }
        }
    }
}

/// A plain goal with a net, the same for every theme.
struct GoalNet: View {
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        ZStack {
            Path { p in
                let step = width / 14
                var x: CGFloat = 0
                while x <= width {
                    p.move(to: CGPoint(x: x, y: 0))
                    p.addLine(to: CGPoint(x: x, y: height))
                    x += step
                }
                var y: CGFloat = 0
                while y <= height {
                    p.move(to: CGPoint(x: 0, y: y))
                    p.addLine(to: CGPoint(x: width, y: y))
                    y += step
                }
            }
            .stroke(Color.white.opacity(0.45), lineWidth: 1.5)
            Path { p in
                p.move(to: CGPoint(x: 0, y: height))
                p.addLine(to: CGPoint(x: 0, y: 0))
                p.addLine(to: CGPoint(x: width, y: 0))
                p.addLine(to: CGPoint(x: width, y: height))
            }
            .stroke(Color.white, style: StrokeStyle(lineWidth: 10, lineCap: .round, lineJoin: .round))
        }
        .frame(width: width, height: height)
        .accessibilityHidden(true)
    }
}
