import SwiftUI

// MARK: - Game-style players and their wardrobe

/// The three ready-made players in the bold game style. They share one
/// puppet body, so every pose and every outfit works for all of them.
enum GameCharacter: String, Codable, CaseIterable, Identifiable {
    case boy, girl, neutral
    var id: String { rawValue }

    var label: String {
        switch self {
        case .boy: return "Messy hair"
        case .girl: return "Ponytail"
        case .neutral: return "Cap kid"
        }
    }

    var skin: Color {
        switch self {
        case .boy: return Color(hex: 0xFFC896)
        case .girl: return Color(hex: 0xF6BE90)
        case .neutral: return Color(hex: 0xC98A5C)
        }
    }
    var skinShade: Color {
        switch self {
        case .boy: return Color(hex: 0xF0A877)
        case .girl: return Color(hex: 0xE39E6E)
        case .neutral: return Color(hex: 0xAD6F44)
        }
    }
    var hair: Color {
        switch self {
        case .boy: return Color(hex: 0x6A3A1C)
        case .girl: return Color(hex: 0xA4441C)
        case .neutral: return Color(hex: 0x2B1D18)
        }
    }
    var hairLight: Color {
        switch self {
        case .boy: return Color(hex: 0x8F552C)
        case .girl: return Color(hex: 0xC9622F)
        case .neutral: return Color(hex: 0x4A3328)
        }
    }
    var iris: Color {
        switch self {
        case .boy: return Color(hex: 0x5A3A22)
        case .girl: return Color(hex: 0x3F6E3A)
        case .neutral: return Color(hex: 0x3A2618)
        }
    }

    /// The hat each one starts in. The cap kid starts in their cap.
    var startingHat: GameHat { self == .neutral ? .cap : .none }
}

/// What the player wears on top (the shorts or trousers come with it).
enum GameTop: String, Codable, CaseIterable, Identifiable {
    case kitBlue, kitRed, kitGreen, kitNavy, kitOrange, school, pyjamas, raincoat
    var id: String { rawValue }

    var label: String {
        switch self {
        case .kitBlue: return "Blue and gold kit"
        case .kitRed: return "Red hoops kit"
        case .kitGreen: return "Green stripes kit"
        case .kitNavy: return "Navy and sky kit"
        case .kitOrange: return "Orange hoops kit"
        case .school: return "School uniform"
        case .pyjamas: return "Pyjamas"
        case .raincoat: return "Rain jacket"
        }
    }

    /// Stars earned needed, only when a grown-up switches on "Unlock outfits with stars".
    var stars: Int {
        switch self {
        case .kitBlue, .school: return 0
        case .kitRed: return 5
        case .kitGreen: return 10
        case .kitNavy: return 15
        case .kitOrange: return 20
        case .pyjamas: return 25
        case .raincoat: return 35
        }
    }

    enum Pattern { case band, hoops, stripes, school, pyjamas, raincoat }

    var pattern: Pattern {
        switch self {
        case .kitBlue, .kitNavy: return .band
        case .kitRed, .kitOrange: return .hoops
        case .kitGreen: return .stripes
        case .school: return .school
        case .pyjamas: return .pyjamas
        case .raincoat: return .raincoat
        }
    }

