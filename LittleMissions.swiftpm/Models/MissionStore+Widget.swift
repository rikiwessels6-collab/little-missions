import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Keeps the Home Screen and Lock Screen widget up to date.
/// Only the TestFlight build has an App Group, so in Swift Playgrounds this does nothing.
extension MissionStore {
    /// Today's and tomorrow's jobs, with what's ticked.
    func widgetSnapshot(now: Date = Date()) -> WidgetSnapshot {
        widgetSnapshot(of: data, now: now)
    }

    func widgetSnapshot(of data: AppData, now: Date = Date()) -> WidgetSnapshot {
        let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: now) ?? now
        let days = [now, tomorrow].map { date -> WidgetSnapshot.Day in
            let key = DateKey.key(for: date)
            let board = data.board(for: key)
            let parts = DayPart.allCases.map { part in
                WidgetSnapshot.Part(
                    key: part.rawValue,
                    label: part.label(on: board),
                    jobs: data.tiles(for: part, on: date).map {
                        WidgetSnapshot.Job(title: $0.title, icon: $0.icon, done: data.isTileDone($0.id, dateKey: key))
                    })
            }
            return WidgetSnapshot.Day(dateKey: key, parts: parts)
        }
        return WidgetSnapshot(childName: data.settings.trimmedName, days: days)
    }

    /// Writes the widget's copy and asks the widget to redraw, only when something changed.
    func refreshWidget() {
        guard WidgetSnapshot.fileURL != nil else { return }
        // The widget follows the younger child's jobs. While a teen board is
        // open on the shared iPad, it shows the last child's board, kept up to date
        // when a phone changes it.
        let source: AppData
        if isTeen {
            guard let id = handBackProfileID, let other = storedData(for: id) else { return }
            source = other
        } else {
            source = data
        }
        let snapshot = widgetSnapshot(of: source)
        guard snapshot != WidgetSnapshot.load(), snapshot.save() else { return }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
