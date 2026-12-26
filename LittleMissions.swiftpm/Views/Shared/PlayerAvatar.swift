import SwiftUI

/// The child's cartoon player: a chibi footy kid with a big round head,
/// a small body, soft shading and an outline. Drawn from their choices
/// (no photos), in the kit of the chosen sport, and always moving a little:
/// a gentle bounce and a blink, plus a wave, a cheer, a kick or a dance.
struct PlayerAvatarView: View {
    enum Pose: Equatable {
        case idle
        case wave
        case cheer
        case kick
        case dance
        /// A high five, one hand up.
        case highFive
        /// A diving try: leaning forward, arms out.
        case dive
    }

    let look: PlayerLook
    var size: CGFloat = 160
    var pose: Pose = .idle
    /// Shows the back, with the name and number on the jersey.
    var back = false

    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @Environment(\.scenePhase) private var scenePhase

    /// The idle bounce and blink loop forever, so they only run on the Full
    /// effects setting. The short action poses run whenever effects are on.
    private var moves: Bool { pose == .idle ? effects.ambientMotion : effects.animates }

    /// The gentle idle bounce looks the same at 12 frames a second; the
    /// action poses keep 30.
    private var frameInterval: Double { pose == .idle ? 1.0 / 12.0 : 1.0 / 30.0 }

    var body: some View {
        if let character = look.character {
            GameKidView(character: character, outfit: look.wardrobe, size: size, pose: gamePose)
                .accessibilityElement()
                .accessibilityLabel("Your player, in the \(look.wardrobe.top.label.lowercased())")
        } else {
            TimelineView(.animation(minimumInterval: frameInterval, paused: !moves || scenePhase != .active)) { context in
                let t = moves ? context.date.timeIntervalSinceReferenceDate : 0
                PlayerDrawing(look: look, sport: palette.sport, pose: pose, back: back, t: t, size: size)
            }
            .frame(width: size * 0.8, height: size)
            .accessibilityElement()
            .accessibilityLabel(back ? "Your player's jersey: \(look.backName), number \(look.number)" : "Your player, number \(look.number)")
        }
    }

    private var gamePose: GameKidView.Pose {
        switch pose {
        case .idle: return .idle
        case .wave: return .wave
        case .cheer: return .cheer
        case .kick: return .kick
        case .dance: return .dance
        case .highFive: return .highFive
        case .dive: return .dive
        }
    }
}

/// One frame of the player at time `t`.
private struct PlayerDrawing: View {
    let look: PlayerLook
    let sport: Sport
    let pose: PlayerAvatarView.Pose
    let back: Bool
    let t: Double
    let size: CGFloat

    private var u: CGFloat { size / 100 }
    private let outline = Color.black.opacity(0.55)
    private var line: CGFloat { max(1, 1.3 * u) }

    // MARK: Motion

    private func wave(_ period: Double, _ phase: Double = 0) -> Double {
        sin((t / period + phase) * 2 * .pi)
    }

    private var bounce: CGFloat {
        switch pose {
        case .idle: return CGFloat(wave(1.6)) * 1.2 * u
        case .wave: return CGFloat(wave(1.2)) * 1.2 * u
        case .cheer: return -CGFloat(abs(wave(0.9))) * 9 * u
        case .dance: return -CGFloat(abs(wave(0.7))) * 4 * u
        case .kick: return 0
        case .highFive: return -CGFloat(abs(wave(0.8))) * 5 * u
        case .dive: return -CGFloat(abs(wave(1.0))) * 6 * u
        }
    }

    private var sway: Double {
        switch pose {
        case .dance: return wave(1.4) * 7
        case .cheer: return wave(0.9) * 2
        case .dive: return -38 + wave(1.0) * 4
        default: return wave(3.2) * 1
        }
    }

    /// Eyes close for a moment every few seconds.
    private var blinking: Bool {
        guard t != 0 else { return false }
        let cycle = t.truncatingRemainder(dividingBy: 3.8)
        return cycle < 0.13
    }

    private var happy: Bool { pose == .cheer || pose == .dance || pose == .highFive || pose == .dive }

    private var armAngles: (left: Double, right: Double) {
        switch pose {
        case .idle: return (14 + wave(1.6) * 3, -14 - wave(1.6) * 3)
        case .wave: return (16, -150 + wave(0.5) * 22)
        case .cheer: return (155 + wave(0.45) * 12, -155 - wave(0.45) * 12)
        case .kick: return (55, -40)
        case .dance: return (110 + wave(0.7) * 45, -110 + wave(0.7, 0.5) * 45)
        case .highFive: return (16, -165 + wave(0.6) * 8)
        case .dive: return (150, -150)
        }
    }

    private var legAngles: (left: Double, right: Double) {
        switch pose {
        case .kick: return (4, -35 - (wave(1.1) + 1) * 30)
        case .dance: return (wave(0.7) * 12, -wave(0.7) * 12)
        case .cheer: return (8, -8)
        default: return (0, 0)
        }
    }

    // MARK: Drawing

    var body: some View {
        ZStack {
            // Shadow on the grass
            Ellipse().fill(Color.black.opacity(0.15))
                .frame(width: 34 * u, height: 6 * u)
                .position(x: 40 * u, y: 97 * u)
                .scaleEffect(1 + bounce / (60 * u))

            ZStack {
                legs
                arm(left: true)
                torso
                arm(left: false)
                head
            }
            .rotationEffect(.degrees(sway), anchor: .bottom)
            .offset(y: bounce)
        }
        .frame(width: 80 * u, height: 100 * u)
    }

    // MARK: Legs and boots

