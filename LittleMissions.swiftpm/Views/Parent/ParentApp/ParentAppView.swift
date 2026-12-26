import SwiftUI
import UserNotifications

/// The parent app: what a linked parent's iPhone opens to.
/// Four tabs: Today, Needs you, Plan and Family. No hold gate,
/// because this is the parent's own phone.
struct ParentAppView: View {
    enum Tab: String { case today, inbox, plan, family, setup }

    @EnvironmentObject private var store: MissionStore
    /// Only used to start a sync, so this view doesn't redraw on every sync status change.
    private var sync: CloudSync { CloudSync.shared }
    @State private var tab: Tab = ParentAppView.launchTab == .setup ? .today : ParentAppView.launchTab
    @State private var demoSetup = ParentAppView.launchTab == .setup


    private var palette: Palette {
        Palette(theme: store.settings.colorTheme, celebration: store.settings.celebrationStyle,
                cheers: store.settings.teamCheers, badgePhotoID: store.settings.badgePhotoID,
                sport: store.settings.sport)
    }

    var body: some View {
        // Every child, worked out once per redraw (a board changing here or arriving from the iPad redraws).
        let family = FamilySnapshot(store: store, revision: store.boardsRevision)
        return TabView(selection: $tab) {
            ParentTodayView(family: family, openInbox: { tab = .inbox })
                .tabItem { Label("Today", systemImage: "sun.max.fill") }
                .tag(Tab.today)
            ParentInboxView(family: family)
                .tabItem { Label("Needs you", systemImage: "tray.full.fill") }
                .badge(family.waitingCount)
                .tag(Tab.inbox)
            ParentPlanTab()
                .tabItem { Label("Plan", systemImage: "calendar") }
                .tag(Tab.plan)
            ParentFamilyTab(family: family)
                .tabItem { Label("Family", systemImage: "person.2.fill") }
                .tag(Tab.family)
        }
        .environment(\.palette, palette)
        .environment(\.effects, EffectsStyle(level: .calm, soundsOn: false, hapticsOn: true))
        .tint(palette.primary)
        .onAppear {
            UNUserNotificationCenter.current().setBadgeCount(family.waitingCount)
            sync.syncNow()
        }
        .onChange(of: family.waitingCount) { _, count in
            UNUserNotificationCenter.current().setBadgeCount(count)
        }
        .sheet(isPresented: $demoSetup) {
            ChildSetupFlow(mode: .child(store.profileID), startAt: .jobs)
        }
    }

    /// Lets the automatic screenshot check open a tab: -parentDemo inbox
    static var launchTab: Tab {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-parentDemo"), i + 1 < args.count, let tab = Tab(rawValue: args[i + 1]) {
            return tab
        }
        return .today
    }

    /// True when the screenshot check asked for the parent app.
    static var isDemo: Bool { ProcessInfo.processInfo.arguments.contains("-parentDemo") }
}

/// Every child on this phone, read once per change.
struct FamilySnapshot {
    var children: [ChildDaySummary] = []
    var activity: [ParentActivity] = []
    var approvals: [(childID: String, name: String, claim: RewardClaim)] = []
    var toGive: [(childID: String, name: String, claim: RewardClaim)] = []
    var proofs: [(childID: String, name: String, tile: RoutineTile, photoID: String)] = []
    /// Jobs a teen asked to be paid for.
    var payAsks: [(childID: String, name: String, tile: RoutineTile)] = []

    var waitingCount: Int { approvals.count + toGive.count + payAsks.count }
    var hasManyChildren: Bool { children.count > 1 }

    init() {}

    @MainActor
    init(store: MissionStore, revision: Int = 0) {
        let today = DateKey.today
        for profile in store.profiles {
            guard let data = store.storedData(for: profile.id) else { continue }
            let name = data.settings.parentName
            children.append(ChildDaySummary(profile: profile, data: data))
            activity += ParentActivity.today(for: profile, data: data)
            approvals += data.claimsToApprove.map { (profile.id, name, $0) }
            toGive += data.claimsToGive.map { (profile.id, name, $0) }
            payAsks += data.payAsks.map { (profile.id, name, $0) }
            if data.settings.extras.photoProof {
                proofs += data.proofs(on: today).map { (profile.id, name, $0.tile, $0.photoID) }
            }
        }
        activity.sort { $0.date > $1.date }
    }

    func name(for childID: String) -> String {
        children.first { $0.id == childID }?.name ?? "Your child"
    }
}

// MARK: - Shared pieces

/// A child's face for the parent app: their player's head, or their emoji.
struct ChildFace: View {
    let look: PlayerLook?
    let icon: String
    var size: CGFloat = 56
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            Circle().fill(
                LinearGradient(colors: [palette.primary.opacity(0.9), palette.secondary.opacity(0.9)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
            )
            if let look {
                PlayerAvatarView(look: look, size: size * 2.1)
                    .offset(y: size * 0.62)
                    .environment(\.effects, EffectsStyle(level: .off, soundsOn: false, hapticsOn: false))
            } else {
                Text(icon).font(.system(size: size * 0.5))
            }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().stroke(.white.opacity(0.8), lineWidth: 2))
        .accessibilityHidden(true)
    }
}

/// A ring that fills as jobs get done.
struct ProgressRing: View {
    let progress: Double
    var lineWidth: CGFloat = 8
    var color: Color

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.001, progress))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.6, dampingFraction: 0.8), value: progress)
        }
    }
}

/// A small rounded label, like "3 stars today".
struct ParentChip: View {
    let text: String
    let symbol: String
    var color: Color = .secondary

    var body: some View {
        Label(text, systemImage: symbol)
            .font(.caption.weight(.semibold))
            .labelStyle(.titleAndIcon)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(color.opacity(0.14), in: Capsule())
            .foregroundStyle(color)
    }
}

/// Shows whether the phone is up to date with the iPad.
struct SyncStatusLine: View {
    @ObservedObject private var sync = CloudSync.shared

    var body: some View {
        Group {
            if case .failed(let text) = sync.status {
                Label(text, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            } else if let last = sync.lastSynced {
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    Label("Up to date \(last.formatted(.relative(presentation: .named)))",
                          systemImage: "checkmark.icloud.fill")
                }
                .foregroundStyle(.secondary)
            } else {
                Label("Linking with the iPad", systemImage: "icloud").foregroundStyle(.secondary)
            }
        }
        .font(.footnote)
    }
}

extension MissionStore {
    /// Opens a child's board on this phone, so changes go to the right child.
    func focus(on childID: String) {
        if childID != profileID { switchProfile(to: childID) }
    }
}

// MARK: - Screenshot check

enum ParentDemo {
    /// Fills the simulator with a believable afternoon, for the automatic screenshots only.
    @MainActor
    static func seed(_ store: MissionStore) {
        guard ParentAppView.isDemo, !UserDefaults.standard.bool(forKey: "parentDemo.seeded") else { return }
        UserDefaults.standard.set(true, forKey: "parentDemo.seeded")
        for part in [DayPart.morning, .afterSchool] {
            for tile in store.tiles(for: part).prefix(part == .morning ? 99 : 2) {
                store.setTile(tile, done: true, dateKey: DateKey.today)
            }
        }
        store.awardStar("Brave try: tried a new food", amount: 2)
        store.awardStar("You finished Reading", amount: 10)
        if let reward = store.data.rewards.min(by: { $0.cost < $1.cost }) {
            _ = store.buyReward(reward, needsApproval: true)
        }
        store.sendCheer(from: store.cheerSenders.first ?? "Mum", text: "Proud of you, mate!")
    }
}
