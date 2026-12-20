import Foundation
import CryptoKit

// MARK: - Missions

enum MissionStyle: String, Codable, CaseIterable, Identifiable {
    case steps
    case blocks

    var id: String { rawValue }

    var label: String {
        switch self {
        case .steps: return "One step at a time"
        case .blocks: return "Short blocks with a timer"
        }
    }
}

struct MissionStep: Identifiable, Codable, Hashable {
    var id = UUID()
    var text: String
    var icon: String
    var photoID: String? = nil
}

struct Mission: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var icon: String
    var style: MissionStyle = .steps
    var steps: [MissionStep] = []
    var blockCount: Int = 3
    /// Minutes per block. When nil, the default from settings is used.
    var blockMinutes: Int? = nil
    var spoonCost: Int = 1
}

// MARK: - Job board

enum DayPart: String, Codable, CaseIterable, Identifiable {
    case morning
    case afterSchool
    case bedtime

    var id: String { rawValue }

    var label: String {
        switch self {
        case .morning: return "Morning"
        case .afterSchool: return "After school"
        case .bedtime: return "Bedtime"
        }
    }

    var icon: String {
        switch self {
        case .morning: return "sunrise.fill"
        case .afterSchool: return "house.fill"
        case .bedtime: return "moon.stars.fill"
        }
    }

    /// The part of the day it is now.
    static func current(at date: Date = Date()) -> DayPart {
        let hour = Calendar.current.component(.hour, from: date)
        if hour < 12 { return .morning }
        if hour < 18 { return .afterSchool }
        return .bedtime
    }
}

/// One picture tile on the job board, like "Brush teeth".
struct RoutineTile: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var icon: String
    var photoID: String? = nil
    var part: DayPart
    /// If set, tapping the tile opens this mission (steps or timer).
    var missionID: UUID? = nil
    /// Only show on Monday to Friday.
    var schoolDaysOnly: Bool = false

    func shows(on date: Date) -> Bool {
        guard schoolDaysOnly else { return true }
        let weekday = Calendar.current.component(.weekday, from: date)
        return weekday >= 2 && weekday <= 6
    }
}

// MARK: - Plans

enum PlanItemKind: String, Codable, CaseIterable, Identifiable {
    case activity
    case mission
    case rest
    case spoonCheck
    case jobs

    var id: String { rawValue }

    var label: String {
        switch self {
        case .activity: return "Activity"
        case .mission: return "Mission"
        case .rest: return "Rest"
        case .spoonCheck: return "Spoon check"
        case .jobs: return "Job board"
        }
    }

    var defaultIcon: String {
        switch self {
        case .activity: return "star.fill"
        case .mission: return "flag.checkered"
        case .rest: return "leaf.fill"
        case .spoonCheck: return "🥄"
        case .jobs: return "square.grid.2x2.fill"
        }
    }
}

enum SpoonMoment: String, Codable, CaseIterable, Identifiable {
    case beforeSchool
    case recess
    case afterSchool
    case evening
    case other

    var id: String { rawValue }

    var label: String {
        switch self {
        case .beforeSchool: return "Before school"
        case .recess: return "Recess"
        case .afterSchool: return "After school"
        case .evening: return "Evening"
        case .other: return "Other"
        }
    }
}

struct PlanItem: Identifiable, Codable, Hashable {
    var id = UUID()
    var kind: PlanItemKind
    var title: String
    var icon: String
    /// Minutes after midnight.
    var minuteOfDay: Int
    var missionID: UUID? = nil
    var spoonCost: Int = 0
    var restMinutes: Int = 10
    var spoonMoment: SpoonMoment? = nil
    /// For a job board item: which part of the day's jobs it opens.
    var jobPart: DayPart? = nil
    /// A pre-warning: this item is different from the usual plan.
    var isChange: Bool = false
    var changeNote: String = ""
    var isDone: Bool = false
    var doneAt: Date? = nil

    /// A fresh copy for a new day (new id, not done).
    func freshCopy() -> PlanItem {
        var copy = self
        copy.id = UUID()
        copy.isDone = false
        copy.doneAt = nil
        copy.isChange = false
        copy.changeNote = ""
        return copy
    }

