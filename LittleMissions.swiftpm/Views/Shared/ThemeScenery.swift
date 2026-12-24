import SwiftUI

/// The illustrated background for each theme, in the same bold game style as
/// the players: layered scenery with soft outlines and flat colour. Each scene
/// is three layers. The back and front never move and are only drawn again
/// when the part of the day or the progress changes. The middle layer holds
/// the few things that drift (clouds, fish, flags, crowd, lights), and it only
/// ticks while `t` changes, which the caller stops on Calm, Off, Reduce Motion,
/// in the background or while the board is covered.
struct ThemeScenery: View {
    var theme: Sport
    var part: DayPart
    var progress: Double
    var primary: Color
    var secondary: Color
    var highlight: Color
    /// False on Calm, Off and Reduce Motion: the scene is a still picture.
    var animate: Bool
    /// True while the timeline should not tick (backgrounded or covered).
    var paused: Bool

    var body: some View {
        let scene = ThemeSceneArt(theme: theme, part: part, progress: progress, primary: primary, secondary: secondary, highlight: highlight)
        ZStack {
            Canvas { ctx, size in scene.drawBack(&ctx, size) }
            TimelineView(.animation(minimumInterval: 1.0 / 10.0, paused: !animate || paused)) { context in
                let t = animate ? context.date.timeIntervalSinceReferenceDate : 0
                Canvas { ctx, size in scene.drawMoving(&ctx, size, t: t) }
            }
            Canvas { ctx, size in scene.drawFront(&ctx, size) }
        }
    }
}

// MARK: - The drawing

struct ThemeSceneArt {
    let theme: Sport
    let part: DayPart
    let progress: Double
    let primary: Color
    let secondary: Color
    let highlight: Color

    private var night: Bool { part == .bedtime }
    private var line: Color { Color(hex: 0x26150F).opacity(0.3) }
    private var lw: CGFloat { 3 }

    func drawBack(_ c: inout GraphicsContext, _ s: CGSize) {
        switch theme {
        case .space: spaceBack(&c, s)
        case .dinosaurs: dinoBack(&c, s)
        case .sea: seaBack(&c, s)
        case .unicorns: unicornBack(&c, s)
        case .dance: danceBack(&c, s)
        case .art: artBack(&c, s)
        default: stadiumBack(&c, s)
        }
    }

    func drawMoving(_ c: inout GraphicsContext, _ s: CGSize, t: Double) {
        switch theme {
        case .space: spaceMoving(&c, s, t)
        case .dinosaurs: dinoMoving(&c, s, t)
        case .sea: seaMoving(&c, s, t)
        case .unicorns: unicornMoving(&c, s, t)
        case .dance: danceMoving(&c, s, t)
        case .art: artMoving(&c, s, t)
        default: stadiumMoving(&c, s, t)
        }
    }

    func drawFront(_ c: inout GraphicsContext, _ s: CGSize) {
        switch theme {
        case .space: spaceFront(&c, s)
        case .dinosaurs: dinoFront(&c, s)
        case .sea: seaFront(&c, s)
        case .unicorns: unicornFront(&c, s)
        case .dance: danceFront(&c, s)
        case .art: artFront(&c, s)
        default: stadiumFront(&c, s)
        }
    }

    // MARK: Shared pieces

    private func sky(_ c: inout GraphicsContext, _ s: CGSize, day: [Color]? = nil, dusk: [Color]? = nil, dark: [Color]? = nil) {
        let colours: [Color]
        switch part {
        case .morning: colours = day ?? [Color(hex: 0x8FD3FF), Color(hex: 0xFFE7BF)]
        case .afterSchool: colours = dusk ?? [Color(hex: 0x5FA8F5), Color(hex: 0xFFC28A)]
        case .bedtime: colours = dark ?? [Color(hex: 0x0E1236), Color(hex: 0x3A2A66)]
        }
        c.fill(Path(CGRect(origin: .zero, size: s)),
               with: .linearGradient(Gradient(colors: colours), startPoint: .zero, endPoint: CGPoint(x: 0, y: s.height * 0.6)))
    }

