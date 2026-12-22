import SwiftUI

@main
struct LittleMissionsApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = MissionStore()
    @ObservedObject private var sync = CloudSync.shared
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("device.purpose") private var devicePurpose = ""

    private var isScreenshotCheck: Bool {
        ProcessInfo.processInfo.arguments.contains("-startTab")
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if sync.role == .parent || ParentAppView.isDemo {
                    // Linked as a parent (scanned the QR code or typed the family code):
                    // the parent app, every time from now on.
                    ParentAppView()
                } else if sync.role == .child || isScreenshotCheck {
                    // The child's device, sharing with parents: the kids' board.
                    HomeView()
                } else if devicePurpose == "parent" {
                    // Chose "I'm a parent" but not linked yet: how to scan the QR code.
                    ParentWelcomeView()
                } else if devicePurpose == "child" {
                    HomeView()
                } else {
                    // A fresh install: ask once whose device it is.
                    DeviceChooserView()
                }
            }
            .environmentObject(store)
            .environmentObject(sync)
            .onChange(of: sync.role) { _, role in
                // Remember what this device is, so it opens the same way next time.
                if role == .parent { devicePurpose = "parent" }
                if role == .child { devicePurpose = "child" }
            }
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
