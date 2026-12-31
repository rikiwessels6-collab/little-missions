import SwiftUI

// The season on the child's screens: this week's round on the job board,
// card packs to open, the Sunday match report, the card album and the
// season ladder on the stars page.

// MARK: - This week's round, on the job board

struct SeasonStrip: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    @State private var showPacks = false
    @State private var showShootout = false
    @State private var showReport: RoundStatus?

    var body: some View {
        if store.settings.seasonOn {
            let round = store.currentRound
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline) {
                    Text(roundTitle(round))
                        .font(.title3.weight(.heavy))
                    Spacer()
                    Text("\(store.seasonLevel.icon) \(store.seasonLevel.name)")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .background(palette.primary.opacity(0.15), in: Capsule())
                }
                RoundDots(days: round.days)
                Text(roundLine(round))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(round.result == .won ? .green : .secondary)
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { buttons(round) }
                    VStack(alignment: .leading, spacing: 10) { buttons(round) }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground.opacity(0.94), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .onAppear {
                store.ensureSeasonStart()
                store.awardSeasonCards()
            }
            .onChange(of: store.starPulse) { _, _ in store.awardSeasonCards() }
            .fullScreenCover(isPresented: $showPacks) {
                PackOpeningView()
                    .environmentObject(store)
                    .environment(\.effects, effects)
                    .environment(\.palette, palette)
            }
            .fullScreenCover(isPresented: $showShootout) {
                ShootoutView()
                    .environmentObject(store)
                    .environment(\.effects, effects)
                    .environment(\.palette, palette)
            }
            .fullScreenCover(item: $showReport) { status in
                MatchReportView(status: status)
                    .environmentObject(store)
                    .environment(\.effects, effects)
                    .environment(\.palette, palette)
            }
        }
    }

    @ViewBuilder
    private func buttons(_ round: RoundStatus) -> some View {
        let packs = store.unopenedCards.count
        if packs > 0 {
            Button {
                showPacks = true
            } label: {
                Label(packs == 1 ? "Open your card pack" : "Open \(packs) card packs", systemImage: "gift.fill")
            }
            .buttonStyle(BigButtonStyle(color: palette.highlight, height: 56))
            .gentleWobble(effects.animates)
        }
        if store.shootoutOpen {
            Button {
                showShootout = true
            } label: {
                Label("Penalty shootout", systemImage: "soccerball")
            }
            .buttonStyle(BigButtonStyle(color: palette.primary, height: 56))
        }
        if let report = reportToShow(round) {
            Button {
                showReport = report
            } label: {
                Label("Match report", systemImage: "newspaper.fill")
            }
            .buttonStyle(BigButtonStyle(color: palette.secondary, height: 56))
        }
    }

    /// Sunday shows this week's report; Monday shows last week's.
    private func reportToShow(_ round: RoundStatus) -> RoundStatus? {
        let weekday = Calendar.current.component(.weekday, from: Date())
        if weekday == 1 { return round }
        if weekday == 2 { return store.lastRound }
        return nil
    }

    private func roundTitle(_ round: RoundStatus) -> String {
        if round.isPreSeason { return "Pre-season" }
        if round.isGrandFinal { return "Grand Final week!" }
        return "Round \(round.round) of \(round.rounds)"
    }

    private func roundLine(_ round: RoundStatus) -> String {
        switch round.result {
        case .won: return "Round won! \(round.played) days played this week."
        case .draw: return "A draw this week. A new round starts Monday."
        case .playing:
            let left = round.daysToGo
            return left == 1 ? "Play 1 more day to win the round." : "Play \(left) more days to win the round."
        }
    }
}

/// Seven dots, Monday to Sunday: played, not yet, or a bye.
struct RoundDots: View {
    let days: [RoundDay]
    @Environment(\.palette) private var palette

