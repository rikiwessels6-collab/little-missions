import SwiftUI

// Little drawn scenes for job timers: a smiling tooth being brushed, soapy
// hands being washed, a shirt going on, a shoe getting its laces tied.
// All drawn in code (original art, no logos), in one Canvas each, so a
// scene is a single cheap layer. They only move while the timer runs and
// effects are on Full; otherwise they show one finished, still frame.

/// Easing curves, so motion speeds up and settles like real movement.
enum Ease {
    static func clamp(_ x: Double) -> Double { min(max(x, 0), 1) }
    /// Slow start, slow finish.
    static func smooth(_ x: Double) -> Double { let c = clamp(x); return c * c * (3 - 2 * c) }
    /// Overshoots a little, then settles (a springy landing).
    static func outBack(_ x: Double) -> Double {
        let c1 = 1.70158, c3 = c1 + 1
        let p = clamp(x) - 1
        return 1 + c3 * p * p * p + c1 * p * p
    }
    /// 0 to 1 across a window of a loop, eased.
    static func window(_ p: Double, from a: Double, to b: Double) -> Double { smooth((p - a) / (b - a)) }
    /// A loop position from 0 to 1.
    static func loop(_ t: Double, period: Double) -> Double {
        let r = t.truncatingRemainder(dividingBy: period)
        return (r < 0 ? r + period : r) / period
    }
}

/// Shared drawing bits: faces, sparkles, bubbles, shadows.
enum SceneArt {
    static let skin = Color(red: 0.98, green: 0.81, blue: 0.66)
    static let skinLine = Color(red: 0.83, green: 0.58, blue: 0.45)
    static let ink = Color(red: 0.16, green: 0.16, blue: 0.22)
    static let foamLine = Color(red: 0.62, green: 0.80, blue: 0.95)

    static func shadow(_ ctx: inout GraphicsContext, x: CGFloat, y: CGFloat, width: CGFloat, opacity: Double = 0.14) {
        ctx.fill(Path(ellipseIn: CGRect(x: x - width / 2, y: y - width * 0.08, width: width, height: width * 0.16)),
                 with: .color(.black.opacity(opacity)))
    }

