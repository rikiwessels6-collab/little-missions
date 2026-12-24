import SwiftUI

// The child's side of the bounty board, the big goal jar and the highlight reel.

/// The game cards at the top of the job board: the season round, the goal jar and the bounty board.
struct BoardExtras: View {
    var body: some View {
        VStack(spacing: 14) {
            SeasonStrip()
            GoalJarCard()
            BountyBoardCard()
        }
    }
}

// MARK: - Bounty board

struct BountyBoardCard: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var cheer = 0
    @State private var justDone: UUID?

    var body: some View {
        if !store.bounties.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label("Bounty board", systemImage: "scroll.fill")
                        .font(.title3.weight(.heavy))
                    Spacer()
                    Text("Extra jobs for bonus stars")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ForEach(store.bounties) { bounty in
                    let done = store.isBountyDone(bounty.id)
                    HStack(spacing: 12) {
                        IconView(icon: bounty.icon, size: 34).frame(width: 46)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(bounty.title)
                                .font(.headline)
                                .foregroundStyle(done ? .secondary : .primary)
                            Text(String(repeating: "⭐️", count: max(1, min(5, bounty.stars))))
                                .font(.subheadline)
                        }
                        Spacer()
                        if done {
                            Label("Done", systemImage: "checkmark.seal.fill")
                                .font(.headline)
                                .foregroundStyle(.green)
                                .scaleEffect(justDone == bounty.id && effects.animates ? 1.15 : 1)
                        } else {
                            Button("I did it!") {
                                if store.doBounty(bounty) {
                                    justDone = bounty.id
                                    cheer += 1
                                    SoundCue.finish.play(effects)
                                }
                            }
                            .font(.headline)
                            .buttonStyle(.borderedProminent)
                            .tint(palette.primary)
                        }
                    }
                    .padding(.vertical, 4)
                    .accessibilityElement(children: .combine)
                }
                Text("Each one can be done once a day.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground.opacity(0.94), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .celebration(trigger: cheer, confetti: false, star: true)
            .softHaptic(.success, trigger: cheer, enabled: effects.hapticsOn)
            .animation(.spring(response: 0.4, dampingFraction: 0.6), value: justDone)
        }
    }
}

// MARK: - Goal jar

struct GoalJarCard: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects

    var body: some View {
        if let jar = store.goalJar, jar.givenAt == nil {
            let filled = min(store.goalJarStars, jar.stars)
            let left = max(0, jar.stars - filled)
            HStack(spacing: 16) {
                StarJar(fraction: jar.stars == 0 ? 1 : Double(filled) / Double(jar.stars), animated: effects.animates)
                    .frame(width: 84, height: 108)
                VStack(alignment: .leading, spacing: 6) {
                    Text("Saving for")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text("\(jar.icon) \(jar.title)")
                        .font(.title3.weight(.heavy))
                        .lineLimit(2)
                    if left == 0 {
                        Text("Your jar is full! Tell a grown-up.")
                            .font(.headline)
                            .foregroundStyle(palette.highlight)
                    } else {
                        Text(left == 1 ? "1 more star to fill the jar" : "\(left) more stars to fill the jar")
                            .font(.subheadline.weight(.semibold))
                        ProgressView(value: Double(filled), total: Double(max(jar.stars, 1)))
                            .tint(palette.highlight)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardBackground.opacity(0.94), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .accessibilityElement(children: .combine)
        }
    }
}

/// A glass jar that fills with gold stars.
struct StarJar: View {
    let fraction: Double
    var animated = true

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let jar = CGRect(x: 0, y: h * 0.14, width: w, height: h * 0.86)
            let level = max(0, min(1, fraction))
            ZStack(alignment: .bottom) {
                // Glass
                RoundedRectangle(cornerRadius: w * 0.22, style: .continuous)
                    .fill(Color.white.opacity(0.35))
                    .frame(width: jar.width, height: jar.height)
                // Stars inside
                RoundedRectangle(cornerRadius: w * 0.22, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.star, .orange], startPoint: .top, endPoint: .bottom))
                    .frame(width: jar.width, height: jar.height)
                    .mask(alignment: .bottom) {
                        Rectangle().frame(height: jar.height * level)
                    }
                    .overlay(alignment: .bottom) {
                        if level > 0.12 {
                            Text("⭐️⭐️\n⭐️")
                                .font(.system(size: w * 0.18))
                                .multilineTextAlignment(.center)
                                .padding(.bottom, jar.height * 0.08)
                        }
                    }
                RoundedRectangle(cornerRadius: w * 0.22, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.35), lineWidth: 3)
                    .frame(width: jar.width, height: jar.height)
                // Lid
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.brown.opacity(0.8))
                    .frame(width: w * 0.8, height: h * 0.12)
                    .offset(y: -jar.height)
            }
            .frame(width: w, height: h, alignment: .bottom)
            .animation(animated ? .spring(response: 0.8, dampingFraction: 0.75) : nil, value: level)
        }
        .accessibilityHidden(true)
    }
}

// MARK: - Highlight reel

/// The week's best bits, one at a time, from the match report.
struct HighlightReelView: View {
    let status: RoundStatus

    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var index = 0
    @State private var cheer = 0

