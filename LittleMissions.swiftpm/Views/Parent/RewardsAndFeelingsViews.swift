import SwiftUI

// MARK: - Rewards and stars

struct RewardsEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var editing: Reward?
    @State private var giving: Reward?
    @State private var bonusReason = ""
    @State private var fairPlay = false

    var body: some View {
        List {
            if !store.claimsToApprove.isEmpty {
                Section {
                    ForEach(store.claimsToApprove) { claim in
                        ClaimApprovalRow(claim: claim)
                    }
                } header: {
                    Text("Asking for")
                } footer: {
                    Text("Your child would like to swap stars for these. Stars are only taken when you say yes.")
                }
            }

            if !store.claimsToGive.isEmpty {
                Section {
                    ForEach(store.claimsToGive) { claim in
                        HStack {
                            IconView(icon: claim.icon, size: 24).frame(width: 34)
                            VStack(alignment: .leading) {
                                Text(claim.title)
                                Text("\(claim.cost) stars, \(claim.date.formatted(.dateTime.weekday(.wide).hour().minute()))")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("Given") { store.markClaimGiven(claim.id) }
                                .buttonStyle(.borderedProminent)
                        }
                        .swipeActions {
                            Button("Give stars back") { store.refundClaim(claim.id) }
                                .tint(.orange)
                        }
                    }
                } header: {
                    Text("To give")
                } footer: {
                    Text("Your child swapped stars for these in the reward shop. Tap Given when you hand it over. Swipe to give the stars back instead.")
                }
            }

            if store.goalJarFull, let jar = store.goalJar, jar.givenAt == nil {
                Section {
                    Label("The goal jar for \(jar.title) is full", systemImage: "trophy.fill")
                        .font(.headline)
                    Button("I gave the reward") { store.markGoalJarGiven() }
                }
            }

            Section {
                NavigationLink {
                    BountyEditorView()
                } label: {
                    Label("Bounty board (\(store.bounties.count))", systemImage: "scroll.fill")
                }
                NavigationLink {
                    GoalJarEditorView()
                } label: {
                    Label(store.goalJar.flatMap { $0.givenAt == nil ? "Big goal jar: \($0.title)" : nil } ?? "Big goal jar", systemImage: "trophy.circle.fill")
                }
            } footer: {
                Text("Extra jobs your child can pick for bonus stars, and one real reward the stars fill up towards.")
            }

            Section {
                NavigationLink {
                    SeasonSettingsView()
                } label: {
                    Label("Season, rounds and card packs", systemImage: "trophy.fill")
                }
            } footer: {
                Text("Each week is a round. Playing most days wins it and opens a card pack. The ladder lasts a whole season.")
            }

            Section {
                Button {
                    fairPlay = true
                } label: {
                    Label("Give fair play stars", systemImage: "star.circle.fill")
                        .font(.headline)
                }
            } footer: {
                Text("Extra stars for a good choice, like staying calm or sharing. Your child sees a fair play award on their board.")
            }

            Section {
                HStack {
                    Text("Stars now")
                    Spacer()
                    Text("\(store.starTotal) ⭐️").font(.headline)
                }
                HStack {
                    TextField("Give a bonus star for…", text: $bonusReason)
                    Button("Give") {
                        let reason = bonusReason.trimmingCharacters(in: .whitespaces)
                        store.awardStar(reason.isEmpty ? "A bonus star from a grown-up" : reason)
                        bonusReason = ""
                    }
                    .buttonStyle(.borderless)
                }
            } footer: {
                Text("Stars come from having a go at missions, each finished block, and finishing. They are never taken away for a hard day.")
            }

            Section {
                ForEach(store.rewards) { reward in
                    HStack {
                        IconView(icon: reward.icon, size: 24).frame(width: 34)
                        Button {
                            editing = reward
                        } label: {
                            VStack(alignment: .leading) {
                                Text(reward.title).foregroundStyle(.primary)
                                Text("\(reward.cost) stars").font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .buttonStyle(.borderless)
                        Spacer()
                        Button("Give") { giving = reward }
                            .buttonStyle(.bordered)
                            .disabled(store.starTotal < reward.cost)
                    }
                }
                .onDelete { offsets in
                    offsets.map { store.rewards[$0].id }.forEach { store.deleteReward(id: $0) }
                }
                Button {
                    editing = Reward(title: "", icon: "🎁", cost: 10)
                } label: {
                    Label("New reward", systemImage: "plus.circle.fill")
                }
            } header: {
                Text("Rewards")
            } footer: {
                Text("Your child can swap stars for these in the reward shop. \"Give\" swaps the stars for them, if you hand one over yourself.")
            }

            Section {
                Toggle("Unlock outfits with stars", isOn: Binding(
                    get: { store.settings.wardrobeUsesStars },
                    set: { var s = store.settings; s.wardrobeUsesStars = $0; store.updateSettings(s) }
                ))
            } header: {
                Text("Player wardrobe")
            } footer: {
                Text("When on, new outfits in the wardrobe open up as your child earns stars. Stars are not spent on them. When off, every outfit is free to try.")
            }
        }
        .navigationTitle("Rewards and stars")
        .sheet(isPresented: $fairPlay) {
            FairPlayAwardView().environmentObject(store)
        }
        .sheet(item: $editing) { reward in
            RewardEditor(reward: reward)
        }
        .confirmationDialog("Give this reward?", isPresented: Binding(
            get: { giving != nil }, set: { if !$0 { giving = nil } }
        ), titleVisibility: .visible, presenting: giving) { reward in
            Button("Give \(reward.title) for \(reward.cost) stars") { store.giveReward(reward) }
        }
    }
}

struct RewardEditor: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @State var reward: Reward

    var body: some View {
        NavigationStack {
            Form {
                TextField("Reward, for example Pick the movie", text: $reward.title)
                IconPickerRow(icon: $reward.icon)
                Stepper("Costs \(reward.cost) stars", value: $reward.cost, in: 1...500)
            }
            .navigationTitle(reward.title.isEmpty ? "New reward" : reward.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        if reward.title.trimmingCharacters(in: .whitespaces).isEmpty { reward.title = "Reward" }
                        store.saveReward(reward)
                        dismiss()
                    }
                }
            }
        }
    }
}