    var main: Color {
        switch self {
        case .kitBlue: return Color(hex: 0x2E7BFF)
        case .kitRed: return Color(hex: 0xE8362E)
        case .kitGreen: return Color(hex: 0x1FA34A)
        case .kitNavy: return Color(hex: 0x1C2B66)
        case .kitOrange: return Color(hex: 0xFF8A1F)
        case .school: return Color(hex: 0xEAF3FF)
        case .pyjamas: return Color(hex: 0xB79CFF)
        case .raincoat: return Color(hex: 0xFFD21F)
        }
    }
    var shade: Color {
        switch self {
        case .kitBlue: return Color(hex: 0x1F5FD6)
        case .kitRed: return Color(hex: 0xC22721)
        case .kitGreen: return Color(hex: 0x178A3D)
        case .kitNavy: return Color(hex: 0x141F4D)
        case .kitOrange: return Color(hex: 0xE07210)
        case .school: return Color(hex: 0xCFE0F5)
        case .pyjamas: return Color(hex: 0x9C7FF0)
        case .raincoat: return Color(hex: 0xF2B705)
        }
    }
    var trim: Color {
        switch self {
        case .kitBlue: return Color(hex: 0xFFD21F)
        case .kitRed: return .white
        case .kitGreen: return Color(hex: 0xFFD21F)
        case .kitNavy: return Color(hex: 0x6EC1FF)
        case .kitOrange: return Color(hex: 0x2B2B36)
        case .school: return Color(hex: 0x1C2B66)
        case .pyjamas: return Color(hex: 0xFFE066)
        case .raincoat: return Color(hex: 0x1C2B66)
        }
    }
    var bottoms: Color {
        switch self {
        case .kitBlue, .kitNavy, .raincoat: return Color(hex: 0x1C2B66)
        case .kitRed, .kitGreen: return .white
        case .kitOrange: return Color(hex: 0x2B2B36)
        case .school: return Color(hex: 0x8A8F9C)
        case .pyjamas: return Color(hex: 0xB79CFF)
        }
    }
    var longSleeves: Bool { self == .pyjamas || self == .raincoat }
    var longTrousers: Bool { self == .pyjamas }
}

enum GameHat: String, Codable, CaseIterable, Identifiable {
    case none, cap, beanie
    var id: String { rawValue }
    var label: String {
        switch self {
        case .none: return "No hat"
        case .cap: return "Cap"
        case .beanie: return "Beanie"
        }
    }
    var stars: Int { self == .beanie ? 10 : 0 }
}

/// Everything a game-style player can wear.
struct GameOutfit: Codable, Hashable {
    var top: GameTop = .kitBlue
    var hat: GameHat = .none
    var cape = false

    static let capeStars = 50

    init(top: GameTop = .kitBlue, hat: GameHat = .none, cape: Bool = false) {
        self.top = top
        self.hat = hat
        self.cape = cape
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        top = (try? c.decodeIfPresent(GameTop.self, forKey: .top)) ?? .kitBlue
        hat = (try? c.decodeIfPresent(GameHat.self, forKey: .hat)) ?? .none
        cape = (try? c.decodeIfPresent(Bool.self, forKey: .cape)) ?? false
    }
}

// MARK: - Drawing

/// A game-style kid, drawn in code from the same puppet parts as the art in
/// the characters folder (a 400 by 640 canvas). Arms and legs swing from
/// the shoulders and hips, so it can wave, cheer, kick, dance and spin.
struct GameKidView: View {
    enum Pose: Equatable { case idle, wave, cheer, kick, dance, highFive, dive }

    let character: GameCharacter
    var outfit = GameOutfit()
    var size: CGFloat = 160
    var pose: Pose = .idle
    /// Small previews, like wardrobe tiles, stand still to save battery.
    var animated = true

    @Environment(\.effects) private var effects
    @Environment(\.scenePhase) private var scenePhase

    private var moves: Bool { animated && (pose == .idle ? effects.ambientMotion : effects.animates) }
    private var frameInterval: Double { pose == .idle ? 1.0 / 12.0 : 1.0 / 30.0 }

    var body: some View {
        TimelineView(.animation(minimumInterval: frameInterval, paused: !moves || scenePhase != .active)) { context in
            let t = moves ? context.date.timeIntervalSinceReferenceDate : 0
            Canvas { ctx, canvas in
                let scale = canvas.height / 640
                ctx.translateBy(x: (canvas.width - 400 * scale) / 2, y: 0)
                ctx.scaleBy(x: scale, y: scale)
                GameKidArt(character: character, outfit: outfit, motion: GameKidMotion(pose: pose, t: t)).draw(&ctx)
            }
        }
        .frame(width: size * 0.8, height: size)
    }
}