    /// Two eyes with shine, rosy cheeks and a smile. `blink` 0 open, 1 shut; `joy` curves the eyes into smiles.
    static func face(_ ctx: inout GraphicsContext, center c: CGPoint, scale s: CGFloat, blink: Double, joy: Double) {
        let eyeDX = 7 * s, eyeY = c.y - 2 * s
        for dx in [-eyeDX, eyeDX] {
            let ex = c.x + dx
            if joy > 0.5 {
                var arc = Path()
                arc.move(to: CGPoint(x: ex - 3.2 * s, y: eyeY + 1 * s))
                arc.addQuadCurve(to: CGPoint(x: ex + 3.2 * s, y: eyeY + 1 * s), control: CGPoint(x: ex, y: eyeY - 3.5 * s))
                ctx.stroke(arc, with: .color(ink), style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round))
            } else {
                let h = CGFloat(max(0.6, 7.5 * (1 - blink))) * s
                ctx.fill(Path(ellipseIn: CGRect(x: ex - 2.8 * s, y: eyeY - h / 2, width: 5.6 * s, height: h)), with: .color(ink))
                if blink < 0.5 {
                    ctx.fill(Path(ellipseIn: CGRect(x: ex - 1.2 * s, y: eyeY - h / 2 + 1.1 * s, width: 2 * s, height: 2 * s)),
                             with: .color(.white))
                }
            }
            ctx.fill(Path(ellipseIn: CGRect(x: ex - (dx < 0 ? 6.5 : 0.5) * s, y: c.y + 4 * s, width: 6 * s, height: 3.4 * s)),
                     with: .color(Color(red: 1, green: 0.55, blue: 0.6).opacity(0.45)))
        }
        var smile = Path()
        smile.move(to: CGPoint(x: c.x - 5 * s, y: c.y + 5 * s))
        smile.addQuadCurve(to: CGPoint(x: c.x + 5 * s, y: c.y + 5 * s), control: CGPoint(x: c.x, y: c.y + CGFloat(10 + 2 * joy) * s))
        ctx.stroke(smile, with: .color(ink), style: StrokeStyle(lineWidth: 2.2 * s, lineCap: .round))
    }

    /// A four-pointed twinkle.
    static func sparkle(_ ctx: inout GraphicsContext, at p: CGPoint, size r: CGFloat, color: Color = Color(red: 1, green: 0.84, blue: 0.2)) {
        guard r > 0.2 else { return }
        var star = Path()
        star.move(to: CGPoint(x: p.x, y: p.y - r))
        star.addQuadCurve(to: CGPoint(x: p.x + r, y: p.y), control: CGPoint(x: p.x + r * 0.18, y: p.y - r * 0.18))
        star.addQuadCurve(to: CGPoint(x: p.x, y: p.y + r), control: CGPoint(x: p.x + r * 0.18, y: p.y + r * 0.18))
        star.addQuadCurve(to: CGPoint(x: p.x - r, y: p.y), control: CGPoint(x: p.x - r * 0.18, y: p.y + r * 0.18))
        star.addQuadCurve(to: CGPoint(x: p.x, y: p.y - r), control: CGPoint(x: p.x - r * 0.18, y: p.y - r * 0.18))
        ctx.fill(star, with: .color(color))
    }

    static func bubble(_ ctx: inout GraphicsContext, at p: CGPoint, radius r: CGFloat, opacity: Double) {
        let rect = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
        ctx.fill(Path(ellipseIn: rect), with: .color(Color.cyan.opacity(0.12 * opacity)))
        ctx.stroke(Path(ellipseIn: rect), with: .color(foamLine.opacity(opacity)), lineWidth: max(0.8, r * 0.22))
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r * 0.45, y: p.y - r * 0.55, width: r * 0.4, height: r * 0.4)),
                 with: .color(.white.opacity(opacity)))
    }

    /// A soft clump of foam: overlapping white puffs that gently breathe.
    static func foam(_ ctx: inout GraphicsContext, around c: CGPoint, spread: CGFloat, puffs: Int, t: Double) {
        for i in 0..<puffs {
            let a = Double(i) * 2.399
            let wobble = sin(t * 3 + Double(i)) * 0.8
            let d = spread * CGFloat(0.35 + 0.65 * Double((i * 37) % 10) / 10)
            let p = CGPoint(x: c.x + CGFloat(cos(a)) * d, y: c.y + CGFloat(sin(a)) * d * 0.6)
            let r = spread * CGFloat(0.32 + 0.06 * Double(i % 3)) + CGFloat(wobble)
            let rect = CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)
            ctx.fill(Path(ellipseIn: rect), with: .color(.white))
            ctx.stroke(Path(ellipseIn: rect), with: .color(foamLine.opacity(0.55)), lineWidth: 1)
        }
    }

    /// Bubbles drifting up and fading, starting near `origin`.
    static func risingBubbles(_ ctx: inout GraphicsContext, from origin: CGPoint, count: Int, rise: CGFloat, t: Double) {
        for i in 0..<count {
            let p = Ease.loop(t * 0.55 + Double(i) / Double(count), period: 1)
            let x = origin.x + CGFloat(sin(Double(i) * 1.7 + p * 5)) * 10
            let y = origin.y - CGFloat(p) * rise
            bubble(&ctx, at: CGPoint(x: x, y: y), radius: CGFloat(1.8 + Double(i % 3) * 1.1), opacity: 1 - p)
        }
    }

    /// A blink every few seconds, quick like a real one.
    static func blink(_ t: Double, period: Double = 3.4) -> Double {
        let p = Ease.loop(t, period: period)
        return p > 0.94 ? sin((p - 0.94) / 0.06 * .pi) : 0
    }
}

/// The scene for a job, sized to fit a square of `size`.
struct JobSceneView: View {
    let motion: JobMotion
    let active: Bool
    let size: CGFloat
    /// For the screenshot check: draw this moment instead of the clock.
    var fixedTime: Double? = nil