    private let advance = Timer.publish(every: 3.5, on: .main, in: .common).autoconnect()

    enum Slide: Hashable {
        case stars(Int, Int)
        case bestDay(String, Int)
        case grandFinal([String])
        case bounties([String])
        case card(SeasonCard)
        case fairPlay(CheerNote)
        case brave([String])
        case end
    }

    private var slides: [Slide] {
        let h = store.highlights(for: status)
        var list: [Slide] = [.stars(h.stars, h.jobsDone)]
        if let best = h.bestDay { list.append(.bestDay(best.name, best.jobs)) }
        if !h.grandFinalJobs.isEmpty { list.append(.grandFinal(h.grandFinalJobs)) }
        if !h.bounties.isEmpty { list.append(.bounties(h.bounties)) }
        list += h.cards.map { .card($0) }
        list += h.fairPlay.prefix(3).map { .fairPlay($0) }
        if !h.braveTries.isEmpty { list.append(.brave(h.braveTries)) }
        list.append(.end)
        return list
    }

    var body: some View {
        let all = slides
        let slide = all[min(index, all.count - 1)]
        ZStack {
            LinearGradient(colors: [palette.primary, .black.opacity(0.85)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 24) {
                HStack {
                    Text("HIGHLIGHTS")
                        .font(.headline.weight(.black))
                        .foregroundStyle(palette.highlight)
                    Spacer()
                    Button("Close") { dismiss() }
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(.thinMaterial, in: Capsule())
                }
                // Progress dashes
                HStack(spacing: 6) {
                    ForEach(0..<all.count, id: \.self) { i in
                        Capsule()
                            .fill(i <= index ? Color.white : Color.white.opacity(0.3))
                            .frame(height: 5)
                    }
                }
                Spacer()
                content(slide)
                    .id(index)
                    .transition(effects.animates ? .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                                               removal: .move(edge: .leading).combined(with: .opacity)) : .opacity)
                Spacer()
                Text(index < all.count - 1 ? "Tap for the next one" : " ")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.7))
            }
            .padding()
        }
        .contentShape(Rectangle())
        .onTapGesture { next(count: all.count) }
        .onReceive(advance) { _ in
            if effects.animates && index < all.count - 1 { next(count: all.count) }
        }
        .celebration(trigger: cheer, confetti: true, star: false)
        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: index)
    }

    private func next(count: Int) {
        guard index < count - 1 else { return }
        index += 1
        SoundCue.pop.play(effects)
        if index == count - 1 { cheer += 1 }
    }

    @ViewBuilder
    private func content(_ slide: Slide) -> some View {
        switch slide {
        case .stars(let stars, let jobs):
            big("⭐️ \(stars)", "stars this week", detail: jobs == 1 ? "1 job done" : "\(jobs) jobs done")
        case .bestDay(let day, let jobs):
            big(day, "was your best day", detail: "\(jobs) jobs done")
        case .grandFinal(let jobs):
            list("Grand Final jobs", icon: "trophy.fill", items: jobs)
        case .bounties(let jobs):
            list("Bounties done", icon: "scroll.fill", items: jobs)
        case .card(let card):
            VStack(spacing: 14) {
                Text("New card!").font(.title.weight(.heavy)).foregroundStyle(.white)
                SeasonCardView(card: card, width: 240)
            }
        case .fairPlay(let note):
            VStack(spacing: 12) {
                Image(systemName: "star.circle.fill").font(.system(size: 70)).foregroundStyle(palette.highlight)
                Text("Fair play award").font(.title.weight(.heavy)).foregroundStyle(.white)
                Text("\"\(note.text)\"").font(.title2.weight(.semibold)).foregroundStyle(.white).multilineTextAlignment(.center)
                Text("from \(note.from), +\(note.fairPlayStars) stars").font(.headline).foregroundStyle(.white.opacity(0.8))
            }
        case .brave(let tries):
            list("Brave tries", icon: "bolt.heart.fill", items: tries)
        case .end:
            VStack(spacing: 16) {
                PlayerAvatarView(look: (store.settings.avatar ?? PlayerLook()).wearingOnlyUnlocked(starsEarned: store.starsEarned),
                                 size: 200, pose: .dance)
                Text("What a week, \(store.settings.spokenName)!")
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
            }
        }
    }

    private func big(_ title: String, _ subtitle: String, detail: String) -> some View {
        VStack(spacing: 10) {
            Text(title)
                .font(.system(size: 64, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
            Text(subtitle).font(.title2.weight(.bold)).foregroundStyle(.white)
            Text(detail).font(.title3).foregroundStyle(.white.opacity(0.8))
        }
    }

    private func list(_ title: String, icon: String, items: [String]) -> some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 60)).foregroundStyle(palette.highlight)
            Text(title).font(.title.weight(.heavy)).foregroundStyle(.white)
            ForEach(Array(items.prefix(4).enumerated()), id: \.offset) { _, item in
                Text(item).font(.title3.weight(.semibold)).foregroundStyle(.white)
            }
            if items.count > 4 {
                Text("and \(items.count - 4) more").font(.headline).foregroundStyle(.white.opacity(0.8))
            }
        }
    }
}
