import SwiftUI

@main
struct LittleMissionsApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = MissionStore()
    @ObservedObject private var sync = CloudSync.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("device.purpose") private var devicePurpose = ""

    private var showParentWelcome: Bool {
        UIDevice.current.userInterfaceIdiom == .phone && sync.role == .off && devicePurpose != "child"
            && !ProcessInfo.processInfo.arguments.contains("-startTab")
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if sync.role == .parent || ParentAppView.isDemo {
                    // A parent's phone opens straight to the parent app.
                    ParentAppView()
                } else if showParentWelcome {
                    // An iPhone that isn't linked yet: show how to make it a parent phone.
                    ParentWelcomeView()
                } else {
                    HomeView()
                }
            }
            .environmentObject(store)
            .environmentObject(sync)
            .onOpenURL { url in
                if let code = CloudSync.code(from: url) { sync.join(code: code) }
            }
            .onAppear {
                sync.attach(store)
                ParentDemo.seed(store)
                WakeAlarm.shared.reschedule(store)
            }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    store.ensureUpcomingPlans()
                    sync.syncNow()
                    WakeAlarm.shared.reschedule(store)
                } else if phase == .background {
                    store.saveNow()
                }
            }
        }
    }
}