    /// A copy for a date's plan, with an id that is the same on every device.
    func copy(forDate dateKey: String) -> PlanItem {
        var copy = freshCopy()
        copy.id = UUID.derived(from: "\(dateKey)/\(id.uuidString)")
        return copy
    }

    var timeText: String { TimeFormat.text(for: minuteOfDay) }
}

extension UUID {
    /// A UUID made from text: the same text always gives the same UUID.
    static func derived(from text: String) -> UUID {
        let digest = SHA256.hash(data: Data(text.utf8))
        var bytes = Array(digest.prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x50
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        return UUID(uuid: (bytes[0], bytes[1], bytes[2], bytes[3], bytes[4], bytes[5], bytes[6], bytes[7],
                           bytes[8], bytes[9], bytes[10], bytes[11], bytes[12], bytes[13], bytes[14], bytes[15]))
    }
}

struct DayPlan: Codable, Hashable {
    var dateKey: String
    var items: [PlanItem]
}

// MARK: - Spoons, stars, rewards

struct SpoonCheck: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var moment: SpoonMoment
    var spoons: Int
}

struct StarEvent: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var reason: String
    var amount: Int
    /// Used so the same thing does not earn a star twice in one day.
    var key: String? = nil
}

struct Reward: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var icon: String
    var cost: Int
}

// MARK: - Brave tries, feelings and cheers

/// "I tried something new." Counts whether or not it went well.
struct BraveTry: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var what: String
}

enum Feeling: String, Codable, CaseIterable, Identifiable {
    case happy, okay, worried, cross, tired, sad

    var id: String { rawValue }

    var face: String {
        switch self {
        case .happy: return "😊"
        case .okay: return "🙂"
        case .worried: return "😟"
        case .cross: return "😠"
        case .tired: return "🥱"
        case .sad: return "😢"
        }
    }

    var label: String {
        switch self {
        case .happy: return "Happy"
        case .okay: return "Okay"
        case .worried: return "Worried"
        case .cross: return "Cross"
        case .tired: return "Tired"
        case .sad: return "Sad"
        }
    }
}

struct FeelingCheck: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var feeling: Feeling
}

/// A short kind note from family that pops up on the child's board.
struct CheerNote: Identifiable, Codable, Hashable {
    var id = UUID()
    var from: String
    var text: String
    var date: Date
    var seen: Bool = false
}

// MARK: - Settings

enum EffectsLevel: String, Codable, CaseIterable, Identifiable {
    case full
    case calm
    case off

    var id: String { rawValue }

    var label: String {
        switch self {
        case .full: return "Full fun"
        case .calm: return "Calm"
        case .off: return "Off"
        }
    }
}

enum ColorTheme: String, Codable, CaseIterable, Identifiable {
    case ocean
    case maroonGold
    case maroonGoldBlue

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ocean: return "Ocean"
        case .maroonGold: return "Maroon and gold"
        case .maroonGoldBlue: return "Maroon, gold and blue"
        }
    }

    var isFooty: Bool { self != .ocean }
}

enum CelebrationStyle: String, Codable, CaseIterable, Identifiable {
    case stars
    case footy
    case fireworks
    case trophy
    case rocket

    var id: String { rawValue }

    var label: String {
        switch self {
        case .stars: return "Stars"
        case .footy: return "Footy goal"
        case .fireworks: return "Fireworks"
        case .trophy: return "Trophy lift"
        case .rocket: return "Rocket launch"
        }
    }

    var emoji: String {
        switch self {
        case .stars: return "⭐️"
        case .footy: return "🏉"
        case .fireworks: return "🎆"
        case .trophy: return "🏆"
        case .rocket: return "🚀"
        }
    }
}

/// The child's favourite sport, for the buddy, goals and the kicking game.
enum Sport: String, Codable, CaseIterable, Identifiable {
    case afl
    case league
    case soccer

    var id: String { rawValue }

    var label: String {
        switch self {
        case .afl: return "AFL footy"
        case .league: return "Rugby league"
        case .soccer: return "Soccer"
        }
    }

    var ball: String {
        switch self {
        case .afl, .league: return "🏉"
        case .soccer: return "⚽️"
        }
    }
}