// MARK: - Feelings and brave tries

struct FeelingsAndBraveView: View {
    @EnvironmentObject private var store: MissionStore

    var body: some View {
        List {
            Section {
                if store.recentFeelings.isEmpty {
                    Text("No feelings checks yet. They come from the calm corner.")
                        .foregroundStyle(.secondary)
                }
                ForEach(store.recentFeelings.prefix(60)) { check in
                    HStack {
                        Text(check.feeling.face).font(.title2)
                        Text(check.feeling.label)
                        Spacer()
                        Text(check.date.formatted(.dateTime.weekday(.abbreviated).hour().minute()))
                            .foregroundStyle(.secondary)
                    }
                }
            } header: {
                Text("Feelings")
            } footer: {
                Text("From the calm corner. Patterns by time of day can help plan rests.")
            }

            Section("Brave tries") {
                if store.recentBraveTries.isEmpty {
                    Text("No brave tries yet.").foregroundStyle(.secondary)
                }
                ForEach(store.recentBraveTries.prefix(60)) { brave in
                    HStack {
                        Text("🏅")
                        Text(brave.what)
                        Spacer()
                        Text(brave.date.formatted(.dateTime.day().month())).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Feelings and brave tries")
    }
}

/// One reward the child asked for, with Yes and Not now.
struct ClaimApprovalRow: View {
    let claim: RewardClaim
    @EnvironmentObject private var store: MissionStore

    var body: some View {
        HStack {
            IconView(icon: claim.icon, size: 24).frame(width: 34)
            VStack(alignment: .leading) {
                Text(claim.title)
                Text("\(claim.cost) stars, \(claim.date.formatted(.dateTime.weekday(.wide).hour().minute()))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button("Not now") { store.declineClaim(claim.id) }
                .buttonStyle(.bordered)
            Button("Yes") { store.approveClaim(claim.id) }
                .buttonStyle(.borderedProminent)
                .disabled(store.starTotal < claim.cost)
        }
    }
}
