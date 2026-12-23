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

    /// What a kick scored.
    enum Outcome: Equatable {
        case miss
        case behind   // AFL: between a goal post and a behind post, 1 point
        case goal     // a goal, a conversion or a penalty

        var scored: Bool { self != .miss }
    }

    enum Flight: Equatable {
        case ready
        case flying(target: CGPoint, outcome: Outcome)
        case result(Outcome)
    }

    @State private var kicksLeft = 3
    @State private var goals = 0
    @State private var behinds = 0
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

                GoalPosts(sport: palette.sport, size: postSize(goalWidth), height: goalWidth * 1.4)
                    .frame(width: postSize(goalWidth), height: goalWidth)
                    .position(x: goalCentreX * size.width, y: goalY)

                if !finished {
                    // The child's player lines up the kick.
                    PlayerFigure(mood: isFlying ? .kick : .idle, size: 130)
                        .position(x: start.x - 95, y: start.y + 5)
                        .allowsHitTesting(false)
                }

                if !finished {
                    // The ball
                    Text(palette.sport.playBall)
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

                if case .result(let outcome) = flight, !finished {
                    resultBanner(outcome)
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

    private var isFlying: Bool {
        if case .flying = flight { return true }
        return false
    }

    // MARK: Pieces

    private var header: some View {
        HStack {
            Text(Footy.kickTitle(sport: palette.sport))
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
                    Text(palette.sport.playBall)
                        .font(.title)
                        .opacity(i < kicksLeft ? 1 : 0.2)
                }
            }
            Spacer()
            Text(scoreText)
                .font(.title.bold())
                .contentTransition(.numericText())
        }
        .padding()
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// AFL shows goals.behinds (total), like a real scoreboard.
    private var scoreText: String {
        switch palette.sport {
        case .afl: return "\(goals).\(behinds) (\(goals * 6 + behinds))"
        case .league: return "Points: \(goals * 2)"
        case .soccer: return "Goals: \(goals)"
        case .cricket: return "Wickets: \(goals)"
        default:
            let w = WorldWords.words(for: palette.sport)
            return w.map { $0.fill($0.score, count: goals) } ?? "Score: \(goals)"
        }
    }

    private func bannerTitle(_ outcome: Outcome) -> String {
        switch outcome {
        case .goal:
            switch palette.sport {
            case .league: return "CONVERTED!"
            case .afl: return "GOAL! 6 points"
            case .soccer: return "GOAL!"
            case .cricket: return "BOWLED HIM!"
            default: return WorldWords.words(for: palette.sport)?.hit ?? "YES!"
            }
        case .behind: return "BEHIND! 1 point"
        case .miss:
            if let w = WorldWords.words(for: palette.sport) { return w.miss }
            return palette.sport == .league ? "Just wide." : (palette.sport == .cricket ? "Past the off stump." : "Just missed.")
        }
    }

    private func resultBanner(_ outcome: Outcome) -> some View {
        VStack(spacing: 6) {
            Text(bannerTitle(outcome))
                .font(.system(size: 50, weight: .black, design: .rounded))
                .foregroundStyle(outcome == .goal ? palette.primary : .primary)
                .multilineTextAlignment(.center)
            if outcome == .goal, let cheer = palette.randomCheer {
                Text(cheer).font(.title2.bold()).foregroundStyle(palette.secondary)
            }
            if outcome == .behind {
                Text("So close! Still on the board.").font(.title2)
            }
            if outcome == .miss {
                Text(WorldWords.words(for: palette.sport)?.tryAgain ?? (palette.sport == .cricket ? "Bowl another one." : "Have another kick.")).font(.title2)
            }
        }
        .padding(24)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var finishedCard: some View {
        VStack(spacing: 18) {
            PlayerFigure(mood: .dance, size: 140)
            Text(finishedText)
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)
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

    private var finishedText: String {
        switch palette.sport {
        case .league: return goals == 0 ? "Good kicking! The try still counts." : "You converted \(goals) of \(totalKicks)!"
        case .afl: return "Final score: \(goals).\(behinds) (\(goals * 6 + behinds))"
        case .soccer: return "You scored \(goals) goal\(goals == 1 ? "" : "s")."
        case .cricket: return goals == 0 ? "Good bowling! The fifty still counts." : "You took \(goals) wicket\(goals == 1 ? "" : "s")!"
        default:
            let w = WorldWords.words(for: palette.sport)
            return w.map { $0.fill($0.score, count: goals) } ?? "You scored \(goals)!"
        }
    }

    /// The posts are drawn wider for AFL, so goals and behinds are both fair to hit.
    private func postSize(_ goalWidth: CGFloat) -> CGFloat {
        palette.sport == .afl ? goalWidth * 2.2 : goalWidth * 1.4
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
                let offset = abs(x - goalCentreX * size.width)
                kick(to: target, outcome: outcome(offset: offset, goalWidth: goalWidth))
            }
    }

    private func outcome(offset: CGFloat, goalWidth: CGFloat) -> Outcome {
        switch palette.sport {
        case .afl:
            let posts = postSize(goalWidth)
            let goalHalf = posts * 0.06 + 5 + 10    // between the two tall posts, a little kind
            let behindHalf = posts * 0.18 + 15 + 10 // out to the short posts
            if offset < goalHalf { return .goal }
            if offset < behindHalf { return .behind }
            return .miss
        default:
            return offset < goalWidth * 0.42 ? .goal : .miss
        }
    }

    private func kick(to target: CGPoint, outcome: Outcome) {
        let scored = outcome.scored
        kicksLeft -= 1
        SoundCue.step.play(effects)
        flight = .flying(target: target, outcome: outcome)
        withAnimation(effects.animates ? .easeOut(duration: 0.7) : nil) {
            ballPosition = target
            ballSpin += 540
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.75) {
            if outcome == .goal { goals += 1 }
            if outcome == .behind { behinds += 1 }
            if scored {
                cheerTick += 1
                SoundCue.finish.play(effects)
            }
            flight = .result(outcome)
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

    /// The goal drifts slowly from side to side. It stays still unless effects
    /// are on Full, and once the game is over, so the view stops redrawing.
    private func moveGoal() {
        guard effects.ambientMotion, !finished else { return }
        if case .flying = flight { return }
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