/// Where the arms, legs and body are at one moment.
struct GameKidMotion {
    var hop: CGFloat = 0          // up is negative
    var sway: Double = 0          // degrees, around the feet
    var leftArm: Double = 4       // degrees out from hanging down
    var rightArm: Double = 4
    var leftLeg: Double = 0
    var rightLeg: Double = 0
    var blink = false

    init() {}

    init(pose: GameKidView.Pose, t: Double) {
        func wave(_ period: Double, _ phase: Double = 0) -> Double { sin((t / period + phase) * 2 * .pi) }
        blink = t > 0 && (t.truncatingRemainder(dividingBy: 3.6)) < 0.12
        switch pose {
        case .idle:
            hop = CGFloat(wave(1.6)) * 3
            leftArm = 5 + wave(1.6) * 3
            rightArm = 5 + wave(1.6) * 3
        case .wave:
            hop = CGFloat(wave(1.2)) * 3
            leftArm = 6
            rightArm = 150 + wave(0.5) * 18
        case .cheer:
            hop = -CGFloat(abs(wave(0.9))) * 30
            leftArm = 150 + wave(0.45) * 12
            rightArm = 150 + wave(0.45) * 12
            leftLeg = 6
            rightLeg = 6
        case .kick:
            leftArm = 40
            rightArm = 28
            rightLeg = 25 + (wave(1.1) + 1) * 20
        case .dance:
            hop = -CGFloat(abs(wave(0.7))) * 12
            sway = wave(1.4) * 6
            leftArm = 100 + wave(0.7) * 40
            rightArm = 100 - wave(0.7, 0.5) * 40
            leftLeg = wave(0.7) * 10
            rightLeg = -wave(0.7) * 10
        case .highFive:
            // One hand up high for a high five, with a little bounce.
            hop = -CGFloat(abs(wave(0.8))) * 14
            leftArm = 10
            rightArm = 168 + wave(0.6) * 6
            sway = wave(1.6) * 2
        case .dive:
            // A diving try: lean forward, both arms reaching out, legs kicked back.
            hop = -CGFloat(abs(wave(1.0))) * 22
            sway = -40 + wave(1.0) * 4
            leftArm = 150
            rightArm = 150
            leftLeg = -18
            rightLeg = -26
        }
    }
}

/// The drawing itself, part by part, in the canvas's 400 by 640 space.
struct GameKidArt {
    let character: GameCharacter
    let outfit: GameOutfit
    var motion = GameKidMotion()

    private var ink: Color { Color(hex: 0x26150F) }
    private var lineWidth: CGFloat { 8 }

    func draw(_ ctx: inout GraphicsContext) {
        // The shadow stays on the ground; everything else hops and sways.
        let shadowScale = 1 - min(0.3, abs(Double(motion.hop)) / 100)
        ctx.fill(Path(ellipseIn: CGRect(x: 200 - 96 * shadowScale, y: 582, width: 192 * shadowScale, height: 28)),
                 with: .color(.black.opacity(0.16)))

        var body = ctx
        body.translateBy(x: 200, y: 590)
        body.rotate(by: .degrees(motion.sway))
        body.translateBy(x: -200, y: -590 + motion.hop)

        if outfit.cape { cape(&body) }
        leg(&body, left: true)
        leg(&body, left: false)
        bottoms(&body)
        torso(&body)
        arm(&body, left: true)
        arm(&body, left: false)
        fill(&body, "M184 296 L216 296 L216 330 L184 330 Z", character.skinShade, rounded: true)
        head(&body)
    }

    // MARK: Parts

    private func cape(_ ctx: inout GraphicsContext) {
        let red = Color(hex: 0xE8362E)
        let p = SVGPath.path("M152 334 Q200 324 248 334 L304 520 Q200 544 96 520 Z")
        ctx.fill(p, with: .color(red))
        ctx.fill(SVGPath.path("M200 340 L232 338 L276 524 Q236 534 204 536 Z"), with: .color(Color(hex: 0xC22721)))
        ctx.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
    }