    @Environment(\.effects) private var effects
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.palette) private var palette

    /// Scenes drawn by hand; other jobs use their picture with springy motion.
    static func hasScene(_ motion: JobMotion) -> Bool {
        switch motion {
        case .brushing, .washing, .dressing, .shoes: return true
        default: return false
        }
    }

    private var moving: Bool { fixedTime == nil && active && effects.ambientMotion && scenePhase == .active }

    /// A good-looking still moment for each scene (brush mid-scrub, shirt on, bow tied).
    private var stillTime: Double {
        switch motion {
        case .dressing: return 1.6
        case .shoes: return 2.0
        default: return 0.35
        }
    }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !moving)) { context in
            let t = fixedTime ?? (moving ? context.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 10_000) : stillTime)
            Canvas { ctx, canvasSize in
                let unit = min(canvasSize.width, canvasSize.height) / 100
                ctx.translateBy(x: (canvasSize.width - unit * 100) / 2, y: (canvasSize.height - unit * 100) / 2)
                ctx.scaleBy(x: unit, y: unit)
                switch motion {
                case .brushing: BrushingScene.draw(&ctx, t: t, accent: palette.primary)
                case .washing: WashingScene.draw(&ctx, t: t)
                case .dressing: DressingScene.draw(&ctx, t: t, shirt: palette.primary, stripe: palette.secondary)
                case .shoes: ShoeScene.draw(&ctx, t: t, colour: palette.primary, trim: palette.secondary)
                default: break
                }
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Brushing teeth

enum BrushingScene {
    static func toothPath() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 30, y: 32))
        p.addCurve(to: CGPoint(x: 50, y: 24), control1: CGPoint(x: 29, y: 19), control2: CGPoint(x: 42, y: 17))
        p.addCurve(to: CGPoint(x: 70, y: 32), control1: CGPoint(x: 58, y: 17), control2: CGPoint(x: 71, y: 19))
        p.addCurve(to: CGPoint(x: 63, y: 86), control1: CGPoint(x: 72, y: 52), control2: CGPoint(x: 69, y: 86))
        p.addCurve(to: CGPoint(x: 55, y: 64), control1: CGPoint(x: 58, y: 86), control2: CGPoint(x: 58, y: 65))
        p.addCurve(to: CGPoint(x: 45, y: 64), control1: CGPoint(x: 52, y: 62), control2: CGPoint(x: 48, y: 62))
        p.addCurve(to: CGPoint(x: 37, y: 86), control1: CGPoint(x: 42, y: 65), control2: CGPoint(x: 42, y: 86))
        p.addCurve(to: CGPoint(x: 30, y: 32), control1: CGPoint(x: 31, y: 86), control2: CGPoint(x: 28, y: 52))
        p.closeSubpath()
        return p
    }

    static func draw(_ ctx: inout GraphicsContext, t: Double, accent: Color) {
        let scrub = sin(t * 2 * .pi * 1.8)            // side to side
        let brushX = 50 + CGFloat(scrub) * 13
        let brushY = 56 + CGFloat(cos(t * 2 * .pi * 3.6)) * 1.6
        let shine = Ease.loop(t, period: 2.6)

        SceneArt.shadow(&ctx, x: 50, y: 92, width: 44)

        // The tooth leans into the scrub a little and squashes softly.
        var tooth = ctx
        tooth.translateBy(x: 50, y: 88)
        tooth.rotate(by: .degrees(scrub * 2.2))
        tooth.scaleBy(x: 1 + CGFloat(abs(scrub)) * 0.015, y: 1 - CGFloat(abs(scrub)) * 0.02)
        tooth.translateBy(x: -50, y: -88)
        let shape = toothPath()
        tooth.fill(shape, with: .linearGradient(Gradient(colors: [.white, Color(red: 0.88, green: 0.93, blue: 1.0)]),
                                                startPoint: CGPoint(x: 40, y: 22), endPoint: CGPoint(x: 62, y: 86)))
        tooth.stroke(shape, with: .color(Color(red: 0.66, green: 0.74, blue: 0.88)), lineWidth: 1.8)
        tooth.fill(Path(ellipseIn: CGRect(x: 34, y: 28, width: 9, height: 15)), with: .color(.white.opacity(0.9)))
        // Squints happily as the brush passes the middle.
        let joy = abs(scrub) < 0.25 ? 1.0 : 0.0
        SceneArt.face(&tooth, center: CGPoint(x: 50, y: 42), scale: 1, blink: SceneArt.blink(t), joy: joy)

        // Foam where the brush is, then the brush in front.
        SceneArt.foam(&ctx, around: CGPoint(x: brushX - 6, y: brushY - 3), spread: 7, puffs: 7, t: t)
        var brush = ctx
        brush.translateBy(x: brushX, y: brushY)
        brush.rotate(by: .degrees(-18 + scrub * 7))
        let handle = Path(roundedRect: CGRect(x: 4, y: -3.2, width: 44, height: 6.4), cornerRadius: 3.2)
        brush.fill(handle, with: .linearGradient(Gradient(colors: [accent.opacity(0.85), accent]),
                                                 startPoint: CGPoint(x: 4, y: -3), endPoint: CGPoint(x: 4, y: 3)))
        brush.fill(Path(roundedRect: CGRect(x: 10, y: -2.2, width: 30, height: 1.6), cornerRadius: 0.8),
                   with: .color(.white.opacity(0.45)))
        brush.fill(Path(roundedRect: CGRect(x: -13, y: -2.6, width: 20, height: 5.6), cornerRadius: 2.6),
                   with: .color(accent))
        for i in 0..<6 {
            let x = -11.5 + CGFloat(i) * 3
            let bristle = Path(roundedRect: CGRect(x: x, y: -10, width: 2.4, height: 7.6), cornerRadius: 1.1)
            brush.fill(bristle, with: .color(i % 2 == 0 ? .white : Color(red: 0.55, green: 0.85, blue: 1.0)))
            brush.stroke(bristle, with: .color(Color(red: 0.6, green: 0.75, blue: 0.9)), lineWidth: 0.5)
        }

        SceneArt.risingBubbles(&ctx, from: CGPoint(x: brushX - 4, y: brushY - 8), count: 6, rise: 40, t: t)

        // Twinkles at the top of the tooth: clean and shiny.
        for (i, spot) in [CGPoint(x: 29, y: 26), CGPoint(x: 72, y: 30), CGPoint(x: 66, y: 16)].enumerated() {
            let local = Ease.loop(shine + Double(i) * 0.33, period: 1)
            let pulse = local < 0.35 ? sin(local / 0.35 * .pi) : 0
            SceneArt.sparkle(&ctx, at: spot, size: CGFloat(pulse) * 6)
        }
    }
}