    private let letters = ["M", "T", "W", "T", "F", "S", "S"]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                VStack(spacing: 4) {
                    ZStack {
                        Circle()
                            .fill(fill(day.state))
                            .frame(width: 34, height: 34)
                        if day.state == .played {
                            Image(systemName: "checkmark")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)
                        } else if day.state == .bye {
                            Text("bye").font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
                        }
                    }
                    Text(index < letters.count ? letters[index] : "")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label(day.state, index: index))
            }
        }
    }

    private func fill(_ state: RoundDay.State) -> Color {
        switch state {
        case .played: return palette.primary
        case .notPlayed, .upcoming: return Color.gray.opacity(0.18)
        case .bye: return Color.gray.opacity(0.08)
        }
    }

    private func label(_ state: RoundDay.State, index: Int) -> String {
        let names = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
        let name = index < names.count ? names[index] : ""
        switch state {
        case .played: return "\(name): played"
        case .notPlayed: return "\(name): not played yet"
        case .upcoming: return "\(name): still to come"
        case .bye: return "\(name): a bye"
        }
    }
}

// MARK: - A player card

struct SeasonCardView: View {
    let card: SeasonCard
    var width: CGFloat = 240
    /// Small album cards stand still to save battery.
    var live = true

    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects

    var body: some View {
        let design = store.cardDesign(card)
        let height = width * 1.4
        ZStack {
            RoundedRectangle(cornerRadius: width * 0.08, style: .continuous)
                .fill(LinearGradient(colors: [palette.primary, palette.secondary], startPoint: .top, endPoint: .bottom))
            if card.shiny {
                ShinyFoil(animated: live && effects.ambientMotion)
                    .clipShape(RoundedRectangle(cornerRadius: width * 0.08, style: .continuous))
            }
            VStack(spacing: width * 0.03) {
                HStack {
                    Text(card.round > 0 ? "ROUND \(card.round)" : "PRE-SEASON")
                        .font(.system(size: width * 0.055, weight: .heavy, design: .rounded))
                    Spacer()
                    Image(systemName: design.icon)
                        .font(.system(size: width * 0.08, weight: .bold))
                }
                .foregroundStyle(.white)
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.18))
                        .frame(width: width * 0.72, height: width * 0.72)
                    PlayerAvatarView(look: look, size: width * 0.78, pose: live ? design.pose : .idle)
                }
                .frame(height: width * 0.8)
                Text(design.title)
                    .font(.system(size: width * 0.11, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(design.line)
                    .font(.system(size: width * 0.06, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                if card.shiny {
                    Label("RARE SHINY", systemImage: "sparkles")
                        .font(.system(size: width * 0.05, weight: .heavy))
                        .foregroundStyle(palette.highlight)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(.black.opacity(0.25), in: Capsule())
                }
            }
            .padding(width * 0.07)
        }
        .frame(width: width, height: height)
        .overlay(
            RoundedRectangle(cornerRadius: width * 0.08, style: .continuous)
                .strokeBorder(card.shiny ? palette.highlight : .white.opacity(0.7), lineWidth: width * 0.025)
        )
        .shadow(color: .black.opacity(0.2), radius: width * 0.04, y: width * 0.02)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(design.title) card\(card.shiny ? ", rare shiny" : ""), \(card.round > 0 ? "round \(card.round)" : "pre-season")")
    }

    private var look: PlayerLook {
        (store.settings.avatar ?? PlayerLook()).wearingOnlyUnlocked(starsEarned: store.starsEarned)
    }
}

/// A rainbow sheen that slides across a shiny card.
struct ShinyFoil: View {
    var animated: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 20.0, paused: !animated)) { context in
            let t = animated ? context.date.timeIntervalSinceReferenceDate : 0
            let shift = CGFloat((t / 3).truncatingRemainder(dividingBy: 1))
            LinearGradient(colors: [.clear, .white.opacity(0.55), .pink.opacity(0.35), .cyan.opacity(0.35), .yellow.opacity(0.35), .clear],
                           startPoint: UnitPoint(x: -1 + shift * 2, y: 0),
                           endPoint: UnitPoint(x: shift * 2, y: 1))
                .blendMode(.screen)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Opening a pack

struct PackOpeningView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    /// A demo card for the screenshot check.
    var demoCard: SeasonCard? = nil

    enum Stage { case pack, bursting, revealed }

    /// Taps it takes to burst the pack open: each one shakes it harder and makes it glow.
    private let tapsToOpen = 3

    @State private var stage: Stage = .pack
    @State private var card: SeasonCard?
    @State private var taps = 0
    @State private var shakes = 0
    @State private var flapOff = false
    @State private var cardIn = false
    @State private var bursts = 0
    @State private var cheer = 0

    var body: some View {
        ZStack {
            LinearGradient(colors: [palette.primary.opacity(0.9), .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            if stage == .revealed {
                Sunburst(color: card?.shiny == true ? palette.highlight : .white)
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
            if bursts > 0 && effects.animates {
                GeometryReader { geo in
                    ImpactBurst(at: CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.45),
                                colors: [palette.highlight, .white, palette.secondary],
                                sparkCount: card?.shiny == true ? 34 : 22, radius: 240, duration: 1.2)
                }
                .id(bursts)
            }
            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    Button("Close") { dismiss() }
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.thinMaterial, in: Capsule())
                }
                Spacer()
                if let card, stage == .revealed {
                    SeasonCardView(card: card, width: 300)
                        .shadow(color: card.shiny ? palette.highlight.opacity(0.9) : .black.opacity(0.4),
                                radius: card.shiny ? 34 : 16)
                        .scaleEffect(cardIn ? 1 : 0.15)
                        .rotationEffect(.degrees(cardIn ? 0 : -540))
                        .offset(y: cardIn ? 0 : 180)
                    SlamText(text: card.shiny ? "A RARE SHINY CARD!" : "NEW CARD!", size: 42,
                             color: card.shiny ? palette.highlight : .white)
                    Text("It's in your album now.")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.85))
                } else {
                    pack
                        .modifier(GameShakeEffect(amount: 5 + CGFloat(taps) * 6, shakes: CGFloat(shakes)))
                        .animation(.linear(duration: 0.35), value: shakes)
                        .scaleEffect(stage == .bursting ? 1.3 : 1 + CGFloat(taps) * 0.05)
                        .opacity(stage == .bursting ? 0 : 1)
                        .animation(.spring(response: 0.3, dampingFraction: 0.45), value: taps)
                        .animation(.easeIn(duration: 0.25), value: stage)
                        .onTapGesture { tap() }
                    Text(tapPrompt)
                        .font(.title2.weight(.heavy))
                        .foregroundStyle(.white)
                        .contentTransition(.opacity)
                        .animation(.easeInOut(duration: 0.2), value: taps)
                    if effects.animates {
                        HStack(spacing: 12) {
                            ForEach(0..<tapsToOpen, id: \.self) { i in
                                Circle()
                                    .fill(i < taps ? palette.highlight : .white.opacity(0.3))
                                    .frame(width: 18, height: 18)
                                    .scaleEffect(i < taps ? 1.3 : 1)
                                    .animation(.spring(response: 0.3, dampingFraction: 0.4), value: taps)
                            }
                        }
                        .accessibilityHidden(true)
                    }
                }
                Spacer()
                if stage == .revealed {
                    Button(store.unopenedCards.isEmpty || demoCard != nil ? "Done" : "Open the next pack") { next() }
                        .buttonStyle(BigButtonStyle(color: palette.highlight, height: 64))
                        .frame(maxWidth: 420)
                }
            }
            .padding()
        }
        .celebration(trigger: cheer, confetti: true, star: false)
        .softHaptic(.success, trigger: cheer, enabled: effects.hapticsOn)
        .softHaptic(.impact(weight: .heavy), trigger: taps, enabled: effects.hapticsOn)
        .onAppear {
            card = demoCard ?? store.unopenedCards.first
            if demoCard != nil { reveal(animated: false) }
        }
    }

    private var tapPrompt: String {
        guard effects.animates else { return "Tap the pack to open it" }
        switch taps {
        case 0: return "Tap the pack to open it!"
        case tapsToOpen - 1: return "One more tap!"
        default: return "Keep tapping!"
        }
    }

    private var pack: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(LinearGradient(colors: [palette.highlight, palette.primary], startPoint: .topLeading, endPoint: .bottomTrailing))
            ShinyFoil(animated: effects.ambientMotion)
                .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            VStack(spacing: 12) {
                Image(systemName: "star.circle.fill")
                    .font(.system(size: 80))
                    .foregroundStyle(.white)
                Text("PLAYER CARDS")
                    .font(.system(size: 30, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                if let card {
                    Text(card.round > 0 ? "Round \(card.round)" : "Pre-season")
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.white.opacity(0.9))
                }
            }
            // The tear strip along the top, which flies off when the pack bursts.
            VStack {
                ZigZag()
                    .stroke(.white.opacity(0.8), style: StrokeStyle(lineWidth: 3, dash: [6, 4]))
                    .frame(height: 14)
                    .padding(.top, 24)
                    .offset(y: flapOff ? -260 : 0)
                    .rotationEffect(.degrees(flapOff ? 40 : 0))
                    .opacity(flapOff ? 0 : 1)
                Spacer()
            }
        }
        .frame(width: 260, height: 360)
        // It glows brighter with each tap.
        .shadow(color: palette.highlight.opacity(0.25 * Double(taps)), radius: 10 + CGFloat(taps) * 14)
        .shadow(color: .black.opacity(0.35), radius: 16, y: 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Card pack. Tap to open.")
        .accessibilityAddTraits(.isButton)
    }

    private func tap() {
        guard stage == .pack, card != nil else { return }
        guard effects.animates else {
            SoundCue.pop.play(effects)
            reveal(animated: false)
            return
        }
        taps += 1
        shakes += 1
        SoundCue.pop.play(effects)
        guard taps >= tapsToOpen else { return }
        stage = .bursting
        withAnimation(.easeIn(duration: 0.25)) { flapOff = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { reveal(animated: true) }
    }

    private func reveal(animated: Bool) {
        guard let card else { return }
        if demoCard == nil { store.openCard(card.id) }
        withAnimation(.easeOut(duration: 0.3)) { stage = .revealed }
        if animated {
            cardIn = false
            bursts += 1
            withAnimation(.spring(response: 0.75, dampingFraction: 0.55)) { cardIn = true }
        } else {
            cardIn = true
        }
        SoundCue.sparkle.play(effects)
        if card.shiny {
            // A rare one gets the crowd as well.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { SoundCue.finish.play(effects) }
        }
        if card.shiny || effects.showsConfetti { cheer += 1 }
    }

    private func next() {
        guard demoCard == nil, let upNext = store.unopenedCards.first else {
            dismiss()
            return
        }
        card = upNext
        taps = 0
        flapOff = false
        cardIn = false
        stage = .pack
    }
}