    private func leg(_ ctx: inout GraphicsContext, left: Bool) {
        let x: CGFloat = left ? 172 : 228
        var c = ctx
        c.translateBy(x: x, y: 478)
        c.rotate(by: .degrees(left ? motion.leftLeg : -motion.rightLeg))
        c.translateBy(x: -x, y: -478)
        let top = outfit.top
        if top.longTrousers {
            tube(&c, "M\(x) 474 L\(x) 536", 36, top.bottoms)
        } else {
            tube(&c, "M\(x) 478 L\(x) 528", 30, character.skin)
            tube(&c, "M\(x) 520 L\(x) 548", 34, .white)
            c.fill(Path(CGRect(x: x - 17, y: 524, width: 34, height: 7)), with: .color(top.trimForSocks))
        }
        // The shoe.
        let s: CGFloat = left ? -1 : 1
        let toe = x + s * 34, heel = x - s * 18
        let d = "M\(heel) 548 Q\(heel) 540 \(x) 540 Q\(x + s * 20) 540 \(x + s * 26) 552 " +
            "Q\(toe + s * 6) 558 \(toe + s * 6) 574 Q\(toe + s * 6) 588 \(toe - s * 6) 588 L\(heel) 588 Q\(heel - s * 6) 588 \(heel - s * 6) 578 Z"
        fill(&c, d, Color(hex: 0xFF5A36))
        c.stroke(SVGPath.path("M\(heel - s * 2) 578 L\(toe + s * 2) 578"), with: .color(.white),
                 style: StrokeStyle(lineWidth: 7, lineCap: .round))
        c.fill(Path(ellipseIn: CGRect(x: x + s * 6 - 4, y: 548, width: 8, height: 8)), with: .color(.white))
    }