    private func sunOrMoon(_ c: inout GraphicsContext, at p: CGPoint, r: CGFloat) {
        if night {
            c.fill(Path(ellipseIn: CGRect(x: p.x - r * 2, y: p.y - r * 2, width: r * 4, height: r * 4)),
                   with: .radialGradient(Gradient(colors: [Color.white.opacity(0.25), .clear]), center: p, startRadius: r * 0.5, endRadius: r * 2))
            let moon = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            c.fill(moon, with: .color(Color(hex: 0xFFF4C7)))
            c.stroke(moon, with: .color(line), lineWidth: lw)
            for (dx, dy, rr) in [(-0.3, -0.2, 0.18), (0.25, 0.3, 0.14), (0.2, -0.35, 0.1)] {
                c.fill(Path(ellipseIn: CGRect(x: p.x + r * CGFloat(dx) - r * CGFloat(rr), y: p.y + r * CGFloat(dy) - r * CGFloat(rr),
                                              width: r * CGFloat(rr) * 2, height: r * CGFloat(rr) * 2)), with: .color(Color(hex: 0xEADBA0)))
            }
        } else {
            c.fill(Path(ellipseIn: CGRect(x: p.x - r * 2.4, y: p.y - r * 2.4, width: r * 4.8, height: r * 4.8)),
                   with: .radialGradient(Gradient(colors: [Color(hex: 0xFFF1A8).opacity(0.7), .clear]), center: p, startRadius: r, endRadius: r * 2.4))
            let sun = Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2))
            c.fill(sun, with: .color(Color(hex: 0xFFD84D)))
            c.stroke(sun, with: .color(line), lineWidth: lw)
        }
    }

    private func stars(_ c: inout GraphicsContext, _ s: CGSize, t: Double, maxY: CGFloat, count: Int = 50) {
        for i in 0..<count {
            let x = CGFloat((i * 97) % 1000) / 1000 * s.width
            let y = CGFloat((i * 53) % 1000) / 1000 * maxY
            let twinkle = 0.5 + 0.5 * sin(t * (1.1 + Double(i % 5) * 0.3) + Double(i))
            let r: CGFloat = i % 7 == 0 ? 3 : 1.8
            if i % 7 == 0 {
                c.fill(GameKidArt.star(center: CGPoint(x: x, y: y), radius: r * 2.2), with: .color(Color.white.opacity(0.5 + 0.5 * twinkle)))
            } else {
                c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(Color.white.opacity(0.35 + 0.6 * twinkle)))
            }
        }
    }

    private func cloud(_ c: inout GraphicsContext, x: CGFloat, y: CGFloat, w: CGFloat, colour: Color = .white) {
        let h = w * 0.38
        let p = CloudShape().path(in: CGRect(x: x, y: y, width: w, height: h))
        c.fill(p, with: .color(colour))
        c.stroke(p, with: .color(line.opacity(0.6)), lineWidth: lw * 0.8)
    }

    /// Drifting clouds in two layers: the far ones slower and smaller.
    private func clouds(_ c: inout GraphicsContext, _ s: CGSize, t: Double, maxY: CGFloat, colour: Color = .white) {
        for i in 0..<5 {
            let far = i < 2
            let speed = far ? 5.0 : 11.0
            let w = s.width * (far ? 0.12 : 0.18)
            let span = Double(s.width + w * 2)
            let x = (t * speed + Double(i) * span / 5).truncatingRemainder(dividingBy: span) - Double(w)
            let y = maxY * (far ? 0.25 + CGFloat(i) * 0.2 : 0.45 + CGFloat(i % 3) * 0.18)
            cloud(&c, x: CGFloat(x), y: y, w: w, colour: colour.opacity(far ? 0.8 : 0.95))
        }
    }

    /// A rolling line of hills across the screen, filled down to the bottom.
    private func hills(_ c: inout GraphicsContext, _ s: CGSize, top: CGFloat, bump: CGFloat, count: Int, phase: CGFloat, colour: Color) {
        var p = Path()
        let step = s.width / CGFloat(count)
        p.move(to: CGPoint(x: -step, y: top))
        var x = -step
        var i = 0
        while x < s.width + step {
            let peak = top - bump * (i % 2 == 0 ? 1 : 0.6)
            p.addQuadCurve(to: CGPoint(x: x + step, y: top), control: CGPoint(x: x + step / 2 + phase, y: peak))
            x += step
            i += 1
        }
        p.addLine(to: CGPoint(x: s.width + step, y: s.height))
        p.addLine(to: CGPoint(x: -step, y: s.height))
        p.closeSubpath()
        c.fill(p, with: .color(colour))
        c.stroke(p, with: .color(line), lineWidth: lw)
    }

    private func outlined(_ c: inout GraphicsContext, _ p: Path, _ colour: Color, width: CGFloat? = nil) {
        c.fill(p, with: .color(colour))
        c.stroke(p, with: .color(line), style: StrokeStyle(lineWidth: width ?? lw, lineJoin: .round))
    }

    private func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    private func dim(_ c: inout GraphicsContext, _ s: CGSize, from y: CGFloat, amount: Double = 0.28) {
        guard night else { return }
        c.fill(Path(CGRect(x: 0, y: y, width: s.width, height: s.height - y)), with: .color(Color(hex: 0x0E1236).opacity(amount)))
    }

    // MARK: Stadium (every ball sport)

    private var standTop: CGFloat { 0.26 }
    private var grassTop: CGFloat { 0.5 }

    private func stadiumBack(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        sky(&c, s)
        sunOrMoon(&c, at: CGPoint(x: w * 0.82, y: h * 0.08), r: min(w, h) * 0.045)
        // A soft city skyline far behind the ground.
        let skyline = night ? Color(hex: 0x262B5C) : Color(hex: 0xA9C1E6)
        var x: CGFloat = 0
        var i = 0
        while x < w {
            let bw = w * (0.05 + CGFloat((i * 37) % 5) * 0.012)
            let bh = h * (0.05 + CGFloat((i * 53) % 7) * 0.012)
            let rect = CGRect(x: x, y: h * 0.25 - bh, width: bw - 4, height: bh + h * 0.05)
            c.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(skyline))
            if night {
                for wy in stride(from: rect.minY + 8, to: rect.maxY - 6, by: 12) where (i + Int(wy)) % 3 != 0 {
                    c.fill(Path(CGRect(x: rect.minX + 6, y: wy, width: 5, height: 5)), with: .color(Color(hex: 0xFFE27A).opacity(0.7)))
                }
            }
            x += bw
            i += 1
        }
        stadiumStand(&c, s)
    }

    private func standPath(_ s: CGSize) -> Path {
        let w = s.width, h = s.height
        var p = Path()
        p.move(to: CGPoint(x: 0, y: h * (standTop - 0.04)))
        p.addQuadCurve(to: CGPoint(x: w, y: h * (standTop - 0.04)), control: CGPoint(x: w / 2, y: h * (standTop + 0.04)))
        p.addLine(to: CGPoint(x: w, y: h * grassTop))
        p.addLine(to: CGPoint(x: 0, y: h * grassTop))
        p.closeSubpath()
        return p
    }

    /// The top edge of the stand at `x`, following its curve.
    private func standEdge(_ x: CGFloat, _ s: CGSize) -> CGFloat {
        let f = x / s.width
        let curve = 4 * f * (1 - f)          // 0 at the sides, 1 in the middle
        return s.height * (standTop - 0.04 + 0.04 * curve)
    }

    private func stadiumMoving(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let w = s.width, h = s.height
        if night {
            stars(&c, s, t: t, maxY: h * 0.18)
        } else {
            clouds(&c, s, t: t, maxY: h * 0.16)
        }
        // Flags on the roof, waving.
        for (i, fx) in [0.14, 0.38, 0.62, 0.86].enumerated() {
            let px = w * CGFloat(fx)
            let base = standEdge(px, s) - h * 0.02
            let top = base - h * 0.06
            c.stroke(Path { $0.move(to: CGPoint(x: px, y: base)); $0.addLine(to: CGPoint(x: px, y: top)) },
                     with: .color(Color(hex: 0x5A5F73)), lineWidth: 3)
            let fw = w * 0.05, fh = h * 0.022
            let wave = CGFloat(sin(t * 4 + Double(i))) * fh * 0.35
            var flag = Path()
            flag.move(to: CGPoint(x: px, y: top))
            flag.addQuadCurve(to: CGPoint(x: px + fw, y: top + wave), control: CGPoint(x: px + fw / 2, y: top - wave))
            flag.addLine(to: CGPoint(x: px + fw, y: top + fh + wave))
            flag.addQuadCurve(to: CGPoint(x: px, y: top + fh), control: CGPoint(x: px + fw / 2, y: top + fh - wave))
            flag.closeSubpath()
            outlined(&c, flag, i % 2 == 0 ? primary : secondary, width: 2)
        }
    }

    /// The stand, the crowd in it and the roof. Still, so it is drawn once:
    /// more fans fill the seats as jobs get done.
    private func stadiumStand(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        let stand = standPath(s)
        c.fill(stand, with: .color(night ? Color(hex: 0x2A3150) : Color(hex: 0x46557A)))
        // Seat colours in two tiers.
        var tier = c
        tier.clip(to: stand)
        tier.fill(Path(CGRect(x: 0, y: h * 0.38, width: w, height: h * 0.12)), with: .color(primary.opacity(0.75)))
        tier.fill(Path(CGRect(x: 0, y: h * 0.375, width: w, height: 6)), with: .color(secondary))
        // Fans: more of them as jobs get done. They bob a little.
        let fill = 0.2 + progress * 0.8
        let colours = [primary, secondary, highlight, Color.white]
        let skins = [Color(hex: 0xFFD3B0), Color(hex: 0xE8A87C), Color(hex: 0xB9784F), Color(hex: 0x8A5634)]
        let spacing: CGFloat = max(13, w / 80)
        var y = h * standTop + 4
        var row = 0
        while y < h * grassTop - 14 {
            var x = row % 2 == 0 ? spacing / 2 : 0
            var col = 0
            while x < w {
                let seed = (row * 131 + col * 37 + row * col * 7) % 100
                if Double(seed) / 100 < fill && y > standEdge(x, s) + 6 {
                    let bob: CGFloat = 0
                    tier.fill(circle(x + 4, y + bob, spacing * 0.27), with: .color(skins[(row + col) % skins.count]))
                    tier.fill(Path(roundedRect: CGRect(x: x - 1, y: y + bob + spacing * 0.25, width: spacing * 0.7, height: spacing * 0.5),
                                   cornerRadius: 3), with: .color(colours[(row + col * 3) % colours.count]))
                }
                x += spacing
                col += 1
            }
            y += spacing * 1.05
            row += 1
        }
        c.stroke(stand, with: .color(line), lineWidth: lw)
        // Roof along the top of the stand.
        var roof = Path()
        roof.move(to: CGPoint(x: 0, y: h * (standTop - 0.06)))
        roof.addQuadCurve(to: CGPoint(x: w, y: h * (standTop - 0.06)), control: CGPoint(x: w / 2, y: h * (standTop + 0.02)))
        roof.addLine(to: CGPoint(x: w, y: h * (standTop - 0.035)))
        roof.addQuadCurve(to: CGPoint(x: 0, y: h * (standTop - 0.035)), control: CGPoint(x: w / 2, y: h * (standTop + 0.045)))
        roof.closeSubpath()
        outlined(&c, roof, night ? Color(hex: 0x8C93B5) : Color(hex: 0xE9EEF7))
    }

    private func stadiumFront(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        // Floodlight towers at each side, glowing in the evening.
        for fx in [0.05, 0.95] {
            let px = w * CGFloat(fx)
            let top = h * 0.08
            c.stroke(Path { $0.move(to: CGPoint(x: px, y: top)); $0.addLine(to: CGPoint(x: px, y: h * grassTop)) },
                     with: .color(Color(hex: 0x6B7186)), lineWidth: 6)
            if part != .morning {
                c.fill(circle(px, top, w * 0.09), with: .radialGradient(Gradient(colors: [Color.white.opacity(night ? 0.5 : 0.28), .clear]),
                                                                       center: CGPoint(x: px, y: top), startRadius: 4, endRadius: w * 0.09))
            }
            let bank = Path(roundedRect: CGRect(x: px - w * 0.03, y: top - h * 0.015, width: w * 0.06, height: h * 0.03), cornerRadius: 5)
            outlined(&c, bank, part == .morning ? Color(hex: 0xC9CED9) : Color(hex: 0xFFF6CF))
        }
        // Advertising boards in the team colours, with no words.
        let boardY = h * grassTop - 4
        let panels = 8
        for i in 0..<panels {
            let rect = CGRect(x: CGFloat(i) * w / CGFloat(panels), y: boardY, width: w / CGFloat(panels), height: 14)
            c.fill(Path(rect), with: .color(i % 2 == 0 ? primary : secondary))
        }
        c.stroke(Path(CGRect(x: -2, y: boardY, width: w + 4, height: 14)), with: .color(line), lineWidth: lw)
        // Grass, with curved mowing stripes that close up towards the far end.
        let grass = CGRect(x: 0, y: boardY + 14, width: w, height: h - boardY - 14)
        c.fill(Path(grass), with: .linearGradient(Gradient(colors: [Color(hex: 0x5BCB5F), Color(hex: 0x2F9E3C)]),
                                                  startPoint: CGPoint(x: 0, y: grass.minY), endPoint: CGPoint(x: 0, y: h)))
        var y = grass.minY
        var band = 0
        while y < h {
            let bandH = 10 + CGFloat(band) * CGFloat(band) * 2.2
            if band % 2 == 0 {
                var p = Path()
                p.move(to: CGPoint(x: 0, y: y))
                p.addQuadCurve(to: CGPoint(x: w, y: y), control: CGPoint(x: w / 2, y: y + bandH * 0.3))
                p.addLine(to: CGPoint(x: w, y: y + bandH))
                p.addQuadCurve(to: CGPoint(x: 0, y: y + bandH), control: CGPoint(x: w / 2, y: y + bandH * 1.3))
                p.closeSubpath()
                c.fill(p, with: .color(Color.white.opacity(0.08)))
            }
            y += bandH
            band += 1
        }
        dim(&c, s, from: grass.minY, amount: 0.3)
    }

    // MARK: Space

    private func spaceBack(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        c.fill(Path(CGRect(origin: .zero, size: s)),
               with: .linearGradient(Gradient(colors: [Color(hex: 0x0B0B2E), Color(hex: 0x2A1452), Color(hex: 0x3E1F6B)]),
                                     startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        for (fx, fy, fr, colour) in [(0.25, 0.22, 0.45, Color(hex: 0x7B4BFF)), (0.8, 0.4, 0.4, Color(hex: 0x22D3C5)), (0.5, 0.7, 0.5, Color(hex: 0xFF5FA2))] {
            let center = CGPoint(x: w * CGFloat(fx), y: h * CGFloat(fy))
            let r = max(w, h) * CGFloat(fr)
            c.fill(circle(center.x, center.y, r), with: .radialGradient(Gradient(colors: [colour.opacity(0.28), .clear]),
                                                                        center: center, startRadius: 0, endRadius: r))
        }
    }

    private func planet(_ c: inout GraphicsContext, at p: CGPoint, r: CGFloat, body: Color, band: Color, ring: Color?) {
        if let ring {
            var back = Path()
            back.addEllipse(in: CGRect(x: p.x - r * 1.8, y: p.y - r * 0.45, width: r * 3.6, height: r * 0.9))
            c.stroke(back, with: .color(ring), lineWidth: r * 0.18)
        }
        let ball = circle(p.x, p.y, r)
        c.fill(ball, with: .color(body))
        var inside = c
        inside.clip(to: ball)
        inside.fill(Path(CGRect(x: p.x - r, y: p.y - r * 0.35, width: r * 2, height: r * 0.25)), with: .color(band))
        inside.fill(Path(CGRect(x: p.x - r, y: p.y + r * 0.2, width: r * 2, height: r * 0.18)), with: .color(band))
        inside.fill(circle(p.x + r * 0.45, p.y + r * 0.35, r * 1.05), with: .color(Color.black.opacity(0.12)))
        c.stroke(ball, with: .color(line), lineWidth: lw)
        if let ring {
            var front = Path()
            front.addArc(center: .zero, radius: 1, startAngle: .degrees(0), endAngle: .degrees(180), clockwise: false)
            let t = CGAffineTransform(translationX: p.x, y: p.y).scaledBy(x: r * 1.8, y: r * 0.45)
            c.stroke(front.applying(t), with: .color(ring), lineWidth: r * 0.18)
        }
    }

    private func spaceMoving(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let w = s.width, h = s.height
        stars(&c, s, t: t, maxY: h * 0.85, count: 90)
        // A comet crossing slowly.
        let cx = CGFloat((t * 14).truncatingRemainder(dividingBy: Double(w + 400))) - 200
        let cy = h * 0.06 + cx * 0.08
        c.stroke(Path { $0.move(to: CGPoint(x: cx - 90, y: cy - 7)); $0.addLine(to: CGPoint(x: cx, y: cy)) },
                 with: .linearGradient(Gradient(colors: [.clear, Color.white.opacity(0.8)]), startPoint: CGPoint(x: cx - 90, y: cy), endPoint: CGPoint(x: cx, y: cy)),
                 style: StrokeStyle(lineWidth: 5, lineCap: .round))
        c.fill(circle(cx, cy, 5), with: .color(.white))
        // Planets appear as jobs get done; each drifts a little.
        let planets: [(CGFloat, CGFloat, CGFloat, Color, Color, Color?)] = [
            (0.2, 0.15, 0.075, Color(hex: 0xFF9F43), Color(hex: 0xE27D1E), Color(hex: 0xFFE08A)),
            (0.8, 0.12, 0.04, Color(hex: 0x6EC1FF), Color(hex: 0x3E95E0), nil),
            (0.62, 0.32, 0.055, Color(hex: 0x4ED48A), Color(hex: 0x2E9E63), nil),
            (0.35, 0.36, 0.03, Color(hex: 0xFF6B8A), Color(hex: 0xE04468), nil),
            (0.9, 0.3, 0.035, Color(hex: 0xB79CFF), Color(hex: 0x8E6FEA), Color(hex: 0xFFFFFF))
        ]
        let shown = max(1, Int((Double(planets.count) * progress).rounded(.up)))
        for (i, p) in planets.prefix(shown).enumerated() {
            let drift = CGFloat(sin(t / 8 + Double(i))) * 6
            planet(&c, at: CGPoint(x: w * p.0 + drift, y: h * p.1 + drift * 0.6), r: min(w, h) * p.2, body: p.3, band: p.4, ring: p.5)
        }
        // The rocket rises off its pad as jobs get done.
        let rx = w * 0.84
        let ry = h * (0.8 - 0.42 * progress) + (progress > 0 ? CGFloat(sin(t * 9)) * 1.5 : 0)
        rocket(&c, at: CGPoint(x: rx, y: ry), size: min(w, h) * 0.12, flame: progress > 0, t: t)
    }

    private func rocket(_ c: inout GraphicsContext, at p: CGPoint, size: CGFloat, flame: Bool, t: Double) {
        let bw = size * 0.42, bh = size
        if flame {
            var f = Path()
            let flicker = CGFloat(sin(t * 20)) * size * 0.06
            f.move(to: CGPoint(x: p.x - bw * 0.3, y: p.y + bh * 0.5))
            f.addQuadCurve(to: CGPoint(x: p.x + bw * 0.3, y: p.y + bh * 0.5), control: CGPoint(x: p.x, y: p.y + bh * 1.05 + flicker))
            c.fill(f, with: .color(Color(hex: 0xFF8A1F)))
            var inner = Path()
            inner.move(to: CGPoint(x: p.x - bw * 0.15, y: p.y + bh * 0.5))
            inner.addQuadCurve(to: CGPoint(x: p.x + bw * 0.15, y: p.y + bh * 0.5), control: CGPoint(x: p.x, y: p.y + bh * 0.8 + flicker))
            c.fill(inner, with: .color(Color(hex: 0xFFE066)))
        }
        for side in [-1.0, 1.0] {
            var fin = Path()
            fin.move(to: CGPoint(x: p.x + CGFloat(side) * bw * 0.4, y: p.y + bh * 0.1))
            fin.addLine(to: CGPoint(x: p.x + CGFloat(side) * bw * 0.85, y: p.y + bh * 0.5))
            fin.addLine(to: CGPoint(x: p.x + CGFloat(side) * bw * 0.4, y: p.y + bh * 0.42))
            fin.closeSubpath()
            outlined(&c, fin, Color(hex: 0xE8362E))
        }
        var body = Path()
        body.move(to: CGPoint(x: p.x, y: p.y - bh * 0.5))
        body.addQuadCurve(to: CGPoint(x: p.x + bw / 2, y: p.y + bh * 0.1), control: CGPoint(x: p.x + bw / 2, y: p.y - bh * 0.35))
        body.addLine(to: CGPoint(x: p.x + bw * 0.38, y: p.y + bh * 0.5))
        body.addLine(to: CGPoint(x: p.x - bw * 0.38, y: p.y + bh * 0.5))
        body.addLine(to: CGPoint(x: p.x - bw / 2, y: p.y + bh * 0.1))
        body.addQuadCurve(to: CGPoint(x: p.x, y: p.y - bh * 0.5), control: CGPoint(x: p.x - bw / 2, y: p.y - bh * 0.35))
        outlined(&c, body, Color(hex: 0xF4F6FB))
        let window = circle(p.x, p.y - bh * 0.08, bw * 0.2)
        outlined(&c, window, Color(hex: 0x6EC1FF))
    }

    private func spaceFront(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        hills(&c, s, top: h * 0.88, bump: h * 0.03, count: 3, phase: 20, colour: Color(hex: 0xA7A9C9))
        hills(&c, s, top: h * 0.93, bump: h * 0.025, count: 4, phase: -30, colour: Color(hex: 0xC9CCE0))
        for (fx, fy, fr) in [(0.12, 0.95, 0.03), (0.4, 0.97, 0.02), (0.66, 0.955, 0.035), (0.9, 0.975, 0.018)] {
            let r = w * CGFloat(fr)
            let crater = Path(ellipseIn: CGRect(x: w * CGFloat(fx) - r, y: h * CGFloat(fy) - r * 0.35, width: r * 2, height: r * 0.7))
            outlined(&c, crater, Color(hex: 0xA7A9C9))
        }
        // The launch pad.
        let pad = Path(roundedRect: CGRect(x: w * 0.84 - w * 0.07, y: h * 0.865, width: w * 0.14, height: h * 0.02), cornerRadius: 4)
        outlined(&c, pad, Color(hex: 0x6B7186))
    }

    // MARK: Dinosaurs

    private func dinoBack(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        sky(&c, s, day: [Color(hex: 0x9EDBFF), Color(hex: 0xFFE2B0)], dusk: [Color(hex: 0x79B6F2), Color(hex: 0xFFB07A)])
        sunOrMoon(&c, at: CGPoint(x: w * 0.18, y: h * 0.1), r: min(w, h) * 0.05)
        hills(&c, s, top: h * 0.4, bump: h * 0.12, count: 3, phase: 30, colour: night ? Color(hex: 0x34386E) : Color(hex: 0xA6B6E8))
        // The volcano, with a glowing top.
        var v = Path()
        let vx = w * 0.7, vb = h * 0.46, vt = h * 0.25
        v.move(to: CGPoint(x: vx - w * 0.22, y: vb))
        v.addLine(to: CGPoint(x: vx - w * 0.05, y: vt))
        v.addQuadCurve(to: CGPoint(x: vx + w * 0.05, y: vt), control: CGPoint(x: vx, y: vt + h * 0.015))
        v.addLine(to: CGPoint(x: vx + w * 0.22, y: vb))
        v.closeSubpath()
        outlined(&c, v, night ? Color(hex: 0x5A3E44) : Color(hex: 0x9A6A52))
        var lava = Path()
        lava.move(to: CGPoint(x: vx - w * 0.05, y: vt))
        lava.addQuadCurve(to: CGPoint(x: vx + w * 0.05, y: vt), control: CGPoint(x: vx, y: vt + h * 0.015))
        lava.addLine(to: CGPoint(x: vx + w * 0.07, y: vt + h * 0.04))
        lava.addQuadCurve(to: CGPoint(x: vx - w * 0.07, y: vt + h * 0.04), control: CGPoint(x: vx, y: vt + h * 0.07))
        lava.closeSubpath()
        outlined(&c, lava, Color(hex: 0xFF6A3D))
        hills(&c, s, top: h * 0.52, bump: h * 0.06, count: 4, phase: -20, colour: Color(hex: 0x59C25E))
        for (fx, fy, fs) in [(0.08, 0.5, 0.11), (0.92, 0.52, 0.13), (0.42, 0.53, 0.08)] {
            palm(&c, at: CGPoint(x: w * CGFloat(fx), y: h * CGFloat(fy)), size: min(w, h) * CGFloat(fs))
        }
        dim(&c, s, from: h * 0.45)
    }

    private func dinoMoving(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let w = s.width, h = s.height
        if night {
            stars(&c, s, t: t, maxY: h * 0.25)
        } else {
            clouds(&c, s, t: t, maxY: h * 0.2)
        }
        // Smoke puffs rising from the volcano.
        for i in 0..<4 {
            let f = (t / 7 + Double(i) / 4).truncatingRemainder(dividingBy: 1)
            let r = min(w, h) * (0.025 + CGFloat(f) * 0.04)
            let x = w * 0.7 + CGFloat(sin(f * 6 + Double(i))) * 14
            let y = h * 0.24 - CGFloat(f) * h * 0.18
            c.fill(circle(x, y, r), with: .color(Color.white.opacity(0.7 * (1 - f))))
        }
        // Dinos join the scene as jobs get done, nodding their heads.
        let dinos: [(CGFloat, CGFloat, CGFloat, Color, Bool)] = [
            (0.28, 0.62, 0.22, Color(hex: 0x7ED957), false),
            (0.76, 0.66, 0.17, Color(hex: 0xFFB14E), true),
            (0.54, 0.72, 0.13, Color(hex: 0x6FC3FF), false)
        ]
        let shown = max(1, Int((Double(dinos.count) * progress).rounded(.up)))
        for (i, d) in dinos.prefix(shown).enumerated() {
            dino(&c, at: CGPoint(x: w * d.0, y: h * d.1), size: min(w, h) * d.2, colour: d.3, flipped: d.4,
                 nod: CGFloat(sin(t * 1.6 + Double(i) * 2)))
        }
    }

    /// A friendly long-neck dinosaur, facing right (or left when flipped).
    private func dino(_ c: inout GraphicsContext, at p: CGPoint, size: CGFloat, colour: Color, flipped: Bool, nod: CGFloat) {
        var d = c
        d.translateBy(x: p.x, y: p.y)
        if flipped { d.scaleBy(x: -1, y: 1) }
        d.scaleBy(x: size / 100, y: size / 100)
        let dark = Color.black.opacity(0.15)
        for x in [-30.0, -12.0, 14.0, 30.0] {
            let leg = Path(roundedRect: CGRect(x: x - 7, y: 10, width: 14, height: 34), cornerRadius: 6)
            outlined(&d, leg, colour, width: 4)
        }
        var tail = Path()
        tail.move(to: CGPoint(x: -38, y: 0))
        tail.addQuadCurve(to: CGPoint(x: -95, y: 24), control: CGPoint(x: -70, y: -4))
        tail.addQuadCurve(to: CGPoint(x: -36, y: 22), control: CGPoint(x: -66, y: 22))
        tail.closeSubpath()
        outlined(&d, tail, colour, width: 4)
        let body = Path(ellipseIn: CGRect(x: -48, y: -24, width: 96, height: 58))
        outlined(&d, body, colour, width: 4)
        d.fill(Path(ellipseIn: CGRect(x: -30, y: 6, width: 60, height: 22)), with: .color(dark))
        var neck = Path()
        neck.move(to: CGPoint(x: 22, y: -14))
        neck.addQuadCurve(to: CGPoint(x: 52, y: -78 + nod * 3), control: CGPoint(x: 46, y: -30))
        neck.addLine(to: CGPoint(x: 70, y: -74 + nod * 3))
        neck.addQuadCurve(to: CGPoint(x: 44, y: 4), control: CGPoint(x: 64, y: -20))
        neck.closeSubpath()
        outlined(&d, neck, colour, width: 4)
        let head = Path(ellipseIn: CGRect(x: 46, y: -96 + nod * 3, width: 44, height: 28))
        outlined(&d, head, colour, width: 4)
        d.fill(circle(76, -86 + nod * 3, 4), with: .color(Color(hex: 0x26150F)))
        d.fill(circle(77, -87 + nod * 3, 1.5), with: .color(.white))
        for (x, y) in [(-20.0, -14.0), (0.0, -20.0), (18.0, -14.0)] {
            d.fill(circle(x, y, 5), with: .color(dark))
        }
    }

    private func dinoFront(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        hills(&c, s, top: h * 0.82, bump: h * 0.03, count: 5, phase: 10, colour: Color(hex: 0x3FA34D))
        for i in 0..<9 {
            let x = w * (0.05 + CGFloat(i) * 0.11)
            fern(&c, at: CGPoint(x: x, y: h * (0.84 + CGFloat(i % 3) * 0.03)), size: min(w, h) * 0.05)
        }
        dim(&c, s, from: h * 0.79)
    }

    private func palm(_ c: inout GraphicsContext, at p: CGPoint, size: CGFloat) {
        var trunk = Path()
        trunk.move(to: CGPoint(x: p.x - size * 0.06, y: p.y))
        trunk.addQuadCurve(to: CGPoint(x: p.x + size * 0.04, y: p.y - size), control: CGPoint(x: p.x + size * 0.15, y: p.y - size * 0.5))
        trunk.addLine(to: CGPoint(x: p.x + size * 0.12, y: p.y - size))
        trunk.addQuadCurve(to: CGPoint(x: p.x + size * 0.06, y: p.y), control: CGPoint(x: p.x + size * 0.25, y: p.y - size * 0.5))
        trunk.closeSubpath()
        outlined(&c, trunk, Color(hex: 0xA8754A))
        let top = CGPoint(x: p.x + size * 0.08, y: p.y - size)
        for angle in [-160.0, -120.0, -60.0, -20.0, 20.0, 160.0] {
            let a = angle * .pi / 180
            let end = CGPoint(x: top.x + CGFloat(cos(a)) * size * 0.55, y: top.y + CGFloat(sin(a)) * size * 0.35 + size * 0.12)
            var leaf = Path()
            leaf.move(to: top)
            leaf.addQuadCurve(to: end, control: CGPoint(x: (top.x + end.x) / 2, y: min(top.y, end.y) - size * 0.18))
            leaf.addQuadCurve(to: top, control: CGPoint(x: (top.x + end.x) / 2, y: (top.y + end.y) / 2 + size * 0.02))
            outlined(&c, leaf, Color(hex: 0x3FAF4F))
        }
    }

    private func fern(_ c: inout GraphicsContext, at p: CGPoint, size: CGFloat) {
        for angle in [-130.0, -90.0, -50.0] {
            let a = angle * .pi / 180
            var leaf = Path()
            leaf.move(to: p)
            leaf.addQuadCurve(to: CGPoint(x: p.x + CGFloat(cos(a)) * size, y: p.y + CGFloat(sin(a)) * size),
                              control: CGPoint(x: p.x + CGFloat(cos(a)) * size * 0.3, y: p.y + CGFloat(sin(a)) * size * 0.9))
            c.stroke(leaf, with: .color(Color(hex: 0x2E8A3C)), style: StrokeStyle(lineWidth: 6, lineCap: .round))
        }
    }

    // MARK: Ocean

    private func seaBack(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        let colours = night ? [Color(hex: 0x1B3E7A), Color(hex: 0x0B1F4A), Color(hex: 0x06122E)]
                            : [Color(hex: 0x6FDCF5), Color(hex: 0x1F7FD6), Color(hex: 0x0D3F8F)]
        c.fill(Path(CGRect(origin: .zero, size: s)), with: .linearGradient(Gradient(colors: colours), startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        // Beams of light from the surface.
        for (i, fx) in [0.15, 0.4, 0.62, 0.85].enumerated() {
            var beam = Path()
            let x = w * CGFloat(fx)
            beam.move(to: CGPoint(x: x - w * 0.03, y: 0))
            beam.addLine(to: CGPoint(x: x + w * 0.03, y: 0))
            beam.addLine(to: CGPoint(x: x + w * (0.1 + CGFloat(i % 2) * 0.04), y: h * 0.75))
            beam.addLine(to: CGPoint(x: x - w * 0.02, y: h * 0.75))
            beam.closeSubpath()
            c.fill(beam, with: .linearGradient(Gradient(colors: [Color.white.opacity(night ? 0.06 : 0.16), .clear]),
                                               startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.75)))
        }
        // Rocks far away.
        hills(&c, s, top: h * 0.72, bump: h * 0.06, count: 3, phase: 30, colour: night ? Color(hex: 0x163061) : Color(hex: 0x2B6CB8))
    }

    private func seaMoving(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let w = s.width, h = s.height
        // Seaweed swaying.
        for i in 0..<7 {
            let x = w * (0.06 + CGFloat(i) * 0.15)
            let height = h * (0.18 + CGFloat(i % 3) * 0.06)
            let sway = CGFloat(sin(t * 1.2 + Double(i))) * w * 0.02
            var weed = Path()
            weed.move(to: CGPoint(x: x, y: h * 0.92))
            weed.addCurve(to: CGPoint(x: x + sway, y: h * 0.92 - height),
                          control1: CGPoint(x: x - w * 0.03, y: h * 0.92 - height * 0.35),
                          control2: CGPoint(x: x + w * 0.03 + sway, y: h * 0.92 - height * 0.7))
            c.stroke(weed, with: .color(line), style: StrokeStyle(lineWidth: 16, lineCap: .round))
            c.stroke(weed, with: .color(i % 2 == 0 ? Color(hex: 0x3FC06A) : Color(hex: 0x2EA358)), style: StrokeStyle(lineWidth: 11, lineCap: .round))
        }
        // Fish swim across, more as jobs get done; nearer fish are bigger and faster.
        let fishColours = [Color(hex: 0xFFB703), Color(hex: 0xFF6B6B), Color(hex: 0x4ECDC4), Color(hex: 0xA78BFA), Color(hex: 0xF72585), Color(hex: 0xFFD166), Color(hex: 0x06D6A0)]
        let shown = max(2, Int((Double(fishColours.count) * progress).rounded(.up)))
        for i in 0..<shown {
            let near = i % 3 == 0
            let size = min(w, h) * (near ? 0.07 : 0.045)
            let speed = near ? 26.0 : 15.0
            let leftward = i % 2 == 1
            let span = Double(w + size * 4)
            var x = CGFloat((t * speed + Double(i) * span / Double(shown)).truncatingRemainder(dividingBy: span)) - size * 2
            if leftward { x = w - x }
            let y = h * (0.16 + CGFloat((i * 37) % 50) / 100) + CGFloat(sin(t * 1.5 + Double(i))) * 8
            fish(&c, at: CGPoint(x: x, y: y), size: size, colour: fishColours[i % fishColours.count], facingLeft: leftward, t: t + Double(i))
        }
        // Bubbles rising.
        for i in 0..<14 {
            let f = (t / 9 + Double(i) / 14).truncatingRemainder(dividingBy: 1)
            let x = w * CGFloat((i * 71) % 100) / 100 + CGFloat(sin(f * 8 + Double(i))) * 6
            let y = h * (1 - CGFloat(f))
            let r = 3 + CGFloat(i % 4) * 2
            c.stroke(circle(x, y, r), with: .color(Color.white.opacity(0.55)), lineWidth: 2)
        }
    }

    private func fish(_ c: inout GraphicsContext, at p: CGPoint, size: CGFloat, colour: Color, facingLeft: Bool, t: Double) {
        var f = c
        f.translateBy(x: p.x, y: p.y)
        if facingLeft { f.scaleBy(x: -1, y: 1) }
        let wag = CGFloat(sin(t * 8)) * size * 0.12
        var tail = Path()
        tail.move(to: CGPoint(x: -size * 0.45, y: 0))
        tail.addLine(to: CGPoint(x: -size * 0.85, y: -size * 0.32 + wag))
        tail.addLine(to: CGPoint(x: -size * 0.85, y: size * 0.32 + wag))
        tail.closeSubpath()
        outlined(&f, tail, colour, width: 2.5)
        let body = Path(ellipseIn: CGRect(x: -size * 0.55, y: -size * 0.35, width: size * 1.1, height: size * 0.7))
        outlined(&f, body, colour, width: 2.5)
        f.fill(Path(CGRect(x: -size * 0.1, y: -size * 0.34, width: size * 0.12, height: size * 0.68)), with: .color(Color.white.opacity(0.45)))
        f.fill(circle(size * 0.28, -size * 0.06, size * 0.09), with: .color(.white))
        f.fill(circle(size * 0.3, -size * 0.06, size * 0.05), with: .color(Color(hex: 0x26150F)))
    }

    private func seaFront(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        hills(&c, s, top: h * 0.9, bump: h * 0.025, count: 5, phase: 0, colour: Color(hex: 0xF5D58A))
        // Coral and shells on the sand.
        for (fx, colour) in [(0.18, Color(hex: 0xFF7AA2)), (0.55, Color(hex: 0xFF9F43)), (0.82, Color(hex: 0xC084FC))] {
            let base = CGPoint(x: w * CGFloat(fx), y: h * 0.9)
            for (dx, height) in [(-0.025, 0.07), (0.0, 0.1), (0.025, 0.06)] {
                let x = base.x + w * CGFloat(dx)
                c.stroke(Path { $0.move(to: CGPoint(x: x, y: base.y)); $0.addLine(to: CGPoint(x: x, y: base.y - h * CGFloat(height))) },
                         with: .color(line), style: StrokeStyle(lineWidth: 18, lineCap: .round))
                c.stroke(Path { $0.move(to: CGPoint(x: x, y: base.y)); $0.addLine(to: CGPoint(x: x, y: base.y - h * CGFloat(height))) },
                         with: .color(colour), style: StrokeStyle(lineWidth: 13, lineCap: .round))
            }
        }
        for (fx, fy) in [(0.35, 0.95), (0.7, 0.96)] {
            outlined(&c, GameKidArt.star(center: CGPoint(x: w * CGFloat(fx), y: h * CGFloat(fy)), radius: min(w, h) * 0.028), Color(hex: 0xFF8A5B))
        }
        outlined(&c, Path(ellipseIn: CGRect(x: w * 0.9, y: h * 0.94, width: w * 0.04, height: h * 0.02)), Color(hex: 0xFFF1E0))
    }

    // MARK: Unicorns

    private func unicornBack(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        sky(&c, s, day: [Color(hex: 0xFFD6F0), Color(hex: 0xD8C8FF)], dusk: [Color(hex: 0xFFB8D9), Color(hex: 0xBFA8FF)],
            dark: [Color(hex: 0x2A2060), Color(hex: 0x5B3C8C)])
        sunOrMoon(&c, at: CGPoint(x: w * 0.85, y: h * 0.09), r: min(w, h) * 0.04)
        // A rainbow that gets brighter as jobs get done.
        let bands = [Color(hex: 0xFF6B6B), Color(hex: 0xFFA94D), Color(hex: 0xFFE066), Color(hex: 0x69DB7C), Color(hex: 0x4DABF7), Color(hex: 0xB197FC)]
        let center = CGPoint(x: w * 0.42, y: h * 0.5)
        let outer = min(w, h) * 0.5
        let thickness = outer * 0.07
        var rainbow = c
        rainbow.opacity = 0.45 + 0.55 * progress
        for (i, colour) in bands.enumerated() {
            var arc = Path()
            arc.addArc(center: center, radius: outer - CGFloat(i) * thickness, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
            rainbow.stroke(arc, with: .color(colour), lineWidth: thickness)
        }
        // A castle on a far hill.
        hills(&c, s, top: h * 0.42, bump: h * 0.05, count: 3, phase: 40, colour: night ? Color(hex: 0x473A80) : Color(hex: 0xCDB4FF))
        let cx = w * 0.78, cy = h * 0.37
        let unit = min(w, h) * 0.03
        for (dx, height) in [(-2.4, 4.0), (0.0, 5.5), (2.4, 4.0)] {
            let tower = Path(roundedRect: CGRect(x: cx + CGFloat(dx) * unit - unit * 0.8, y: cy - CGFloat(height) * unit, width: unit * 1.6, height: CGFloat(height) * unit + unit), cornerRadius: 3)
            outlined(&c, tower, Color(hex: 0xFFF0FA))
            var roof = Path()
            roof.move(to: CGPoint(x: cx + CGFloat(dx) * unit - unit, y: cy - CGFloat(height) * unit))
            roof.addLine(to: CGPoint(x: cx + CGFloat(dx) * unit, y: cy - CGFloat(height) * unit - unit * 2))
            roof.addLine(to: CGPoint(x: cx + CGFloat(dx) * unit + unit, y: cy - CGFloat(height) * unit))
            roof.closeSubpath()
            outlined(&c, roof, Color(hex: 0xFF8CC6))
        }
        let wall = Path(roundedRect: CGRect(x: cx - unit * 2.6, y: cy - unit * 2, width: unit * 5.2, height: unit * 3), cornerRadius: 3)
        outlined(&c, wall, Color(hex: 0xFFF0FA))
        outlined(&c, Path(roundedRect: CGRect(x: cx - unit * 0.6, y: cy - unit * 0.8, width: unit * 1.2, height: unit * 1.8), cornerRadius: unit * 0.6), Color(hex: 0xB197FC))
    }

    private func unicornMoving(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let w = s.width, h = s.height
        if night {
            stars(&c, s, t: t, maxY: h * 0.3)
        } else {
            clouds(&c, s, t: t, maxY: h * 0.22, colour: Color(hex: 0xFFFDFE))
        }
        // Sparkles drifting over the hills.
        for i in 0..<16 {
            let x = w * CGFloat((i * 61) % 100) / 100
            let y = h * (0.25 + CGFloat((i * 29) % 50) / 100)
            let twinkle = 0.5 + 0.5 * sin(t * 2 + Double(i) * 1.3)
            c.fill(GameKidArt.star(center: CGPoint(x: x, y: y + CGFloat(sin(t / 2 + Double(i))) * 6), radius: 4 + 5 * twinkle),
                   with: .color(Color.white.opacity(0.4 + 0.5 * twinkle)))
        }
    }

    private func unicornFront(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        hills(&c, s, top: h * 0.6, bump: h * 0.06, count: 3, phase: -40, colour: Color(hex: 0x9BE8C6))
        hills(&c, s, top: h * 0.78, bump: h * 0.05, count: 4, phase: 30, colour: Color(hex: 0xFFB8D9))
        hills(&c, s, top: h * 0.92, bump: h * 0.03, count: 5, phase: 0, colour: Color(hex: 0xCDB4FF))
        for i in 0..<14 {
            let x = w * (0.04 + CGFloat(i) * 0.07)
            let y = h * (0.66 + CGFloat((i * 37) % 30) / 100)
            let colour = [Color(hex: 0xFFFFFF), Color(hex: 0xFFE066), Color(hex: 0xFF8CC6)][i % 3]
            for k in 0..<5 {
                let a = Double(k) / 5 * 2 * .pi
                c.fill(circle(x + CGFloat(cos(a)) * 5, y + CGFloat(sin(a)) * 5, 4), with: .color(colour))
            }
            c.fill(circle(x, y, 3.5), with: .color(Color(hex: 0xFFB703)))
        }
        dim(&c, s, from: h * 0.55, amount: 0.22)
    }

    // MARK: Dance stage

    private func danceBack(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        c.fill(Path(CGRect(origin: .zero, size: s)),
               with: .linearGradient(Gradient(colors: [Color(hex: 0x2B0F4C), Color(hex: 0x5A1E7A)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.7)))
        // Curtains at each side, with folds.
        for side in [0.0, 1.0] {
            var curtain = Path()
            let edge = side == 0 ? w * 0.16 : w * 0.84
            let outerX: CGFloat = side == 0 ? -10 : w + 10
            curtain.move(to: CGPoint(x: outerX, y: 0))
            curtain.addLine(to: CGPoint(x: edge, y: 0))
            curtain.addQuadCurve(to: CGPoint(x: side == 0 ? w * 0.08 : w * 0.92, y: h * 0.72),
                                 control: CGPoint(x: side == 0 ? w * 0.2 : w * 0.8, y: h * 0.4))
            curtain.addLine(to: CGPoint(x: outerX, y: h * 0.72))
            curtain.closeSubpath()
            outlined(&c, curtain, Color(hex: 0xD7263D))
            var folds = c
            folds.clip(to: curtain)
            for k in 0..<4 {
                let x = side == 0 ? w * (0.02 + CGFloat(k) * 0.04) : w * (0.98 - CGFloat(k) * 0.04)
                folds.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: h * 0.72)) },
                             with: .color(Color(hex: 0xA8172B)), lineWidth: 6)
            }
        }
        // The top valance, scalloped.
        var valance = Path()
        valance.move(to: CGPoint(x: -10, y: 0))
        valance.addLine(to: CGPoint(x: w + 10, y: 0))
        valance.addLine(to: CGPoint(x: w + 10, y: h * 0.06))
        let scallops = 8
        for i in stride(from: scallops, to: 0, by: -1) {
            let x1 = w * CGFloat(i) / CGFloat(scallops), x0 = w * CGFloat(i - 1) / CGFloat(scallops)
            valance.addQuadCurve(to: CGPoint(x: x0, y: h * 0.06), control: CGPoint(x: (x0 + x1) / 2, y: h * 0.1))
        }
        valance.addLine(to: CGPoint(x: -10, y: h * 0.06))
        valance.closeSubpath()
        outlined(&c, valance, Color(hex: 0xB81D33))
        c.stroke(Path { $0.move(to: CGPoint(x: 0, y: h * 0.045)); $0.addLine(to: CGPoint(x: w, y: h * 0.045)) },
                 with: .color(Color(hex: 0xFFD21F)), lineWidth: 4)
    }

    private func danceMoving(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let w = s.width, h = s.height
        // Spotlights sweep the stage; more of them as jobs get done.
        let colours = [primary, highlight, secondary, Color(hex: 0xFF8CC6)]
        let shown = max(1, Int((Double(colours.count) * progress).rounded(.up)))
        for i in 0..<shown {
            let origin = CGPoint(x: w * (0.2 + CGFloat(i) * 0.2), y: h * 0.07)
            let sweep = sin(t * 0.6 + Double(i) * 1.7) * 0.12
            let target = CGPoint(x: origin.x + w * CGFloat(sweep) * 2, y: h * 0.82)
            var beam = Path()
            beam.move(to: CGPoint(x: origin.x - 8, y: origin.y))
            beam.addLine(to: CGPoint(x: origin.x + 8, y: origin.y))
            beam.addLine(to: CGPoint(x: target.x + w * 0.08, y: target.y))
            beam.addLine(to: CGPoint(x: target.x - w * 0.08, y: target.y))
            beam.closeSubpath()
            c.fill(beam, with: .linearGradient(Gradient(colors: [colours[i].opacity(0.45), colours[i].opacity(0.08)]),
                                               startPoint: origin, endPoint: target))
            c.fill(Path(ellipseIn: CGRect(x: target.x - w * 0.09, y: target.y - h * 0.02, width: w * 0.18, height: h * 0.04)),
                   with: .color(colours[i].opacity(0.3)))
        }
        // A disco ball, turning and glinting.
        let ball = CGPoint(x: w / 2, y: h * 0.13)
        let r = min(w, h) * 0.05
        c.stroke(Path { $0.move(to: CGPoint(x: ball.x, y: h * 0.06)); $0.addLine(to: CGPoint(x: ball.x, y: ball.y - r)) },
                 with: .color(Color(hex: 0xC9CED9)), lineWidth: 3)
        let disc = circle(ball.x, ball.y, r)
        c.fill(disc, with: .color(Color(hex: 0xC9D2E8)))
        var tiles = c
        tiles.clip(to: disc)
        let turn = CGFloat((t * 0.4).truncatingRemainder(dividingBy: 1))
        for row in 0..<6 {
            for col in 0..<7 {
                let x = ball.x - r + (CGFloat(col) + turn) * r / 3
                let y = ball.y - r + CGFloat(row) * r / 3
                let bright = (row + col) % 3 == 0
                tiles.fill(Path(CGRect(x: x + 1, y: y + 1, width: r / 3 - 2, height: r / 3 - 2)),
                           with: .color(bright ? Color.white : Color(hex: 0x9AA6C4)))
            }
        }
        c.stroke(disc, with: .color(line), lineWidth: lw)
        for i in 0..<6 {
            let a = Double(i) / 6 * 2 * .pi + t * 0.8
            let twinkle = 0.5 + 0.5 * sin(t * 3 + Double(i))
            c.fill(GameKidArt.star(center: CGPoint(x: ball.x + CGFloat(cos(a)) * r * 1.8, y: ball.y + CGFloat(sin(a)) * r * 1.4),
                                   radius: 4 + 4 * twinkle), with: .color(Color.white.opacity(0.4 + 0.5 * twinkle)))
        }
    }

    private func danceFront(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        let top = h * 0.72
        var floor = Path()
        floor.move(to: CGPoint(x: 0, y: top))
        floor.addLine(to: CGPoint(x: w, y: top))
        floor.addLine(to: CGPoint(x: w, y: h))
        floor.addLine(to: CGPoint(x: 0, y: h))
        floor.closeSubpath()
        c.fill(floor, with: .linearGradient(Gradient(colors: [Color(hex: 0xB9773F), Color(hex: 0xD99A5B)]),
                                            startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        // Planks that spread out towards the front.
        for i in 0...12 {
            let f = CGFloat(i) / 12
            c.stroke(Path { $0.move(to: CGPoint(x: w * (0.3 + f * 0.4), y: top)); $0.addLine(to: CGPoint(x: w * (f * 1.6 - 0.3), y: h)) },
                     with: .color(Color(hex: 0x8E5A2B).opacity(0.4)), lineWidth: 2)
        }
        c.fill(Path(CGRect(x: 0, y: top - 6, width: w, height: 10)), with: .color(Color(hex: 0x7A4A22)))
        c.stroke(Path(CGRect(x: -2, y: top - 6, width: w + 4, height: 10)), with: .color(line), lineWidth: lw)
        // Footlights along the edge.
        for i in 0..<10 {
            let x = w * (0.05 + CGFloat(i) * 0.1)
            c.fill(circle(x, top + 12, 6), with: .color(Color(hex: 0xFFE27A)))
        }
    }

    // MARK: Art studio

    private func artBack(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        c.fill(Path(CGRect(origin: .zero, size: s)), with: .color(Color(hex: 0xFFF3D6)))
        // Little spots on the wallpaper.
        for i in 0..<60 {
            let x = w * CGFloat((i * 89) % 100) / 100
            let y = h * 0.7 * CGFloat((i * 47) % 100) / 100
            c.fill(circle(x, y, 3), with: .color(Color(hex: 0xF2DDB0)))
        }
        // A window with the sky outside.
        let win = CGRect(x: w * 0.68, y: h * 0.12, width: w * 0.24, height: h * 0.22)
        var outside = c
        outside.clip(to: Path(roundedRect: win, cornerRadius: 10))
        sky(&outside, s)
        if night {
            outside.fill(circle(win.midX + win.width * 0.2, win.minY + win.height * 0.3, win.width * 0.09), with: .color(Color(hex: 0xFFF4C7)))
        } else {
            cloud(&outside, x: win.minX + win.width * 0.1, y: win.minY + win.height * 0.35, w: win.width * 0.5)
        }
        c.stroke(Path(roundedRect: win, cornerRadius: 10), with: .color(Color(hex: 0xA8754A)), lineWidth: 10)
        c.stroke(Path { $0.move(to: CGPoint(x: win.midX, y: win.minY)); $0.addLine(to: CGPoint(x: win.midX, y: win.maxY)) },
                 with: .color(Color(hex: 0xA8754A)), lineWidth: 6)
        // Paint splats on the wall.
        let splats = [Color(hex: 0xFF6B6B), Color(hex: 0x4DABF7), Color(hex: 0xFFD43B), Color(hex: 0x69DB7C)]
        for (i, colour) in splats.enumerated() {
            let p = CGPoint(x: w * (0.1 + CGFloat(i) * 0.15), y: h * (0.15 + CGFloat(i % 2) * 0.12))
            let r = min(w, h) * 0.03
            for k in 0..<7 {
                let a = Double(k) / 7 * 2 * .pi
                c.fill(circle(p.x + CGFloat(cos(a)) * r, p.y + CGFloat(sin(a)) * r, r * 0.5), with: .color(colour.opacity(0.55)))
            }
            c.fill(circle(p.x, p.y, r), with: .color(colour.opacity(0.55)))
        }
        // A shelf with paint pots.
        let shelfY = h * 0.48
        outlined(&c, Path(roundedRect: CGRect(x: w * 0.06, y: shelfY, width: w * 0.36, height: 14), cornerRadius: 4), Color(hex: 0xA8754A))
        for (i, colour) in ([Color(hex: 0xFF6B6B), Color(hex: 0xFFD43B), Color(hex: 0x4DABF7), Color(hex: 0x69DB7C), Color(hex: 0xB197FC)]).enumerated() {
            let x = w * (0.08 + CGFloat(i) * 0.065)
            let pot = Path(roundedRect: CGRect(x: x, y: shelfY - h * 0.05, width: w * 0.05, height: h * 0.05), cornerRadius: 6)
            outlined(&c, pot, Color(hex: 0xF4F6FB))
            c.fill(Path(roundedRect: CGRect(x: x + 3, y: shelfY - h * 0.05 + 3, width: w * 0.05 - 6, height: h * 0.015), cornerRadius: 4), with: .color(colour))
        }
    }

    private func artMoving(_ c: inout GraphicsContext, _ s: CGSize, _ t: Double) {
        let w = s.width, h = s.height
        // Bunting across the top, swaying.
        let colours = [primary, secondary, highlight, Color(hex: 0xFF8CC6), Color(hex: 0x69DB7C)]
        let count = 11
        for i in 0..<count {
            let x0 = w * CGFloat(i) / CGFloat(count)
            let x1 = w * CGFloat(i + 1) / CGFloat(count)
            func sag(_ x: CGFloat) -> CGFloat {
                let f = x / w
                return h * 0.04 + h * 0.05 * 4 * f * (1 - f)
            }
            let sway = CGFloat(sin(t * 1.4 + Double(i))) * 4
            var flag = Path()
            flag.move(to: CGPoint(x: x0 + 4, y: sag(x0 + 4)))
            flag.addLine(to: CGPoint(x: x1 - 4, y: sag(x1 - 4)))
            flag.addLine(to: CGPoint(x: (x0 + x1) / 2 + sway, y: sag((x0 + x1) / 2) + h * 0.05))
            flag.closeSubpath()
            outlined(&c, flag, colours[i % colours.count], width: 2)
        }
        var string = Path()
        string.move(to: CGPoint(x: 0, y: h * 0.04))
        string.addQuadCurve(to: CGPoint(x: w, y: h * 0.04), control: CGPoint(x: w / 2, y: h * 0.14))
        c.stroke(string, with: .color(Color(hex: 0x8E5A2B)), lineWidth: 2)
    }

    private func artFront(_ c: inout GraphicsContext, _ s: CGSize) {
        let w = s.width, h = s.height
        let top = h * 0.7
        c.fill(Path(CGRect(x: 0, y: top, width: w, height: h - top)),
               with: .linearGradient(Gradient(colors: [Color(hex: 0xD9A066), Color(hex: 0xC48A50)]), startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: h)))
        for i in 0..<8 {
            let y = top + (h - top) * CGFloat(i) / 8
            c.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: w, y: y)) },
                     with: .color(Color(hex: 0xA8754A).opacity(0.4)), lineWidth: 2)
        }
        c.stroke(Path { $0.move(to: CGPoint(x: 0, y: top)); $0.addLine(to: CGPoint(x: w, y: top)) }, with: .color(line), lineWidth: lw)
        // The easel, with a painting that fills in as jobs get done.
        let ex = w * 0.62, canvasTop = h * 0.42
        let cw = w * 0.26, ch = h * 0.22
        for (dx0, dx1) in [(-0.08, -0.12), (0.08, 0.12), (0.0, 0.0)] {
            c.stroke(Path { $0.move(to: CGPoint(x: ex + w * CGFloat(dx0), y: canvasTop - h * 0.03)); $0.addLine(to: CGPoint(x: ex + w * CGFloat(dx1), y: top + h * 0.12)) },
                     with: .color(Color(hex: 0x8E5A2B)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
        }
        let board = CGRect(x: ex - cw / 2, y: canvasTop, width: cw, height: ch)
        outlined(&c, Path(roundedRect: board, cornerRadius: 6), .white, width: 5)
        var paint = c
        paint.clip(to: Path(roundedRect: board.insetBy(dx: 8, dy: 8), cornerRadius: 4))
        let strokes: [(Color, CGFloat)] = [(Color(hex: 0x8FD3FF), 0.0), (Color(hex: 0x69DB7C), 0.65), (Color(hex: 0xFFD43B), 0.2),
                                           (Color(hex: 0xFF6B6B), 0.45), (Color(hex: 0xB197FC), 0.8)]
        let shown = max(1, Int((Double(strokes.count) * progress).rounded(.up)))
        for (i, stroke) in strokes.prefix(shown).enumerated() {
            switch i {
            case 0:   // sky
                paint.fill(Path(board), with: .color(stroke.0))
            case 1:   // grass
                paint.fill(Path(CGRect(x: board.minX, y: board.minY + ch * stroke.1, width: cw, height: ch)), with: .color(stroke.0))
            case 2:   // sun
                paint.fill(circle(board.minX + cw * 0.78, board.minY + ch * 0.25, ch * 0.13), with: .color(stroke.0))
            case 3:   // a little house
                paint.fill(Path(CGRect(x: board.minX + cw * 0.22, y: board.minY + ch * 0.42, width: cw * 0.24, height: ch * 0.26)), with: .color(stroke.0))
            default:  // flowers
                for k in 0..<4 {
                    paint.fill(circle(board.minX + cw * (0.58 + CGFloat(k) * 0.1), board.minY + ch * 0.8, ch * 0.05), with: .color(stroke.0))
                }
            }
        }
        // A tub of brushes by the easel.
        let tub = Path(roundedRect: CGRect(x: w * 0.82, y: top + h * 0.03, width: w * 0.07, height: h * 0.07), cornerRadius: 8)
        for (dx, colour) in [(-0.015, Color(hex: 0xFF6B6B)), (0.005, Color(hex: 0x4DABF7)), (0.02, Color(hex: 0xFFD43B))] {
            let x = w * (0.855 + CGFloat(dx))
            c.stroke(Path { $0.move(to: CGPoint(x: x, y: top + h * 0.05)); $0.addLine(to: CGPoint(x: x + CGFloat(dx) * w, y: top - h * 0.03)) },
                     with: .color(Color(hex: 0xA8754A)), style: StrokeStyle(lineWidth: 5, lineCap: .round))
            c.fill(circle(x + CGFloat(dx) * w, top - h * 0.035, 6), with: .color(colour))
        }
        outlined(&c, tub, Color(hex: 0x6EC1FF))
    }
}

// MARK: - Screenshot check

/// Every theme's background side by side, still, for the automatic screenshot check.
struct ThemeGalleryDemoView: View {
    var part: DayPart
    @EnvironmentObject private var store: MissionStore

    private let themes: [Sport] = [.league, .afl, .soccer, .cricket, .netball, .space, .dinosaurs, .sea, .unicorns, .dance, .art]

    var body: some View {
        GeometryReader { geo in
            let cellW = geo.size.width / 3, cellH = geo.size.height / 4
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(cellW), spacing: 0), count: 3), spacing: 0) {
                ForEach(themes) { sport in
                    ZStack(alignment: .bottomLeading) {
                        LivingStadiumBackground(part: part, progress: 0.7, paused: true)
                            .environment(\.palette, Palette(theme: store.settings.colorTheme, celebration: .footy, sport: sport))
                        Text(sport.label)
                            .font(.headline)
                            .padding(.horizontal, 10).padding(.vertical, 6)
                            .background(.ultraThinMaterial, in: Capsule())
                            .padding(10)
                    }
                    .frame(width: cellW, height: cellH)
                    .clipped()
                }
            }
        }
        .ignoresSafeArea()
    }
}
