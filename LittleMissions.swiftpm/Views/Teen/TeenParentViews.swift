import SwiftUI

/// Parent mode: switch teen mode on for the child whose board is open, set her PIN and colour.
struct TeenSettingsView: View {
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared
    @State private var newPIN = ""
    @State private var confirmOff = false

    private var name: String { store.settings.parentName }

    var body: some View {
        Form {
            Section {
                Toggle("Teen mode for \(name)", isOn: Binding(
                    get: { store.isTeen },
                    set: { on in
                        if on { store.setTeenMode(true) } else { confirmOff = true }
                    }
                ))
            } footer: {
                Text("A clean, grown-up board for an older child: no players, crowd, games or read-aloud. Paid jobs earn real money, ticks earn points for privileges, and they can add and move their own jobs. Pay they ask for waits for your yes. Nothing they've earned is ever taken away.")
            }

            if store.isTeen {
                Section {
                    if store.teenPIN(for: store.profileID) != nil {
                        Label("PIN is set", systemImage: "lock.fill")
                        Button("Remove PIN", role: .destructive) { store.setTeenPIN(nil) }
                    } else {
                        SecureField("4 to 6 numbers", text: $newPIN)
                            .keyboardType(.numberPad)
                        Button("Save PIN") {
                            store.setTeenPIN(newPIN)
                            newPIN = ""
                        }
                        .disabled(newPIN.filter(\.isNumber).count < 4)
                    }
                } header: {
                    Text("\(name)'s PIN")
                } footer: {
                    Text("Asked for when \(name)'s board is picked on the family iPad, so a younger brother or sister can't tick their jobs. Their board locks again when they tap I'm done or the iPad goes to sleep. Let \(name) choose it, and keep it out of the parent PIN.")
                }

                Section("Colour") {
                    Picker("Colour", selection: Binding(get: { store.settings.teenAccent }, set: { store.setTeenAccent($0) })) {
                        ForEach(TeenAccent.allCases) { accent in
                            Label {
                                Text(accent.label)
                            } icon: {
                                Image(systemName: "circle.fill").foregroundStyle(accent.color)
                            }
                            .tag(accent)
                        }
                    }
                    .pickerStyle(.inline)
                    .labelsHidden()
                }

                if !store.data.payAsks.isEmpty {
                    Section("Pay asks") {
                        ForEach(store.data.payAsks) { tile in
                            PayAskRow(childID: store.profileID, name: name, tile: tile, showName: false)
                        }
                    }
                }

                Section {
                    LabeledContent("To be paid", value: Money.text(store.moneyOwedCents))
                    NavigationLink { PocketMoneyEditorView() } label: {
                        Label("Pay out money", systemImage: "dollarsign.circle.fill")
                    }
                    NavigationLink { JobBoardEditorView() } label: {
                        Label("Jobs and pay", systemImage: "square.grid.2x2.fill")
                    }
                    NavigationLink { BountyEditorView() } label: {
                        Label("Paid extra jobs", systemImage: "plus.circle.fill")
                    }
                    NavigationLink { RewardsEditorView() } label: {
                        Label("Privileges", systemImage: "gift.fill")
                    }
                } header: {
                    Text("Money and privileges")
                } footer: {
                    Text("Set pay on any job in Jobs and pay. Privileges cost points, and every ask waits for your yes.")
                }
            }
        }
        .navigationTitle("Teen mode")
        .confirmationDialog("Switch teen mode off for \(name)?", isPresented: $confirmOff, titleVisibility: .visible) {
            Button("Switch off") {
                store.setTeenMode(false)
                sync.syncNow()
            }
        } message: {
            Text("Their kids' board comes back. Their jobs, money and points stay.")
        }
        .onChange(of: store.isTeen) { _, _ in sync.syncNow() }
    }
}

/// A job a teen asked to be paid for, with Yes and Not now.
struct PayAskRow: View {
    let childID: String
    let name: String
    let tile: RoutineTile
    var showName: Bool

    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                IconView(icon: tile.icon, size: 26).frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tile.title).font(.headline)
                    Text(detail).font(.caption).foregroundStyle(.secondary)
                }
            }
            HStack(spacing: 10) {
                Button {
                    store.focus(on: childID)
                    withAnimation { store.approvePay(tileID: tile.id) }
                    sync.syncNow()
                } label: {
                    Text("Yes, \(Money.text(tile.payAsked ?? 0))").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.green)
                Button {
                    store.focus(on: childID)
                    withAnimation { store.declinePay(tileID: tile.id) }
                    sync.syncNow()
                } label: {
                    Text("Not now").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(.vertical, 4)
    }

    private var detail: String {
        let who = showName ? "\(name) asked" : "Asked"
        let asked = Money.text(tile.payAsked ?? 0)
        if let now = tile.payCents, now > 0 {
            return "\(who) for \(asked) each time (it pays \(Money.text(now)) now)"
        }
        return "\(who) for \(asked) each time it's done"
    }
}

// MARK: - Screenshot check

/// Fills the simulator with a teen's afternoon, for the automatic screenshots only.
enum TeenDemo {
    /// The page asked for with -teenDemo, if any.
    static var page: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-teenDemo"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    @MainActor
    static func seed(_ store: MissionStore) {
        guard page != nil, !UserDefaults.standard.bool(forKey: "teenDemo.seeded") else { return }
        UserDefaults.standard.set(true, forKey: "teenDemo.seeded")
        var settings = store.settings
        settings.childName = "Ava"
        store.updateSettings(settings)
        store.setTeenMode(true)
        // Earlier screenshot runs may have touched the board, so start from the teen starters.
        store.change { d in
            d.tiles = TeenStarter.board()
            d.rewards = TeenStarter.rewards.map { Reward(title: $0.title, icon: $0.icon, cost: $0.cost) }
            d.bounties = TeenStarter.bounties.map { Bounty(title: $0.title, icon: $0.icon, stars: $0.stars, cents: $0.cents) }
        }
        store.setTeenPIN("2468")
        let today = DateKey.today
        for tile in store.tiles(for: .morning) {
            store.setTile(tile, done: true, dateKey: today)
        }
        if let paid = store.tiles(for: .afterSchool).first(where: { ($0.payCents ?? 0) > 0 }) {
            store.setTile(paid, done: true, dateKey: today)
        }
        store.saveTeenJob(RoutineTile(title: "Walk the dog", icon: "🐕", part: .afterSchool,
                                      board: store.activeBoard, addedByTeen: true), askCents: 300)
        store.addMoney(500, reason: "Extra job: Wash the car", key: "demo-car")
        store.awardStar("A busy week", amount: 24)
        store.setSavingsGoal(SavingsGoal(title: "New headphones", icon: "🎧", cents: 12_000,
                                         startedAt: Date().addingTimeInterval(-7 * 86_400)))
        if let privilege = store.data.rewards.first(where: { $0.cost <= store.starsToSpend }) {
            store.askForReward(privilege)
        }
    }
}
