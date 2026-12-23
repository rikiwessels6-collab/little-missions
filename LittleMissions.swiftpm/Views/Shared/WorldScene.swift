import SwiftUI

/// The living background for the themes that aren't a ball sport. Each world
/// fills up as jobs get done: more planets, dinos, fish, rainbows, lights or
/// paintings. `t` is the time, for gentle movement (0 when motion is off).
struct WorldScene: View {
    var theme: Sport
    var part: DayPart
    var progress: Double
    var t: Double

    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .top) {
                switch theme {
                case .space: space(w, h)
                case .dinosaurs: dinos(w, h)
                case .sea: sea(w, h)
                case .unicorns: unicorns(w, h)
                case .dance: stage(w, h)
                case .art: studio(w, h)
                default: Color.clear
                }
            }
            .frame(width: w, height: h)
        }
    }

    private func wave(_ period: Double, _ phase: Double = 0) -> CGFloat {
        CGFloat(sin((t / period + phase) * 2 * .pi))
    }

    /// How many of `max` things to show for the progress so far (at least `min`).
    private func count(_ max: Int, min: Int = 1) -> Int {
        Swift.max(min, Int((Double(max) * progress).rounded(.up)))
    }

    // MARK: Space

    private func space(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.03, green: 0.03, blue: 0.12), Color(red: 0.15, green: 0.08, blue: 0.3)],
                           startPoint: .top, endPoint: .bottom)
            Canvas { ctx, size in Self.drawStars(&ctx, size: size, t: t) }
            // Planets appear as jobs get done
            let planets: [(String, CGFloat, CGFloat, CGFloat)] = [("🪐", 0.18, 0.12, 70), ("🌕", 0.8, 0.08, 56), ("🌍", 0.65, 0.3, 60),
                                                                  ("☄️", 0.3, 0.32, 40), ("🌟", 0.9, 0.24, 34), ("🛸", 0.45, 0.16, 44)]
            ForEach(0..<count(planets.count), id: \.self) { i in
                let p = planets[i]
                Text(p.0).font(.system(size: p.3))
                    .position(x: w * p.1 + wave(9, Double(i) * 0.3) * 8, y: h * p.2 + wave(7, Double(i) * 0.2) * 6)
                    .transition(.scale.combined(with: .opacity))
            }
            // The launch pad, with the rocket rising as jobs get done
            Rectangle().fill(Color(white: 0.25)).frame(width: w, height: h * 0.12).position(x: w / 2, y: h * 0.94)
            Text("🚀").font(.system(size: 70))
                .rotationEffect(.degrees(-45))
                .position(x: w * 0.85, y: h * (0.82 - 0.45 * progress) + wave(0.4) * (progress > 0 ? 2 : 0))
        }
    }

    // MARK: Dinosaurs

    private func dinos(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: part == .bedtime
                           ? [Color(red: 0.08, green: 0.1, blue: 0.25), Color(red: 0.35, green: 0.2, blue: 0.3)]
                           : [Color(red: 0.6, green: 0.85, blue: 1.0), Color(red: 1.0, green: 0.85, blue: 0.6)],
                           startPoint: .top, endPoint: .bottom)
            // Volcanoes with a puff of smoke
            ForEach([0.22, 0.72], id: \.self) { fx in
                VolcanoShape().fill(Color(red: 0.42, green: 0.3, blue: 0.25))
                    .frame(width: w * 0.42, height: h * 0.3)
                    .position(x: w * fx, y: h * 0.42)
                Circle().fill(Color.white.opacity(0.55))
                    .frame(width: 40, height: 40)
                    .position(x: w * fx + wave(6) * 6, y: smokeY(h))
            }
            HillsShape().fill(Color(red: 0.3, green: 0.6, blue: 0.25))
                .frame(width: w, height: h * 0.5).position(x: w / 2, y: h * 0.78)
            // Palm leaves and the herd, which grows
            ForEach(0..<5, id: \.self) { i in
                Text("🌴").font(.system(size: 46)).position(x: w * (0.08 + CGFloat(i) * 0.22), y: h * 0.56)
            }
            let herd = ["🦕", "🦖", "🦕", "🦖", "🥚", "🦕"]
            ForEach(0..<count(herd.count), id: \.self) { i in
                Text(herd[i]).font(.system(size: 54))
                    .scaleEffect(x: i % 2 == 0 ? -1 : 1, y: 1)
                    .position(x: w * (0.12 + CGFloat(i) * 0.15), y: h * 0.68 - abs(wave(1.2, Double(i) * 0.3)) * 6)
                    .transition(.scale)
            }
        }
    }

    private func smokeY(_ h: CGFloat) -> CGFloat {
        let drift: Double = (t * 8).truncatingRemainder(dividingBy: 30)
        return h * 0.24 - CGFloat(drift)
    }

    // MARK: Ocean

    private func sea(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.3, green: 0.75, blue: 0.95), Color(red: 0.05, green: 0.25, blue: 0.55)],
                           startPoint: .top, endPoint: .bottom)
            // Light rays
            ForEach(0..<4, id: \.self) { i in
                Rectangle().fill(Color.white.opacity(0.08))
                    .frame(width: 50, height: h)
                    .rotationEffect(.degrees(18))
                    .position(x: w * (0.15 + CGFloat(i) * 0.25) + wave(8, Double(i)) * 10, y: h * 0.4)
            }
            // Bubbles rising
            Canvas { ctx, size in Self.drawBubbles(&ctx, size: size, t: t) }
            // Sand, weed and treasure
            Rectangle().fill(Color(red: 0.95, green: 0.85, blue: 0.6)).frame(width: w, height: h * 0.14).position(x: w / 2, y: h * 0.93)
            ForEach(0..<6, id: \.self) { i in
                Text("🌿").font(.system(size: 40))
                    .rotationEffect(.degrees(Double(wave(3, Double(i) * 0.2)) * 8), anchor: .bottom)
                    .position(x: w * (0.06 + CGFloat(i) * 0.18), y: h * 0.84)
            }
            Text(progress >= 1 ? "💰" : "🧰").font(.system(size: 50)).position(x: w * 0.82, y: h * 0.88)
            // Fish join as jobs get done
            ForEach(0..<count(Self.fish.count), id: \.self) { i in
                fishView(i, w: w, h: h)
            }
        }
    }

    private static let fish = ["🐠", "🐟", "🐡", "🐢", "🐙", "🐬", "🦀"]

    private func fishView(_ i: Int, w: CGFloat, h: CGFloat) -> some View {
        let span: Double = Double(w) + 120
        let speed: Double = 18 + Double(i) * 4
        let start: Double = Double(i) * span / 7
        let x: Double = (t * speed + start).truncatingRemainder(dividingBy: span) - 60
        let row: CGFloat = 0.15 + CGFloat(i % 4) * 0.14
        let y: CGFloat = h * row + wave(2, Double(i)) * 8
        return Text(Self.fish[i]).font(.system(size: 40))
            .scaleEffect(x: -1, y: 1)
            .position(x: CGFloat(x), y: y)
    }

    // MARK: Unicorns

    private func unicorns(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: part == .bedtime
                           ? [Color(red: 0.2, green: 0.12, blue: 0.4), Color(red: 0.55, green: 0.35, blue: 0.65)]
                           : [Color(red: 0.75, green: 0.85, blue: 1.0), Color(red: 1.0, green: 0.85, blue: 0.95)],
                           startPoint: .top, endPoint: .bottom)
            // The rainbow grows a band for each part of the progress
            let bands: [Color] = [.red, .orange, .yellow, .green, .blue, .purple]
            ForEach(0..<count(bands.count), id: \.self) { i in
                Circle().trim(from: 0.5, to: 1)
                    .stroke(bands[i].opacity(0.75), lineWidth: 14)
                    .frame(width: w * 0.9 - CGFloat(i) * 28, height: w * 0.9 - CGFloat(i) * 28)
                    .position(x: w / 2, y: h * 0.5)
            }
            ForEach(0..<3, id: \.self) { i in
                CloudShape().fill(.white.opacity(0.9))
                    .frame(width: 130, height: 46)
                    .position(x: w * (0.15 + CGFloat(i) * 0.35) + wave(10, Double(i)) * 14, y: h * (0.12 + CGFloat(i % 2) * 0.1))
            }
            HillsShape().fill(Color(red: 0.75, green: 0.92, blue: 0.75))
                .frame(width: w, height: h * 0.45).position(x: w / 2, y: h * 0.8)
            Text("🦄").font(.system(size: 70))
                .position(x: w * (0.15 + 0.6 * progress), y: h * 0.7 - abs(wave(0.8)) * 10)
            Canvas { ctx, size in Self.drawSparkles(&ctx, size: size, t: t) }
        }
    }

    // MARK: Dance

    private func stage(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.12, green: 0.05, blue: 0.2), Color(red: 0.3, green: 0.08, blue: 0.3)],
                           startPoint: .top, endPoint: .bottom)
            // Spotlights sweep; more come on as jobs get done
            ForEach(0..<count(4), id: \.self) { i in
                SpotlightShape()
                    .fill(LinearGradient(colors: [spotColour(i).opacity(0.45), Color.clear],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: w * 0.4, height: h * 0.85)
                    .rotationEffect(.degrees(Double(wave(4, Double(i) * 0.25)) * 18), anchor: .top)
                    .position(x: w * (0.15 + CGFloat(i) * 0.23), y: h * 0.42)
            }
            // Curtains
            ForEach([0.0, 1.0], id: \.self) { side in
                Rectangle()
                    .fill(LinearGradient(colors: [Color(red: 0.6, green: 0.05, blue: 0.12), Color(red: 0.35, green: 0.02, blue: 0.08)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: w * 0.14, height: h)
                    .position(x: side == 0 ? w * 0.07 : w * 0.93, y: h / 2)
            }
            // The stage floor
            Rectangle().fill(Color(red: 0.45, green: 0.28, blue: 0.15)).frame(width: w, height: h * 0.2).position(x: w / 2, y: h * 0.9)
            ForEach(0..<5, id: \.self) { i in
                Text(["🎵", "🎶", "✨", "🎵", "🎶"][i]).font(.system(size: 30))
                    .opacity(progress > Double(i) / 5 ? 0.9 : 0)
                    .position(x: w * (0.2 + CGFloat(i) * 0.15), y: h * 0.6 + wave(1.5, Double(i) * 0.2) * 14)
            }
        }
    }

    private func spotColour(_ i: Int) -> Color {
        let colours: [Color] = [palette.highlight, palette.secondary, Color.white, palette.primary]
        return colours[i % colours.count]
    }

    // MARK: Art

    private func studio(_ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            Color(red: 0.98, green: 0.95, blue: 0.88)
            // Paint splats on the wall
            Canvas { ctx, size in Self.drawSplats(&ctx, size: size) }
            // Frames fill with paintings as jobs get done
            let art = ["🌅", "🌻", "🐱", "🏠", "🌈", "🚀"]
            ForEach(0..<6, id: \.self) { i in
                let shown = i < count(art.count, min: 0)
                ZStack {
                    RoundedRectangle(cornerRadius: 4).fill(shown ? Color.white : Color.white.opacity(0.5))
                    if shown { Text(art[i]).font(.system(size: 36)).transition(.scale) }
                }
                .frame(width: 70, height: 56)
                .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color(red: 0.6, green: 0.42, blue: 0.2), lineWidth: 6))
                .position(x: w * (0.15 + CGFloat(i % 3) * 0.35), y: h * (0.15 + CGFloat(i / 3) * 0.2))
            }
            // Floor, easel and palette
            Rectangle().fill(Color(red: 0.75, green: 0.6, blue: 0.42)).frame(width: w, height: h * 0.2).position(x: w / 2, y: h * 0.9)
            Text("🎨").font(.system(size: 54)).position(x: w * 0.18, y: h * 0.86)
            Text("🖌️").font(.system(size: 44))
                .rotationEffect(.degrees(Double(wave(2)) * 10))
                .position(x: w * 0.82, y: h * 0.84)
        }
    }
}