    private func bottoms(_ ctx: inout GraphicsContext) {
        let top = outfit.top
        let d = top.longTrousers
            ? "M142 436 H258 L262 484 L240 486 L200 466 L160 486 L138 484 Z"
            : "M142 436 H258 L266 486 Q236 494 208 490 L200 466 L192 490 Q164 494 134 486 Z"
        fill(&ctx, d, top.bottoms)
        if top.pattern != .school && top.pattern != .pyjamas {
            let stripe = top.bottoms == .white ? top.main : Color(hex: 0xFFD21F)
            for line in ["M244 446 L250 484", "M156 446 L150 484"] {
                ctx.stroke(SVGPath.path(line), with: .color(stripe), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            }
        }
    }

    private func torso(_ ctx: inout GraphicsContext) {
        let top = outfit.top
        let shape = top == .raincoat
            ? SVGPath.path("M150 330 Q200 318 250 330 L268 352 L268 472 Q200 486 132 472 L132 352 Z")
            : SVGPath.path("M150 330 Q200 318 250 330 L268 352 L260 440 Q200 452 140 440 L132 352 Z")
        ctx.fill(shape, with: .color(top.main))
        var inside = ctx
        inside.clip(to: shape)
        switch top.pattern {
        case .band:
            inside.fill(Path(CGRect(x: 130, y: 378, width: 140, height: 20)), with: .color(top.trim))
        case .hoops:
            for y in [362.0, 398.0] {
                inside.fill(Path(CGRect(x: 130, y: y, width: 140, height: 16)), with: .color(top.trim))
            }
        case .stripes:
            for x in stride(from: 150.0, through: 250.0, by: 32.0) {
                inside.fill(Path(CGRect(x: x, y: 320, width: 14, height: 140)), with: .color(top.trim))
            }
        case .school:
            inside.fill(Path(roundedRect: CGRect(x: 222, y: 372, width: 26, height: 24), cornerRadius: 4), with: .color(top.shade))
        case .pyjamas:
            for (x, y) in [(158.0, 372.0), (230.0, 360.0), (188.0, 414.0), (244.0, 420.0), (150.0, 428.0)] {
                inside.fill(GameKidArt.star(center: CGPoint(x: x, y: y), radius: 9), with: .color(top.trim))
            }
            for y in [362.0, 388.0, 414.0] {
                inside.fill(Path(ellipseIn: CGRect(x: 196, y: y, width: 8, height: 8)), with: .color(.white))
            }
        case .raincoat:
            inside.stroke(SVGPath.path("M200 336 L200 478"), with: .color(top.trim), style: StrokeStyle(lineWidth: 5))
            for x in [146.0, 214.0] {
                inside.fill(Path(roundedRect: CGRect(x: x, y: 420, width: 40, height: 8), cornerRadius: 3), with: .color(top.shade))
            }
        }
        // Shading down the right side.
        inside.fill(SVGPath.path("M222 330 L262 346 L262 480 Q240 486 224 488 Z"), with: .color(top.shade.opacity(top.pattern == .school ? 0.6 : 0.55)))

        // Collar.
        switch top.pattern {
        case .school:
            fill(&ctx, "M176 326 L200 350 L188 362 L168 336 Z", .white)
            fill(&ctx, "M224 326 L200 350 L212 362 L232 336 Z", .white)
        case .raincoat:
            fill(&ctx, "M168 330 Q200 344 232 330 L236 346 Q200 362 164 346 Z", top.shade)
        default:
            ctx.stroke(SVGPath.path("M180 326 L200 350 L220 326"), with: .color(top == .kitRed ? Color(hex: 0x26150F) : .white),
                       style: StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round))
        }
        ctx.stroke(shape, with: .color(ink), style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
    }

    private func arm(_ ctx: inout GraphicsContext, left: Bool) {
        let top = outfit.top
        let sx: CGFloat = left ? 150 : 250
        var c = ctx
        c.translateBy(x: sx, y: 352)
        c.rotate(by: .degrees(left ? motion.leftArm - 5 : -(motion.rightArm - 5)))
        c.translateBy(x: -sx, y: -352)
        let upper = left ? "M150 352 Q130 374 124 400" : "M250 352 Q270 374 276 400"
        let lower = left ? "M124 400 Q118 424 120 446" : "M276 400 Q282 424 280 446"
        let armColour = top.longSleeves ? top.main : character.skin
        tube(&c, upper, 26, armColour)
        tube(&c, lower, 24, armColour)
        if !top.longSleeves {
            tube(&c, left ? "M150 352 L141 364" : "M250 352 L259 364", 34, top.main)
        }
        let hx: CGFloat = left ? 120 : 280
        let hand = Path(ellipseIn: CGRect(x: hx - 22, y: 438, width: 44, height: 44))
        c.fill(hand, with: .color(character.skin))
        c.stroke(hand, with: .color(ink), lineWidth: lineWidth)
        c.stroke(SVGPath.path("M\(hx - 10) 466 Q\(hx) 472 \(hx + 10) 466"), with: .color(character.skinShade),
                 style: StrokeStyle(lineWidth: 5, lineCap: .round))
    }

    private func head(_ ctx: inout GraphicsContext) {
        let skin = character.skin, shade = character.skinShade
        if character == .girl { ponytail(&ctx) }
        for cx in [78.0, 322.0] {
            let ear = Path(ellipseIn: CGRect(x: cx - 22, y: 168, width: 44, height: 56))
            ctx.fill(ear, with: .color(skin))
            ctx.stroke(ear, with: .color(ink), lineWidth: lineWidth)
        }
        for d in ["M76 186 Q68 198 78 210", "M324 186 Q332 198 322 210"] {
            ctx.stroke(SVGPath.path(d), with: .color(shade), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        }
        let face = Path(ellipseIn: CGRect(x: 76, y: 74, width: 248, height: 232))
        ctx.fill(face, with: .color(skin))
        var inFace = ctx
        inFace.clip(to: face)
        inFace.fill(SVGPath.path("M96 244 Q200 316 304 244 Q290 292 200 302 Q110 292 96 244 Z"), with: .color(shade))
        ctx.stroke(face, with: .color(ink), lineWidth: lineWidth)
        for cx in [124.0, 276.0] {
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 22, y: 223, width: 44, height: 26)), with: .color(Color(hex: 0xFF8C8C).opacity(0.85)))
        }
        eye(&ctx, cx: 152, look: 3, side: -1)
        eye(&ctx, cx: 248, look: -3, side: 1)
        if character != .neutral || outfit.hat == .none {
            for d in ["M126 152 Q150 138 176 148", "M224 148 Q250 138 274 152"] {
                ctx.stroke(SVGPath.path(d), with: .color(character.hair), style: StrokeStyle(lineWidth: 10, lineCap: .round))
            }
        }
        ctx.stroke(SVGPath.path("M194 226 Q202 236 208 228"), with: .color(shade), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        // A big open grin.
        let mouth = SVGPath.path("M160 248 Q200 260 240 248 Q236 290 200 292 Q164 290 160 248 Z")
        ctx.fill(mouth, with: .color(Color(hex: 0x7A2430)))
        var inMouth = ctx
        inMouth.clip(to: mouth)
        inMouth.fill(SVGPath.path("M160 244 Q200 262 240 244 L240 262 Q200 270 160 262 Z"), with: .color(.white))
        inMouth.fill(SVGPath.path("M180 282 Q200 270 220 282 Q210 292 200 292 Q190 292 180 282 Z"), with: .color(Color(hex: 0xFF7A86)))
        ctx.stroke(mouth, with: .color(ink), style: StrokeStyle(lineWidth: 7, lineJoin: .round))
        hair(&ctx)
        hat(&ctx)
    }