// MARK: - Washing hands

enum WashingScene {
    /// A cartoon hand: palm, four fingers and a thumb, pointing up.
    static func hand(_ ctx: inout GraphicsContext, mirrored: Bool) {
        var h = ctx
        if mirrored { h.scaleBy(x: -1, y: 1) }
        var shape = Path(roundedRect: CGRect(x: -10, y: -6, width: 20, height: 22), cornerRadius: 9)
        for (i, len) in [CGFloat(12), 14, 13.5, 11].enumerated() {
            shape.addPath(Path(roundedRect: CGRect(x: -9.6 + CGFloat(i) * 5, y: -6 - len, width: 4.6, height: len + 6), cornerRadius: 2.3))
        }
        let thumb = Path(roundedRect: CGRect(x: -4, y: -2.5, width: 14, height: 5.2), cornerRadius: 2.6)
            .applying(CGAffineTransform(rotationAngle: -0.7).concatenating(CGAffineTransform(translationX: 10, y: 5)))
        shape.addPath(thumb)
        h.fill(shape, with: .color(SceneArt.skin))
        h.stroke(shape, with: .color(SceneArt.skinLine), lineWidth: 1.2)
        h.fill(Path(ellipseIn: CGRect(x: -6, y: 2, width: 9, height: 7)), with: .color(.white.opacity(0.25)))
    }