/// The season ladder: climbing it with effort stars unlocks new celebrations.
struct SeasonLevel: Identifiable, Hashable {
    let name: String
    let icon: String
    let stars: Int
    let unlocks: CelebrationStyle?

    var id: String { name }
}

enum Season {
    static let levels: [SeasonLevel] = [
        SeasonLevel(name: "Rookie", icon: "🌱", stars: 0, unlocks: nil),
        SeasonLevel(name: "Junior", icon: "🥉", stars: 10, unlocks: .fireworks),
        SeasonLevel(name: "Club player", icon: "🥈", stars: 30, unlocks: .trophy),
        SeasonLevel(name: "Rep player", icon: "🥇", stars: 60, unlocks: .rocket),
        SeasonLevel(name: "Star player", icon: "🌟", stars: 100, unlocks: nil),
        SeasonLevel(name: "Captain", icon: "🎖️", stars: 150, unlocks: nil),
        SeasonLevel(name: "Legend", icon: "👑", stars: 250, unlocks: nil)
    ]

    static func level(for earned: Int) -> SeasonLevel {
        levels.last { earned >= $0.stars } ?? levels[0]
    }

    static func next(after earned: Int) -> SeasonLevel? {
        levels.first { $0.stars > earned }
    }

    /// Stars and footy are open from the start; the rest unlock on the ladder.
    static func isUnlocked(_ style: CelebrationStyle, earned: Int) -> Bool {
        guard let level = levels.first(where: { $0.unlocks == style }) else { return true }
        return earned >= level.stars
    }
}

struct AppSettings: Codable, Hashable {
    var childName: String = "Alex"
    var maxSpoons: Int = 5
    var blockMinutes: Int = 6
    var breakMinutes: Int = 2
    var calmPassMinutes: Int = 5
    var parentPIN: String? = nil
    var effects: EffectsLevel = .full
    var soundsOn: Bool = false
    var hapticsOn: Bool = true
    var movementIdeas: [String] = SampleData.movementIdeas
    var colorTheme: ColorTheme = .ocean
    var celebrationStyle: CelebrationStyle = .stars
    /// Words shown in footy celebrations, chosen by the parent.
    var teamCheers: [String] = []
    /// A picture the parent added from Photos, shown as the team badge.
    var badgePhotoID: String? = nil
    var sport: Sport = .afl
    var readAloudOn: Bool = true
    /// The highest ladder step this device has celebrated.
    var seenLevelStars: Int = 0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        childName = try c.decodeIfPresent(String.self, forKey: .childName) ?? d.childName
        maxSpoons = try c.decodeIfPresent(Int.self, forKey: .maxSpoons) ?? d.maxSpoons
        blockMinutes = try c.decodeIfPresent(Int.self, forKey: .blockMinutes) ?? d.blockMinutes
        breakMinutes = try c.decodeIfPresent(Int.self, forKey: .breakMinutes) ?? d.breakMinutes
        calmPassMinutes = try c.decodeIfPresent(Int.self, forKey: .calmPassMinutes) ?? d.calmPassMinutes
        parentPIN = try c.decodeIfPresent(String.self, forKey: .parentPIN)
        effects = try c.decodeIfPresent(EffectsLevel.self, forKey: .effects) ?? d.effects
        soundsOn = try c.decodeIfPresent(Bool.self, forKey: .soundsOn) ?? d.soundsOn
        hapticsOn = try c.decodeIfPresent(Bool.self, forKey: .hapticsOn) ?? d.hapticsOn
        movementIdeas = try c.decodeIfPresent([String].self, forKey: .movementIdeas) ?? d.movementIdeas
        colorTheme = try c.decodeIfPresent(ColorTheme.self, forKey: .colorTheme) ?? d.colorTheme
        celebrationStyle = try c.decodeIfPresent(CelebrationStyle.self, forKey: .celebrationStyle) ?? d.celebrationStyle
        teamCheers = try c.decodeIfPresent([String].self, forKey: .teamCheers) ?? d.teamCheers
        badgePhotoID = try c.decodeIfPresent(String.self, forKey: .badgePhotoID)
        seenLevelStars = try c.decodeIfPresent(Int.self, forKey: .seenLevelStars) ?? 0
        sport = try c.decodeIfPresent(Sport.self, forKey: .sport) ?? d.sport
        readAloudOn = try c.decodeIfPresent(Bool.self, forKey: .readAloudOn) ?? d.readAloudOn
    }
}