    private var legs: some View {
        ZStack {
            leg(angle: legAngles.left).position(x: 34 * u, y: 79 * u + 7 * u)
            leg(angle: legAngles.right).position(x: 46 * u, y: 79 * u + 7 * u)
            // Shorts
            RoundedRectangle(cornerRadius: 5 * u, style: .continuous)
                .fill((cricketKit ? Self.cream : look.shortsColor).gradient)
                .overlay(RoundedRectangle(cornerRadius: 5 * u, style: .continuous).stroke(outline, lineWidth: line))
                .frame(width: 27 * u, height: 10 * u)
                .position(x: 40 * u, y: 77 * u)
        }
    }

    private func leg(angle: Double) -> some View {
        VStack(spacing: -1 * u) {
            if cricketKit {
                // Whites with batting pads
                ZStack(alignment: .bottom) {
                    Capsule().fill(Self.cream.gradient)
                    RoundedRectangle(cornerRadius: 3 * u, style: .continuous)
                        .fill(Color.white.gradient)
                        .overlay(HStack(spacing: 1.4 * u) {
                            ForEach(0..<3, id: \.self) { _ in
                                Capsule().fill(Color.black.opacity(0.1)).frame(width: 0.8 * u)
                            }
                        }.padding(.vertical, 1.5 * u))
                        .overlay(RoundedRectangle(cornerRadius: 3 * u, style: .continuous).stroke(outline, lineWidth: line))
                        .frame(width: 9.5 * u, height: 10 * u)
                }
                .frame(width: 9.5 * u, height: 12 * u)
                boot
            } else {
            ZStack(alignment: .bottom) {
                Capsule().fill(look.skinColor.gradient)
                Capsule().fill(sockColor.gradient)
                    .frame(height: inKit ? 9 * u : 4 * u)
                    .overlay(alignment: .top) {
                        if inKit && sport == .afl {
                            Rectangle().fill(look.trim).frame(height: 2 * u).padding(.top, 2 * u)
                        } else if inKit && sport == .soccer {
                            Rectangle().fill(look.trim).frame(height: 1.6 * u).padding(.top, 1 * u)
                        }
                    }
                    .clipShape(Capsule())
            }
            .frame(width: 7.5 * u, height: 12 * u)
            .overlay(Capsule().stroke(outline, lineWidth: line))
            boot
            }
        }
        .frame(width: 13 * u, height: 16 * u, alignment: .top)
        .rotationEffect(.degrees(angle), anchor: .top)
    }

    private var inKit: Bool { look.outfit == .footy }
    private var cricketKit: Bool { inKit && sport == .cricket }
    static let cream = Color(red: 0.97, green: 0.95, blue: 0.88)
    static let dinoGreen = Color(red: 0.35, green: 0.68, blue: 0.3)
    static let wetsuit = Color(red: 0.1, green: 0.14, blue: 0.28)

    /// The theme's own outfit (space suit, dino hoodie, wetsuit and so on), when the footy kit is on.
    private var worldKit: Sport? { inKit && (sport.isWorld || sport == .netball) ? sport : nil }

    /// The colour of the top for the kit being worn.
    private var kitTop: Color {
        if cricketKit { return Self.cream }
        switch worldKit {
        case .space?: return Color(white: 0.95)
        case .dinosaurs?: return Self.dinoGreen
        case .sea?: return Self.wetsuit
        case .art?: return Self.cream
        default: return look.topColor
        }
    }

    /// Long sleeves for the space suit, dino hoodie and wetsuit.
    private var worldLongSleeves: Bool {
        worldKit == .space || worldKit == .dinosaurs || worldKit == .sea
    }

    private var sockColor: Color {
        guard inKit else { return .white }
        switch sport {
        case .league: return .white
        case .afl: return look.main
        case .soccer: return look.main
        case .cricket: return .white
        case .space: return Color(white: 0.9)
        case .sea: return Self.wetsuit
        case .dinosaurs: return Self.dinoGreen
        default: return look.main
        }
    }

    private var boot: some View {
        let colour: Color = look.goldenBoots ? Theme.gold : (look.colouredBoots ? Color(red: 0.15, green: 0.8, blue: 0.4) : Color(white: 0.12))
        return ZStack(alignment: .bottom) {
            BootShape().fill(colour.gradient)
            BootShape().fill(Color.white.opacity(0.85)).frame(height: 1.4 * u).mask(BootShape())
        }
        .overlay(BootShape().stroke(outline, lineWidth: line))
        .frame(width: 12 * u, height: 5.5 * u)
        .offset(x: 1.5 * u)
    }

    // MARK: Torso and kit

    private var torso: some View {
        ZStack {
            if look.outfit == .hoodie {
                Capsule().fill(PlayerLook.hoodieBrown.gradient)
                    .overlay(Capsule().stroke(outline, lineWidth: line))
                    .frame(width: 22 * u, height: 8 * u)
                    .position(x: 40 * u, y: 52 * u)
            }
            TorsoShape()
                .fill(kitTop.gradient)
                .overlay(kitPattern.clipShape(TorsoShape()))
                .overlay(TorsoShape().stroke(outline, lineWidth: line))
                .frame(width: 30 * u, height: 25 * u)
                .position(x: 40 * u, y: 63 * u)
        }
    }

