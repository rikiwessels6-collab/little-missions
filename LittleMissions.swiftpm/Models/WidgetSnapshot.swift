import Foundation

/// A small copy of today's and tomorrow's jobs for the Home Screen and Lock Screen widget.
/// The app writes it to the shared App Group folder; the widget only reads it.
/// This file uses Foundation only, so the widget can compile it without the rest of the app.
struct WidgetSnapshot: Codable, Equatable {
    struct Job: Codable, Equatable {
        var title: String
        var icon: String
        var done: Bool
    }

    struct Part: Codable, Equatable {
        /// The DayPart raw value: morning, afterSchool or bedtime.
        var key: String
        var label: String
        var jobs: [Job]
    }

    struct Day: Codable, Equatable {
        var dateKey: String
        var parts: [Part]
    }

    var childName: String
    var days: [Day]

    /// What the widget shows at one moment.
    struct Status: Equatable {
        var partLabel: String
        /// The next job to do now, or nil when this part of the day is finished.
        var next: Job?
        /// The jobs after the next one in this part of the day.
        var later: [Job]
        var done: Int
        var total: Int
        /// The next part of the day that has jobs, once this one is finished.
        var nextPartLabel: String?

        var isPartDone: Bool { next == nil }
        var fraction: Double { total == 0 ? 1 : Double(done) / Double(total) }
    }

    // MARK: Where it is kept

    /// The Info.plist key that holds the App Group id. Swift Playgrounds has no App Group,
    /// so there the widget file is simply never written.
    static let appGroupKey = "LMAppGroup"
    static let fileName = "widget-snapshot.json"

    static var fileURL: URL? {
        guard let group = Bundle.main.object(forInfoDictionaryKey: appGroupKey) as? String, !group.isEmpty,
              let folder = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: group)
        else { return nil }
        return folder.appendingPathComponent(fileName)
    }

    static func load() -> WidgetSnapshot? {
        guard let url = fileURL, let raw = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(WidgetSnapshot.self, from: raw)
    }

    @discardableResult
    func save() -> Bool {
        guard let url = Self.fileURL, let raw = try? JSONEncoder().encode(self) else { return false }
        return (try? raw.write(to: url, options: [.atomic])) != nil
    }

    // MARK: What to show

    /// Same keys as the app's DateKey (yyyy-MM-dd).
    static func dateKey(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// The part of the day at a time. Matches DayPart.current in the app.
    static func partKey(at date: Date, calendar: Calendar = .current) -> String {
        let hour = calendar.component(.hour, from: date)
        if hour < 12 { return "morning" }
        if hour < 18 { return "afterSchool" }
        return "bedtime"
    }

    /// What to show at a time, or nil when the copy has no jobs for that day
    /// (the app hasn't been opened for a while).
    func status(at date: Date, calendar: Calendar = .current) -> Status? {
        let key = Self.dateKey(for: date, calendar: calendar)
        guard let day = days.first(where: { $0.dateKey == key }) else { return nil }
        let nowKey = Self.partKey(at: date, calendar: calendar)
        guard let index = day.parts.firstIndex(where: { $0.key == nowKey }) else { return nil }
        let part = day.parts[index]
        let remaining = part.jobs.filter { !$0.done }
        let later = day.parts[(index + 1)...].first { !$0.jobs.isEmpty }
        return Status(partLabel: part.label,
                      next: remaining.first,
                      later: Array(remaining.dropFirst()),
                      done: part.jobs.count - remaining.count,
                      total: part.jobs.count,
                      nextPartLabel: later?.label)
    }

    /// When the widget should look again even if nothing is ticked:
    /// at noon, at 6 pm and at midnight, for the next day or so.
    static func changeTimes(after date: Date, calendar: Calendar = .current) -> [Date] {
        var times: [Date] = []
        let start = calendar.startOfDay(for: date)
        for dayOffset in 0...1 {
            guard let day = calendar.date(byAdding: .day, value: dayOffset, to: start) else { continue }
            for hour in [12, 18, 24] {
                if let t = calendar.date(byAdding: .hour, value: hour, to: day), t > date { times.append(t) }
            }
        }
        return Array(Set(times)).sorted().prefix(4).map { $0 }
    }

    /// Used for the widget gallery and previews.
    static let sample = WidgetSnapshot(childName: "", days: [
        Day(dateKey: dateKey(for: Date()), parts: [
            Part(key: "morning", label: "Morning", jobs: [
                Job(title: "Get dressed", icon: "tshirt.fill", done: true),
                Job(title: "Brush teeth", icon: "🪥", done: false),
                Job(title: "Pack school bag", icon: "backpack.fill", done: false)
            ]),
            Part(key: "afterSchool", label: "After school", jobs: [
                Job(title: "Unpack lunchbox", icon: "takeoutbag.and.cup.and.straw.fill", done: false)
            ]),
            Part(key: "bedtime", label: "Bedtime", jobs: [
                Job(title: "Pyjamas on", icon: "moon.stars.fill", done: false)
            ])
        ])
    ])
}