extension WorldScene {
    static func drawBubbles(_ ctx: inout GraphicsContext, size: CGSize, t: Double) {
        let height: Double = Double(max(size.height, 1))
        for i in 0..<24 {
            let wobble: CGFloat = CGFloat(sin(t + Double(i))) * 6
            let x: CGFloat = CGFloat((i * 131) % 100) / 100 * size.width + wobble
            let speed: Double = 20 + Double(i % 5) * 6
            let rise: Double = (t * speed + Double(i) * 40).truncatingRemainder(dividingBy: height)
            let y: CGFloat = size.height - CGFloat(rise)
            let r: CGFloat = 4 + CGFloat(i % 4) * 2
            ctx.stroke(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(0.5)), lineWidth: 1.2)
        }
    }

    static func drawStars(_ ctx: inout GraphicsContext, size: CGSize, t: Double) {
        for i in 0..<90 {
            let x: CGFloat = CGFloat((i * 97) % 1000) / 1000 * size.width
            let y: CGFloat = CGFloat((i * 53) % 1000) / 1000 * size.height
            let speed: Double = 1 + Double(i % 4) * 0.4
            let twinkle: Double = 0.5 + 0.5 * sin(t * speed + Double(i))
            let r: CGFloat = i % 9 == 0 ? 2.4 : 1.3
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(0.3 + 0.6 * twinkle)))
        }
    }

    static func drawSparkles(_ ctx: inout GraphicsContext, size: CGSize, t: Double) {
        for i in 0..<30 {
            let x: CGFloat = CGFloat((i * 71) % 100) / 100 * size.width
            let y: CGFloat = CGFloat((i * 37) % 100) / 100 * size.height * 0.7
            let glow: Double = 0.5 + 0.5 * sin(t * 2 + Double(i))
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 3, height: 3)), with: .color(.white.opacity(glow)))
        }
    }

    static func drawSplats(_ ctx: inout GraphicsContext, size: CGSize) {
        let colours: [Color] = [.red, .orange, .yellow, .green, .blue, .purple, .pink]
        for i in 0..<18 {
            let x: CGFloat = CGFloat((i * 89) % 100) / 100 * size.width
            let y: CGFloat = CGFloat((i * 47) % 100) / 100 * size.height * 0.8
            let r: CGFloat = CGFloat(10 + (i % 5) * 6)
            ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r * 0.8)), with: .color(colours[i % colours.count].opacity(0.18)))
        }
    }
}

struct VolcanoShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX - r.width * 0.12, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX + r.width * 0.12, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct HillsShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.3))
        p.addQuadCurve(to: CGPoint(x: r.midX, y: r.minY + r.height * 0.25), control: CGPoint(x: r.width * 0.25, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.3), control: CGPoint(x: r.width * 0.75, y: r.minY + r.height * 0.05))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct SpotlightShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX - r.width * 0.06, y: r.minY))
        p.addLine(to: CGPoint(x: r.midX + r.width * 0.06, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}