    @ViewBuilder
    private var kitPattern: some View {
        let numberColour: Color = look.trim == look.main ? .white : look.trim
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack {
                switch look.outfit {
                case .footy:
                    switch sport {
                    case .netball, .space, .dinosaurs, .sea, .unicorns, .dance, .art:
                        worldPattern(w: w, h: h)
                    case .league:
                        ChevronShape().fill(look.trim).frame(width: w, height: h * 0.4).position(x: w / 2, y: h * 0.3)
                        Rectangle().fill(look.accent).frame(width: w, height: h * 0.12).position(x: w / 2, y: h * 0.86)
                        if back { backText(numberColour, w: w, h: h) } else {
                            number(numberColour).position(x: w / 2, y: h * 0.6)
                        }
                        collar(look.trim).position(x: w / 2, y: 0)
                    case .afl:
                        VYokeShape().fill(look.trim).frame(width: w, height: h * 0.42).position(x: w / 2, y: h * 0.21)
                        Rectangle().fill(look.accent).frame(width: w, height: h * 0.1).position(x: w / 2, y: h * 0.84)
                        if back { backText(numberColour, w: w, h: h) } else {
                            number(numberColour).position(x: w / 2, y: h * 0.6)
                        }
                    case .cricket:
                        // Whites with a coloured V collar and a band at the bottom
                        VYokeShape().stroke(look.main, lineWidth: 1.6 * u).frame(width: w * 0.36, height: h * 0.3).position(x: w / 2, y: h * 0.15)
                        Rectangle().fill(look.main.opacity(0.85)).frame(width: w, height: h * 0.06).position(x: w / 2, y: h * 0.9)
                        if back { backText(look.main, w: w, h: h) } else {
                            Text("\(look.number)")
                                .font(.system(size: 6 * u, weight: .black, design: .rounded))
                                .foregroundStyle(look.main)
                                .position(x: w * 0.7, y: h * 0.42)
                        }
                    case .soccer:
                        Rectangle().fill(look.trim).frame(width: w * 0.08, height: h).position(x: w * 0.12, y: h / 2)
                        Rectangle().fill(look.trim).frame(width: w * 0.08, height: h).position(x: w * 0.88, y: h / 2)
                        if back { backText(numberColour, w: w, h: h) } else {
                            number(numberColour).position(x: w / 2, y: h * 0.55)
                        }
                        collar(look.trim).position(x: w / 2, y: 0)
                    }
                case .tee:
                    Capsule().fill(Color.black.opacity(0.12)).frame(width: w * 0.36, height: h * 0.1).position(x: w / 2, y: h * 0.04)
                case .hoodie:
                    RoundedRectangle(cornerRadius: h * 0.08).fill(Color.black.opacity(0.12))
                        .frame(width: w * 0.55, height: h * 0.24).position(x: w / 2, y: h * 0.72)
                    if !back {
                        Capsule().fill(.white.opacity(0.85)).frame(width: 1.2 * u, height: h * 0.3).position(x: w * 0.42, y: h * 0.2)
                        Capsule().fill(.white.opacity(0.85)).frame(width: 1.2 * u, height: h * 0.3).position(x: w * 0.58, y: h * 0.2)
                    }
                }
                // Soft light from the top left
                LinearGradient(colors: [.white.opacity(0.18), .clear, .black.opacity(0.12)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }

    /// Patterns on the top for each theme's outfit.
    @ViewBuilder
    private func worldPattern(w: CGFloat, h: CGFloat) -> some View {
        switch sport {
        case .netball:
            // A bib with the playing position
            RoundedRectangle(cornerRadius: 3 * u).fill(Color.white)
                .frame(width: w * 0.46, height: h * 0.36).position(x: w / 2, y: h * 0.42)
            Text("GA").font(.system(size: 7 * u, weight: .black, design: .rounded))
                .foregroundStyle(look.main).position(x: w / 2, y: h * 0.42)
        case .space:
            Rectangle().fill(look.main).frame(width: w, height: h * 0.1).position(x: w / 2, y: h * 0.75)
            RoundedRectangle(cornerRadius: 2 * u).fill(look.trim)
                .frame(width: w * 0.22, height: h * 0.18).position(x: w * 0.68, y: h * 0.32)
            Circle().fill(look.main).frame(width: 3 * u).position(x: w * 0.3, y: h * 0.32)
            if back { backText(look.main, w: w, h: h) }
        case .dinosaurs:
            // A dino hoodie with a light tummy and spots
            Ellipse().fill(Color(red: 0.85, green: 0.92, blue: 0.6)).frame(width: w * 0.5, height: h * 0.6).position(x: w / 2, y: h * 0.62)
            ForEach(0..<3, id: \.self) { i in
                Circle().fill(Color.black.opacity(0.12)).frame(width: 3 * u)
                    .position(x: w * [0.15, 0.85, 0.2][i], y: h * [0.3, 0.45, 0.75][i])
            }
        case .sea:
            Rectangle().fill(look.main).frame(width: w * 0.12, height: h).position(x: w * 0.3, y: h / 2)
            Rectangle().fill(look.trim).frame(width: w * 0.06, height: h).position(x: w * 0.4, y: h / 2)
            Capsule().fill(Color(white: 0.8)).frame(width: 1 * u, height: h * 0.5).position(x: w / 2, y: h * 0.3)
        case .unicorns:
            VStack(spacing: 0) {
                ForEach([Color.red, .orange, .yellow, .green, .blue, .purple], id: \.self) { c in
                    Rectangle().fill(c.opacity(0.8))
                }
            }
            .frame(width: w, height: h)
            Text("⭐️").font(.system(size: 8 * u)).position(x: w / 2, y: h * 0.45)
        case .dance:
            ForEach(0..<14, id: \.self) { i in
                Circle().fill([look.trim, Color.white, look.accent][i % 3].opacity(0.9))
                    .frame(width: 1.8 * u)
                    .position(x: w * CGFloat((i * 37) % 100) / 100, y: h * CGFloat((i * 53) % 100) / 100)
            }
            Capsule().fill(look.trim).frame(width: w, height: h * 0.08).position(x: w / 2, y: h * 0.8)
        case .art:
            // A smock with paint splats and a pocket
            ForEach(0..<6, id: \.self) { i in
                Ellipse().fill([Color.red, .blue, .yellow, .green, .purple, .orange][i].opacity(0.85))
                    .frame(width: CGFloat(3 + i % 3) * u, height: CGFloat(2 + i % 2) * u)
                    .position(x: w * CGFloat((i * 41 + 13) % 100) / 100, y: h * CGFloat((i * 29 + 17) % 100) / 100)
            }
            RoundedRectangle(cornerRadius: 1.5 * u).stroke(Color.black.opacity(0.25), lineWidth: 0.8 * u)
                .frame(width: w * 0.3, height: h * 0.18).position(x: w / 2, y: h * 0.7)
        default:
            EmptyView()
        }
    }

    /// Something on the head for each theme, when no hat is picked.
    @ViewBuilder
    private func worldHeadwear(_ world: Sport) -> some View {
        switch world {
        case .unicorns:
            // A unicorn horn headband
            HornShape().fill(LinearGradient(colors: [Theme.gold, .pink], startPoint: .bottom, endPoint: .top))
                .overlay(HornShape().stroke(outline, lineWidth: line))
                .frame(width: 8 * u, height: 16 * u)
                .position(x: 40 * u, y: 2 * u)
        case .dinosaurs:
            // Spikes from the hoodie along the top of the head
            SpikesShape(count: 4).fill(Color(red: 0.95, green: 0.55, blue: 0.2))
                .overlay(SpikesShape(count: 4).stroke(outline, lineWidth: line))
                .frame(width: 26 * u, height: 9 * u)
                .position(x: 40 * u, y: 2 * u)
        case .sea:
            // Goggles pushed up on the forehead
            HStack(spacing: 1 * u) {
                Circle().fill(Color.cyan.opacity(0.6)).overlay(Circle().stroke(Color(white: 0.2), lineWidth: 1.4 * u))
                Circle().fill(Color.cyan.opacity(0.6)).overlay(Circle().stroke(Color(white: 0.2), lineWidth: 1.4 * u))
            }
            .frame(width: 22 * u, height: 10 * u)
            .position(x: 40 * u, y: 17 * u)
        case .space:
            // A headset with a microphone
            Capsule().stroke(Color(white: 0.3), lineWidth: 1.6 * u)
                .frame(width: 50 * u, height: 30 * u)
                .position(x: 40 * u, y: 20 * u)
                .mask(Rectangle().frame(width: 60 * u, height: 16 * u).position(x: 40 * u, y: 10 * u))
            Circle().fill(Color(white: 0.3)).frame(width: 6 * u).position(x: 64 * u, y: 33 * u)
        case .art:
            // A beret
            Ellipse().fill(Color(red: 0.75, green: 0.1, blue: 0.2).gradient)
                .overlay(Ellipse().stroke(outline, lineWidth: line))
                .frame(width: 34 * u, height: 12 * u)
                .rotationEffect(.degrees(-12))
                .position(x: 36 * u, y: 8 * u)
        case .dance:
            // A sparkly headband
            Capsule().fill(look.trim)
                .frame(width: 44 * u, height: 3 * u)
                .position(x: 40 * u, y: 12 * u)
            Text("✨").font(.system(size: 7 * u)).position(x: 54 * u, y: 10 * u)
        default:
            EmptyView()
        }
    }

    private func number(_ colour: Color) -> some View {
        Text("\(look.number)")
            .font(.system(size: 10 * u, weight: .black, design: .rounded))
            .foregroundStyle(colour)
            .shadow(color: .black.opacity(0.35), radius: 0, x: 0.5 * u, y: 0.5 * u)
    }

    private func backText(_ colour: Color, w: CGFloat, h: CGFloat) -> some View {
        VStack(spacing: 0) {
            Text(look.backName.isEmpty ? " " : look.backName)
                .font(.system(size: 3.6 * u, weight: .heavy, design: .rounded))
                .lineLimit(1)
                .minimumScaleFactor(0.4)
            Text("\(look.number)")
                .font(.system(size: 11 * u, weight: .black, design: .rounded))
        }
        .foregroundStyle(colour)
        .shadow(color: .black.opacity(0.3), radius: 0, x: 0.5 * u, y: 0.5 * u)
        .frame(width: w * 0.8)
        .position(x: w / 2, y: h * 0.5)
    }

    private func collar(_ colour: Color) -> some View {
        Capsule().fill(colour).frame(width: 10 * u, height: 3 * u)
    }

    // MARK: Arms

    private func arm(left: Bool) -> some View {
        let angle = left ? armAngles.left : armAngles.right
        let sleeveLong: Bool = {
            switch look.outfit {
            case .footy: return sport == .league || worldLongSleeves
            case .tee: return false
            case .hoodie: return true
            }
        }()
        let sleeveColour: Color = look.outfit == .footy ? (worldLongSleeves ? kitTop : PlayerLook.navy) : look.topColor
        let bare = look.outfit == .footy && sport == .afl
        return VStack(spacing: -1.5 * u) {
            ZStack(alignment: .top) {
                Capsule().fill((sleeveLong ? sleeveColour : look.skinColor).gradient)
                if !bare && !sleeveLong {
                    // Short sleeve in the top colour
                    Capsule().fill(kitTop.gradient).frame(height: 6 * u)
                } else if look.outfit == .footy && sport == .league {
                    Capsule().fill(look.topColor.gradient).frame(height: 6 * u)
                }
                if !left && look.armband {
                    Rectangle().fill(Theme.gold).frame(height: 2.4 * u).padding(.top, 6.5 * u)
                }
            }
            .frame(width: 7 * u, height: 15 * u)
            .clipShape(Capsule())
            .overlay(Capsule().stroke(outline, lineWidth: line))
            // Hand (a batting glove in cricket whites)
            Circle().fill((cricketKit ? Color.white : look.skinColor).gradient)
                .overlay(Circle().stroke(outline, lineWidth: line))
                .frame(width: 7.5 * u, height: 7.5 * u)
                .overlay(alignment: .top) {
                    if cricketKit && !left { bat.offset(y: 4 * u) }
                }
        }
        .frame(width: 8 * u, height: 21 * u, alignment: .top)
        .rotationEffect(.degrees(angle), anchor: .top)
        .position(x: (left ? 27 : 53) * u, y: 54 * u + 10.5 * u)
    }

    // MARK: Head

    private var head: some View {
        ZStack {
            // Ears
            ForEach([-1.0, 1.0], id: \.self) { side in
                Circle().fill(look.skinColor.gradient)
                    .overlay(Circle().stroke(outline, lineWidth: line))
                    .frame(width: 8 * u, height: 9 * u)
                    .position(x: (40 + side * 23) * u, y: 33 * u)
            }
            if look.hairStyle == .long && !back { longHairBack }
            // Face
            faceShape
                .fill(LinearGradient(colors: [look.skinColor, look.skinColor.opacity(0.9)], startPoint: .top, endPoint: .bottom))
                .overlay(faceShape.stroke(outline, lineWidth: line))
                .frame(width: faceWidth, height: 42 * u)
                .position(x: 40 * u, y: 30 * u)
            if back {
                // Hair covers the back of the head.
                Ellipse().fill(look.hair.gradient)
                    .overlay(Ellipse().stroke(outline, lineWidth: line))
                    .frame(width: faceWidth + 1 * u, height: 36 * u)
                    .position(x: 40 * u, y: 25 * u)
            } else {
                face
            }
            if !look.headgear { hair }
            if cricketKit {
                helmet
            } else {
                if !look.headgear { hat }
                if look.headgear { headgear }
            }
            if let world = worldKit, look.hat == .none, !look.headgear { worldHeadwear(world) }
        }
    }

    private var faceWidth: CGFloat {
        switch look.face {
        case .round: return 46 * u
        case .oval: return 43 * u
        case .square: return 45 * u
        }
    }

    private var faceShape: AnyShape {
        switch look.face {
        case .round: return AnyShape(Ellipse())
        case .oval: return AnyShape(Ellipse())
        case .square: return AnyShape(RoundedRectangle(cornerRadius: 16 * u, style: .continuous))
        }
    }

    private var face: some View {
        ZStack {
            // Cheeks
            ForEach([-1.0, 1.0], id: \.self) { side in
                Ellipse().fill(Color(red: 1, green: 0.5, blue: 0.5).opacity(0.28))
                    .frame(width: 7 * u, height: 4.5 * u)
                    .position(x: (40 + side * 13.5) * u, y: 41 * u)
            }
            if look.freckles {
                ForEach(Array(frecklePoints.enumerated()), id: \.offset) { _, p in
                    Circle().fill(Color(red: 0.62, green: 0.38, blue: 0.22).opacity(0.55))
                        .frame(width: 1.2 * u, height: 1.2 * u)
                        .position(x: p.x * u, y: p.y * u)
                }
            }
            // Eyebrows
            ForEach([-1.0, 1.0], id: \.self) { side in
                Capsule().fill(look.hair.opacity(0.9))
                    .frame(width: 6 * u, height: 1.4 * u)
                    .rotationEffect(.degrees(side * (happy ? -14 : -8)))
                    .position(x: (40 + side * 9) * u, y: (happy ? 25.5 : 26.5) * u)
            }
            // Eyes
            ForEach([-1.0, 1.0], id: \.self) { side in
                eye.position(x: (40 + side * 9) * u, y: 33 * u)
            }
            if look.glasses {
                HStack(spacing: 2.4 * u) {
                    RoundedRectangle(cornerRadius: 3 * u).stroke(Color(white: 0.15), lineWidth: 1.2 * u).frame(width: 11 * u, height: 10 * u)
                    RoundedRectangle(cornerRadius: 3 * u).stroke(Color(white: 0.15), lineWidth: 1.2 * u).frame(width: 11 * u, height: 10 * u)
                }
                .position(x: 40 * u, y: 33 * u)
            }
            // Nose
            Capsule().fill(look.skinColor.opacity(0.0))
                .overlay(NoseShape().stroke(outline.opacity(0.6), style: StrokeStyle(lineWidth: line * 0.9, lineCap: .round)))
                .frame(width: 3 * u, height: 3 * u)
                .position(x: 40 * u, y: 38 * u)
            mouth.position(x: 41 * u, y: 43.5 * u)
        }
    }

    private var frecklePoints: [CGPoint] {
        [CGPoint(x: 37, y: 37.5), CGPoint(x: 43, y: 37.5), CGPoint(x: 35.5, y: 39.5), CGPoint(x: 44.5, y: 39.5),
         CGPoint(x: 28, y: 38), CGPoint(x: 30, y: 39.5), CGPoint(x: 52, y: 38), CGPoint(x: 50, y: 39.5)]
    }

    private var eye: some View {
        ZStack {
            Ellipse().fill(.white)
                .overlay(Ellipse().stroke(outline, lineWidth: line))
                .frame(width: 9 * u, height: 11 * u)
            Circle().fill(look.eyes.gradient)
                .frame(width: 6.5 * u, height: 6.5 * u)
                .offset(y: 1 * u)
            Circle().fill(Color.black.opacity(0.85))
                .frame(width: 3.2 * u, height: 3.2 * u)
                .offset(y: 1 * u)
            Circle().fill(.white)
                .frame(width: 2 * u, height: 2 * u)
                .offset(x: 1.3 * u, y: -0.6 * u)
            Circle().fill(.white.opacity(0.8))
                .frame(width: 0.9 * u, height: 0.9 * u)
                .offset(x: -1.2 * u, y: 2.2 * u)
        }
        .scaleEffect(x: 1, y: blinking ? 0.08 : 1)
    }

    @ViewBuilder
    private var mouth: some View {
        if happy {
            OpenGrinShape()
                .fill(Color(red: 0.45, green: 0.1, blue: 0.12))
                .overlay(alignment: .bottom) {
                    Ellipse().fill(Color(red: 0.95, green: 0.45, blue: 0.5)).frame(width: 5 * u, height: 2.5 * u).offset(y: -0.5 * u)
                }
                .clipShape(OpenGrinShape())
                .overlay(OpenGrinShape().stroke(outline, lineWidth: line))
                .frame(width: 11 * u, height: 6 * u)
        } else {
            // A cheeky closed grin, a little higher on one side, with a dimple.
            ZStack {
                CheekyGrinShape()
                    .stroke(Color(red: 0.4, green: 0.12, blue: 0.12), style: StrokeStyle(lineWidth: 1.5 * u, lineCap: .round))
                    .frame(width: 12 * u, height: 3.5 * u)
                Circle().fill(Color(red: 0.4, green: 0.12, blue: 0.12).opacity(0.6))
                    .frame(width: 1 * u, height: 1 * u)
                    .offset(x: 6.8 * u, y: -1.6 * u)
            }
        }
    }

    // MARK: Hair

    @ViewBuilder
    private var hair: some View {
        let fill = look.hair.gradient
        let hatOn = look.hat != .none || cricketKit
        switch look.hairStyle {
        case .tousled:
            TousledHairShape(spikes: hatOn ? 0.2 : 1)
                .fill(fill)
                .overlay(TousledHairShape(spikes: hatOn ? 0.2 : 1).stroke(outline, lineWidth: line))
                .overlay(HairStrandsShape().stroke(Color.black.opacity(0.18), style: StrokeStyle(lineWidth: 0.8 * u, lineCap: .round)))
                .frame(width: 50 * u, height: 26 * u)
                .position(x: 40 * u, y: 17 * u)
        case .short:
            TousledHairShape(spikes: 0)
                .fill(fill)
                .overlay(TousledHairShape(spikes: 0).stroke(outline, lineWidth: line))
                .frame(width: 49 * u, height: 24 * u)
                .position(x: 40 * u, y: 17 * u)
        case .spiky:
            TousledHairShape(spikes: 2.2)
                .fill(fill)
                .overlay(TousledHairShape(spikes: 2.2).stroke(outline, lineWidth: line))
                .frame(width: 50 * u, height: 28 * u)
                .position(x: 40 * u, y: 16 * u)
        case .curly:
            ZStack {
                ForEach(0..<9, id: \.self) { i in
                    let angle = Double(i) / 8 * Double.pi
                    Circle().fill(fill)
                        .overlay(Circle().stroke(outline, lineWidth: line))
                        .frame(width: 13 * u, height: 13 * u)
                        .position(x: (40 - cos(angle) * 21) * u, y: (24 - sin(angle) * 15) * u)
                }
            }
        case .long:
            TousledHairShape(spikes: 0.4)
                .fill(fill)
                .overlay(TousledHairShape(spikes: 0.4).stroke(outline, lineWidth: line))
                .frame(width: 51 * u, height: 26 * u)
                .position(x: 40 * u, y: 17 * u)
        case .buzz:
            TousledHairShape(spikes: 0)
                .fill(look.hair.opacity(0.65))
                .frame(width: 46 * u, height: 20 * u)
                .position(x: 40 * u, y: 16 * u)
        case .mohawk:
            SpikesShape(count: 5)
                .fill(fill)
                .overlay(SpikesShape(count: 5).stroke(outline, lineWidth: line))
                .frame(width: 10 * u, height: 16 * u)
                .position(x: 40 * u, y: 8 * u)
        }
    }

    private var longHairBack: some View {
        RoundedRectangle(cornerRadius: 14 * u, style: .continuous)
            .fill(look.hair.gradient)
            .overlay(RoundedRectangle(cornerRadius: 14 * u, style: .continuous).stroke(outline, lineWidth: line))
            .frame(width: 52 * u, height: 40 * u)
            .position(x: 40 * u, y: 34 * u)
    }

    @ViewBuilder
    private var hat: some View {
        switch look.hat {
        case .none:
            EmptyView()
        case .cap:
            ZStack {
                CapDomeShape().fill(PlayerLook.navy.gradient)
                    .overlay(CapDomeShape().stroke(outline, lineWidth: line))
                    .frame(width: 48 * u, height: 20 * u)
                    .position(x: 40 * u, y: 12 * u)
                Capsule().fill(PlayerLook.navy.gradient)
                    .overlay(Capsule().stroke(outline, lineWidth: line))
                    .frame(width: 30 * u, height: 5 * u)
                    .position(x: 46 * u, y: 21.5 * u)
                Circle().fill(PlayerLook.navy).frame(width: 3 * u).position(x: 40 * u, y: 2.5 * u)
            }
        case .beanie:
            ZStack {
                CapDomeShape().fill(PlayerLook.beanieBlue.gradient)
                    .overlay(CapDomeShape().stroke(outline, lineWidth: line))
                    .frame(width: 49 * u, height: 22 * u)
                    .position(x: 40 * u, y: 12 * u)
                RoundedRectangle(cornerRadius: 3 * u).fill(PlayerLook.beanieBlue.gradient)
                    .overlay(RoundedRectangle(cornerRadius: 3 * u).stroke(outline, lineWidth: line))
                    .frame(width: 50 * u, height: 7 * u)
                    .position(x: 40 * u, y: 21 * u)
                Circle().fill(Color.white.gradient)
                    .overlay(Circle().stroke(outline, lineWidth: line))
                    .frame(width: 7 * u).position(x: 40 * u, y: 1.5 * u)
            }
        }
    }

    /// A cricket bat, hanging from the batting glove.
    private var bat: some View {
        VStack(spacing: 0) {
            Capsule().fill(Color(white: 0.15)).frame(width: 2.4 * u, height: 8 * u)
            RoundedRectangle(cornerRadius: 2 * u, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.96, green: 0.86, blue: 0.62), Color(red: 0.84, green: 0.68, blue: 0.42)],
                                     startPoint: .leading, endPoint: .trailing))
                .overlay(RoundedRectangle(cornerRadius: 2 * u, style: .continuous).stroke(outline, lineWidth: line))
                .frame(width: 6 * u, height: 22 * u)
        }
        .rotationEffect(.degrees(-12), anchor: .top)
    }

