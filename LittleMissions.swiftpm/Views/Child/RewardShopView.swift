import SwiftUI

/// The reward shop: the child swaps effort stars for rewards a grown-up has set.
struct RewardShopView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @State private var choosing: Reward?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Reward shop", systemImage: "gift.fill")
                .font(.title2.bold())
            Text("Swap your stars for a reward.")
                .font(.title3)
                .foregroundStyle(.secondary)

            if !store.claimsToApprove.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Asked for")
                        .font(.headline)
                    ForEach(store.claimsToApprove) { claim in
                        HStack(spacing: 12) {
                            IconView(icon: claim.icon, size: 30)
                                .frame(width: 46, height: 46)
                                .background(palette.primary.opacity(0.18), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(claim.title).font(.title3.weight(.semibold))
                                Text("Waiting for a grown-up's yes.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "hourglass")
                                .font(.title2)
                                .foregroundStyle(palette.primary)
                        }
                    }
                }
                .padding(16)
                .background(palette.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }

            if !store.claimsToGive.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Waiting for a grown-up")
                        .font(.headline)
                    ForEach(store.claimsToGive) { claim in
                        HStack(spacing: 12) {
                            IconView(icon: claim.icon, size: 30)
                                .frame(width: 46, height: 46)
                                .background(palette.highlight.opacity(0.25), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(claim.title).font(.title3.weight(.semibold))
                                Text("Show a grown-up to get it.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Image(systemName: "gift.fill")
                                .font(.title2)
                                .foregroundStyle(palette.highlight)
                                .gentleWobble()
                        }
                    }
                }
                .padding(16)
                .background(palette.highlight.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }

            if store.rewards.isEmpty {
                Text("A grown-up can add rewards in parent mode.")
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170, maximum: 260), spacing: 14)], spacing: 14) {
                    ForEach(store.rewards) { reward in
                        RewardCard(reward: reward) { choosing = reward }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sheet(item: $choosing) { reward in
            RewardSwapSheet(reward: reward)
                .environmentObject(store)
                .environment(\.palette, palette)
                .tint(palette.primary)
        }
    }
}

struct RewardCard: View {
    let reward: Reward
    let choose: () -> Void
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects
    @State private var nudge = 0

    private var canSwap: Bool { store.starsToSpend >= reward.cost }

    var body: some View {
        Button {
            if canSwap { choose() } else { nudge += 1 }
        } label: {
            VStack(spacing: 10) {
                IconView(icon: reward.icon, size: 56)
                    .frame(height: 70)
                Text(reward.title)
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(.primary)
                Text("\(reward.cost) ⭐️")
                    .font(.headline)
                    .foregroundStyle(.primary)
                if canSwap {
                    Text("Swap")
                        .font(.headline)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 22)
                        .padding(.vertical, 8)
                        .background(Color.green, in: Capsule())
                } else {
                    ProgressView(value: Double(min(store.starsToSpend, reward.cost)), total: Double(max(reward.cost, 1)))
                        .tint(palette.primary)
                    Text("\(reward.cost - store.starsToSpend) more stars")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 220)
            .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(canSwap ? Color.green : palette.primary.opacity(0.2), lineWidth: canSwap ? 3 : 2)
            )
        }
        .buttonStyle(SquishyButtonStyle())
        .modifier(ShakeEffect(shakes: CGFloat(nudge)))
        .animation(.default, value: nudge)
        .accessibilityLabel("\(reward.title), \(reward.cost) stars\(canSwap ? ", you can swap" : "")")
    }
}

/// Asks once, then shows the stars flying into the reward.
struct RewardSwapSheet: View {
    let reward: Reward
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects

    @State private var swapped = false
    @State private var flying = false
    @State private var pop = false
    @State private var cue = 0

    private let flyingStars = 7

    var body: some View {
        ZStack {
            if swapped && effects.showsConfetti {
                ConfettiBurst(pieceCount: 90, duration: 2.4).ignoresSafeArea()
            }
            VStack(spacing: 22) {
                ZStack {
                    IconView(icon: reward.icon, size: 110)
                        .frame(width: 180, height: 180)
                        .background(palette.highlight.opacity(0.2), in: Circle())
                        .scaleEffect(pop ? 1.12 : 1)
                    if swapped {
                        ForEach(0..<flyingStars, id: \.self) { index in
                            Image(systemName: "star.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(palette.highlight)
                                .offset(x: flying ? 0 : CGFloat(index - flyingStars / 2) * 46,
                                        y: flying ? 0 : 320)
                                .opacity(flying ? 0 : 1)
                                .scaleEffect(flying ? 0.3 : 1)
                                .animation(effects.animates
                                           ? .easeIn(duration: 0.6).delay(Double(index) * 0.08)
                                           : nil, value: flying)
                        }
                    }
                }
                .frame(height: 220)

                if swapped {
                    Text(store.settings.rewardApproval ? "Asked!" : "It's yours!")
                        .font(.largeTitle.bold())
                    Text(store.settings.rewardApproval
                         ? "A grown-up will say yes or not now. Your stars are kept safe until then."
                         : "Show a grown-up to get \(reward.title.lowercased()).")
                        .font(.title2)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    Button("Great!") { dismiss() }
                        .buttonStyle(BigButtonStyle(color: .green, height: 72))
                        .frame(maxWidth: 360)
                } else {
                    Text("Swap \(reward.cost) stars for \(reward.title)?")
                        .font(.title.bold())
                        .multilineTextAlignment(.center)
                    Text("You will have \(store.starsToSpend - reward.cost) stars left.")
                        .font(.title3)
                        .foregroundStyle(.secondary)
                    Button {
                        swap()
                    } label: {
                        Label(store.settings.rewardApproval ? "Ask a grown-up" : "Yes, swap my stars", systemImage: "gift.fill")
                    }
                    .buttonStyle(BigButtonStyle(color: .green, height: 72))
                    .frame(maxWidth: 360)
                    Button("Not now") { dismiss() }
                        .font(.title3)
                }
            }
            .padding(32)
        }
        .presentationDetents([.large])
        .softHaptic(.success, trigger: cue, enabled: effects.hapticsOn)
    }

    private func swap() {
        guard store.buyReward(reward) != nil else { dismiss(); return }
        swapped = true
        DispatchQueue.main.async { flying = true }
        let landing = effects.animates ? 0.6 + Double(flyingStars) * 0.08 : 0
        DispatchQueue.main.asyncAfter(deadline: .now() + landing) {
            cue += 1
            SoundCue.finish.play(effects)
            guard effects.animates else { return }
            withAnimation(.spring(response: 0.35, dampingFraction: 0.45)) { pop = true }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
                withAnimation(.spring(response: 0.4, dampingFraction: 0.7)) { pop = false }
            }
        }
    }
}