    static func draw(_ ctx: inout GraphicsContext, t: Double) {
        let w = t * 2 * .pi * 1.5
        let dx = CGFloat(sin(w)) * 6, dy = CGFloat(cos(w)) * 3
        let handScale: CGFloat = 1.4

        // Basin and tap.
        let basin = Path(roundedRect: CGRect(x: 12, y: 78, width: 76, height: 16), cornerRadius: 8)
        ctx.fill(basin, with: .linearGradient(Gradient(colors: [Color(red: 0.9, green: 0.95, blue: 1), Color(red: 0.75, green: 0.84, blue: 0.95)]),
                                              startPoint: CGPoint(x: 0, y: 78), endPoint: CGPoint(x: 0, y: 94)))
        ctx.fill(Path(roundedRect: CGRect(x: 56, y: 2, width: 6, height: 12), cornerRadius: 2), with: .color(Color(white: 0.72)))
        ctx.fill(Path(roundedRect: CGRect(x: 44, y: 10, width: 18, height: 6), cornerRadius: 3), with: .color(Color(white: 0.78)))
        for i in 0..<3 {
            let p = Ease.loop(t * 1.3 + Double(i) / 3, period: 1)
            let y = 18 + CGFloat(Ease.smooth(p)) * 26
            var drop = Path()
            drop.move(to: CGPoint(x: 47, y: y - 3))
            drop.addQuadCurve(to: CGPoint(x: 47, y: y + 2.5), control: CGPoint(x: 51, y: y + 2.5))
            drop.addQuadCurve(to: CGPoint(x: 47, y: y - 3), control: CGPoint(x: 43, y: y + 2.5))
            ctx.fill(drop, with: .color(Color(red: 0.45, green: 0.72, blue: 1).opacity(1 - p * 0.6)))
        }

        // Two hands rubbing in circles, opposite ways.
        var left = ctx
        left.translateBy(x: 40 + dx, y: 66 + dy)
        left.rotate(by: .degrees(18 + Double(dy) * 1.5))
        left.scaleBy(x: handScale, y: handScale)
        hand(&left, mirrored: false)
        SceneArt.foam(&ctx, around: CGPoint(x: 50, y: 60), spread: 12, puffs: 10, t: t)
        var right = ctx
        right.translateBy(x: 60 - dx, y: 66 - dy)
        right.rotate(by: .degrees(-18 - Double(dy) * 1.5))
        right.scaleBy(x: handScale, y: handScale)
        hand(&right, mirrored: true)
        SceneArt.foam(&ctx, around: CGPoint(x: 50 - dx * 0.5, y: 54), spread: 6, puffs: 6, t: t + 1)
        SceneArt.risingBubbles(&ctx, from: CGPoint(x: 50, y: 50), count: 8, rise: 42, t: t)
    }
}

// MARK: - Getting dressed

enum DressingScene {
    static func shirtPath() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 41, y: 0))
        p.addQuadCurve(to: CGPoint(x: 59, y: 0), control: CGPoint(x: 50, y: 7))
        p.addLine(to: CGPoint(x: 72, y: 5))
        p.addLine(to: CGPoint(x: 82, y: 18))
        p.addLine(to: CGPoint(x: 72, y: 24))
        p.addLine(to: CGPoint(x: 68, y: 19))
        p.addLine(to: CGPoint(x: 69, y: 46))
        p.addQuadCurve(to: CGPoint(x: 31, y: 46), control: CGPoint(x: 50, y: 50))
        p.addLine(to: CGPoint(x: 32, y: 19))
        p.addLine(to: CGPoint(x: 28, y: 24))
        p.addLine(to: CGPoint(x: 18, y: 18))
        p.addLine(to: CGPoint(x: 28, y: 5))
        p.closeSubpath()
        return p
    }

    static func draw(_ ctx: inout GraphicsContext, t: Double, shirt: Color, stripe: Color) {
        let p = Ease.loop(t, period: 2.8)
        // Shirt drops from above and lands with a springy settle; fades out to loop.
        let drop = Ease.outBack(Ease.clamp(p / 0.45))
        let shirtTop = -50 + CGFloat(drop) * 102          // ends at y 52
        let fade = p > 0.9 ? 1 - Ease.smooth((p - 0.9) / 0.1) : (p < 0.06 ? Ease.smooth(p / 0.06) : 1)
        let pop = Ease.window(p, from: 0.42, to: 0.55) - Ease.window(p, from: 0.55, to: 0.7) * 0.6
        let happy = p > 0.45 && p < 0.92

        SceneArt.shadow(&ctx, x: 50, y: 95, width: 46)

        // Shoulders and arms, then the head.
        let body = Path(roundedRect: CGRect(x: 33, y: 52, width: 34, height: 40), cornerRadius: 12)
        ctx.fill(body, with: .color(SceneArt.skin))
        ctx.stroke(body, with: .color(SceneArt.skinLine), lineWidth: 1.2)
        var head = ctx
        head.translateBy(x: 50, y: 36)
        head.scaleBy(x: 1 + CGFloat(pop) * 0.06, y: 1 + CGFloat(pop) * 0.06)
        head.translateBy(x: -50, y: -36)
        let face = Path(ellipseIn: CGRect(x: 35, y: 19, width: 30, height: 30))
        head.fill(face, with: .color(SceneArt.skin))
        head.stroke(face, with: .color(SceneArt.skinLine), lineWidth: 1.2)
        var hair = Path()
        hair.move(to: CGPoint(x: 35.5, y: 31))
        hair.addCurve(to: CGPoint(x: 64.5, y: 31), control1: CGPoint(x: 34, y: 14), control2: CGPoint(x: 66, y: 14))
        hair.addQuadCurve(to: CGPoint(x: 52, y: 25), control: CGPoint(x: 58, y: 22))
        hair.addQuadCurve(to: CGPoint(x: 35.5, y: 31), control: CGPoint(x: 42, y: 22))
        head.fill(hair, with: .color(Color(red: 0.55, green: 0.36, blue: 0.22)))
        SceneArt.face(&head, center: CGPoint(x: 50, y: 36), scale: 0.85, blink: SceneArt.blink(t, period: 2.8), joy: happy ? 1 : 0)

        // The shirt, in the team colours.
        var top = ctx
        top.opacity = fade
        top.translateBy(x: 0, y: shirtTop)
        let shape = shirtPath()
        top.fill(shape, with: .linearGradient(Gradient(colors: [shirt.opacity(0.9), shirt]),
                                              startPoint: CGPoint(x: 50, y: 0), endPoint: CGPoint(x: 50, y: 48)))
        top.fill(Path(CGRect(x: 32, y: 22, width: 36, height: 5)), with: .color(stripe))
        var hem = Path()
        hem.move(to: CGPoint(x: 31.5, y: 42.5))
        hem.addQuadCurve(to: CGPoint(x: 68.5, y: 42.5), control: CGPoint(x: 50, y: 46.5))
        top.stroke(hem, with: .color(.black.opacity(0.12)), lineWidth: 1)
        top.stroke(shape, with: .color(.black.opacity(0.18)), lineWidth: 1.2)
        var collar = Path()
        collar.move(to: CGPoint(x: 41, y: 0))
        collar.addQuadCurve(to: CGPoint(x: 59, y: 0), control: CGPoint(x: 50, y: 7))
        top.stroke(collar, with: .color(.white), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

        // A burst of twinkles when it's on.
        let burst = Ease.window(p, from: 0.47, to: 0.62)
        if burst > 0 && p < 0.85 {
            let fadeOut = 1 - Ease.window(p, from: 0.66, to: 0.82)
            for i in 0..<5 {
                let a = Double(i) / 5 * 2 * .pi - .pi / 2
                let r = 26 + CGFloat(burst) * 12
                SceneArt.sparkle(&ctx, at: CGPoint(x: 50 + CGFloat(cos(a)) * r, y: 56 + CGFloat(sin(a)) * r * 0.8),
                                 size: CGFloat(fadeOut) * 5)
            }
        }
    }
}

