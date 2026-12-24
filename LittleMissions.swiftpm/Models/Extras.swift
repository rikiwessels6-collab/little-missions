import Foundation

/// Extra features a parent can switch on and off. Each one stands alone, so
/// any of them could later become part of a paid upgrade.
struct ExtraFeatures: Codable, Hashable {
    var profiles = true
    var pocketMoney = true
    var photoProof = true
    var trophies = true
    var kitLists = true
    var weekReview = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        profiles = try c.decodeIfPresent(Bool.self, forKey: .profiles) ?? true
        pocketMoney = try c.decodeIfPresent(Bool.self, forKey: .pocketMoney) ?? true
        photoProof = try c.decodeIfPresent(Bool.self, forKey: .photoProof) ?? true
        trophies = try c.decodeIfPresent(Bool.self, forKey: .trophies) ?? true
        kitLists = try c.decodeIfPresent(Bool.self, forKey: .kitLists) ?? true
        weekReview = try c.decodeIfPresent(Bool.self, forKey: .weekReview) ?? true
    }
}

// MARK: - Kit checklists

/// A packing list, like training kit. Shows on the board on its weekdays,
/// or on days with a planner event that uses it.
struct KitList: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var icon: String
    var items: [String]
    /// Weekdays it shows on, 1 (Sunday) to 7 (Saturday), as in Calendar.
    var weekdays: [Int] = []
    var part: DayPart = .morning

    static var starters: [KitList] {
        [
            KitList(name: "Training kit", icon: "🏉", items: ["Boots", "Mouthguard", "Water bottle", "Training socks", "Jumper"]),
            KitList(name: "Swimming bag", icon: "🏊", items: ["Togs", "Towel", "Goggles", "Swim cap", "Thongs"]),
            KitList(name: "Library day", icon: "📚", items: ["Library bag", "Library books"])
        ]
    }
}

// MARK: - Pocket money

struct MoneyPayment: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var cents: Int
}

enum Money {
    static func text(_ cents: Int) -> String {
        let dollars = Double(cents) / 100
        return dollars.formatted(.currency(code: Locale.current.currency?.identifier ?? "AUD"))
    }
}

// MARK: - Trophies

struct Trophy: Identifiable, Hashable {
    let id: String
    let icon: String
    let title: String
    let detail: String
    let unlocked: Bool
    /// How far along, 0 to 1, for locked trophies.
    let progress: Double
}

// MARK: - Children

/// One child on this device.
struct ChildProfile: Identifiable, Codable, Hashable {
    static let mainID = "main"
    var id: String
    var name: String
    var icon: String = "🙂"

    /// The name to show, or "Your child" when none is set.
    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Your child" : trimmed
    }
}