/// A zig-zag line for the top of a card pack.
struct ZigZag: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let steps = 14
        let w = rect.width / CGFloat(steps)
        p.move(to: CGPoint(x: rect.minX, y: rect.midY))
        for i in 0..<steps {
            let x = rect.minX + CGFloat(i) * w
            p.addLine(to: CGPoint(x: x + w / 2, y: i.isMultiple(of: 2) ? rect.minY : rect.maxY))
            p.addLine(to: CGPoint(x: x + w, y: rect.midY))
        }
        return p
    }
}

// MARK: - The Sunday match report

struct MatchReportView: View {
    let status: RoundStatus

    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @ObservedObject private var speaker = Speaker.shared
    @State private var showReel = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 22) {
                    VStack(spacing: 8) {
                        Text(headline)
                            .font(.system(size: 40, weight: .black, design: .rounded))
                            .multilineTextAlignment(.center)
                        Text(resultText)
                            .font(.system(size: 56, weight: .black, design: .rounded))
                            .foregroundStyle(status.result == .won ? palette.highlight : palette.primary)
                    }
                    PlayerAvatarView(look: (store.settings.avatar ?? PlayerLook()).wearingOnlyUnlocked(starsEarned: store.starsEarned),
                                     size: 170, pose: status.result == .won ? .cheer : .wave)
                    VStack(spacing: 10) {
                        RoundDots(days: status.days)
                            .padding(.bottom, 6)
                        statRow("Days played", "\(status.played) of \(status.days.filter { $0.state != .bye }.count)")
                        statRow("Jobs done", "\(jobsDone)")
                        statRow("Stars this week", "\(starsThisWeek)")
                        statRow("Ladder", "\(store.seasonLevel.icon) \(store.seasonLevel.name)")
                    }
                    .padding(18)
                    .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    Text(nextText)
                        .font(.title3.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Theme.cardBackground, in: Capsule())
                    Button {
                        showReel = true
                    } label: {
                        Label("Play my highlights", systemImage: "play.rectangle.fill")
                    }
                    .buttonStyle(BigButtonStyle(color: palette.highlight, height: 60))
                    .frame(maxWidth: 420)
                    if store.settings.readAloudOn {
                        Button {
                            if speaker.isSpeaking { speaker.stop() } else { speaker.speak(spoken) }
                        } label: {
                            Label(speaker.isSpeaking ? "Stop" : "Read it to me", systemImage: speaker.isSpeaking ? "stop.fill" : "speaker.wave.2.fill")
                        }
                        .buttonStyle(BigButtonStyle(color: palette.primary, height: 60))
                        .frame(maxWidth: 420)
                    }
                }
                .padding()
                .frame(maxWidth: 700)
                .frame(maxWidth: .infinity)
            }
            .background(ThemedPageBackground())
            .fullScreenCover(isPresented: $showReel) {
                HighlightReelView(status: status)
                    .environmentObject(store)
                    .environment(\.palette, palette)
                    .environment(\.effects, effects)
            }
            .navigationTitle("Match report")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") {
                        speaker.stop()
                        dismiss()
                    }
                }
            }
        }
    }

    private var headline: String {
        if status.isPreSeason { return "Pre-season" }
        return status.isGrandFinal ? "Grand Final week" : "Round \(status.round)"
    }

    private var resultText: String {
        switch status.result {
        case .won: return "WIN!"
        case .draw: return "DRAW"
        case .playing: return status.daysToGo == 0 ? "WIN!" : "\(status.daysToGo) to go"
        }
    }

    private var nextText: String {
        if status.isGrandFinal { return "That's the end of the season. Your cards and outfits stay with you." }
        if status.isPreSeason { return "Next week: another pre-season round." }
        return "Next week: Round \(min(status.round + 1, status.rounds))."
    }

    private var jobsDone: Int {
        status.days.reduce(0) { $0 + (store.data.tilesDone[$1.dateKey]?.count ?? 0) }
    }

    private var starsThisWeek: Int {
        status.days.reduce(0) { $0 + store.starsEarned(on: $1.dateKey) }
    }

    /// Written to be read aloud: short sentences, the way a person would say it.
    private var spoken: String {
        let name = store.settings.spokenName
        let week = status.isPreSeason ? "pre-season" : (status.isGrandFinal ? "Grand Final week" : "round \(status.round)")
        var lines = ["Here's your match report for \(week), \(name)."]
        switch status.result {
        case .won: lines.append("You won the round. Great work!")
        case .draw: lines.append("This one was a draw. That's okay, a new round starts on Monday.")
        case .playing:
            lines.append(status.daysToGo == 1 ? "Just one more day and the round is yours." : "Play \(status.daysToGo) more days to win the round.")
        }
        let days = status.played == 1 ? "one day" : "\(status.played) days"
        let jobs = jobsDone == 1 ? "one job" : "\(jobsDone) jobs"
        lines.append("You played \(days) and did \(jobs).")
        if starsThisWeek > 0 {
            lines.append(starsThisWeek == 1 ? "You earned one star." : "You earned \(starsThisWeek) stars.")
        }
        lines.append("On the ladder, you're \(store.seasonLevel.name).")
        lines.append(nextText)
        return lines.joined(separator: " ")
    }

    private func statRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.title3)
            Spacer()
            Text(value).font(.title3.weight(.bold))
        }
    }
}

