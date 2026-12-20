import SwiftUI
import Charts

// MARK: - Rewards and stars

struct RewardsEditorView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var editing: Reward?
    @State private var giving: Reward?
    @State private var bonusReason = ""

    var body: some View {
        List {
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
                Text("\"Give\" swaps stars for the reward when you hand it over.")
            }
        }
        .navigationTitle("Rewards and stars")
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

// MARK: - Spoon check history

struct SpoonHistoryView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var confirmClear = false

    private var lastTwoWeeks: [SpoonCheck] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -14, to: Date()) ?? Date()
        return store.recentSpoonChecks.filter { $0.date >= cutoff }
    }

    var body: some View {
        List {
            Section {
                if lastTwoWeeks.isEmpty {
                    Text("No spoon checks in the last two weeks yet.")
                        .foregroundStyle(.secondary)
                } else {
                    Chart(lastTwoWeeks) { check in
                        PointMark(
                            x: .value("Day", check.date, unit: .day),
                            y: .value("Spoons", check.spoons)
                        )
                        .foregroundStyle(by: .value("When", check.moment.label))
                        .symbolSize(90)
                    }
                    .chartYScale(domain: 0...store.settings.maxSpoons)
                    .frame(height: 220)
                    .padding(.vertical, 8)
                }
            } header: {
                Text("Last two weeks")
            } footer: {
                Text("Look for times of day that are often low. Plan rest before them, and move demanding things earlier.")
            }

            Section("All checks") {
                ForEach(store.recentSpoonChecks.prefix(100)) { check in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(check.date.formatted(.dateTime.weekday(.abbreviated).day().month()))
                            Text("\(check.moment.label), \(check.date.formatted(date: .omitted, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        SpoonRow(filled: check.spoons, total: store.settings.maxSpoons, size: 16)
                    }
                }
            }

            if !store.recentSpoonChecks.isEmpty {
                Section {
                    Button("Clear spoon history", role: .destructive) { confirmClear = true }
                }
            }
        }
        .navigationTitle("Spoon checks")
        .confirmationDialog("Clear all spoon checks?", isPresented: $confirmClear, titleVisibility: .visible) {
            Button("Clear", role: .destructive) { store.clearSpoonHistory() }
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
