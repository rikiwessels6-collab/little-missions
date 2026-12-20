import SwiftUI

@main
struct LittleMissionsApp: App {
    @StateObject private var store = MissionStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active {
                        store.ensureUpcomingPlans()
                    } else if phase == .background {
                        store.saveNow()
                    }
                }
        }
    }
}
