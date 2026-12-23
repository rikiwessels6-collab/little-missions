import Foundation
import SwiftUI
import UserNotifications
#if canImport(AlarmKit)
import AlarmKit
import ActivityKit
#endif

/// The wake-up alarm on the child's iPad.
///
/// Each kind of day (school, holiday, weekend) has its own time, and the
/// planner says which kind each date is. So instead of one repeating alarm,
/// the next 7 mornings are set one by one, and set again whenever the app
/// opens or the times or planner change.
///
/// On iPadOS 26 and later it uses Apple's alarm system, which rings like the
/// Clock app's alarm, even on silent. On older systems it falls back to a
/// notification with the chosen sound.
@MainActor
final class WakeAlarm: ObservableObject {
    static let shared = WakeAlarm()

    enum Method: Equatable {
        case none
        case realAlarm
        case notification
    }

    @Published private(set) var method: Method = .none
    @Published private(set) var permissionDenied = false

    private let notificationPrefix = "wake-"
    private let daysAhead = 7

    /// True on systems that can ring a real alarm.
    static var supportsRealAlarms: Bool {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) { return true }
        #endif
        return false
    }

    /// Asks for permission. Called when a parent turns the alarm on.
    func requestPermission() async {
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let state = (try? await AlarmManager.shared.requestAuthorization()) ?? .denied
            permissionDenied = state != .authorized
            return
        }
        #endif
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
        permissionDenied = !granted
    }

    /// Sets the next mornings again, or clears them if the alarm is off.
    func reschedule(_ store: MissionStore) {
        let settings = store.settings
        let isParentPhone = CloudSync.shared.role == .parent
        let mornings = settings.alarmOn && !isParentPhone ? upcomingMornings(store) : []
        Task {
            await clearAll()
            guard !mornings.isEmpty else {
                method = .none
                return
            }
            #if canImport(AlarmKit)
            if #available(iOS 26.0, *) {
                if await scheduleRealAlarms(mornings, sound: settings.wakeSound, name: settings.spokenName) {
                    method = .realAlarm
                    return
                }
            }
            #endif
            await scheduleNotifications(mornings, sound: settings.wakeSound, name: settings.spokenName)
            method = .notification
        }
    }

    /// The next week of wake-up times that are still ahead.
    func upcomingMornings(_ store: MissionStore, from now: Date = Date()) -> [Date] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        return (0..<daysAhead).compactMap { offset -> Date? in
            guard let day = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let minute = store.settings.wakeMinute(for: store.board(for: DateKey.key(for: day)))
            guard let time = calendar.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: day),
                  time > now else { return nil }
            return time
        }
    }

    /// Today's wake-up time, whether or not the alarm is on.
    func todaysWakeTime(_ store: MissionStore) -> Date? {
        let minute = store.settings.wakeMinute(for: store.activeBoard)
        return Calendar.current.date(bySettingHour: minute / 60, minute: minute % 60, second: 0, of: Date())
    }

    // MARK: Clearing

    private func clearAll() async {
        let center = UNUserNotificationCenter.current()
        let pending = await center.pendingNotificationRequests()
        let ids = pending.map(\.identifier).filter { $0.hasPrefix(notificationPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        #if canImport(AlarmKit)
        if #available(iOS 26.0, *) {
            let manager = AlarmManager.shared
            if let alarms = try? manager.alarms {
                for alarm in alarms { try? manager.cancel(id: alarm.id) }
            }
        }
        #endif
    }

    // MARK: Notifications (older systems)

    private func scheduleNotifications(_ mornings: [Date], sound: WakeSound, name: String) async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
        let hasSoundFile = Bundle.main.url(forResource: sound.fileName, withExtension: nil) != nil
        for date in mornings {
            let content = UNMutableNotificationContent()
            content.title = "Good morning, \(name)!"
            content.body = "Time to get up. Tap to see today's game plan."
            content.sound = hasSoundFile ? UNNotificationSound(named: UNNotificationSoundName(sound.fileName)) : .default
            content.userInfo = ["wake": true]
            let comps = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: comps, repeats: false)
            let request = UNNotificationRequest(identifier: notificationPrefix + DateKey.key(for: date),
                                                content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    // MARK: Real alarms (iPadOS 26 and later)

    #if canImport(AlarmKit)
    @available(iOS 26.0, *)
    private func scheduleRealAlarms(_ mornings: [Date], sound: WakeSound, name: String) async -> Bool {
        let manager = AlarmManager.shared
        var state = manager.authorizationState
        if state == .notDetermined {
            state = (try? await manager.requestAuthorization()) ?? .denied
        }
        guard state == .authorized else {
            permissionDenied = true
            return false
        }
        permissionDenied = false
        let stop = AlarmButton(text: "I'm up!", textColor: .white, systemImageName: "sun.max.fill")
        let alert = AlarmPresentation.Alert(title: "Good morning, \(name)!", stopButton: stop)
        let attributes = AlarmAttributes<WakeAlarmMetadata>(presentation: AlarmPresentation(alert: alert),
                                                            metadata: WakeAlarmMetadata(),
                                                            tintColor: Theme.maroon)
        let hasSoundFile = Bundle.main.url(forResource: sound.fileName, withExtension: nil) != nil
        let alertSound: AlertConfiguration.AlertSound = hasSoundFile ? .named(sound.fileName) : .default
        var scheduledAny = false
        for date in mornings {
            let configuration = AlarmManager.AlarmConfiguration<WakeAlarmMetadata>(
                countdownDuration: nil,
                schedule: .fixed(date),
                attributes: attributes,
                stopIntent: nil,
                secondaryIntent: nil,
                sound: alertSound
            )
            let id = UUID.derived(from: "wake-alarm-\(DateKey.key(for: date))")
            if (try? await manager.schedule(id: id, configuration: configuration)) != nil {
                scheduledAny = true
            }
        }
        return scheduledAny
    }
    #endif
}

#if canImport(AlarmKit)
@available(iOS 26.0, *)
struct WakeAlarmMetadata: AlarmMetadata {}
#endif