    private func eye(_ ctx: inout GraphicsContext, cx: CGFloat, look: CGFloat, side: CGFloat) {
        if motion.blink {
            ctx.stroke(SVGPath.path("M\(cx - 24) 200 Q\(cx) 214 \(cx + 24) 200"), with: .color(ink),
                       style: StrokeStyle(lineWidth: 7, lineCap: .round))
            return
        }
        let white = Path(ellipseIn: CGRect(x: cx - 27, y: 163, width: 54, height: 66))
        ctx.fill(white, with: .color(.white))
        ctx.fill(Path(ellipseIn: CGRect(x: cx + look - 19, y: 183, width: 38, height: 38)), with: .color(character.iris))
        ctx.fill(Path(ellipseIn: CGRect(x: cx + look - 11, y: 192, width: 22, height: 22)), with: .color(ink))
        ctx.fill(Path(ellipseIn: CGRect(x: cx + look - 14, y: 187, width: 14, height: 14)), with: .color(.white))
        ctx.fill(Path(ellipseIn: CGRect(x: cx + look + 4, y: 207, width: 6, height: 6)), with: .color(.white))
        ctx.stroke(white, with: .color(ink), lineWidth: 7)
        if character == .girl {
            let ox = cx + side * 22
            for d in ["M\(ox) 174 L\(ox + side * 12) 164", "M\(ox + side * 4) 184 L\(ox + side * 17) 178"] {
                ctx.stroke(SVGPath.path(d), with: .color(ink), style: StrokeStyle(lineWidth: 6, lineCap: .round))
            }
        }
    }

    private func ponytail(_ ctx: inout GraphicsContext) {
        let swing = motion.hop < -4 ? 8.0 : 0
        var c = ctx
        c.translateBy(x: 290, y: 100)
        c.rotate(by: .degrees(swing))
        c.translateBy(x: -290, y: -100)
        fill(&c, "M282 90 C350 78 384 142 366 214 C358 248 336 266 318 258 C340 222 344 176 300 134 Z", character.hair)
        c.stroke(SVGPath.path("M330 120 Q356 160 348 214"), with: .color(character.hairLight),
                 style: StrokeStyle(lineWidth: 7, lineCap: .round))
    }