    /// A cricket helmet with a peak and a light grille, so the face still shows.
    private var helmet: some View {
        ZStack {
            CapDomeShape().fill(PlayerLook.navy.gradient)
                .overlay(CapDomeShape().stroke(outline, lineWidth: line))
                .frame(width: 50 * u, height: 22 * u)
                .position(x: 40 * u, y: 11 * u)
            Capsule().fill(PlayerLook.navy.gradient)
                .overlay(Capsule().stroke(outline, lineWidth: line))
                .frame(width: 44 * u, height: 4.5 * u)
                .position(x: 40 * u, y: 22 * u)
            // Grille: two thin bars across the chin, see-through
            ForEach([44.0, 48.5], id: \.self) { y in
                Capsule().fill(Color(white: 0.75).opacity(0.8))
                    .frame(width: 30 * u, height: 1 * u)
                    .position(x: 40 * u, y: y * u)
            }
            ForEach([-1.0, 1.0], id: \.self) { side in
                Capsule().fill(Color(white: 0.75).opacity(0.8))
                    .frame(width: 1 * u, height: 26 * u)
                    .position(x: (40 + side * 17) * u, y: 36 * u)
            }
        }
    }

    private var headgear: some View {
        ZStack {
            CapDomeShape().fill(look.trim.gradient)
                .overlay(CapDomeShape().stroke(outline, lineWidth: line))
                .frame(width: 50 * u, height: 24 * u)
                .position(x: 40 * u, y: 14 * u)
            ForEach([-1.0, 0.0, 1.0], id: \.self) { side in
                Capsule().fill(look.main.opacity(0.55)).frame(width: 2.2 * u, height: 16 * u)
                    .position(x: (40 + side * 10) * u, y: 13 * u)
            }
        }
    }
}

