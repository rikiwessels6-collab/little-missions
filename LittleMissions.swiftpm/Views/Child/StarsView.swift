import SwiftUI

/// The child's stars: how many, what they were for, and the reward ladder.
/// Also where the child picks their colours and celebration style.
struct StarsView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    totalCard
                    SeasonLadderView()
                    BadgesCard()
                    MyFactsView()
                    MyStylePicker()
                    ladder
                    recent
                }
                .padding()
            }
            .background(Theme.pageBackground)
            .navigationTitle("My stars")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Close") { dismiss() }
                }
            }
        }
    }

    private var totalCard: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "star.fill")
                    .font(.system(size: 60))
                    .foregroundStyle(palette.highlight)
                    .symbolEffect(.bounce, value: effects.animates ? store.starTotal : 0)
                Text("\(store.starTotal)")
                    .font(.system(size: 72, weight: .black, design: .rounded))
                    .contentTransition(.numericText(value: Double(store.starTotal)))
            }
            Text("Stars are for having a go, not only for finishing.")
                .font(.title3)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    /// Rewards shown as a ladder to climb, with a cup at the top.
    private var ladder: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Rewards")
                .font(.title2.bold())
            if store.rewards.isEmpty {
                Text("A grown-up can add rewards in parent mode.")
                    .foregroundStyle(.secondary)
            }
            ForEach(store.rewards.reversed()) { reward in
                let reached = store.starTotal >= reward.cost
                HStack(spacing: 14) {
                    IconView(icon: reward.icon, size: 34)
                        .frame(width: 54, height: 54)
                        .background((reached ? palette.highlight : Color.secondary).opacity(0.18), in: Circle())
                    VStack(alignment: .leading, spacing: 6) {
                        Text(reward.title).font(.title3.weight(.semibold))
                        ProgressView(value: Double(min(store.starTotal, reward.cost)), total: Double(max(reward.cost, 1)))
                            .tint(reached ? .green : palette.primary)
                        Text(reached ? "You have enough stars. Ask a grown-up." : "\(reward.cost - store.starTotal) more stars")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Text("\(reward.cost) ⭐️")
                        .font(.headline)
                }
                .padding(14)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
        }
    }

    private var recent: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recent stars").font(.title2.bold())
            if store.recentStars.isEmpty {
                Text("Start a mission to earn your first star.")
                    .foregroundStyle(.secondary)
            }
            ForEach(store.recentStars) { event in
                HStack {
                    Text(event.amount > 0 ? "⭐️ +\(event.amount)" : "🎁 \(event.amount)")
                        .font(.headline)
                        .frame(width: 80, alignment: .leading)
                    Text(event.reason)
                    Spacer()
                    Text(event.date.formatted(.dateTime.weekday(.abbreviated)))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Lets the child pick colours and how wins are celebrated.
struct MyStylePicker: View {
    @EnvironmentObject private var store: MissionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("My colours").font(.title2.bold())
            HStack(spacing: 14) {
                ForEach(ColorTheme.allCases) { theme in
                    let palette = Palette(theme: theme, celebration: store.settings.celebrationStyle)
                    let selected = store.settings.colorTheme == theme
                    Button {
                        var s = store.settings
                        s.colorTheme = theme
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { store.updateSettings(s) }
                    } label: {
                        VStack(spacing: 8) {
                            HStack(spacing: 0) {
                                palette.primary
                                palette.secondary
                                palette.highlight
                            }
                            .frame(height: 50)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .stroke(selected ? Color.primary : .clear, lineWidth: 3)
                            )
                            .scaleEffect(selected ? 1.05 : 1)
                            Text(theme.label)
                                .font(.subheadline.weight(selected ? .bold : .regular))
                                .foregroundStyle(.primary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .buttonStyle(SquishyButtonStyle())
                }
            }

            Text("My sport").font(.title3.bold())
                .padding(.top, 4)
            Picker("My sport", selection: Binding(
                get: { store.settings.sport },
                set: { value in
                    var s = store.settings
                    s.sport = value
                    store.updateSettings(s)
                })) {
                ForEach(Sport.allCases) { Text("\($0.ball) \($0.label)").tag($0) }
            }
            .pickerStyle(.segmented)
            .controlSize(.large)

            Text("When I finish").font(.title3.bold())
                .padding(.top, 4)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
                ForEach(CelebrationStyle.allCases) { style in
                    let unlocked = Season.isUnlocked(style, earned: store.starsEarned)
                    let selected = store.settings.celebrationStyle == style
                    Button {
                        guard unlocked else { return }
                        var s = store.settings
                        s.celebrationStyle = style
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.6)) { store.updateSettings(s) }
                    } label: {
                        VStack(spacing: 6) {
                            Text(unlocked ? (style == .footy ? store.settings.sport.ball : style.emoji) : "🔒")
                                .font(.system(size: 36))
                            Text(style == .footy ? "Goal" : style.label)
                                .font(.subheadline.weight(selected ? .bold : .regular))
                            if !unlocked, let level = Season.levels.first(where: { $0.unlocks == style }) {
                                Text("At \(level.name)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, minHeight: 100)
                        .background(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .fill(selected ? Color.primary.opacity(0.12) : Color(.tertiarySystemFill))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 18, style: .continuous)
                                .stroke(selected ? Color.primary : .clear, lineWidth: 2)
                        )
                        .opacity(unlocked ? 1 : 0.6)
                        .scaleEffect(selected ? 1.04 : 1)
                    }
                    .buttonStyle(SquishyButtonStyle())
                    .foregroundStyle(.primary)
                }
            }
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// The season ladder: rungs from Rookie to Legend, climbed with stars earned.
struct SeasonLadderView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects

    var body: some View {
        let earned = store.starsEarned
        let current = Season.level(for: earned)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("My season ladder").font(.title2.bold())
                Spacer()
                Text("\(current.icon) \(current.name)")
                    .font(.headline)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(palette.primary.opacity(0.15), in: Capsule())
            }
            if let next = Season.next(after: earned) {
                VStack(alignment: .leading, spacing: 6) {
                    ProgressView(value: Double(earned - current.stars), total: Double(next.stars - current.stars))
                        .tint(palette.primary)
                    Text("\(next.stars - earned) more stars to reach \(next.name)\(next.unlocks.map { ". That unlocks \($0.label)." } ?? ".")")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else {
                Text("You reached the top of the ladder!").font(.headline)
            }
            VStack(spacing: 0) {
                ForEach(Season.levels.reversed()) { level in
                    let reached = earned >= level.stars
                    let isCurrent = level == current
                    HStack(spacing: 12) {
                        Text(reached ? level.icon : "⚪️").font(.title2)
                            .frame(width: 40)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(level.name).font(.headline)
                                .foregroundStyle(reached ? .primary : .secondary)
                            if let unlock = level.unlocks {
                                Text("Unlocks \(unlock.emoji) \(unlock.label)")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        if isCurrent {
                            BuddyFigure(mood: .idle, size: 44)
                        } else {
                            Text("\(level.stars) ⭐️")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(isCurrent ? palette.primary.opacity(0.12) : .clear,
                                in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

/// Shown once when the child climbs to a new rung.
struct LevelUpOverlay: View {
    let level: SeasonLevel
    let close: () -> Void
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var pop = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea().onTapGesture(perform: close)
            if effects.showsConfetti { ConfettiBurst(pieceCount: 120, duration: 2.6).ignoresSafeArea() }
            VStack(spacing: 18) {
                BuddyFigure(mood: pop ? .cheer : .idle, size: 130, levelIcon: level.icon)
                Text("You moved up the ladder!")
                    .font(.title2.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text("\(level.icon) \(level.name)")
                    .font(.system(size: 44, weight: .black, design: .rounded))
                    .foregroundStyle(palette.primary)
                    .scaleEffect(pop ? 1 : 0.4)
                if let unlock = level.unlocks {
                    Text("New celebration: \(unlock.emoji) \(unlock.label). Pick it on My stars.")
                        .font(.title3)
                        .multilineTextAlignment(.center)
                }
                Button("Yes!", action: close)
                    .buttonStyle(BigButtonStyle(height: 64))
                    .frame(maxWidth: 320)
            }
            .padding(32)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
            .padding(24)
        }
        .onAppear {
            guard effects.animates else { pop = true; return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.5).delay(0.2)) { pop = true }
        }
        .softHaptic(.success, trigger: pop, enabled: effects.hapticsOn)
    }
}

/// Brave try badges earned.
struct BadgesCard: View {
    @EnvironmentObject private var store: MissionStore

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("My brave tries").font(.title2.bold())
                Spacer()
                BraveTryButton()
            }
            if store.braveTryCount == 0 {
                Text("Tried something new? Tap the button to earn a brave try badge.")
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 12) {
                        ForEach(store.recentBraveTries) { brave in
                            VStack(spacing: 4) {
                                Text("🏅").font(.system(size: 40))
                                Text(brave.what).font(.caption.weight(.semibold))
                                    .lineLimit(2).multilineTextAlignment(.center)
                                Text(brave.date.formatted(.dateTime.day().month())).font(.caption2).foregroundStyle(.secondary)
                            }
                            .frame(width: 96)
                        }
                    }
                }
            }
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