// MARK: - Shoes on

enum ShoeScene {
    static func shoePath() -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 18, y: 72))
        p.addLine(to: CGPoint(x: 18, y: 54))
        p.addQuadCurve(to: CGPoint(x: 32, y: 42), control: CGPoint(x: 18, y: 42))
        p.addLine(to: CGPoint(x: 44, y: 42))
        p.addQuadCurve(to: CGPoint(x: 60, y: 56), control: CGPoint(x: 50, y: 52))
        p.addQuadCurve(to: CGPoint(x: 84, y: 64), control: CGPoint(x: 80, y: 56))
        p.addQuadCurve(to: CGPoint(x: 84, y: 72), control: CGPoint(x: 88, y: 68))
        p.closeSubpath()
        return p
    }

    static func draw(_ ctx: inout GraphicsContext, t: Double, colour: Color, trim: Color) {
        let p = Ease.loop(t, period: 3.0)
        // Two taps of the toe, then the laces tie into a bow.
        func tap(_ a: Double) -> Double { p > a && p < a + 0.14 ? sin((p - a) / 0.14 * .pi) : 0 }
        let lift = tap(0.05) + tap(0.24)
        let bow = Ease.outBack(Ease.clamp((p - 0.45) / 0.16)) * (p > 0.92 ? 1 - Ease.smooth((p - 0.92) / 0.08) : 1)

        SceneArt.shadow(&ctx, x: 51, y: 82, width: 64 - CGFloat(lift) * 8)

        var shoe = ctx
        shoe.translateBy(x: 20, y: 78)
        shoe.rotate(by: .degrees(-9 * lift))
        shoe.translateBy(x: -20, y: -78)
        let sole = Path(roundedRect: CGRect(x: 16, y: 70, width: 70, height: 9), cornerRadius: 4.5)
        shoe.fill(sole, with: .color(.white))
        shoe.stroke(sole, with: .color(Color(white: 0.7)), lineWidth: 1.2)
        let upper = shoePath()
        shoe.fill(upper, with: .linearGradient(Gradient(colors: [colour.opacity(0.85), colour]),
                                               startPoint: CGPoint(x: 30, y: 42), endPoint: CGPoint(x: 70, y: 72)))
        shoe.stroke(upper, with: .color(.black.opacity(0.2)), lineWidth: 1.2)
        // A swoosh-free side stripe and toe cap in the trim colour.
        var stripeLine = Path()
        stripeLine.move(to: CGPoint(x: 26, y: 66))
        stripeLine.addQuadCurve(to: CGPoint(x: 70, y: 66), control: CGPoint(x: 48, y: 58))
        shoe.stroke(stripeLine, with: .color(trim), style: StrokeStyle(lineWidth: 3, lineCap: .round))
        shoe.fill(Path(ellipseIn: CGRect(x: 72, y: 62, width: 14, height: 9)), with: .color(.white.opacity(0.85)))
        // Laces criss-crossing up the tongue.
        for i in 0..<3 {
            let y = 48 + CGFloat(i) * 4.5
            var lace = Path()
            lace.move(to: CGPoint(x: 41 + CGFloat(i) * 3, y: y))
            lace.addLine(to: CGPoint(x: 49 + CGFloat(i) * 3, y: y + 3))
            lace.move(to: CGPoint(x: 49 + CGFloat(i) * 3, y: y))
            lace.addLine(to: CGPoint(x: 41 + CGFloat(i) * 3, y: y + 3))
            shoe.stroke(lace, with: .color(.white), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
        }
        // The bow pops in.
        if bow > 0.01 {
            var b = shoe
            b.translateBy(x: 44, y: 44)
            b.scaleBy(x: CGFloat(bow), y: CGFloat(bow))
            for side in [-1.0, 1.0] {
                let loop = Path(ellipseIn: CGRect(x: side < 0 ? -11 : 1, y: -5, width: 10, height: 7))
                b.stroke(loop, with: .color(.white), lineWidth: 2)
                var tail = Path()
                tail.move(to: .zero)
                tail.addQuadCurve(to: CGPoint(x: CGFloat(side) * 6, y: 9), control: CGPoint(x: CGFloat(side) * 2, y: 5))
                b.stroke(tail, with: .color(.white), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            b.fill(Path(ellipseIn: CGRect(x: -2, y: -2, width: 4, height: 4)), with: .color(.white))
        }
        // Little motion lines on each tap, and a twinkle once tied.
        if lift > 0.2 {
            for i in 0..<3 {
                var line = Path()
                let y = 52 + CGFloat(i) * 6
                line.move(to: CGPoint(x: 90, y: y))
                line.addLine(to: CGPoint(x: 96, y: y - 2))
                ctx.stroke(line, with: .color(SceneArt.ink.opacity(0.35 * lift)), style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
            }
        }
        let twinkle = Ease.window(p, from: 0.58, to: 0.68) * (1 - Ease.window(p, from: 0.75, to: 0.88))
        SceneArt.sparkle(&ctx, at: CGPoint(x: 58, y: 34), size: CGFloat(twinkle) * 7)
        SceneArt.sparkle(&ctx, at: CGPoint(x: 30, y: 36), size: CGFloat(twinkle) * 4.5)
    }
}

/// For the screenshot check: every scene at a few moments, side by side.
struct JobScenesDemoView: View {
    private let rows: [(String, JobMotion)] = [("Brush teeth", .brushing), ("Wash hands", .washing),
                                               ("Get dressed", .dressing), ("Shoes on", .shoes)]
    var body: some View {
        VStack(spacing: 18) {
            ForEach(rows.indices, id: \.self) { index in
                let row = rows[index]
                HStack(spacing: 16) {
                    Text(row.0).font(.headline).frame(width: 120, alignment: .leading)
                    ForEach([0.1, 0.55, 1.3, 2.1], id: \.self) { time in
                        JobSceneView(motion: row.1, active: false, size: 140, fixedTime: time)
                            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                }
            }
            HStack(spacing: 16) {
                Text("Other jobs").font(.headline).frame(width: 120, alignment: .leading)
                ForEach(["🎒", "🥣", "🛏️", "🪮"], id: \.self) { icon in
                    JobMotionView(motion: .packing, active: false, size: 90) { IconView(icon: icon, size: 72) }
                        .frame(width: 140, height: 140)
                        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                }
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.pageBackground.ignoresSafeArea())
        .environment(\.effects, EffectsStyle(level: .full, soundsOn: false, hapticsOn: false))
    }
}
