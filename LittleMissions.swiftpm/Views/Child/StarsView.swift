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
                    ladder
                    MyStylePicker()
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
            Text(palette.isFooty ? "My ladder" : "Rewards")
                .font(.title2.bold())
            if store.rewards.isEmpty {
                Text("A grown-up can add rewards in parent mode.")
                    .foregroundStyle(.secondary)
            }
            if palette.isFooty, !store.rewards.isEmpty {
                HStack {
                    Spacer()
                    Text("🏆").font(.system(size: 56))
                        .gentleWobble(store.rewards.allSatisfy { store.starTotal >= $0.cost })
                    Spacer()
                }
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

            Text("When I finish").font(.title3.bold())
                .padding(.top, 4)
            Picker("When I finish", selection: Binding(
                get: { store.settings.celebrationStyle },
                set: { value in
                    var s = store.settings
                    s.celebrationStyle = value
                    store.updateSettings(s)
                })) {
                Text("⭐️ Stars").tag(CelebrationStyle.stars)
                Text("🏉 Footy goal").tag(CelebrationStyle.footy)
            }
            .pickerStyle(.segmented)
            .controlSize(.large)
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}
