import SwiftUI
import Combine

/// The child's main screen: the jobs for right now, one tap away.
/// Today's and tomorrow's plans open from "What's next".
struct HomeView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var whatsNext: WhatsNextView.Page?
    /// The game plan was asked for from What's next; it plays once that sheet closes.
    @State private var gamePlanAfterSheet = false
    @State private var part: DayPart = .current()
    @State private var lastAutoPart: DayPart = .current()
    @State private var todayKey = DateKey.today
    @State private var showParent = false
    @State private var showStars = false
    @State private var levelUp: SeasonLevel?
    @State private var showPlayerDemo = false
    @ObservedObject private var briefing = MorningBriefing.shared
    @Environment(\.scenePhase) private var scenePhase

    private let minuteTimer = Timer.publish(every: 60, on: .main, in: .common).autoconnect()

    private var effects: EffectsStyle {
        let s = store.settings
        var level = s.effects
        if reduceMotion && level == .full { level = .calm }
        return EffectsStyle(level: level, soundsOn: s.soundsOn, hapticsOn: s.hapticsOn)
    }

    private var palette: Palette {
        Palette(theme: store.settings.colorTheme,
                celebration: store.settings.celebrationStyle,
                cheers: store.settings.teamCheers,
                badgePhotoID: store.settings.badgePhotoID,
                sport: store.settings.sport)
    }

    var body: some View {
        if store.settings.teenMode {
            // An older child's board: clean and grown-up, no players or games.
            TeenHomeView()
        } else {
            kidsBody
        }
    }

    private var kidsBody: some View {
        ZStack {
        NavigationStack {
            VStack(spacing: 12) {
                header
                JobsBoardView(dateKey: todayKey, part: $part) { whatsNext = .today }
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            .padding(.top, 8)
            .background { Theme.pageBackground.ignoresSafeArea() }
            .toolbar(.hidden, for: .navigationBar)
        }
            if let cheer = store.unseenCheer, levelUp == nil {
                CheerPopup(cheer: cheer) {
                    withAnimation(.easeOut(duration: 0.25)) { store.markCheerSeen(cheer.id) }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                .zIndex(3)
            }
            if let level = levelUp {
                LevelUpOverlay(level: level) {
                    withAnimation(.easeOut(duration: 0.25)) { levelUp = nil }
                }
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                .zIndex(2)
            }
        }
        .onChange(of: store.starsEarned) { _, _ in
            if let level = store.unseenLevel {
                store.markLevelSeen()
                // Let the tick celebration finish first.
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.8) {
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { levelUp = level }
                }
            }
        }
        .environment(\.effects, effects)
        .environment(\.palette, palette)
        .tint(palette.primary)
        .animation(.easeInOut(duration: 0.4), value: store.settings.colorTheme)
        .onAppear {
            SoundCueBank.shared.warmUp()
            // Lets the automatic screenshot check open a screen: -startTab today
            let args = ProcessInfo.processInfo.arguments
            if args.contains("-holidayDemo") {
                // Screenshot check: today is a holiday with a cricket game in the evening.
                let today = DateKey.today
                store.setBoard(.holiday, for: [today])
                if !store.events(on: today).contains(where: { $0.title == "Cricket game" }) {
                    store.saveEvent(PlannerEvent(dateKey: today, title: "Cricket game", icon: "🏏",
                                                 minuteOfDay: 18 * 60, part: .bedtime))
                }
            }
            if let i = args.firstIndex(of: "-startTab"), i + 1 < args.count {
                switch args[i + 1] {
                case "today": whatsNext = .today
                case "tomorrow": whatsNext = .tomorrow
                case "stars": showStars = true
                case "player": showPlayerDemo = true
                case "briefing": briefing.show()
                default: break
                }
            }
        }
        .onReceive(minuteTimer) { _ in
            if todayKey != DateKey.today {
                todayKey = DateKey.today
                store.ensureUpcomingPlans()
            }
            // Move the job board on when a new part of the day starts.
            let current = DayPart.current()
            if current != lastAutoPart {
                lastAutoPart = current
                part = current
            }
        }
        .sheet(item: $whatsNext, onDismiss: {
            if gamePlanAfterSheet {
                gamePlanAfterSheet = false
                briefing.show()
            }
        }) { page in
            WhatsNextView(page: page, todayKey: todayKey,
                          playGamePlan: { gamePlanAfterSheet = true },
                          openJobs: { picked in part = picked })
            .environmentObject(store)
            .environment(\.effects, effects)
            .environment(\.palette, palette)
            .tint(palette.primary)
        }
        .fullScreenCover(isPresented: $briefing.isShowing, onDismiss: {
            whatsNext = nil
            part = .morning
        }) {
            MorningBriefingView()
                .environmentObject(store)
                .environment(\.effects, effects)
                .environment(\.palette, palette)
                .tint(palette.primary)
        }
        .onChange(of: scenePhase) { _, phase in
            // The full-screen briefing can't open over What's next.
            if phase == .active && whatsNext == nil { briefing.showIfMorning(store) }
        }
        .task { if whatsNext == nil { briefing.showIfMorning(store) } }
        .fullScreenCover(isPresented: $showPlayerDemo) {
            PlayerMakerView()
                .environmentObject(store)
                .environment(\.effects, effects)
                .environment(\.palette, palette)
        }
        .fullScreenCover(isPresented: $showStars) {
            StarsView()
                .environmentObject(store)
                .environment(\.effects, effects)
                .environment(\.palette, palette)
                .tint(palette.primary)
        }
        .fullScreenCover(isPresented: $showParent) {
            ParentHomeView()
                .environmentObject(store)
                .environment(\.palette, palette)
                .tint(palette.primary)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                if store.extras.profiles && store.profiles.count > 1 {
                    ProfileSwitcher()
                } else {
                    Text(store.settings.greeting)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                Text(DateKey.dayName(for: todayKey))
                    .font(.largeTitle.bold())
                    .contentTransition(.numericText())
            }
            Spacer()
            if let badge = PhotoStore.image(store.settings.badgePhotoID, maxPoints: 110) {
                Image(uiImage: badge)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 52, height: 52)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(palette.highlight, lineWidth: 3))
                    .accessibilityLabel("Team badge")
            }
            StarJarButton { showStars = true }
            ParentGateButton { showParent = true }
        }
        .padding(.horizontal)
    }
}

/// The star count. It bounces when a new star arrives.
struct StarJarButton: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: "star.fill")
                    .foregroundStyle(Theme.star)
                    .symbolEffect(.bounce, value: effects.animates ? store.starPulse : 0)
                Text("\(store.starTotal)")
                    .contentTransition(.numericText(value: Double(store.starTotal)))
                    .animation(.spring, value: store.starTotal)
            }
            .font(.title2.bold())
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Theme.cardBackground, in: Capsule())
        }
        .buttonStyle(SquishyButtonStyle())
        .accessibilityLabel("\(store.starTotal) stars. Show my stars.")
    }
}