// MARK: - Shapes

/// A chunky footy boot.
struct BootShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + r.width * 0.15, y: r.minY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.55, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY * 0.75), control: CGPoint(x: r.maxX, y: r.minY + r.height * 0.15))
        p.addQuadCurve(to: CGPoint(x: r.maxX - r.width * 0.08, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + r.width * 0.08, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.15, y: r.minY), control: CGPoint(x: r.minX - r.width * 0.05, y: r.maxY * 0.4))
        p.closeSubpath()
        return p
    }
}

/// Shoulders a little wider than the waist, with rounded corners.
struct TorsoShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let inset = r.width * 0.06
        p.move(to: CGPoint(x: r.minX + r.width * 0.25, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - r.width * 0.25, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.25), control: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - inset, y: r.maxY - r.height * 0.08))
        p.addQuadCurve(to: CGPoint(x: r.maxX - inset - r.width * 0.08, y: r.maxY), control: CGPoint(x: r.maxX - inset, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + inset + r.width * 0.08, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.minX + inset, y: r.maxY - r.height * 0.08), control: CGPoint(x: r.minX + inset, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.25))
        p.addQuadCurve(to: CGPoint(x: r.minX + r.width * 0.25, y: r.minY), control: CGPoint(x: r.minX, y: r.minY))
        p.closeSubpath()
        return p
    }
}

