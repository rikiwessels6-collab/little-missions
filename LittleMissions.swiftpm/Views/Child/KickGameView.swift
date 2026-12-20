import SwiftUI

/// A quick "kick for goal" game, a reward when a part of the day is done.
/// Swipe the ball up towards the goal. Three kicks, no losing.
struct KickGameView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @Environment(\.dismiss) private var dismiss

    /// Used so the bonus star is given once per part of the day.
    let bonusKey: String

    private let totalKicks = 3

    enum Flight: Equatable {
        case ready
        case flying(target: CGPoint, scored: Bool)
        case result(scored: Bool)
    }

    @State private var kicksLeft = 3
    @State private var goals = 0
    @State private var flight: Flight = .ready
    @State private var drag: CGSize = .zero
    @State private var ballPosition: CGPoint = .zero
    @State private var ballSpin: Double = 0
    @State private var goalCentreX: CGFloat = 0.5
    @State private var movingRight = true
    @State private var cheerTick = 0
    @State private var finished = false

    private let ticker = Timer.publish(every: 1.0 / 30.0, on: .main, in: .common).autoconnect()

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let goalWidth = min(size.width * 0.42, 320)
            let goalY = size.height * 0.22
            let start = CGPoint(x: size.width / 2, y: size.height * 0.8)

            ZStack {
                // Grass
                LinearGradient(colors: [Color.green.opacity(0.35), Color.green.opacity(0.6)],
                               startPoint: .top, endPoint: .bottom)
                    .ignoresSafeArea()
                Stripes().fill(Color.white.opacity(0.08)).ignoresSafeArea()

                GoalPosts(sport: palette.sport, size: goalWidth * 1.4)
                    .frame(width: goalWidth * 1.4, height: goalWidth)
                    .position(x: goalCentreX * size.width, y: goalY)

                if !finished {
                    // The ball
                    Text(palette.sport.ball)
                        .font(.system(size: ballSize(at: ballPosition, start: start)))
                        .rotationEffect(.degrees(ballSpin))
                        .position(ballPosition == .zero ? start : ballPosition)
                        .offset(flight == .ready ? drag : .zero)
                        .gesture(kickGesture(start: start, goalY: goalY, goalWidth: goalWidth, size: size))
                        .accessibilityLabel("Ball. Swipe up to kick.")
                }

                VStack {
                    header
                    Spacer()
                    footer(start: start)
                }
                .padding()

                if case .result(let scored) = flight, !finished {
                    resultBanner(scored: scored)
                        .position(x: size.width / 2, y: size.height * 0.48)
                        .transition(.scale.combined(with: .opacity))
                }

                if finished {
                    finishedCard
                        .transition(.scale(scale: 0.85).combined(with: .opacity))
                }
            }
            .onAppear { ballPosition = start }
            .onReceive(ticker) { _ in moveGoal() }
        }
        .celebration(trigger: cheerTick, confetti: true, star: false)
        .softHaptic(.success, trigger: cheerTick, enabled: effects.hapticsOn)
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: flight)
        .animation(.spring(response: 0.5, dampingFraction: 0.75), value: finished)
    }

    // MARK: Pieces

    private var header: some View {
        HStack {
            Text("Kick for goal!")
                .font(.largeTitle.bold())
            Spacer()
            Button("Close") { dismiss() }
                .font(.headline)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.thinMaterial, in: Capsule())
        }
    }

    private func footer(start: CGPoint) -> some View {
        HStack {
            HStack(spacing: 6) {
                ForEach(0..<totalKicks, id: \.self) { i in
                    Text(palette.sport.ball)
                        .font(.title)
                        .opacity(i < kicksLeft ? 1 : 0.2)
                }
            }
            Spacer()
            Text("Goals: \(goals)")
                .font(.title.bold())
                .contentTransition(.numericText())
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    private func resultBanner(scored: Bool) -> some View {
        VStack(spacing: 6) {
            Text(scored ? "GOAL!" : "Just missed.")
                .font(.system(size: 54, weight: .black, design: .rounded))
                .foregroundStyle(scored ? palette.primary : .primary)
            if scored, let cheer = palette.randomCheer {
                Text(cheer).font(.title2.bold()).foregroundStyle(palette.secondary)
            }
            if !scored {
                Text("Have another kick.").font(.title2)
            }
        }
        .padding(24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var finishedCard: some View {
        VStack(spacing: 18) {
            BuddyFigure(mood: .cheer, size: 120)
            Text("You kicked \(goals) goal\(goals == 1 ? "" : "s").")
                .font(.largeTitle.bold())
            Label("You earned a bonus star.", systemImage: "star.fill")
                .font(.title2)
            Button("Back to my jobs") { dismiss() }
                .buttonStyle(BigButtonStyle(height: 64))
                .frame(maxWidth: 360)
        }
        .padding(32)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
        .padding()
    }

    // MARK: Kicking

    private func kickGesture(start: CGPoint, goalY: CGFloat, goalWidth: CGFloat, size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 10)
            .onChanged { value in
                guard flight == .ready, kicksLeft > 0 else { return }
                drag = CGSize(width: value.translation.width * 0.3, height: min(0, value.translation.height) * 0.3)
            }
            .onEnded { value in
                guard flight == .ready, kicksLeft > 0 else { return }
                drag = .zero
                let dy = value.predictedEndTranslation.height
                guard dy < -40 else { return } // a swipe upward kicks
                let dx = value.predictedEndTranslation.width
                // Where the ball crosses the goal line.
                let travel = start.y - goalY
                let x = start.x + dx * travel / max(-dy, 1)
                let target = CGPoint(x: x, y: goalY)
                let scored = abs(x - goalCentreX * size.width) < goalWidth * 0.42
                kick(to: target, scored: scored)
            }
    }

    private func kick(to target: CGPoint, scored: Bool) {
        kicksLeft -= 1
        SoundCue.step.play(effects)
        flight = .flying(target: target, scored: scored)
        withAnimation(effects.animates ? .easeOut(duration: 0.7) : nil) {
            ballPosition = target
            ballSpin += 540
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
            if scored {
                goals += 1
                cheerTick += 1
                SoundCue.finish.play(effects)
            }
            flight = .result(scored: scored)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { nextKick() }
        }
    }

    private func nextKick() {
        if kicksLeft == 0 {
            store.awardStar("Bonus star from kicking for goal", key: bonusKey)
            finished = true
            return
        }
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) {
            ballPosition = .zero
            flight = .ready
        }
    }

    /// The goal drifts slowly from side to side. It stays still if animations are off.
    private func moveGoal() {
        guard effects.animates, flight == .ready || flight == Flight.result(scored: false) || flight == Flight.result(scored: true) else { return }
        let speed: CGFloat = 0.0035
        goalCentreX += movingRight ? speed : -speed
        if goalCentreX > 0.68 { movingRight = false }
        if goalCentreX < 0.32 { movingRight = true }
    }

    private func ballSize(at point: CGPoint, start: CGPoint) -> CGFloat {
        guard point != .zero, start.y > 0 else { return 80 }
        let progress = max(0, min(1, (start.y - point.y) / (start.y * 0.7)))
        return 80 - progress * 40
    }
}

/// Mown-grass stripes.
struct Stripes: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let band = rect.height / 10
        var y = rect.minY
        var on = true
        while y < rect.maxY {
            if on { p.addRect(CGRect(x: rect.minX, y: y, width: rect.width, height: band)) }
            on.toggle()
            y += band
        }
        return p
    }
}
