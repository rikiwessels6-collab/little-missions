import SwiftUI

/// What the child opens from the plan.
enum ActiveScreen: Identifiable {
    case mission(PlanItem, Mission)
    case rest(PlanItem?, Int)
    case spoonCheck(PlanItem?)
    case calmCorner

    var id: String {
        switch self {
        case .mission(let item, _): return "mission-\(item.id)"
        case .rest(let item, _): return "rest-\(item?.id.uuidString ?? "pass")"
        case .spoonCheck(let item): return "spoon-\(item?.id.uuidString ?? "now")"
        case .calmCorner: return "calm-corner"
        }
    }
}

/// The "What's next" board: Now, Then, spoons, and the whole plan.
struct BoardView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    let dateKey: String
    let isToday: Bool
    let showTomorrow: () -> Void
    var openJobs: (DayPart) -> Void = { _ in }

    @State private var active: ActiveScreen?
    @State private var activityItem: PlanItem?
    @State private var celebrate = 0
    @State private var confettiOn = true
    @State private var doneTick = 0

    private var items: [PlanItem] { store.items(for: dateKey) }

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > 760
            ScrollView {
                if wide {
                    HStack(alignment: .top, spacing: 20) {
                        VStack(spacing: 16) { sidePanels }
                            .frame(width: min(420, geo.size.width * 0.42))
                        planList
                    }
                    .padding()
                } else {
                    VStack(spacing: 16) {
                        sidePanels
                        planList
                    }
                    .padding()
                }
            }
        }
        .celebration(trigger: celebrate, confetti: confettiOn)
        .softHaptic(.success, trigger: doneTick, enabled: effects.hapticsOn)
        .fullScreenCover(item: $active) { screen in
            Group {
                switch screen {
                case .mission(let item, let mission):
                    MissionRunView(mission: mission, planItem: item, dateKey: dateKey) { finished in
                        // The mission screen already had confetti; just fly a star here.
                        if finished { celebrateDone(confetti: false) }
                    }
                case .rest(let item, let minutes):
                    CalmSpaceView(minutes: minutes) {
                        if let item { store.setDone(true, itemID: item.id, dateKey: dateKey) }
                    }
                case .spoonCheck(let item):
                    SpoonCheckView(moment: item?.spoonMoment ?? .other) { _ in
                        if let item { store.setDone(true, itemID: item.id, dateKey: dateKey) }
                    }
                case .calmCorner:
                    CalmCornerView()
                }
            }
            .environmentObject(store)
            .environment(\.effects, effects)
            .environment(\.palette, palette)
            .tint(palette.primary)
        }
        .sheet(item: $activityItem) { item in
            ActivitySheet(item: item, canMarkDone: isToday) { done in
                store.setDone(done, itemID: item.id, dateKey: dateKey)
                if done { celebrateDone() }
            }
            .presentationDetents([.medium])
            .environment(\.effects, effects)
            .environment(\.palette, palette)
            .tint(palette.primary)
        }
    }

    private func celebrateDone(confetti: Bool = true) {
        doneTick += 1
        confettiOn = confetti
        if confetti { SoundCue.finish.play(effects) }
        // Wait for the screen to close so the confetti is seen on the board.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { celebrate += 1 }
    }

    // MARK: Panels

    @ViewBuilder
    private var sidePanels: some View {
        if isToday {
            let tomorrowChanges = store.changes(for: DateKey.tomorrow)
            if !tomorrowChanges.isEmpty {
                ChangeBanner(title: "Tomorrow has a change", items: tomorrowChanges, action: showTomorrow)
            }
            NowNextCard(dateKey: dateKey) { open($0) }
            SpoonsCard(dateKey: dateKey) {
                active = .spoonCheck(nil)
            } restNow: {
                active = .rest(nil, store.settings.calmPassMinutes)
            }
            Button {
                active = .calmCorner
            } label: {
                Label("I need a rest", systemImage: "leaf.fill")
            }
            .buttonStyle(BigButtonStyle(color: Theme.calm, height: 64))
            HStack {
                ReadAloudButton(text: { ReadAloudText.plan(store, dateKey: dateKey) })
                Spacer()
            }
        } else {
            let changes = store.changes(for: dateKey)
            if changes.isEmpty {
                InfoCard(icon: "checkmark.seal.fill", text: "Tomorrow is a normal \(DateKey.dayName(for: dateKey)).")
            } else {
                ChangeBanner(title: "Tomorrow is different", items: changes, action: nil)
            }
            HStack {
                ReadAloudButton(text: { ReadAloudText.tomorrow(store) })
                Spacer()
            }
        }
    }

    private var planList: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(isToday ? "Today's plan" : "Tomorrow's plan")
                .font(.title2.bold())
            if items.isEmpty {
                InfoCard(icon: "calendar", text: "There is nothing on this plan yet. A grown-up can add things in parent mode.")
            }
            let nowID = isToday ? store.nowItem(for: dateKey)?.id : nil
            ForEach(items) { item in
                Button {
                    if isToday { open(item) }
                } label: {
                    PlanItemCard(item: item, isNow: item.id == nowID)
                }
                .buttonStyle(SquishyButtonStyle())
                .disabled(!isToday)
                .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(effects.animates ? .spring(response: 0.45, dampingFraction: 0.75) : nil, value: items)
    }

    private func open(_ item: PlanItem) {
        switch item.kind {
        case .mission:
            if let mission = store.mission(id: item.missionID) {
                active = .mission(item, mission)
            } else {
                activityItem = item
            }
        case .rest:
            active = .rest(item, item.restMinutes)
        case .spoonCheck:
            active = .spoonCheck(item)
        case .activity:
            activityItem = item
        case .jobs:
            openJobs(item.jobPart ?? DayPart.current())
        }
    }
}

