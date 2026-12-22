import SwiftUI

/// The job board's background: a living stadium. The sky follows the part of
/// the day, clouds drift by day and stars twinkle at bedtime, floodlights glow
/// in the evening, and the stands fill with fans as jobs get done. Kept soft
/// so the tiles stay easy to read. It stops moving when motion is turned down.
struct LivingStadiumBackground: View {
    var part: DayPart
    /// How many of today's jobs are done, from 0 to 1. Fills the crowd.
    var progress: Double

    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !effects.animates)) { context in
            let t = effects.animates ? context.date.timeIntervalSinceReferenceDate : 0
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                ZStack(alignment: .top) {
                    sky
                    if night {
                        stars(t: t, w: w, h: h)
                    } else {
                        sun.position(x: w * 0.82, y: h * 0.09)
                        clouds(t: t, w: w, h: h)
                    }
                    stands(t: t, w: w, h: h)
                    grass(w: w, h: h)
                    // A soft wash keeps the tiles easy to read.
                    Rectangle().fill(washColor)
                }
                .frame(width: w, height: h)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
        .animation(.easeInOut(duration: 0.8), value: part)
        .animation(.easeInOut(duration: 0.8), value: progress)
    }

    private var night: Bool { part == .bedtime }
    private var evening: Bool { part != .morning }

    private var washColor: Color {
        colorScheme == .dark ? Color.black.opacity(0.35) : Color.white.opacity(0.42)
    }

    private var sky: some View {
        let colours: [Color]
        switch part {
        case .morning:
            colours = [Color(red: 0.55, green: 0.78, blue: 1.0), Color(red: 1.0, green: 0.86, blue: 0.7)]
        case .afterSchool:
            colours = [Color(red: 0.35, green: 0.62, blue: 0.95), Color(red: 1.0, green: 0.72, blue: 0.5)]
        case .bedtime:
            colours = [Color(red: 0.05, green: 0.07, blue: 0.2), Color(red: 0.2, green: 0.17, blue: 0.4)]
        }
        return LinearGradient(colors: colours, startPoint: .top, endPoint: .bottom)
    }

    private var sun: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(red: 1, green: 0.93, blue: 0.6), Color(red: 1, green: 0.8, blue: 0.3).opacity(0)],
                                 center: .center, startRadius: 6, endRadius: 60))
            .frame(width: 120, height: 120)
    }

    private func clouds(t: Double, w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            ForEach(0..<4, id: \.self) { i in
                let speed = 8.0 + Double(i) * 3
                let span = Double(w) + 240
                let x = (t * speed + Double(i) * span / 4).truncatingRemainder(dividingBy: span) - 120
                CloudShape()
                    .fill(.white.opacity(0.85))
                    .frame(width: 140 - CGFloat(i) * 15, height: 46 - CGFloat(i) * 4)
                    .position(x: CGFloat(x), y: h * (0.05 + CGFloat(i % 3) * 0.06))
            }
        }
    }

    private func stars(t: Double, w: CGFloat, h: CGFloat) -> some View {
        Canvas { ctx, size in
            for i in 0..<60 {
                let x = CGFloat((i * 97) % 1000) / 1000 * size.width
                let y = CGFloat((i * 53) % 1000) / 1000 * size.height * 0.3
                let twinkle = 0.5 + 0.5 * sin(t * (1.2 + Double(i % 5) * 0.3) + Double(i))
                let r: CGFloat = i % 7 == 0 ? 2.2 : 1.3
                ctx.fill(Path(ellipseIn: CGRect(x: x, y: y, width: r, height: r)), with: .color(.white.opacity(0.35 + 0.6 * twinkle)))
            }
        }
    }

    private func stands(t: Double, w: CGFloat, h: CGFloat) -> some View {
        let top = h * 0.3
        let height = h * 0.2
        return ZStack(alignment: .top) {
            // Roof and floodlight towers
            Rectangle().fill(Color(white: 0.25)).frame(width: w, height: 10).position(x: w / 2, y: top - 4)
            ForEach([0.08, 0.92], id: \.self) { fx in
                floodlight(t: t).position(x: w * fx, y: top - 50)
            }
            // The stand with fans, filling as jobs get done
            Rectangle().fill(Color(white: night ? 0.18 : 0.32)).frame(width: w, height: height).position(x: w / 2, y: top + height / 2)
            Fans(fill: 0.15 + progress * 0.85, t: t, colours: [palette.primary, palette.secondary, palette.highlight, .white])
                .frame(width: w, height: height)
                .position(x: w / 2, y: top + height / 2)
            // Advertising boards in the team colours
            HStack(spacing: 0) {
                ForEach(0..<6, id: \.self) { i in
                    Rectangle().fill(i % 2 == 0 ? palette.primary : palette.secondary)
                }
            }
            .frame(width: w, height: 8)
            .position(x: w / 2, y: top + height + 4)
        }
    }

    private func floodlight(t: Double) -> some View {
        VStack(spacing: 0) {
            ZStack {
                if evening {
                    Circle()
                        .fill(RadialGradient(colors: [Color.white.opacity(night ? 0.55 : 0.3), .clear],
                                             center: .center, startRadius: 4, endRadius: 70))
                        .frame(width: 140, height: 140)
                }
                RoundedRectangle(cornerRadius: 3).fill(evening ? Color(red: 1, green: 0.98, blue: 0.85) : Color(white: 0.75))
                    .frame(width: 30, height: 14)
            }
            .frame(height: 30)
            Rectangle().fill(Color(white: 0.3)).frame(width: 4, height: 70)
        }
    }

    private func grass(w: CGFloat, h: CGFloat) -> some View {
        let top = h * 0.5 + 8
        return ZStack {
            LinearGradient(colors: [Color(red: 0.32, green: 0.7, blue: 0.32), Color(red: 0.2, green: 0.52, blue: 0.22)],
                           startPoint: .top, endPoint: .bottom)
            HStack(spacing: 0) {
                ForEach(0..<10, id: \.self) { i in
                    Rectangle().fill(i % 2 == 0 ? Color.white.opacity(0.07) : .clear)
                }
            }
        }
        .frame(width: w, height: h - top)
        .position(x: w / 2, y: top + (h - top) / 2)
        .brightness(night ? -0.25 : 0)
    }
}

