import SwiftUI
import Combine

/// Teen mode: her own clean board on the shared iPad. No players, crowd,
/// commentator or read-aloud. Jobs she can plan herself, money for paid jobs,
/// and points to ask for privileges.
struct TeenHomeView: View {
    @EnvironmentObject private var store: MissionStore

    enum Tab: String, CaseIterable, Identifiable {
        case today = "Today"
        case plan = "My jobs"
        case rewards = "Money and rewards"
        var id: String { rawValue }
    }

    @State private var tab: Tab = .today
    @State private var todayKey = DateKey.today
    @State private var showParent = false
    @State private var editing: TeenJobDraft?
    @State private var showGoal = false
    @State private var timerTile: RoutineTile?
    @State private var ticks = 0

    private let minuteTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private var accent: Color { store.settings.teenAccent.color }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    TeenSummaryRow(todayKey: todayKey, accent: accent) { tab = .rewards }
                    Picker("Show", selection: $tab) {
                        ForEach(Tab.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    switch tab {
                    case .today:
                        TeenTodayView(todayKey: todayKey, accent: accent,
                                      ticked: { ticks += 1 },
                                      openTimer: { timerTile = $0 })
                    case .plan:
                        TeenPlanView(accent: accent, edit: { editing = $0 })
                    case .rewards:
                        TeenRewardsView(accent: accent, editGoal: { showGoal = true })
                    }
                }
                .padding(20)
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .background(Theme.pageBackground.ignoresSafeArea())
            .toolbar(.hidden, for: .navigationBar)
        }
        .tint(accent)
        .softHaptic(.success, trigger: ticks, enabled: store.settings.hapticsOn)
        .environment(\.effects, EffectsStyle(level: .off, soundsOn: false, hapticsOn: store.settings.hapticsOn))
        .onReceive(minuteTimer) { _ in
            if todayKey != DateKey.today {
                todayKey = DateKey.today
                store.ensureUpcomingPlans()
            }
        }
        .onAppear {
            let args = ProcessInfo.processInfo.arguments
            if let i = args.firstIndex(of: "-teenDemo"), i + 1 < args.count {
                switch args[i + 1] {
                case "plan": tab = .plan
                case "rewards": tab = .rewards
                case "add": tab = .plan; editing = TeenJobDraft(tile: nil, part: .afterSchool, board: .school)
                default: break
                }
            }
        }
        .sheet(item: $editing) { draft in
            TeenJobEditor(draft: draft, accent: accent)
                .environmentObject(store)
        }
        .sheet(isPresented: $showGoal) {
            SavingsGoalEditor(accent: accent)
                .environmentObject(store)
        }
        .sheet(item: $timerTile) { tile in
            TeenTimerSheet(tile: tile, todayKey: todayKey, accent: accent) { ticks += 1 }
                .environmentObject(store)
                .presentationDetents([.medium])
        }
        .fullScreenCover(isPresented: $showParent) {
            ParentHomeView()
                .environmentObject(store)
                .environment(\.palette, Palette.standard)
                .tint(accent)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text(store.settings.trimmedName.isEmpty ? "Hi" : "Hi \(store.settings.trimmedName)")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.secondary)
                Text(headerDate)
                    .font(.largeTitle.bold())
            }
            Spacer()
            if store.handBackProfileID != nil {
                Button {
                    withAnimation(.easeInOut(duration: 0.3)) { store.handBack() }
                } label: {
                    Label("I'm done", systemImage: "rectangle.portrait.and.arrow.right")
                        .font(.headline)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Theme.cardBackground, in: Capsule())
                }
                .buttonStyle(.plain)
                .foregroundStyle(accent)
                .accessibilityHint("Locks your board and goes back to the family board")
            }
            ParentGateButton { showParent = true }
        }
    }

    private var headerDate: String {
        guard let date = DateKey.date(for: todayKey) else { return "" }
        return date.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
    }
}

// MARK: - Summary

/// To be paid, points to spend and today's progress, in three plain cards.
struct TeenSummaryRow: View {
    @EnvironmentObject private var store: MissionStore
    let todayKey: String
    let accent: Color
    var openMoney: () -> Void

