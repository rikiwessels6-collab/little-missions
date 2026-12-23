import SwiftUI

// MARK: - Set of six / the field

/// The jobs for this part of the day, played as a set of six (rugby league),
/// a run at goal (AFL) or an attack on goal (soccer).
struct FieldProgressCard: View {
    let done: Int
    let total: Int
    let part: DayPart
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects

    private var sport: Sport { palette.sport }
    private var progress: Double { Footy.fieldProgress(done: done, total: total) }
    private var finished: Bool { total > 0 && done >= total }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(headline)
                    .font(.title3.weight(.heavy))
                    .contentTransition(.numericText())
                Spacer()
                if sport == .league {
                    tackleDots
                } else if sport == .cricket {
                    Text("\(Footy.runs(done: done, total: total))/50")
                        .font(.title3.weight(.black))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .foregroundStyle(.white)
                        .background(palette.primary, in: Capsule())
                } else if sport == .afl {
                    Text(quarterLabel)
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(palette.primary.opacity(0.15), in: Capsule())
                }
            }
            field
                .frame(height: 64)
        }
        .padding(16)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .animation(effects.animates ? .spring(response: 0.6, dampingFraction: 0.75) : nil, value: done)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(headline)
    }

    private var headline: String {
        guard total > 0 else { return "No jobs to play" }
        if let w = WorldWords.words(for: sport) {
            if finished { return w.finished }
            return done == 0 ? w.start : w.fill(w.going, left: total - done)
        }
        switch sport {
        case .league:
            if finished { return "Try scored!" }
            if done == 0 { return "Kick-off! Six tackles to score." }
            return "Tackle \(max(1, Footy.tackle(done: done, total: total))) of 6"
        case .afl:
            if finished { return "Goal!" }
            if done == 0 { return "Ball up! Move it to the goals." }
            return "\(total - done) more to get in range"
        case .soccer:
            if finished { return "Goal!" }
            return done == 0 ? "Kick-off!" : "\(total - done) more to score"
        case .cricket:
            if finished { return "Fifty! Raise the bat!" }
            if done == 0 { return "Padded up. Every job is runs!" }
            return "\(50 - Footy.runs(done: done, total: total)) runs to your fifty"
        default:
            return "\(total - done) more to go"
        }
    }

    private var quarterLabel: String {
        switch part {
        case .morning: return "1st quarter"
        case .afterSchool: return "2nd quarter"
        case .bedtime: return "Last quarter"
        }
    }

    private var tackleDots: some View {
        let tackle = Footy.tackle(done: done, total: total)
        return HStack(spacing: 6) {
            ForEach(1...6, id: \.self) { number in
                Text("\(number)")
                    .font(.subheadline.weight(.heavy))
                    .frame(width: 30, height: 30)
                    .foregroundStyle(number <= tackle ? .white : .secondary)
                    .background(Circle().fill(number <= tackle ? palette.primary : Color(.tertiarySystemFill)))
                    .scaleEffect(number == tackle && effects.animates ? 1.12 : 1)
            }
        }
        .accessibilityHidden(true)
    }

    private var field: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let endZone: CGFloat = 54
            let runWidth = width - endZone - 24
            ZStack(alignment: .leading) {
                // Grass with field lines.
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(LinearGradient(colors: [Color.green.opacity(0.45), Color.green.opacity(0.7)],
                                         startPoint: .leading, endPoint: .trailing))
                HStack(spacing: 0) {
                    ForEach(0..<6, id: \.self) { _ in
                        Rectangle().fill(Color.white.opacity(0.35)).frame(width: 2)
                        Spacer()
                    }
                }
                .padding(.horizontal, 12)
                .frame(width: width - endZone)

                // The end: try line, goals or net.
                endMarker
                    .frame(width: endZone, height: geo.size.height)
                    .offset(x: width - endZone)

                // The ball.
                Text(sport.ball)
                    .font(.system(size: 34))
                    .rotationEffect(.degrees(finished ? (sport == .league ? 90 : 0) : progress * 360))
                    .offset(x: 12 + runWidth * progress + (finished ? 22 : 0))
                    .shadow(color: .black.opacity(0.2), radius: 2, y: 2)
            }
        }
    }

    @ViewBuilder
    private var endMarker: some View {
        switch sport {
        case .league:
            ZStack {
                Rectangle().fill(palette.highlight.opacity(finished ? 0.9 : 0.5))
                Text("TRY")
                    .font(.headline.weight(.black))
                    .rotationEffect(.degrees(-90))
                    .foregroundStyle(palette.primary)
            }
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        case .afl:
            HStack(alignment: .bottom, spacing: 6) {
                ForEach([0.55, 0.9, 0.9, 0.55], id: \.self) { h in
                    RoundedRectangle(cornerRadius: 2).fill(Color.white).frame(width: 4, height: 56 * h)
                }
            }
        case .soccer:
            ZStack {
                NetPattern().stroke(Color.white.opacity(0.6), lineWidth: 1).padding(6)
                RoundedRectangle(cornerRadius: 4).stroke(Color.white, lineWidth: 4).padding(4)
            }
        case .cricket:
            StumpsView(height: 48, falling: false)
        default:
            Text(WorldWords.words(for: sport)?.target ?? "⭐️")
                .font(.system(size: 40))
                .scaleEffect(finished ? 1.25 : 1)
        }
    }
}