// MARK: - Everything saved on the device

struct AppData: Codable, Equatable {
    var settings = AppSettings()
    var missions: [Mission] = []
    /// Weekday plans, keyed "1" (Sunday) to "7" (Saturday), as in Calendar.
    var templates: [String: [PlanItem]] = [:]
    /// Plans for actual dates, keyed "yyyy-MM-dd".
    var days: [String: DayPlan] = [:]
    var spoonChecks: [SpoonCheck] = []
    var starEvents: [StarEvent] = []
    var rewards: [Reward] = []
    var tiles: [RoutineTile] = []
    /// Tiles done on each date, keyed "yyyy-MM-dd".
    var tilesDone: [String: [UUID]] = [:]
    var braveTries: [BraveTry] = []
    var feelingChecks: [FeelingCheck] = []
    var cheers: [CheerNote] = []
    /// Names a parent has approved to send cheers.
    var cheerSenders: [String] = ["Mum", "Dad"]
    /// Science facts the child has unlocked (by number).
    var unlockedFacts: [Int] = []
    /// When anything was last changed on this device. Used when syncing.
    var lastEdit: Date = .distantPast

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        missions = try c.decodeIfPresent([Mission].self, forKey: .missions) ?? []
        templates = try c.decodeIfPresent([String: [PlanItem]].self, forKey: .templates) ?? [:]
        days = try c.decodeIfPresent([String: DayPlan].self, forKey: .days) ?? [:]
        spoonChecks = try c.decodeIfPresent([SpoonCheck].self, forKey: .spoonChecks) ?? []
        starEvents = try c.decodeIfPresent([StarEvent].self, forKey: .starEvents) ?? []
        rewards = try c.decodeIfPresent([Reward].self, forKey: .rewards) ?? []
        tiles = try c.decodeIfPresent([RoutineTile].self, forKey: .tiles) ?? []
        tilesDone = try c.decodeIfPresent([String: [UUID]].self, forKey: .tilesDone) ?? [:]
        lastEdit = try c.decodeIfPresent(Date.self, forKey: .lastEdit) ?? .distantPast
        braveTries = try c.decodeIfPresent([BraveTry].self, forKey: .braveTries) ?? []
        feelingChecks = try c.decodeIfPresent([FeelingCheck].self, forKey: .feelingChecks) ?? []
        cheers = try c.decodeIfPresent([CheerNote].self, forKey: .cheers) ?? []
        cheerSenders = try c.decodeIfPresent([String].self, forKey: .cheerSenders) ?? ["Mum", "Dad"]
        unlockedFacts = try c.decodeIfPresent([Int].self, forKey: .unlockedFacts) ?? []
    }
}

// MARK: - Dates and times

enum TimeFormat {
    static func text(for minuteOfDay: Int) -> String {
        var comps = DateComponents()
        comps.hour = minuteOfDay / 60
        comps.minute = minuteOfDay % 60
        let date = Calendar.current.date(from: comps) ?? Date()
        return date.formatted(date: .omitted, time: .shortened)
    }

    static func date(from minuteOfDay: Int) -> Date {
        let start = Calendar.current.startOfDay(for: Date())
        return start.addingTimeInterval(TimeInterval(minuteOfDay * 60))
    }

    static func minuteOfDay(from date: Date) -> Int {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }
}

enum DateKey {
    private static let formatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func key(for date: Date) -> String { formatter.string(from: date) }

    static func date(for key: String) -> Date? { formatter.date(from: key) }

    static var today: String { key(for: Date()) }

    static var tomorrow: String {
        key(for: Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date())
    }

    static func weekdayKey(for date: Date) -> String {
        String(Calendar.current.component(.weekday, from: date))
    }

    static func dayName(for key: String) -> String {
        guard let date = date(for: key) else { return "" }
        return date.formatted(.dateTime.weekday(.wide))
    }

    static let weekdayNames: [(key: String, name: String)] = [
        ("2", "Monday"), ("3", "Tuesday"), ("4", "Wednesday"),
        ("5", "Thursday"), ("6", "Friday"), ("7", "Saturday"), ("1", "Sunday")
    ]
}
