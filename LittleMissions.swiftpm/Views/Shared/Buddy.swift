import SwiftUI

/// Boots, the footy buddy: an original character made from simple shapes,
/// in the child's chosen colours. Boots blinks, wiggles when tapped and
/// jumps with arms up when something gets done.
struct BuddyFigure: View {
    enum Mood: Equatable {
        case idle
        case wiggle
        case cheer
        case sleepy
    }

    var mood: Mood = .idle
    var size: CGFloat = 110
    var levelIcon: String? = nil

    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var blink = false
    @State private var bob = false

    private var armsUp: Bool { mood == .cheer }

    var body: some View {
        let w = size * 0.62
        let h = size * 0.82
        ZStack {
            // Legs and boots
            HStack(spacing: w * 0.18) {
                leg
                leg
            }
            .offset(y: h * 0.5)

            // Arms
            arm.rotationEffect(.degrees(armsUp ? -150 : -25), anchor: .top)
                .offset(x: -w * 0.5, y: -h * 0.02)
            arm.rotationEffect(.degrees(armsUp ? 150 : 25), anchor: .top)
                .offset(x: w * 0.5, y: -h * 0.02)

            // Body: a footy shape
            Ellipse()
                .fill(palette.primary)
                .frame(width: w, height: h)
                .overlay(
                    // Jersey band
                    Rectangle()
                        .fill(palette.secondary)
                        .frame(height: h * 0.16)
                        .offset(y: h * 0.18)
                        .clipShape(Ellipse())
                )
                .overlay(
                    Ellipse().stroke(.black.opacity(0.15), lineWidth: 2)
                )

            // Laces on top
            VStack(spacing: size * 0.025) {
                ForEach(0..<3, id: \.self) { _ in
                    Capsule().fill(.white).frame(width: w * 0.22, height: size * 0.025)
                }
            }
            .offset(y: -h * 0.36)

            // Face
            VStack(spacing: size * 0.04) {
                HStack(spacing: w * 0.2) {
                    eye
                    eye
                }
                mouth
                    .stroke(.white, style: StrokeStyle(lineWidth: size * 0.035, lineCap: .round))
                    .frame(width: w * 0.36, height: size * 0.09)
            }
            .offset(y: -h * 0.05)

            // The ball for the chosen sport.
            Text(palette.sport.ball)
                .font(.system(size: size * 0.24))
                .rotationEffect(.degrees(mood == .cheer ? 360 : 0))
                .offset(x: armsUp ? 0 : w * 0.66, y: armsUp ? -h * 0.78 : h * 0.18)

            if let levelIcon {
                Text(levelIcon)
                    .font(.system(size: size * 0.2))
                    .offset(x: w * 0.38, y: h * 0.28)
            }
        }
        .frame(width: size, height: size * 1.15)
        .offset(y: mood == .cheer ? -size * 0.18 : (bob ? -size * 0.03 : 0))
        .rotationEffect(.degrees(mood == .wiggle ? 10 : 0))
        .animation(effects.animates ? .spring(response: 0.3, dampingFraction: 0.35) : nil, value: mood)
        .onAppear(perform: startIdle)
        // Cancelled when Boots leaves the screen, so blinking stops with it.
        .task { await blinkLoop() }
        .accessibilityLabel("Boots the footy buddy")
    }

    private var eye: some View {
        ZStack {
            Circle().fill(.white)
            Circle().fill(.black)
                .frame(width: size * 0.07, height: size * 0.07)
                .offset(y: mood == .cheer ? -size * 0.01 : size * 0.01)
        }
        .frame(width: size * 0.15, height: size * 0.15)
        .scaleEffect(y: (blink || mood == .sleepy) ? 0.12 : 1)
    }

    private var mouth: Path {
        Path { p in
            if mood == .sleepy {
                p.move(to: CGPoint(x: size * 0.06, y: size * 0.05))
                p.addLine(to: CGPoint(x: size * 0.16, y: size * 0.05))
            } else {
                p.move(to: .zero)
                p.addQuadCurve(to: CGPoint(x: size * 0.22, y: 0),
                               control: CGPoint(x: size * 0.11, y: mood == .cheer ? size * 0.16 : size * 0.1))
            }
        }
    }

    private var arm: some View {
        Capsule()
            .fill(palette.primary)
            .frame(width: size * 0.09, height: size * 0.32)
            .overlay(Circle().fill(.white).frame(width: size * 0.11).offset(y: size * 0.16))
    }

