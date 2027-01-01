import SwiftUI

@main
struct LittleMissionsApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = MissionStore()
    @ObservedObject private var sync = CloudSync.shared
    @Environment(\.scenePhase) private var scenePhase
    /// While the app is open, check for changes from the family's phones every few
    /// minutes, in case iCloud's "something changed" ping is late or never comes.
    private let checkTimer = Timer.publish(every: 180, on: .main, in: .common).autoconnect()

    private var isScreenshotCheck: Bool {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-startTab") || args.contains("-teenDemo")
    }

    var body: some Scene {
        WindowGroup {
            RootView(isScreenshotCheck: isScreenshotCheck)
                .environmentObject(store)
                .environmentObject(sync)
                .onOpenURL { url in
                    if let code = CloudSync.code(from: url) { sync.join(code: code) }
                }
                .onAppear {
                    sync.attach(store)
                    ParentDemo.seed(store)
                    TeenDemo.seed(store)
                    WakeAlarm.shared.reschedule(store)
                }
                .onReceive(checkTimer) { _ in
                    guard scenePhase == .active else { return }
                    store.ensureUpcomingPlans()
                    sync.syncNow()
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        store.ensureUpcomingPlans()
                        sync.syncNow()
                        WakeAlarm.shared.reschedule(store)
                        store.refreshWidget()
                    } else if phase == .background {
                        // On the shared iPad, a teen's board locks again when the iPad sleeps.
                        if sync.role != .parent && UserDefaults.standard.string(forKey: "device.purpose") != "parent" {
                            store.handBack()
                        }
                        store.saveNow()
                        // Send anything changed in the last moments before sleeping.
                        sync.sendBeforeSleep()
                    }
                }
        }
    }
}

/// Picks what this device opens to: the parent app, the kids' board, or (on a fresh install) a choice.
/// The guided setup sheet lives here, above that choice, so it stays open when the device
/// becomes the child's device part way through (for example while showing the QR code).
struct RootView: View {
    let isScreenshotCheck: Bool
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared
    @AppStorage("device.purpose") private var devicePurpose = ""
    @State private var settingUpChild = false

    /// What this device is. Devices updated from an older version (which never asked) carry on as before.
    private var purpose: String {
        if ProcessInfo.processInfo.arguments.contains("-showChooser") { return "" }  // screenshot check
        if !devicePurpose.isEmpty { return devicePurpose }
        if sync.role == .parent { return "parent" }
        if sync.role == .child || store.hadSavedBoardAtLaunch || !CloudSync.isAvailable { return "child" }
        return ""
    }

    var body: some View {
        let args = ProcessInfo.processInfo.arguments
        if args.contains("-syncDemo") {
            // Screenshot check for the sync screens.
            SyncDemoView()
        } else if args.contains("-juiceDemo") {
            // Screenshot check for the livelier games: a goal mid-celebration.
            JuiceDemoView()
        } else if args.contains("-sceneDemo") {
            // Screenshot check for the job timer scenes.
            JobScenesDemoView()
        } else if let i = args.firstIndex(of: "-fairPlayDemo"), i + 1 < args.count {
            // Screenshot check for the fair play award (the parent's sheet and the child's cheer).
            if args[i + 1] == "cheer" {
                CheerPopup(cheer: CheerNote(from: store.cheerSenders.first ?? "Dad", text: "You stayed calm", date: Date(), fairPlayStars: 2)) {}
            } else {
                FairPlayAwardView()
            }
        } else if let i = args.firstIndex(of: "-seasonDemo"), i + 1 < args.count {
            // Screenshot check for the season: card pack, match report, shootout and the season card.
            SeasonDemoView(page: args[i + 1])
        } else if let i = args.firstIndex(of: "-themeDemo"), i + 1 < args.count {
            // Screenshot check for every theme's background.
            ThemeGalleryDemoView(part: args[i + 1] == "bedtime" ? .bedtime : .morning)
        } else if let i = args.firstIndex(of: "-playerDemo"), i + 1 < args.count {
            // Screenshot check for the player picker and the wardrobe.
            PlayerMakerView(startTab: args[i + 1] == "wardrobe" ? .wardrobe : .player, demoCharacter: .girl)
        } else if TeenDemo.page == "parent" {
            // Screenshot check for teen mode in parent mode.
            NavigationStack { TeenSettingsView() }
        } else {
            mainBody
        }
    }

    private var mainBody: some View {
        ZStack {
            if sync.role == .parent || ParentAppView.isDemo {
                // Linked as a parent (scanned the QR code or typed the family code):
                // the parent app, every time from now on.
                ParentAppView()
            } else if sync.role == .child || isScreenshotCheck {
                // The child's device, sharing with parents: the kids' board.
                HomeView()
            } else if purpose == "parent" {
                // Chose "I'm a parent" but not linked yet: how to scan the QR code.
                ParentWelcomeView()
            } else if purpose == "child" {
                HomeView()
            } else {
                // A fresh install: ask once whose device it is.
                DeviceChooserView(startChildSetup: { settingUpChild = true })
            }
        }
        .onAppear {
            // Remember what an updated device already was, so it never asks.
            if devicePurpose.isEmpty, !purpose.isEmpty, !ParentAppView.isDemo, !isScreenshotCheck {
                devicePurpose = purpose
            }
        }
        .onChange(of: sync.role) { _, role in
            // Remember what this device is, so it opens the same way next time (also after unlinking).
            if role == .parent { devicePurpose = "parent" }
            if role == .child { devicePurpose = "child" }
        }
        .sheet(isPresented: $settingUpChild) {
            ChildSetupFlow(mode: .child(store.profileID), linkAfter: CloudSync.isAvailable,
                           onFinish: { devicePurpose = "child" })
                .environmentObject(store)
        }
    }
}