/// Fans in the stand. More of them as `fill` goes up; they bob and wave a little.
private struct Fans: View {
    var fill: Double
    var t: Double
    var colours: [Color]

    var body: some View {
        Canvas { ctx, size in
            let rows = 6
            let spacing: CGFloat = 11
            let cols = Int(size.width / spacing)
            for r in 0..<rows {
                for c in 0..<cols {
                    let seed = (r * 131 + c * 37 + r * c * 7) % 100
                    guard Double(seed) / 100 < fill else { continue }
                    let bob = CGFloat(sin(t * 3 + Double(c) * 0.7 + Double(r))) * 1.5
                    let x = CGFloat(c) * spacing + (r % 2 == 0 ? spacing / 2 : 0)
                    let y = CGFloat(r) * size.height / CGFloat(rows) + 4 + bob
                    let colour = colours[(r + c * 3) % colours.count]
                    // Head and shirt
                    ctx.fill(Path(ellipseIn: CGRect(x: x + 1, y: y, width: 6, height: 6)), with: .color(Color(red: 0.95, green: 0.8, blue: 0.68)))
                    ctx.fill(Path(roundedRect: CGRect(x: x, y: y + 6, width: 8, height: 6), cornerRadius: 2), with: .color(colour))
                    // Some fans wave a flag
                    if seed % 9 == 0 {
                        let wave = CGFloat(sin(t * 5 + Double(c))) * 2
                        ctx.fill(Path(CGRect(x: x + 6 + wave, y: y - 6, width: 6, height: 4)), with: .color(colours[(c + 1) % colours.count]))
                    }
                }
            }
        }
    }
}

struct CloudShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.addEllipse(in: CGRect(x: r.minX, y: r.minY + r.height * 0.35, width: r.width * 0.45, height: r.height * 0.65))
        p.addEllipse(in: CGRect(x: r.minX + r.width * 0.25, y: r.minY, width: r.width * 0.45, height: r.height * 0.9))
        p.addEllipse(in: CGRect(x: r.minX + r.width * 0.5, y: r.minY + r.height * 0.25, width: r.width * 0.5, height: r.height * 0.75))
        return p
    }
}
