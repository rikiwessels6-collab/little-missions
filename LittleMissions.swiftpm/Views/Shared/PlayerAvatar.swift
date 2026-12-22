import SwiftUI

/// The child's cartoon player, drawn from their choices.
struct PlayerAvatarView: View {
    enum Pose: Equatable {
        case idle
        case wave
        case cheer
        case kick
        case dance
    }

    let look: PlayerLook
    var size: CGFloat = 160
    var pose: Pose = .idle

    @Environment(\.effects) private var effects
    @State private var beat = false

    private var u: CGFloat { size / 100 } // one unit; the player is 100 units tall

    var body: some View {
        ZStack {
            legs
            body_
            arms
            head
        }
        .frame(width: size * 0.8, height: size)
        .offset(y: bounce)
        .rotationEffect(.degrees(pose == .dance && beat ? 4 : (pose == .dance ? -4 : 0)), anchor: .bottom)
        .onAppear { startMoving() }
        .onChange(of: pose) { _, _ in startMoving() }
        .accessibilityElement()
        .accessibilityLabel("Your player, number \(look.number)")
    }

    // MARK: Movement

    private var bounce: CGFloat {
        guard effects.animates else { return 0 }
        switch pose {
        case .cheer: return beat ? -8 * u : 0
        case .dance: return beat ? -4 * u : 0
        case .idle, .wave: return beat ? -1.5 * u : 0
        case .kick: return 0
        }
    }

    private func startMoving() {
        beat = false
        guard effects.animates else { return }
        let duration: Double
        switch pose {
        case .idle: duration = 1.4
        case .wave: duration = 0.45
        case .cheer: duration = 0.4
        case .kick: duration = 0.5
        case .dance: duration = 0.35
        }
        withAnimation(.easeInOut(duration: duration).repeatForever(autoreverses: true)) { beat = true }
    }

    // MARK: Parts

    private var legs: some View {
        let kickAngle: Double = pose == .kick ? (beat ? -55 : -10) : 0
        return ZStack {
            leg(boot: bootColor).rotationEffect(.degrees(pose == .dance && beat ? -12 : 0), anchor: .top)
                .offset(x: -8 * u, y: 30 * u)
            leg(boot: bootColor).rotationEffect(.degrees(kickAngle + (pose == .dance && !beat ? 12 : 0)), anchor: .top)
                .offset(x: 8 * u, y: 30 * u)
            // Shorts
            RoundedRectangle(cornerRadius: 4 * u)
                .fill(look.trim == .white ? look.main.opacity(0.85) : look.trim)
                .frame(width: 30 * u, height: 12 * u)
                .offset(y: 20 * u)
        }
    }

    private var bootColor: Color {
        if look.goldenBoots { return Theme.gold }
        if look.colouredBoots { return Color(red: 0.2, green: 0.85, blue: 0.4) }
        return .black
    }