    private var leg: some View {
        VStack(spacing: -size * 0.02) {
            Capsule().fill(.white).frame(width: size * 0.07, height: size * 0.16)
            Capsule().fill(.black).frame(width: size * 0.15, height: size * 0.07)
        }
    }

    /// The endless idle bob only runs on the Full effects setting.
    private func startIdle() {
        guard effects.ambientMotion else { return }
        withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { bob = true }
    }

    /// Blinks every few seconds while Boots is on screen (Full effects only).
    @MainActor
    private func blinkLoop() async {
        guard effects.ambientMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(nanoseconds: UInt64(Double.random(in: 2.5...5) * 1_000_000_000))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration: 0.08)) { blink = true }
            try? await Task.sleep(nanoseconds: 150_000_000)
            withAnimation(.easeInOut(duration: 0.08)) { blink = false }
        }
    }
}

/// Boots with a speech bubble. Tap Boots for a friendly line.
/// Boots cheers whenever a new star arrives.
struct BuddyStrip: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    let part: DayPart
    let dateKey: String

    @State private var mood: BuddyFigure.Mood = .idle
    @State private var line = ""
    @State private var tapCount = 0
    /// The living player's move after a tick: a high five, a dance, a diving try or a cheer.
    @State private var reaction: PlayerFigure.Mood?
    @State private var reactionID = 0

    private static let tickMoves: [PlayerFigure.Mood] = [.highFive, .dance, .dive, .cheer]

    private var playerMood: PlayerFigure.Mood {
        if let reaction { return reaction }
        switch mood {
        case .idle: return .idle
        case .wiggle: return .wave
        case .cheer: return .cheer
        case .sleepy: return .sleepy
        }
    }

    private static let tapLines = [
        "Hi! Tap a job when it is done.",
        "You can do it. One job at a time.",
        "Having a go earns stars.",
        "I like footy. And jobs. Mostly footy.",
        "Need a break? Tap \"I need a rest\".",
        "Ready when you are."
    ]

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            PlayerFigure(mood: playerMood, size: 96, levelIcon: store.settings.seasonOn ? store.seasonLevel.icon : Season.level(for: store.starsEarned, sport: store.settings.sport).icon)
                .onTapGesture { tapped() }
            if !line.isEmpty {
                Text(line)
                    .font(.title3.weight(.semibold))
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(alignment: .leading) {
                        Image(systemName: "arrowtriangle.left.fill")
                            .foregroundStyle(Theme.cardBackground)
                            .offset(x: -12)
                    }
                    .id(line)
                    .transition(.scale(scale: 0.8, anchor: .leading).combined(with: .opacity))
            }
            Spacer(minLength: 0)
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: line)
        .softHaptic(.impact(weight: .light), trigger: tapCount, enabled: effects.hapticsOn)
        .onAppear {
            line = greeting
            // The player waves hello when the board opens.
            react(.wave, for: 1.6)
        }
        .onChange(of: part) { _, _ in line = greeting }
        .onChange(of: store.starPulse) { _, _ in cheer() }
    }

    private var greeting: String {
        let left = store.tiles(for: part).count - store.doneCount(for: part, dateKey: dateKey)
        if store.isPartDone(part, dateKey: dateKey) {
            return "All \(part.label(on: store.activeBoard).lowercased()) jobs are done. Great effort!"
        }
        return left == 1 ? "1 job to go." : "\(left) jobs to go. Let's start."
    }

    private func tapped() {
        tapCount += 1
        SoundCue.step.play(effects)
        mood = .wiggle
        line = Self.tapLines[tapCount % Self.tapLines.count]
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { mood = .idle }
    }

    /// Holds a move for a moment, then back to standing.
    private func react(_ move: PlayerFigure.Mood, for seconds: Double) {
        guard effects.animates else { return }
        reactionID += 1
        let id = reactionID
        reaction = move
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
            if id == reactionID { reaction = nil }
        }
    }

    private func cheer() {
        react(Self.tickMoves.randomElement() ?? .cheer, for: 1.5)
        mood = .cheer
        let cheers = ["Yes! Nice work.", "Great job!", "That's a star for you.", "Woohoo!"]
        let teamCheer = Bool.random() ? store.settings.teamCheers.randomElement() : nil
        line = teamCheer ?? cheers.randomElement() ?? "Great job!"
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) {
            mood = .idle
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
            line = greeting
        }
    }
}