// MARK: - Commentator

/// A short commentator call that drops in from the top, then goes away.
struct CommentatorBanner: View {
    let text: String
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "mic.fill")
                .font(.title3)
                .foregroundStyle(.white)
                .frame(width: 40, height: 40)
                .background(palette.primary, in: Circle())
            Text(text)
                .font(.title3.weight(.bold))
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().stroke(palette.highlight.opacity(0.6), lineWidth: 2))
        .shadow(color: .black.opacity(0.12), radius: 10, y: 4)
        .padding(.horizontal, 24)
        .accessibilityLabel("Commentator: \(text)")
    }
}

// MARK: - Golden point

struct GoldenPointBadge: View {
    let sport: Sport
    @Environment(\.effects) private var effects
    @State private var shine = false

    var body: some View {
        HStack(spacing: 10) {
            Text("⏱️").font(.title)
            VStack(alignment: .leading, spacing: 2) {
                Text(Footy.goldenPointTitle(sport: sport))
                    .font(.title3.weight(.black))
                Text("You finished early. Bonus star!")
                    .font(.subheadline)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(Theme.gold.opacity(shine ? 0.35 : 0.2), in: Capsule())
        .overlay(Capsule().stroke(Theme.gold, lineWidth: 2))
        .onAppear {
            guard effects.animates else { return }
            withAnimation(.easeInOut(duration: 1.4).repeatCount(2, autoreverses: true)) { shine = true }
        }
    }
}

// MARK: - Player of the match

struct PlayerOfMatchCard: View {
    let sport: Sport
    let name: String
    let starsToday: Int
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var pop = false

    var body: some View {
        VStack(spacing: 10) {
            Text(Footy.awardIcon(sport: sport))
                .font(.system(size: 64))
                .scaleEffect(pop ? 1 : 0.3)
                .rotationEffect(.degrees(pop ? 0 : -30))
            Text(Footy.awardTitle(sport: sport).uppercased())
                .font(.system(size: 28, weight: .black, design: .rounded))
                .foregroundStyle(palette.primary)
            Text(Footy.awardLine(sport: sport, name: name))
                .font(.title3)
                .multilineTextAlignment(.center)
            Label("\(starsToday) stars today, plus 3 for the award", systemImage: "star.fill")
                .font(.headline)
                .foregroundStyle(palette.highlight)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(palette.highlight.opacity(0.15), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onAppear {
            guard effects.animates else { pop = true; return }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.5).delay(0.4)) { pop = true }
        }
    }
}

// MARK: - The try moment

/// A full-width stadium moment when part of the day is done: the child's
/// player sprints in, dives over the line (or kicks, for soccer), the crowd
/// goes up with camera flashes, then the player jumps up cheering.
struct TryMomentStage: View {
    var title: String
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    enum Phase { case waiting, running, scoring, cheering }
    @State private var phase: Phase = .waiting

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            ZStack(alignment: .bottom) {
                StadiumBackdrop(crowdFill: 1)
                CameraFlashes()
                // The try line, or the stumps in cricket
                if palette.sport == .cricket {
                    StumpsView(height: 50).position(x: w * 0.82, y: geo.size.height - 50)
                } else {
                    Rectangle().fill(.white.opacity(0.85))
                        .frame(width: 4, height: 70)
                        .position(x: w * 0.7, y: geo.size.height - 40)
                }
                PlayerFigure(mood: mood, size: 150)
                    .rotationEffect(.degrees(phase == .scoring && dives ? 68 : 0), anchor: .bottom)
                    .offset(y: phase == .scoring && dives ? 34 : 0)
                    .position(x: playerX(w), y: geo.size.height - 82)
                Text(title)
                    .font(.system(size: phase == .cheering ? 64 : 20, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: palette.primary, radius: 0, x: 4, y: 4)
                    .shadow(color: .black.opacity(0.4), radius: 6)
                    .opacity(phase == .cheering ? 1 : 0)
                    .scaleEffect(phase == .cheering ? 1 : 0.3)
                    .position(x: w / 2, y: 52)
            }
        }
        .frame(height: 300)
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .accessibilityElement()
        .accessibilityLabel("\(title)! Your player scores.")
        .onAppear(perform: play)
    }

    private var mood: PlayerFigure.Mood {
        switch phase {
        case .waiting, .running: return .idle
        case .scoring:
            switch palette.sport {
            case .soccer: return .kick
            case .league, .afl: return .idle
            default: return .wave
            }
        case .cheering: return .cheer
        }
    }

    /// League and AFL players dive over the line; soccer kicks; cricket raises the bat.
    private var dives: Bool { palette.sport == .league || palette.sport == .afl }

    private func playerX(_ w: CGFloat) -> CGFloat {
        switch phase {
        case .waiting: return -80
        case .running: return w * 0.55
        case .scoring: return w * 0.72
        case .cheering: return w * 0.5
        }
    }

    private func play() {
        guard effects.animates else { phase = .cheering; return }
        withAnimation(.easeIn(duration: 0.7)) { phase = .running }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) { phase = .scoring }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.55)) { phase = .cheering }
        }
    }
}