    var body: some View {
        let jobs = DayPart.allCases.flatMap { store.tiles(for: $0) }.filter { !$0.isOneOff }
        let done = jobs.filter { store.isTileDone($0.id, dateKey: todayKey) }.count
        HStack(spacing: 12) {
            Button(action: openMoney) {
                TeenStatCard(title: "To be paid", value: Money.text(store.moneyOwedCents),
                             detail: "\(Money.text(store.data.moneyThisWeekCents)) this week", color: accent)
            }
            .buttonStyle(.plain)
            TeenStatCard(title: "Points", value: "\(store.starsToSpend)",
                         detail: "for privileges", color: accent)
            TeenStatCard(title: "Today", value: "\(done) of \(jobs.count)",
                         detail: done == jobs.count && !jobs.isEmpty ? "All done" : "jobs done", color: accent)
        }
    }
}

struct TeenStatCard: View {
    let title: String
    let value: String
    let detail: String
    let color: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
            Text(value)
                .font(.title2.bold())
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .contentTransition(.numericText())
            Text(detail).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// A rounded card with a title, used for each section.
struct TeenCard<Content: View>: View {
    let title: String
    var trailing: String? = nil
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                if let trailing {
                    Text(trailing).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Today

struct TeenTodayView: View {
    @EnvironmentObject private var store: MissionStore
    let todayKey: String
    let accent: Color
    var ticked: () -> Void
    var openTimer: (RoutineTile) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            let events = store.events(on: todayKey)
            if !events.isEmpty {
                TeenCard(title: "On today") {
                    ForEach(events) { event in
                        HStack(spacing: 12) {
                            Text(event.icon).font(.title3)
                            Text(event.title).font(.body)
                            Spacer()
                            if let time = event.timeText {
                                Text(time).font(.subheadline).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }

            ForEach(DayPart.allCases) { part in
                let jobs = store.tiles(for: part)
                if !jobs.isEmpty {
                    let done = jobs.filter { store.isTileDone($0.id, dateKey: todayKey) }.count
                    TeenCard(title: part.teenLabel, trailing: "\(done) of \(jobs.count)") {
                        ForEach(jobs) { tile in
                            TeenJobRow(tile: tile, done: store.isTileDone(tile.id, dateKey: todayKey), accent: accent,
                                       toggle: { toggle(tile) },
                                       timer: tile.timerMinutes == nil ? nil : { openTimer(tile) })
                            if tile.id != jobs.last?.id { Divider() }
                        }
                    }
                }
            }

            ForEach(store.kitLists(on: todayKey)) { list in
                TeenCard(title: "\(list.icon) \(list.name)") {
                    ForEach(Array(list.items.enumerated()), id: \.offset) { index, item in
                        let packed = store.isPacked(list, item: index, dateKey: todayKey)
                        Button {
                            store.setPacked(list, item: index, packed: !packed, dateKey: todayKey)
                        } label: {
                            HStack {
                                Image(systemName: packed ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(packed ? accent : .secondary)
                                Text(item).foregroundStyle(.primary)
                                Spacer()
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            if !store.bounties.isEmpty {
                TeenCard(title: "Extra jobs", trailing: "once a day each") {
                    ForEach(store.bounties) { bounty in
                        let done = store.isBountyDone(bounty.id, dateKey: todayKey)
                        HStack(spacing: 12) {
                            Text(bounty.icon).font(.title3)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(bounty.title)
                                Text(bountyReward(bounty)).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            if done {
                                Label("Done", systemImage: "checkmark.circle.fill")
                                    .foregroundStyle(accent)
                                    .font(.subheadline.weight(.semibold))
                            } else {
                                Button("I did it") {
                                    if store.doBounty(bounty, dateKey: todayKey) { ticked() }
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }
        }
    }

    private func bountyReward(_ bounty: Bounty) -> String {
        let points = "\(max(1, min(5, bounty.stars))) points"
        guard let cents = bounty.cents, cents > 0 else { return points }
        return "\(Money.text(cents)) and \(points)"
    }

    private func toggle(_ tile: RoutineTile) {
        let done = store.isTileDone(tile.id, dateKey: todayKey)
        withAnimation(.easeInOut(duration: 0.2)) {
            store.setTile(tile, done: !done, dateKey: todayKey)
        }
        if !done { ticked() }
    }
}

/// One job: a big tick circle, the name, and any pay.
struct TeenJobRow: View {
    let tile: RoutineTile
    let done: Bool
    let accent: Color
    var toggle: () -> Void
    var timer: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 12) {
            Button(action: toggle) {
                HStack(spacing: 12) {
                    Image(systemName: done ? "checkmark.circle.fill" : "circle")
                        .font(.title2)
                        .foregroundStyle(done ? accent : .secondary)
                        .contentTransition(.symbolEffect(.replace))
                    IconView(icon: tile.icon, size: 22, color: accent)
                        .frame(width: 28)
                    Text(tile.title)
                        .strikethrough(done, color: .secondary)
                        .foregroundStyle(done ? .secondary : .primary)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 4)
                    TeenPayBadge(tile: tile, accent: accent)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(tile.title)\(done ? ", done" : "")")
            .accessibilityHint(done ? "Tap to untick" : "Tap to tick off")
            if let timer, !done {
                Button(action: timer) {
                    Image(systemName: "timer")
                        .font(.title3)
                        .foregroundStyle(accent)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Start a \(tile.timerMinutes ?? 0) minute timer")
            }
        }
        .padding(.vertical, 4)
    }
}

/// "$1.00" for an agreed pay, or "Asked $2.00" while it waits for a yes.
struct TeenPayBadge: View {
    let tile: RoutineTile
    let accent: Color

    var body: some View {
        if let asked = tile.payAsked, asked > 0 {
            Text("Asked \(Money.text(asked))")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.orange)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Color.orange.opacity(0.12), in: Capsule())
        } else if let pay = tile.payCents, pay > 0 {
            Text(Money.text(pay))
                .font(.caption.weight(.semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(accent.opacity(0.12), in: Capsule())
        }
    }
}

// MARK: - Her jobs, to plan

struct TeenJobDraft: Identifiable {
    let id = UUID()
    var tile: RoutineTile?
    var part: DayPart
    var board: TileBoard
}

struct TeenPlanView: View {
    @EnvironmentObject private var store: MissionStore
    let accent: Color
    var edit: (TeenJobDraft) -> Void
    @State private var board: TileBoard = .school

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Picker("Board", selection: $board) {
                ForEach(TileBoard.allCases) { Text($0.label).tag($0) }
            }
            .pickerStyle(.segmented)

            Text("Add your own jobs and move them to suit your day. If you want a job to pay, ask, and it pays once Mum or Dad says yes. Jobs with a lock were set by them.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            ForEach(DayPart.allCases) { part in
                let jobs = store.allTiles(for: part, board: board)
                TeenCard(title: part.teenLabel) {
                    if jobs.isEmpty {
                        Text("Nothing yet").foregroundStyle(.secondary)
                    }
                    ForEach(jobs) { tile in
                        HStack(spacing: 12) {
                            IconView(icon: tile.icon, size: 22, color: accent).frame(width: 28)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tile.title)
                                if tile.schoolDaysOnly && board == .school {
                                    Text("Monday to Friday").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            TeenPayBadge(tile: tile, accent: accent)
                            Menu {
                                if tile.addedByTeen {
                                    Button { edit(TeenJobDraft(tile: tile, part: tile.part, board: tile.board)) } label: {
                                        Label("Change", systemImage: "pencil")
                                    }
                                } else {
                                    Button { edit(TeenJobDraft(tile: tile, part: tile.part, board: tile.board)) } label: {
                                        Label("Ask for pay", systemImage: "dollarsign.circle")
                                    }
                                }
                                ForEach(DayPart.allCases.filter { $0 != part }) { other in
                                    Button { withAnimation { store.moveTeenJob(tile, to: other) } } label: {
                                        Label("Move to \(other.teenLabel.lowercased())", systemImage: "arrow.right")
                                    }
                                }
                                if tile.addedByTeen {
                                    Button(role: .destructive) { withAnimation { store.deleteTiles([tile.id]) } } label: {
                                        Label("Remove", systemImage: "trash")
                                    }
                                }
                            } label: {
                                Image(systemName: tile.addedByTeen ? "ellipsis.circle" : "lock.circle")
                                    .font(.title3)
                                    .foregroundStyle(tile.addedByTeen ? accent : .secondary)
                            }
                            .accessibilityLabel("Options for \(tile.title)")
                        }
                        .padding(.vertical, 2)
                    }
                    Button {
                        edit(TeenJobDraft(tile: nil, part: part, board: board))
                    } label: {
                        Label("Add a job", systemImage: "plus.circle.fill")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(accent)
                    .padding(.top, 2)
                }
            }
        }
    }
}

// MARK: - Money and rewards

struct TeenRewardsView: View {
    @EnvironmentObject private var store: MissionStore
    let accent: Color
    var editGoal: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TeenCard(title: "Saving for") {
                if let goal = store.data.savingsGoal {
                    let saved = store.data.savedCents(for: goal)
                    HStack {
                        Text("\(goal.icon) \(goal.title)").font(.title3.weight(.semibold))
                        Spacer()
                        Button("Change", action: editGoal).font(.subheadline)
                    }
                    ProgressView(value: Double(min(saved, goal.cents)), total: Double(max(goal.cents, 1)))
                        .tint(accent)
                    Text(saved >= goal.cents
                         ? "You've earned enough. Nice work."
                         : "\(Money.text(saved)) earned of \(Money.text(goal.cents)). \(Money.text(goal.cents - saved)) to go.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Pick something to save for, and see how close your paid jobs get you.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Button("Set a savings goal", action: editGoal)
                        .buttonStyle(.borderedProminent)
                }
            }

            TeenCard(title: "Privileges", trailing: "\(store.starsToSpend) points") {
                Text("Every job you tick earns a point. Ask for a privilege and Mum or Dad says yes or not now. No points go until they say yes.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                ForEach(store.data.rewards) { reward in
                    HStack(spacing: 12) {
                        IconView(icon: reward.icon, size: 22, color: accent).frame(width: 28)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(reward.title)
                            Text("\(reward.cost) points").font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        if store.claimsToApprove.contains(where: { $0.rewardID == reward.id }) {
                            Text("Asked").font(.subheadline.weight(.semibold)).foregroundStyle(.orange)
                        } else {
                            Button("Ask") { store.askForReward(reward) }
                                .buttonStyle(.bordered)
                                .disabled(store.starsToSpend < reward.cost)
                        }
                    }
                }
                if !store.claimsToGive.isEmpty {
                    Divider()
                    ForEach(store.claimsToGive) { claim in
                        Label("Yes to \(claim.title). Coming up.", systemImage: "checkmark.seal.fill")
                            .font(.subheadline)
                            .foregroundStyle(accent)
                    }
                }
            }

            TeenCard(title: "Money", trailing: "\(Money.text(store.moneyOwedCents)) to be paid") {
                let recent = store.recentMoney
                if recent.isEmpty {
                    Text("Paid jobs and paid extra jobs show here once you tick them.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                ForEach(recent.prefix(8)) { event in
                    HStack {
                        Text(event.reason)
                        Spacer()
                        Text(event.date.formatted(.dateTime.weekday(.abbreviated)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(Money.text(event.cents))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(accent)
                            .frame(minWidth: 60, alignment: .trailing)
                    }
                }
            }
        }
    }
}

// MARK: - Shared-iPad PIN

/// Asks for her PIN before showing her board, so a younger brother or sister can't tick her jobs.
struct TeenUnlockSheet: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    let childID: String

    var body: some View {
        if let pin = store.teenPIN(for: childID) {
            PINEntryView(expected: pin, title: "\(name)'s PIN") {
                dismiss()
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.3) { open() }
            }
        } else {
            Color.clear.onAppear {
                dismiss()
                open()
            }
        }
    }

    private var name: String {
        store.profiles.first { $0.id == childID }?.displayName ?? "Her"
    }

    private func open() {
        store.noteLeavingKidsBoard()
        withAnimation(.easeInOut(duration: 0.3)) { store.switchProfile(to: childID) }
    }
}
