import SwiftUI

@main
struct LittleMissionsApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = MissionStore()
    @ObservedObject private var sync = CloudSync.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            Group {
                if sync.role == .parent {
                    // A parent's phone opens straight to the parent view.
                    ParentPhoneHomeView()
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