    private func leg(boot: Color) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(look.skinColor).frame(width: 8 * u, height: 8 * u)
            // Socks in the jersey colours
            VStack(spacing: 0) {
                Rectangle().fill(look.main).frame(height: 4 * u)
                Rectangle().fill(look.trim).frame(height: 2 * u)
                Rectangle().fill(look.main).frame(height: 4 * u)
            }
            .frame(width: 9 * u)
            Capsule().fill(boot).frame(width: 13 * u, height: 5 * u)
                .offset(x: 2 * u)
        }
        .frame(height: 24 * u, alignment: .top)
    }

    private var body_: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9 * u, style: .continuous)
                .fill(look.main)
                .frame(width: 38 * u, height: 34 * u)
            // A chevron in the trim colour across the chest.
            ChevronShape()
                .fill(look.trim)
                .frame(width: 38 * u, height: 12 * u)
                .offset(y: -6 * u)
            Text("\(look.number)")
                .font(.system(size: 13 * u, weight: .black, design: .rounded))
                .foregroundStyle(look.trim == look.main ? .white : look.trim)
                .shadow(color: .black.opacity(0.25), radius: 0, x: 0.6 * u, y: 0.6 * u)
                .offset(y: 7 * u)
            // Collar
            Capsule().fill(look.trim).frame(width: 14 * u, height: 3 * u).offset(y: -16 * u)
        }
        .offset(y: 2 * u)
    }

    private var arms: some View {
        let angles: (Double, Double)
        switch pose {
        case .idle: angles = (10, -10)
        case .wave: angles = (10, beat ? -150 : -120)
        case .cheer: angles = (beat ? 160 : 140, beat ? -160 : -140)
        case .kick: angles = (40, -40)
        case .dance: angles = (beat ? 120 : 40, beat ? -40 : -120)
        }
        let left = angles.0
        let right = angles.1
        return ZStack {
            arm(armband: false).rotationEffect(.degrees(left), anchor: .top).offset(x: -21 * u, y: -6 * u)
            arm(armband: look.armband).rotationEffect(.degrees(right), anchor: .top).offset(x: 21 * u, y: -6 * u)
        }
    }

    private func arm(armband: Bool) -> some View {
        VStack(spacing: 0) {
            Rectangle().fill(look.main).frame(width: 9 * u, height: 8 * u)
            ZStack {
                Rectangle().fill(look.skinColor).frame(width: 7 * u, height: 12 * u)
                if armband {
                    Rectangle().fill(Theme.gold).frame(width: 8 * u, height: 3.5 * u)
                        .overlay(Text("C").font(.system(size: 3 * u, weight: .black)))
                        .offset(y: -3 * u)
                }
            }
            Circle().fill(look.skinColor).frame(width: 8 * u, height: 8 * u)
        }
        .frame(height: 28 * u, alignment: .top)
        .offset(y: 14 * u)
    }

    private var head: some View {
        ZStack {
            // Ears
            HStack(spacing: 25 * u) {
                Circle().fill(look.skinColor).frame(width: 7 * u)
                Circle().fill(look.skinColor).frame(width: 7 * u)
            }
            faceShape.fill(look.skinColor)
                .frame(width: faceWidth, height: 30 * u)
            if !look.headgear { hairView }
            // Eyes
            HStack(spacing: 8 * u) {
                eye
                eye
            }
            .offset(y: -1 * u)
            if look.glasses {
                HStack(spacing: 2 * u) {
                    Circle().stroke(Color.black.opacity(0.8), lineWidth: 1.2 * u).frame(width: 9 * u)
                    Circle().stroke(Color.black.opacity(0.8), lineWidth: 1.2 * u).frame(width: 9 * u)
                }
                .offset(y: -1 * u)
            }
            if look.freckles {
                HStack(spacing: 11 * u) {
                    frecklePatch
                    frecklePatch
                }
                .offset(y: 4 * u)
            }
            // Smile
            SmileShape(open: pose == .cheer || pose == .dance)
                .fill(Color(red: 0.55, green: 0.15, blue: 0.15))
                .frame(width: 10 * u, height: pose == .cheer || pose == .dance ? 6 * u : 3.5 * u)
                .offset(y: 8 * u)
            if look.headgear { headgearView }
        }
        .offset(y: -32 * u)
    }

    private var faceWidth: CGFloat {
        switch look.face {
        case .round: return 30 * u
        case .oval: return 26 * u
        case .square: return 29 * u
        }
    }

    private var faceShape: AnyShape {
        switch look.face {
        case .round: return AnyShape(Circle())
        case .oval: return AnyShape(Ellipse())
        case .square: return AnyShape(RoundedRectangle(cornerRadius: 9 * u, style: .continuous))
        }
    }

    private var eye: some View {
        ZStack {
            Ellipse().fill(.white).frame(width: 6 * u, height: 7 * u)
            Circle().fill(look.eyes).frame(width: 4 * u)
            Circle().fill(.black).frame(width: 2 * u)
            Circle().fill(.white).frame(width: 1 * u).offset(x: 0.8 * u, y: -0.8 * u)
        }
    }

    private var frecklePatch: some View {
        HStack(spacing: 1 * u) {
            ForEach(0..<3, id: \.self) { i in
                Circle().fill(Color(red: 0.6, green: 0.35, blue: 0.2).opacity(0.6))
                    .frame(width: 1.2 * u)
                    .offset(y: i == 1 ? -0.8 * u : 0)
            }
        }
    }

    @ViewBuilder
    private var hairView: some View {
        switch look.hairStyle {
        case .short:
            HalfCapShape().fill(look.hair).frame(width: faceWidth + 2 * u, height: 14 * u).offset(y: -10 * u)
        case .buzz:
            HalfCapShape().fill(look.hair.opacity(0.75)).frame(width: faceWidth, height: 10 * u).offset(y: -11 * u)
        case .spiky:
            SpikesShape(count: 6).fill(look.hair).frame(width: faceWidth + 4 * u, height: 16 * u).offset(y: -11 * u)
        case .curly:
            HStack(spacing: -3 * u) {
                ForEach(0..<5, id: \.self) { i in
                    Circle().fill(look.hair).frame(width: 9 * u).offset(y: i == 0 || i == 4 ? 3 * u : 0)
                }
            }
            .offset(y: -12 * u)
        case .long:
            ZStack {
                RoundedRectangle(cornerRadius: 10 * u).fill(look.hair).frame(width: faceWidth + 6 * u, height: 30 * u).offset(y: 2 * u)
                HalfCapShape().fill(look.hair).frame(width: faceWidth + 4 * u, height: 14 * u).offset(y: -10 * u)
            }
            .zIndex(-1)
        case .mohawk:
            Capsule().fill(look.hair).frame(width: 6 * u, height: 16 * u).offset(y: -15 * u)
        }
    }

    private var headgearView: some View {
        ZStack {
            HalfCapShape().fill(look.trim.opacity(0.95)).frame(width: faceWidth + 6 * u, height: 18 * u)
            HStack(spacing: 4 * u) {
                ForEach(0..<3, id: \.self) { _ in
                    Capsule().fill(look.main.opacity(0.5)).frame(width: 2 * u, height: 12 * u)
                }
            }
        }
        .offset(y: -9 * u)
    }
}