/// Short sides, a messy top with a few tufts, and a fringe sweeping to one side.
struct TousledHairShape: Shape {
    /// How tall the tufts are: 0 is smooth, 1 is messy, 2 is spiky.
    var spikes: CGFloat = 1

    func path(in r: CGRect) -> Path {
        var p = Path()
        let w = r.width, h = r.height
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * w, y: r.minY + y * h) }
        let tuft = 0.1 * spikes
        p.move(to: pt(0.04, 0.92))
        p.addQuadCurve(to: pt(0.12, 0.32), control: pt(0.0, 0.5))
        // Tufts across the top
        p.addLine(to: pt(0.18, 0.22 - tuft))
        p.addLine(to: pt(0.27, 0.18))
        p.addLine(to: pt(0.36, 0.06 - tuft))
        p.addLine(to: pt(0.45, 0.12))
        p.addLine(to: pt(0.55, 0.0 - tuft))
        p.addLine(to: pt(0.63, 0.1))
        p.addLine(to: pt(0.74, 0.08 - tuft))
        p.addLine(to: pt(0.8, 0.22))
        p.addLine(to: pt(0.9, 0.24 - tuft * 0.6))
        p.addQuadCurve(to: pt(0.96, 0.92), control: pt(1.02, 0.5))
        // Down the right side, then the fringe sweeping left
        p.addQuadCurve(to: pt(0.82, 0.62), control: pt(0.9, 0.62))
        p.addQuadCurve(to: pt(0.5, 0.66), control: pt(0.66, 0.56))
        p.addQuadCurve(to: pt(0.3, 0.86), control: pt(0.36, 0.7))
        p.addQuadCurve(to: pt(0.2, 0.62), control: pt(0.24, 0.66))
        p.addQuadCurve(to: pt(0.04, 0.92), control: pt(0.1, 0.62))
        p.closeSubpath()
        return p
    }
}

