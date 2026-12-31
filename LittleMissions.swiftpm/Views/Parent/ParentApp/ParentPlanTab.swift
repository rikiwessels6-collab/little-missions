import SwiftUI

/// Plan tab: change jobs, plans, the planner and rewards for the chosen child.
struct ParentPlanTab: View {
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared
    @Environment(\.palette) private var palette
    @State private var setupTarget: SetupTarget?

    var body: some View {
        NavigationStack {
            List {
                ParentChildPicker()

                Section {
                    Button {
                        setupTarget = SetupTarget(mode: .child(store.profileID))
                    } label: {
                        PlanLinkLabel(title: "Guided setup", detail: "Set up \(store.settings.nameInSentence)'s board step by step",
                                      symbol: "wand.and.stars", color: palette.primary)
                    }
                    .foregroundStyle(.primary)
                    if store.settings.extras.profiles {
                        Button {
                            setupTarget = SetupTarget(mode: .newChild)
                        } label: {
                            PlanLinkLabel(title: "Add a child", detail: "Their own board, stars and rewards",
                                          symbol: "person.badge.plus", color: .green)
                        }
                        .foregroundStyle(.primary)
                    }
                } header: {
                    Text("Quick setup")
                }

                Section {
                    PlanDayRow(title: "Today", date: Date())
                    PlanDayRow(title: "Tomorrow", date: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())
                } header: {
                    Text("Days")
                } footer: {
                    Text("Change a plan here and it shows on \(store.settings.nameInSentence)'s iPad straight away.")
                }

                Section("Jobs and routines") {
                    NavigationLink { JobBoardEditorView() } label: {
                        PlanLinkLabel(title: "Job board", detail: "Morning, after school and bedtime jobs", symbol: "square.grid.2x2.fill", color: palette.primary)
                    }
                    NavigationLink { PlannerView() } label: {
                        PlanLinkLabel(title: "Planner", detail: "Holidays, weekends and one-off events", symbol: "calendar.day.timeline.left", color: .blue)
                    }
                    NavigationLink { PlanEditorView(target: .weekday(AppData.holidayPlanKey), title: "Holiday days") } label: {
                        PlanLinkLabel(title: "Holiday plan", detail: "What a day at home looks like, with no school", symbol: TileBoard.holiday.icon, color: .orange)
                    }
                    NavigationLink { MissionsListView() } label: {
                        PlanLinkLabel(title: "Missions", detail: "Step-by-step jobs and timers", symbol: "list.bullet.rectangle.fill", color: .indigo)
                    }
                    if store.settings.extras.kitLists {
                        NavigationLink { KitListsEditorView() } label: {
                            PlanLinkLabel(title: "Kit lists", detail: "What to pack on each kind of day", symbol: "bag.fill", color: .teal)
                        }
                    }
                }

                Section("Stars and rewards") {
                    NavigationLink { RewardsEditorView() } label: {
                        PlanLinkLabel(title: "Reward shop", detail: "What stars can be swapped for", symbol: "gift.fill", color: .pink)
                    }
                    Toggle(isOn: Binding(get: { store.settings.rewardApproval },
                                         set: { var s = store.settings; s.rewardApproval = $0; store.updateSettings(s) })) {
                        PlanLinkLabel(title: "Rewards need my yes", detail: "Ask before stars are swapped", symbol: "hand.raised.fill", color: .orange)
                    }
                }

                Section("Mornings") {
                    NavigationLink { MorningSettingsView() } label: {
                        PlanLinkLabel(title: "Wake-up and morning briefing", detail: "Alarm and spoken game plan", symbol: "alarm.fill", color: .yellow)
                    }
                }
            }
            .navigationTitle("Plan")
            .refreshable { sync.syncNow() }
            .sheet(item: $setupTarget) { target in
                ChildSetupFlow(mode: target.mode).environmentObject(store)
            }
        }
    }
}

/// Today or tomorrow, with how many things are on and a link to change it.
struct PlanDayRow: View {
    let title: String
    let date: Date
    @EnvironmentObject private var store: MissionStore

    var body: some View {
        let key = DateKey.key(for: date)
        let items = store.items(in: .date(key))
        let events = store.events(on: key)
        NavigationLink {
            PlanEditorView(target: .date(key), title: title)
        } label: {
            HStack(spacing: 12) {
                VStack(spacing: 0) {
                    Text(date.formatted(.dateTime.weekday(.abbreviated)).uppercased())
                        .font(.caption2.bold())
                        .foregroundStyle(.red)
                    Text(date.formatted(.dateTime.day()))
                        .font(.title3.bold())
                }
                .frame(width: 44, height: 44)
                .background(Color(.tertiarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.headline)
                    Text(detail(items: items.count, events: events.count, board: store.board(for: key)))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private func detail(items: Int, events: Int, board: TileBoard) -> String {
        var parts = ["\(board.label)"]
        parts.append("\(items) thing\(items == 1 ? "" : "s") on the plan")
        if events > 0 { parts.append("\(events) event\(events == 1 ? "" : "s")") }
        return parts.joined(separator: ", ")
    }
}

struct PlanLinkLabel: View {
    let title: String
    let detail: String
    let symbol: String
    let color: Color

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 32, height: 32)
                .background(color.gradient, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

/// Picks which child the Plan and Family tabs change. Hidden with one child.
struct ParentChildPicker: View {
    @EnvironmentObject private var store: MissionStore

    var body: some View {
        if store.profiles.count > 1 {
            Section {
                Picker("Child", selection: Binding(get: { store.profileID }, set: { store.switchProfile(to: $0) })) {
                    ForEach(store.profiles) { Text("\($0.icon) \($0.name)").tag($0.id) }
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets())
            } footer: {
                Text("Changes here are for \(store.settings.nameInSentence).")
            }
        }
    }
}