// MARK: - The season on the stars page

struct SeasonRoundsCard: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var showAlbum = false

    var body: some View {
        let round = store.currentRound
        let levels = Season.levels(for: store.settings.sport)
        let thresholds = store.seasonThresholds
        let won = round.seasonKey.map { store.roundsWon(seasonKey: $0) } ?? 0
        let current = store.seasonLevelIndex
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("My season").font(.title2.bold())
                Spacer()
                Text(round.isPreSeason ? "Pre-season" : "Round \(round.round) of \(round.rounds)")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.primary.opacity(0.15), in: Capsule())
            }
            Text(round.isPreSeason
                 ? "The season starts soon. Win pre-season rounds for bonus cards."
                 : "\(won) round\(won == 1 ? "" : "s") won. Win a round by playing most days of the week.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            VStack(spacing: 0) {
                ForEach(Array(levels.enumerated()).reversed(), id: \.offset) { index, level in
                    let reached = index <= current
                    HStack(spacing: 12) {
                        Text(reached ? level.icon : "⚪️").font(.title2).frame(width: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(level.name).font(.headline)
                                .foregroundStyle(reached ? .primary : .secondary)
                            if index > 0, index < thresholds.count {
                                Text("\(thresholds[index]) round\(thresholds[index] == 1 ? "" : "s") won")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if index == current {
                            PlayerFigure(mood: .idle, size: 44)
                        }
                    }
                    .padding(.vertical, 6)
                    .padding(.horizontal, 10)
                    .background(index == current ? palette.primary.opacity(0.12) : .clear,
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
            }
            Button {
                showAlbum = true
            } label: {
                Label("My card album (\(store.openedCards.count))", systemImage: "rectangle.stack.fill")
            }
            .buttonStyle(BigButtonStyle(color: palette.primary, height: 56))
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .sheet(isPresented: $showAlbum) {
            CardAlbumView()
                .environmentObject(store)
                .environment(\.palette, palette)
                .environment(\.effects, effects)
        }
    }
}

struct CardAlbumView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var big: SeasonCard?

    var body: some View {
        NavigationStack {
            ScrollView {
                if store.openedCards.isEmpty {
                    Text("Win a round to get your first card pack.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                        .padding(40)
                }
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 16)], spacing: 16) {
                    ForEach(store.openedCards) { card in
                        SeasonCardView(card: card, width: 150, live: false)
                            .onTapGesture { big = card }
                    }
                }
                .padding()
            }
            .background(ThemedPageBackground())
            .navigationTitle("My card album")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Close") { dismiss() } }
            }
            .sheet(item: $big) { card in
                SeasonCardView(card: card, width: 300)
                    .environmentObject(store)
                    .environment(\.palette, palette)
                    .environment(\.effects, effects)
                    .padding(30)
                    .presentationDetents([.large])
            }
        }
    }
}