/// A few strands drawn on the hair, for texture.
struct HairStrandsShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: r.minX + x * r.width, y: r.minY + y * r.height) }
        p.move(to: pt(0.36, 0.2)); p.addQuadCurve(to: pt(0.32, 0.5), control: pt(0.3, 0.3))
        p.move(to: pt(0.55, 0.12)); p.addQuadCurve(to: pt(0.52, 0.45), control: pt(0.5, 0.25))
        p.move(to: pt(0.72, 0.18)); p.addQuadCurve(to: pt(0.74, 0.45), control: pt(0.7, 0.3))
        return p
    }
}

struct CapDomeShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.maxY),
                   control1: CGPoint(x: r.minX, y: r.minY - r.height * 0.25),
                   control2: CGPoint(x: r.maxX, y: r.minY - r.height * 0.25))
        p.closeSubpath()
        return p
    }
}

struct NoseShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.maxY + r.height * 0.6))
        return p
    }
}

/// A closed smile, higher on the right: cheeky.
struct CheekyGrinShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.45))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY), control: CGPoint(x: r.midX * 0.9, y: r.maxY + r.height * 0.6))
        return p
    }
}

/// A big open grin for cheering.
struct OpenGrinShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY), control: CGPoint(x: r.midX, y: r.maxY * 1.6))
        p.closeSubpath()
        return p
    }
}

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