// MARK: - Now and Then

struct NowNextCard: View {
    @Environment(\.palette) private var palette
    @EnvironmentObject private var store: MissionStore
    let dateKey: String
    let open: (PlanItem) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let now = store.nowItem(for: dateKey) {
                Text("Now")
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Button { open(now) } label: {
                    HStack(spacing: 16) {
                        IconView(icon: now.icon, size: 56, color: palette.color(for: now.kind))
                            .frame(width: 80, height: 80)
                            .background(palette.color(for: now.kind).opacity(0.15), in: RoundedRectangle(cornerRadius: 20))
                        VStack(alignment: .leading, spacing: 4) {
                            Text(now.title)
                                .font(.title.bold())
                                .multilineTextAlignment(.leading)
                            Text(now.timeText)
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "play.circle.fill")
                            .font(.system(size: 44))
                            .foregroundStyle(palette.color(for: now.kind))
                    }
                    .foregroundStyle(.primary)
                }
                .buttonStyle(SquishyButtonStyle())
                .gentleWobble()
                .id(now.id)
                .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                        removal: .move(edge: .leading).combined(with: .opacity)))

                if let then = store.thenItem(for: dateKey) {
                    Divider()
                    HStack(spacing: 12) {
                        Text("Then")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                        IconView(icon: then.icon, size: 26, color: palette.color(for: then.kind))
                        Text(then.title).font(.title3.weight(.semibold))
                        Spacer()
                        Text(then.timeText).foregroundStyle(.secondary)
                    }
                    .id(then.id)
                    .transition(.opacity)
                }
            } else {
                HStack(spacing: 16) {
                    Text("🎉").font(.system(size: 56))
                    Text("Everything on today's plan is done.")
                        .font(.title2.bold())
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: store.nowItem(for: dateKey)?.id)
    }
}

// MARK: - Plan card

struct PlanItemCard: View {
    let item: PlanItem
    var isNow: Bool = false
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 14) {
            Text(item.timeText)
                .font(.headline.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 84, alignment: .leading)
            IconView(icon: item.icon, size: 30, color: palette.color(for: item.kind))
                .frame(width: 50, height: 50)
                .background(palette.color(for: item.kind).opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.title3.weight(.semibold))
                    .strikethrough(item.isDone, color: .secondary)
                    .foregroundStyle(item.isDone ? .secondary : .primary)
                    .multilineTextAlignment(.leading)
                if item.isChange {
                    Label(item.changeNote.isEmpty ? "Different today" : item.changeNote, systemImage: "exclamationmark.bubble.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(Theme.change)
                        .multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            SpoonCostBadge(cost: item.kind == .rest || item.kind == .spoonCheck ? 0 : item.spoonCost)
            ZStack {
                if item.isDone {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(.green)
                        .transition(.scale(scale: 0.1).combined(with: .opacity))
                } else if isNow {
                    Text("Now")
                        .font(.subheadline.bold())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(palette.primary, in: Capsule())
                }
            }
            .frame(minWidth: 44)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Theme.cardBackground)
                .overlay(
                    RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(isNow ? palette.primary : (item.isChange ? Theme.change : .clear), lineWidth: 3)
                )
        )
        .opacity(item.isDone ? 0.7 : 1)
        .animation(effects.animates ? .spring(response: 0.4, dampingFraction: 0.5) : nil, value: item.isDone)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Small cards

struct ChangeBanner: View {
    let title: String
    let items: [PlanItem]
    let action: (() -> Void)?

    var body: some View {
        Button { action?() } label: {
            VStack(alignment: .leading, spacing: 10) {
                Label(title, systemImage: "exclamationmark.bubble.fill")
                    .font(.title3.bold())
                    .foregroundStyle(Theme.change)
                ForEach(items) { item in
                    HStack(alignment: .top, spacing: 10) {
                        IconView(icon: item.icon, size: 22, color: Theme.change)
                        VStack(alignment: .leading) {
                            Text("\(item.timeText)  \(item.title)").font(.headline)
                            if !item.changeNote.isEmpty {
                                Text(item.changeNote).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                if action != nil {
                    Text("Tap to see tomorrow's plan.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.change.opacity(0.12), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .foregroundStyle(.primary)
        }
        .buttonStyle(SquishyButtonStyle())
        .disabled(action == nil)
    }
}

struct InfoCard: View {
    let icon: String
    let text: String

    var body: some View {
        HStack(spacing: 14) {
            IconView(icon: icon, size: 30)
            Text(text).font(.title3)
            Spacer(minLength: 0)
        }
        .padding(18)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

// MARK: - An activity like School or Dinner

struct ActivitySheet: View {
    @Environment(\.palette) private var palette
    let item: PlanItem
    let canMarkDone: Bool
    let onDone: (Bool) -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 20) {
            IconView(icon: item.icon, size: 80, color: palette.color(for: item.kind))
                .padding(.top, 24)
            Text(item.title).font(.largeTitle.bold())
            Text(item.timeText).font(.title2).foregroundStyle(.secondary)
            if item.isChange {
                Label(item.changeNote.isEmpty ? "This is different today." : item.changeNote,
                      systemImage: "exclamationmark.bubble.fill")
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(Theme.change)
            }
            Spacer()
            if canMarkDone {
                if item.isDone {
                    Button("Mark as not done") {
                        onDone(false)
                        dismiss()
                    }
                    .font(.title3)
                } else {
                    Button {
                        onDone(true)
                        dismiss()
                    } label: {
                        Label("Done", systemImage: "checkmark")
                    }
                    .buttonStyle(BigButtonStyle(color: .green))
                }
            }
        }
        .padding()
    }
}