/// Little bursts of light in the stands, like phones and cameras going off.
/// They go off for a few seconds during the moment, then stop, and only on
/// the Full effects setting.
private struct CameraFlashes: View {
    @Environment(\.effects) private var effects
    /// Set after a few seconds, so the timeline stops redrawing.
    @State private var over = false

    private var flashing: Bool { effects.ambientMotion && !over }

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: !flashing)) { context in
            if flashing {
                let t = context.date.timeIntervalSinceReferenceDate
                Canvas { ctx, size in
                    for i in 0..<14 {
                        let cycle = (t * 1.7 + Double(i) * 0.37).truncatingRemainder(dividingBy: 2.2)
                        guard cycle < 0.12 else { continue }
                        let x = CGFloat((i * 137) % 100) / 100 * size.width
                        let y = size.height * (0.16 + CGFloat((i * 59) % 100) / 100 * 0.26)
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 4, y: y - 4, width: 8, height: 8)), with: .color(.white))
                        ctx.fill(Path(ellipseIn: CGRect(x: x - 10, y: y - 10, width: 20, height: 20)), with: .color(.white.opacity(0.25)))
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .task {
            over = false
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            over = true
        }
    }
}

// MARK: - Cricket stumps

/// Three stumps and two bails. The bails fly off when `falling` is true.
struct StumpsView: View {
    var height: CGFloat = 60
    var falling = false

    var body: some View {
        let stumpWidth = height * 0.09
        ZStack(alignment: .bottom) {
            HStack(spacing: height * 0.11) {
                ForEach(0..<3, id: \.self) { i in
                    RoundedRectangle(cornerRadius: stumpWidth / 2)
                        .fill(LinearGradient(colors: [Color(red: 0.98, green: 0.93, blue: 0.8), Color(red: 0.85, green: 0.72, blue: 0.5)],
                                             startPoint: .leading, endPoint: .trailing))
                        .overlay(RoundedRectangle(cornerRadius: stumpWidth / 2).stroke(Color.black.opacity(0.35), lineWidth: 1))
                        .frame(width: stumpWidth, height: height)
                        .rotationEffect(.degrees(falling ? Double(i - 1) * 14 : 0), anchor: .bottom)
                }
            }
            HStack(spacing: 2) {
                ForEach(0..<2, id: \.self) { i in
                    Capsule().fill(Color(red: 0.9, green: 0.8, blue: 0.6))
                        .overlay(Capsule().stroke(Color.black.opacity(0.35), lineWidth: 0.8))
                        .frame(width: height * 0.2, height: height * 0.06)
                        .rotationEffect(.degrees(falling ? (i == 0 ? -60 : 75) : 0))
                        .offset(x: falling ? (i == 0 ? -height * 0.3 : height * 0.35) : 0,
                                y: falling ? -height * 0.35 : 0)
                }
            }
            .offset(y: -height + height * 0.03)
        }
        .frame(height: height * 1.1, alignment: .bottom)
        .accessibilityHidden(true)
    }
}