/// The V-shaped yoke at the neck of an AFL guernsey.
struct VYokeShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY * 0.5))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY * 0.5))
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

// MARK: - A stadium to stand in

/// A small stadium: sky, a crowd in the stands and striped grass.
struct StadiumBackdrop: View {
    var crowdFill: Double = 0.6
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .top) {
                LinearGradient(colors: [Color(red: 0.55, green: 0.8, blue: 1.0), Color(red: 0.85, green: 0.94, blue: 1.0)],
                               startPoint: .top, endPoint: .bottom)
                // Stands with a crowd
                VStack(spacing: 0) {
                    Spacer().frame(height: h * 0.14)
                    ZStack {
                        Rectangle().fill(Color(white: 0.35))
                        CrowdDots(fill: crowdFill, colours: [palette.primary, palette.secondary, palette.highlight, .white])
                    }
                    .frame(height: h * 0.3)
                    Rectangle().fill(palette.primary).frame(height: h * 0.025)
                    // Grass
                    ZStack {
                        LinearGradient(colors: [Color(red: 0.3, green: 0.68, blue: 0.3), Color(red: 0.22, green: 0.55, blue: 0.22)],
                                       startPoint: .top, endPoint: .bottom)
                        HStack(spacing: 0) {
                            ForEach(0..<8, id: \.self) { i in
                                Rectangle().fill(i % 2 == 0 ? Color.white.opacity(0.06) : .clear)
                            }
                        }
                        Rectangle().fill(.white.opacity(0.7)).frame(height: 2).offset(y: -h * 0.12)
                    }
                }
            }
            .frame(width: w, height: h)
        }
        .accessibilityHidden(true)
    }
}

/// Little heads in the stands. `fill` is how full the crowd is, from 0 to 1.
struct CrowdDots: View {
    var fill: Double
    var colours: [Color]

    var body: some View {
        Canvas { ctx, size in
            let rows = 5
            let cols = Int(size.width / 9)
            for r in 0..<rows {
                for c in 0..<cols {
                    let seed = (r * 131 + c * 37) % 100
                    guard Double(seed) / 100 < fill else { continue }
                    let x = CGFloat(c) * 9 + (r % 2 == 0 ? 4 : 0) + 3
                    let y = CGFloat(r) * size.height / CGFloat(rows) + 5
                    let colour = colours[(r + c) % colours.count]
                    ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 5, height: 5)), with: .color(colour.opacity(0.9)))
                }
            }
        }
    }
}

// MARK: - The player everywhere

/// Shows the child's own player (or the starting player until they make one).
struct PlayerFigure: View {
    var mood: Mood = .idle
    var size: CGFloat = 110
    var levelIcon: String? = nil
    @EnvironmentObject private var store: MissionStore

    enum Mood: Equatable {
        case idle, wave, cheer, kick, dance, sleepy, highFive, dive
    }

    var body: some View {
        PlayerAvatarView(look: (store.settings.avatar ?? PlayerLook()).wearingOnlyUnlocked(starsEarned: store.starsEarned),
                         size: size, pose: pose)
    }

    private var pose: PlayerAvatarView.Pose {
        switch mood {
        case .idle, .sleepy: return .idle
        case .wave: return .wave
        case .cheer: return .cheer
        case .kick: return .kick
        case .dance: return .dance
        case .highFive: return .highFive
        case .dive: return .dive
        }
    }
}

/// A unicorn horn.
struct HornShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