// MARK: - Shapes

struct ChevronShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY * 0.6))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.4))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + rect.height * 0.4))
        p.closeSubpath()
        return p
    }
}

struct HalfCapShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addCurve(to: CGPoint(x: rect.maxX, y: rect.maxY),
                   control1: CGPoint(x: rect.minX, y: rect.minY - rect.height * 0.3),
                   control2: CGPoint(x: rect.maxX, y: rect.minY - rect.height * 0.3))
        p.closeSubpath()
        return p
    }
}

struct SpikesShape: Shape {
    let count: Int
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        let step = rect.width / CGFloat(count)
        for i in 0..<count {
            p.addLine(to: CGPoint(x: rect.minX + step * (CGFloat(i) + 0.5), y: rect.minY + (i % 2 == 0 ? 0 : rect.height * 0.2)))
            p.addLine(to: CGPoint(x: rect.minX + step * CGFloat(i + 1), y: rect.maxY * 0.75))
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

struct SmileShape: Shape {
    let open: Bool
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addQuadCurve(to: CGPoint(x: rect.maxX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY * (open ? 1.6 : 1.4)))
        if open {
            p.closeSubpath()
        } else {
            p.addQuadCurve(to: CGPoint(x: rect.minX, y: rect.minY), control: CGPoint(x: rect.midX, y: rect.maxY * 0.9))
        }
        return p
    }
}

// MARK: - The player or Boots

/// Shows the child's own player if they made one, otherwise Boots the buddy.
struct PlayerFigure: View {
    var mood: Mood = .idle
    var size: CGFloat = 110
    var levelIcon: String? = nil
    @EnvironmentObject private var store: MissionStore

    enum Mood: Equatable {
        case idle, wave, cheer, kick, dance, sleepy
    }

    var body: some View {
        if let look = store.settings.avatar {
            PlayerAvatarView(look: look.wearingOnlyUnlocked(starsEarned: store.starsEarned), size: size, pose: pose)
        } else {
            BuddyFigure(mood: buddyMood, size: size, levelIcon: levelIcon)
        }
    }

    private var pose: PlayerAvatarView.Pose {
        switch mood {
        case .idle, .sleepy: return .idle
        case .wave: return .wave
        case .cheer: return .cheer
        case .kick: return .kick
        case .dance: return .dance
        }
    }

    private var buddyMood: BuddyFigure.Mood {
        switch mood {
        case .idle: return .idle
        case .wave: return .wiggle
        case .cheer, .kick, .dance: return .cheer
        case .sleepy: return .sleepy
        }
    }
}
