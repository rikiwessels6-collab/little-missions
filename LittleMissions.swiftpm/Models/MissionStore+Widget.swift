import Foundation
#if canImport(WidgetKit)
import WidgetKit
#endif

/// Keeps the Home Screen and Lock Screen widget up to date.
/// Only the TestFlight build has an App Group, so in Swift Playgrounds this does nothing.
extension MissionStore {
    /// Today's and tomorrow's jobs, with what's ticked.
    func widgetSnapshot(now: Date = Date()) -> WidgetSnapshot {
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
        // open on the shared iPad, leave the widget showing the last child's.
        guard !isTeen else { return }
        let snapshot = widgetSnapshot()
        guard snapshot != WidgetSnapshot.load(), snapshot.save() else { return }
        #if canImport(WidgetKit)
        WidgetCenter.shared.reloadAllTimelines()
        #endif
    }
}