// MARK: - Screenshot check

/// Shows one season screen for the automatic screenshot check: -seasonDemo pack|report|shootout|album
struct SeasonDemoView: View {
    let page: String
    @EnvironmentObject private var store: MissionStore

    var body: some View {
        Group {
            switch page {
            case "pack":
                PackOpeningView(demoCard: SeasonCard(id: "demo-r3", seasonKey: "demo", round: 3, design: 2,
                                                     shiny: true, earnedAt: Date(), opened: true))
            case "report":
                MatchReportView(status: store.currentRound)
            case "shootout":
                ShootoutView()
            case "highlights":
                HighlightReelView(status: store.currentRound)
            case "extras":
                ScrollView {
                    VStack(spacing: 20) {
                        GoalJarCard()
                        BountyBoardCard()
                    }
                    .padding()
                }
                .background(ThemedPageBackground())
                .onAppear { SeasonDemoData.seedExtras(store) }
            default:
                ScrollView {
                    VStack(spacing: 20) {
                        SeasonStrip()
                        SeasonRoundsCard()
                    }
                    .padding()
                }
                .background(ThemedPageBackground())
            }
        }
        .environment(\.palette, Palette(theme: store.settings.colorTheme, celebration: store.settings.celebrationStyle,
                                         cheers: store.settings.teamCheers, sport: store.settings.sport))
        .environment(\.effects, EffectsStyle(level: .calm, soundsOn: false, hapticsOn: false))
    }
}

/// Demo bounty board and goal jar for the screenshot check only.
@MainActor
enum SeasonDemoData {
    static func seedExtras(_ store: MissionStore) {
        guard ProcessInfo.processInfo.arguments.contains("-seasonDemo") else { return }
        if store.bounties.isEmpty {
            BountyIdeas.all.prefix(3).forEach { store.saveBounty($0) }
        }
        if store.goalJar == nil {
            store.setGoalJar(GoalJar(title: "A Lions game", icon: "🏉", stars: 120,
                                     startedAt: Date().addingTimeInterval(-60 * 60 * 24 * 30)))
        }
    }
}