    private func hair(_ ctx: inout GraphicsContext) {
        let hatOn = outfit.hat != .none
        switch character {
        case .boy:
            fill(&ctx, "M78 196 C66 110 120 62 196 60 C230 46 262 52 280 70 C316 88 336 130 322 196 " +
                 "C314 170 302 154 288 146 C290 162 282 176 266 182 C266 160 256 146 240 140 " +
                 "C236 160 222 170 204 172 C210 154 206 142 196 136 C184 156 162 166 136 166 " +
                 "C148 152 150 142 144 132 C118 146 92 166 78 196 Z", character.hair)
            ctx.fill(SVGPath.path("M132 98 Q170 76 214 80 Q186 92 160 110 Z"), with: .color(character.hairLight))
            if !hatOn { fill(&ctx, "M206 62 Q214 34 240 34 Q226 46 228 62", character.hair) }
        case .girl:
            fill(&ctx, "M78 200 C64 104 124 58 200 58 C276 58 336 104 322 200 " +
                 "C316 172 306 150 292 136 C284 150 270 160 252 164 C258 148 256 134 248 124 " +
                 "C226 150 186 164 140 164 C158 152 168 138 170 124 C140 140 98 162 78 200 Z", character.hair)
            ctx.fill(SVGPath.path("M128 100 Q168 74 214 76 Q186 90 158 112 Z"), with: .color(character.hairLight))
            if !hatOn {
                var tie = ctx
                tie.translateBy(x: 299, y: 90)
                tie.rotate(by: .degrees(-24))
                let band = Path(roundedRect: CGRect(x: -15, y: -10, width: 30, height: 20), cornerRadius: 8)
                tie.fill(band, with: .color(Color(hex: 0xFFD21F)))
                tie.stroke(band, with: .color(ink), lineWidth: 6)
            }
        case .neutral:
            // Soft hair to the jaw on each side.
            fill(&ctx, "M84 150 Q64 206 86 252 Q104 258 114 240 Q102 200 118 158 Z", character.hair)
            fill(&ctx, "M316 150 Q336 206 314 252 Q296 258 286 240 Q298 200 282 158 Z", character.hair)
            if !hatOn {
                fill(&ctx, "M80 196 C70 100 130 64 200 64 C270 64 330 100 320 196 C312 168 300 152 284 146 " +
                     "Q262 160 236 150 Q212 164 190 152 Q166 164 140 150 Q110 156 96 172 Z", character.hair)
                ctx.fill(SVGPath.path("M134 98 Q170 80 212 82 Q186 94 160 112 Z"), with: .color(character.hairLight))
            }
        }
    }

    private func hat(_ ctx: inout GraphicsContext) {
        // The cap kid's cap is yellow and blue; other caps follow the kit.
        let capDome = character == .neutral ? Color(hex: 0xFFD21F) : outfit.top.main
        let capBrim = character == .neutral ? Color(hex: 0x2E7BFF) : outfit.top.trimForHat
        switch outfit.hat {
        case .none:
            return
        case .cap:
            fill(&ctx, "M86 160 C86 64 314 64 314 160 Z", capDome)
            for d in ["M200 88 Q190 120 192 152", "M146 98 Q136 124 138 152"] {
                ctx.stroke(SVGPath.path(d), with: .color(ink.opacity(0.3)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            }
            let button = Path(ellipseIn: CGRect(x: 191, y: 77, width: 18, height: 18))
            ctx.fill(button, with: .color(capBrim))
            ctx.stroke(button, with: .color(ink), lineWidth: 6)
            fill(&ctx, "M80 156 Q200 122 320 156 Q332 178 308 178 Q200 142 92 178 Q68 178 80 156 Z", capBrim)
        case .beanie:
            fill(&ctx, "M84 156 C84 52 316 52 316 156 Z", outfit.top.main)
            for x in stride(from: 112.0, through: 288.0, by: 22.0) {
                ctx.stroke(SVGPath.path("M\(x) 136 L\(x) 162"), with: .color(ink.opacity(0.18)), style: StrokeStyle(lineWidth: 4))
            }
            let band = Path(roundedRect: CGRect(x: 78, y: 132, width: 244, height: 32), cornerRadius: 16)
            ctx.fill(band, with: .color(outfit.top.trimForHat))
            ctx.stroke(band, with: .color(ink), lineWidth: lineWidth)
            let pom = Path(ellipseIn: CGRect(x: 182, y: 36, width: 36, height: 36))
            ctx.fill(pom, with: .color(outfit.top.trimForHat))
            ctx.stroke(pom, with: .color(ink), lineWidth: lineWidth)
        }
    }

    // MARK: Helpers

    private func tube(_ ctx: inout GraphicsContext, _ d: String, _ width: CGFloat, _ colour: Color) {
        let p = SVGPath.path(d)
        ctx.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: width + 2 * lineWidth, lineCap: .round, lineJoin: .round))
        ctx.stroke(p, with: .color(colour), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }

    private func fill(_ ctx: inout GraphicsContext, _ d: String, _ colour: Color, rounded: Bool = false) {
        let p = SVGPath.path(d)
        ctx.fill(p, with: .color(colour))
        ctx.stroke(p, with: .color(ink), style: StrokeStyle(lineWidth: lineWidth, lineJoin: .round))
    }

    static func star(center c: CGPoint, radius r: CGFloat) -> Path {
        var p = Path()
        for i in 0..<10 {
            let a = Double(i) * .pi / 5 - .pi / 2
            let rr = i.isMultiple(of: 2) ? r : r * 0.45
            let pt = CGPoint(x: c.x + CGFloat(cos(a)) * rr, y: c.y + CGFloat(sin(a)) * rr)
            if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
        }
        p.closeSubpath()
        return p
    }
}

private extension GameTop {
    /// The band on the socks.
    var trimForSocks: Color { self == .school || self == .pyjamas ? Color(hex: 0x2E7BFF) : (main == .white ? trim : main) }
    /// Brim, beanie band and pom colour.
    var trimForHat: Color { self == .kitOrange ? Color(hex: 0x2B2B36) : (self == .school ? Color(hex: 0x1C2B66) : trim) }
}

// MARK: - A tiny SVG path reader

/// Reads the simple path strings used by the character art (M, L, H, V, Q, C
/// and Z, absolute coordinates only) and keeps each one once read.
enum SVGPath {
    private static var cache: [String: Path] = [:]
    private static let lock = NSLock()

    static func path(_ d: String) -> Path {
        lock.lock()
        defer { lock.unlock() }
        if let hit = cache[d] { return hit }
        let p = parse(d)
        if cache.count > 400 { cache.removeAll() }
        cache[d] = p
        return p
    }

    static func parse(_ d: String) -> Path {
        var tokens: [String] = []
        var number = ""
        func flush() { if !number.isEmpty { tokens.append(number); number = "" } }
        for ch in d {
            if ch.isLetter {
                flush()
                tokens.append(String(ch))
            } else if ch == " " || ch == "," {
                flush()
            } else if ch == "-" && !number.isEmpty {
                flush()
                number = "-"
            } else {
                number.append(ch)
            }
        }
        flush()

        var p = Path()
        var i = 0
        var command = "M"
        var current = CGPoint.zero
        func num() -> CGFloat {
            defer { i += 1 }
            return i < tokens.count ? CGFloat(Double(tokens[i]) ?? 0) : 0
        }
        func point() -> CGPoint { let x = num(); let y = num(); return CGPoint(x: x, y: y) }
        while i < tokens.count {
            if let first = tokens[i].first, first.isLetter {
                command = tokens[i]
                i += 1
                if command == "Z" || command == "z" { p.closeSubpath(); continue }
            }
            switch command {
            case "M":
                current = point()
                p.move(to: current)
                command = "L"
            case "L":
                current = point()
                p.addLine(to: current)
            case "H":
                current = CGPoint(x: num(), y: current.y)
                p.addLine(to: current)
            case "V":
                current = CGPoint(x: current.x, y: num())
                p.addLine(to: current)
            case "Q":
                let c = point()
                current = point()
                p.addQuadCurve(to: current, control: c)
            case "C":
                let c1 = point(), c2 = point()
                current = point()
                p.addCurve(to: current, control1: c1, control2: c2)
            default:
                i += 1
            }
        }
        return p
    }
}

extension Color {
    /// A colour from a hex number such as 0xFFD21F.
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}
