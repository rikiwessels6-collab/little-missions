import Foundation
import SwiftUI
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

    /// The name shown for this part of the day on a board.
    func label(on board: TileBoard) -> String {
        if board != .school && self == .afterSchool { return "Afternoon" }
        return label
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
/// Which set of job tiles is in use: school days, or days at home in the holidays.
enum TileBoard: String, Codable, CaseIterable, Identifiable {
    case school
    case holiday
    case weekend

    var id: String { rawValue }

    var label: String {
        switch self {
        case .school: return "School days"
        case .holiday: return "Holidays"
        case .weekend: return "Weekends"
        }
    }

    /// One day of this kind, for the child: "a school day".
    var dayName: String {
        switch self {
        case .school: return "school day"
        case .holiday: return "holiday"
        case .weekend: return "weekend day"
        }
    }

    var icon: String {
        switch self {
        case .school: return "backpack.fill"
        case .holiday: return "sun.max.fill"
        case .weekend: return "figure.play"
        }
    }

    /// The usual wake-up time, in minutes after midnight.
    var defaultWakeMinute: Int {
        switch self {
        case .school: return 7 * 60
        case .holiday, .weekend: return 7 * 60 + 30
        }
    }
}

/// A one-off thing on a date, like footy training or the dentist.
/// It shows as a tile on the child's board that day.
struct PlannerEvent: Identifiable, Codable, Hashable {
    var id = UUID()
    var dateKey: String
    var title: String
    var icon: String = "📅"
    /// Minutes after midnight, if it has a time.
    var minuteOfDay: Int? = nil
    var part: DayPart = .afterSchool
    /// A packing list that goes with this event, like training kit.
    var kitListID: UUID? = nil
    /// A "Grand Final job": a bigger job for double stars. Optional so older saves still load.
    var isBoss: Bool? = nil

    var boss: Bool { isBoss ?? false }

    var timeText: String? { minuteOfDay.map { TimeFormat.text(for: $0) } }

    /// "Footy training at 4:00 pm"
    var spokenText: String {
        if let time = timeText { return "\(title) at \(time)" }
        return title
    }
}

enum BriefingMode: String, Codable, CaseIterable, Identifiable {
    case off
    case button
    case auto

    var id: String { rawValue }

    var label: String {
        switch self {
        case .off: return "Off"
        case .button: return "Button only"
        case .auto: return "Plays in the morning"
        }
    }
}

/// How the wake-up alarm sounds.
enum WakeSound: String, Codable, CaseIterable, Identifiable {
    case crowd
    case siren
    case gentle

    var id: String { rawValue }

    var label: String {
        switch self {
        case .crowd: return "Crowd roar"
        case .siren: return "Siren"
        case .gentle: return "Gentle start"
        }
    }

    /// The sound file in the app.
    var fileName: String { "wake-\(rawValue).wav" }
}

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
    /// The board this tile belongs to.
    var board: TileBoard = .school
    /// If set, tapping the tile shows a shrinking timer ring for this many minutes.
    var timerMinutes: Int? = nil
    /// A one-off tile made from a planner event (not saved as a tile).
    var isOneOff: Bool = false
    /// The child takes a photo to show it's done (photo proof).
    var needsPhoto: Bool = false
    /// A Grand Final job: worth double stars.
    var isBoss: Bool = false
    /// Teen mode: money this job earns each time it's done, in cents (agreed by a grown-up).
    var payCents: Int? = nil
    /// Teen mode: pay the teen asked for, in cents, waiting for a grown-up's yes.
    /// The job works as an unpaid job in the meantime.
    var payAsked: Int? = nil
    /// Teen mode: the teen added this job herself, so she can change or remove it.
    var addedByTeen: Bool = false

    func shows(on date: Date) -> Bool {
        guard schoolDaysOnly else { return true }
        let weekday = Calendar.current.component(.weekday, from: date)
        return weekday >= 2 && weekday <= 6
    }
}

extension RoutineTile {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        title = try c.decodeIfPresent(String.self, forKey: .title) ?? "Job"
        icon = try c.decodeIfPresent(String.self, forKey: .icon) ?? "⭐️"
        photoID = try c.decodeIfPresent(String.self, forKey: .photoID)
        part = try c.decodeIfPresent(DayPart.self, forKey: .part) ?? .morning
        missionID = try c.decodeIfPresent(UUID.self, forKey: .missionID)
        schoolDaysOnly = try c.decodeIfPresent(Bool.self, forKey: .schoolDaysOnly) ?? false
        board = try c.decodeIfPresent(TileBoard.self, forKey: .board) ?? .school
        timerMinutes = try c.decodeIfPresent(Int.self, forKey: .timerMinutes)
        isOneOff = try c.decodeIfPresent(Bool.self, forKey: .isOneOff) ?? false
        needsPhoto = try c.decodeIfPresent(Bool.self, forKey: .needsPhoto) ?? false
        isBoss = try c.decodeIfPresent(Bool.self, forKey: .isBoss) ?? false
        payCents = try c.decodeIfPresent(Int.self, forKey: .payCents)
        payAsked = try c.decodeIfPresent(Int.self, forKey: .payAsked)
        addedByTeen = try c.decodeIfPresent(Bool.self, forKey: .addedByTeen) ?? false
    }
}

// MARK: - Plans

enum PlanItemKind: String, Codable, CaseIterable, Identifiable {
    case activity
    case mission
    case rest
    case jobs
    /// A kind that is no longer used (for example the old energy check).
    /// Items like this are removed when the app loads.
    case retired

    var id: String { rawValue }

    /// The kinds a parent can add.
    static var editable: [PlanItemKind] { [.activity, .mission, .rest, .jobs] }

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        self = PlanItemKind(rawValue: raw) ?? .retired
    }

    var label: String {
        switch self {
        case .activity: return "Activity"
        case .mission: return "Mission"
        case .rest: return "Rest"
        case .jobs: return "Job board"
        case .retired: return "Removed"
        }
    }

    var defaultIcon: String {
        switch self {
        case .activity, .retired: return "star.fill"
        case .mission: return "flag.checkered"
        case .rest: return "leaf.fill"
        case .jobs: return "square.grid.2x2.fill"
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
    var restMinutes: Int = 10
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
    /// The usual plan this day was copied from: a weekday ("2" is Monday) or "holiday".
    /// Nil for days saved by older versions, which were always copied from their weekday.
    var source: String? = nil
}

// MARK: - Stars and rewards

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

/// A reward the child swapped stars for, waiting for a grown-up to give it.
struct RewardClaim: Identifiable, Codable, Hashable {
    var id = UUID()
    var rewardID: UUID
    var title: String
    var icon: String
    var cost: Int
    var date: Date
    var given: Bool = false
    var givenAt: Date? = nil
    /// A grown-up gave the stars back instead.
    var refunded: Bool = false
    /// False while it waits for a grown-up to say yes (when reward approval is on).
    var approved: Bool = true
    /// A grown-up said not this time. No stars were taken.
    var declined: Bool = false

    init(rewardID: UUID, title: String, icon: String, cost: Int, date: Date, approved: Bool = true) {
        self.rewardID = rewardID
        self.title = title
        self.icon = icon
        self.cost = cost
        self.date = date
        self.approved = approved
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        rewardID = try c.decode(UUID.self, forKey: .rewardID)
        title = try c.decode(String.self, forKey: .title)
        icon = try c.decode(String.self, forKey: .icon)
        cost = try c.decode(Int.self, forKey: .cost)
        date = try c.decode(Date.self, forKey: .date)
        given = try c.decodeIfPresent(Bool.self, forKey: .given) ?? false
        givenAt = try c.decodeIfPresent(Date.self, forKey: .givenAt)
        refunded = try c.decodeIfPresent(Bool.self, forKey: .refunded) ?? false
        approved = try c.decodeIfPresent(Bool.self, forKey: .approved) ?? true
        declined = try c.decodeIfPresent(Bool.self, forKey: .declined) ?? false
    }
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
    /// Stars given with a fair play award (0 for an ordinary cheer).
    var fairPlayStars: Int = 0

    init(from: String, text: String, date: Date, fairPlayStars: Int = 0) {
        self.from = from
        self.text = text
        self.date = date
        self.fairPlayStars = fairPlayStars
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        from = try c.decodeIfPresent(String.self, forKey: .from) ?? ""
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        seen = try c.decodeIfPresent(Bool.self, forKey: .seen) ?? false
        fairPlayStars = try c.decodeIfPresent(Int.self, forKey: .fairPlayStars) ?? 0
    }
}

/// Good choices a grown-up can give fair play stars for. Stars are only ever
/// added for behaviour, never taken away.
enum FairPlayChoice: String, CaseIterable, Identifiable {
    case calm, shared, kind, helped, kept, listened, brave
    var id: String { rawValue }

    var label: String {
        switch self {
        case .calm: return "Stayed calm"
        case .shared: return "Shared"
        case .kind: return "Was kind"
        case .helped: return "Helped out"
        case .kept: return "Kept trying"
        case .listened: return "Listened well"
        case .brave: return "Was brave"
        }
    }

    /// What the child sees and hears.
    var forChild: String {
        switch self {
        case .calm: return "You stayed calm"
        case .shared: return "You shared"
        case .kind: return "You were kind"
        case .helped: return "You helped out"
        case .kept: return "You kept trying"
        case .listened: return "You listened well"
        case .brave: return "You were brave"
        }
    }

    var symbol: String {
        switch self {
        case .calm: return "leaf.fill"
        case .shared: return "hands.and.sparkles.fill"
        case .kind: return "heart.fill"
        case .helped: return "hand.raised.fill"
        case .kept: return "arrow.clockwise.circle.fill"
        case .listened: return "ear.fill"
        case .brave: return "shield.fill"
        }
    }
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
    case teamMaroon
    case teamBlue
    case maroonGold
    case maroonGoldBlue
    case ocean
    case sunset
    case forest
    case galaxy
    case candy
    case rainbow
    case mint
    case lava
    case berry
    case sky
    case lemon
    case midnight

    var id: String { rawValue }

    var label: String {
        switch self {
        case .teamMaroon: return "Team Maroon"
        case .teamBlue: return "Team Blue"
        case .ocean: return "Ocean"
        case .maroonGold: return "Maroon and gold"
        case .maroonGoldBlue: return "Maroon, gold and blue"
        case .sunset: return "Sunset"
        case .forest: return "Forest"
        case .galaxy: return "Galaxy"
        case .candy: return "Candy"
        case .rainbow: return "Rainbow"
        case .mint: return "Mint"
        case .lava: return "Lava"
        case .berry: return "Berry"
        case .sky: return "Sky"
        case .lemon: return "Lemon"
        case .midnight: return "Midnight"
        }
    }

    /// The two sides for a state-against-state match.
    var isSide: Bool { self == .teamMaroon || self == .teamBlue }

    /// The side's own cheer, shown in celebrations.
    var sideCheer: String? {
        switch self {
        case .teamMaroon: return "Up the Maroons!"
        case .teamBlue: return "Go the Blues!"
        default: return nil
        }
    }

    var isFooty: Bool { self == .teamMaroon || self == .teamBlue || self == .maroonGold || self == .maroonGoldBlue }

    private static func rgb(_ r: Double, _ g: Double, _ b: Double) -> Color { Color(red: r, green: g, blue: b) }

    var primary: Color {
        switch self {
        case .ocean: return .teal
        case .maroonGold, .maroonGoldBlue, .teamMaroon: return Theme.maroon
        case .teamBlue: return Theme.skyBlue
        case .sunset: return Self.rgb(0.93, 0.36, 0.25)
        case .forest: return Self.rgb(0.18, 0.5, 0.28)
        case .galaxy: return Self.rgb(0.36, 0.22, 0.72)
        case .candy: return Self.rgb(0.93, 0.35, 0.62)
        case .rainbow: return Self.rgb(0.55, 0.3, 0.85)
        case .mint: return Self.rgb(0.2, 0.66, 0.56)
        case .lava: return Self.rgb(0.8, 0.18, 0.1)
        case .berry: return Self.rgb(0.6, 0.15, 0.45)
        case .sky: return Self.rgb(0.2, 0.55, 0.9)
        case .lemon: return Self.rgb(0.85, 0.62, 0.0)
        case .midnight: return Self.rgb(0.12, 0.16, 0.4)
        }
    }

    var secondary: Color {
        switch self {
        case .ocean: return .blue
        case .maroonGold, .teamMaroon: return Theme.gold
        case .maroonGoldBlue: return Theme.blue
        case .teamBlue: return Theme.navy
        case .sunset: return Self.rgb(0.98, 0.65, 0.2)
        case .forest: return Self.rgb(0.55, 0.38, 0.2)
        case .galaxy: return Self.rgb(0.1, 0.12, 0.35)
        case .candy: return Self.rgb(0.45, 0.78, 0.95)
        case .rainbow: return Self.rgb(0.2, 0.7, 0.95)
        case .mint: return Self.rgb(0.55, 0.85, 0.75)
        case .lava: return Self.rgb(0.2, 0.2, 0.22)
        case .berry: return Self.rgb(0.95, 0.45, 0.6)
        case .sky: return Self.rgb(0.6, 0.82, 1.0)
        case .lemon: return Self.rgb(0.35, 0.7, 0.3)
        case .midnight: return Self.rgb(0.45, 0.55, 0.95)
        }
    }

    var highlight: Color {
        switch self {
        case .ocean, .teamBlue: return Theme.star
        case .maroonGold, .maroonGoldBlue, .teamMaroon: return Theme.gold
        case .sunset: return Self.rgb(1.0, 0.85, 0.3)
        case .forest: return Self.rgb(0.95, 0.8, 0.3)
        case .galaxy: return Self.rgb(1.0, 0.6, 0.9)
        case .candy: return Self.rgb(1.0, 0.85, 0.35)
        case .rainbow: return Self.rgb(1.0, 0.8, 0.2)
        case .mint: return Self.rgb(1.0, 0.7, 0.6)
        case .lava: return Self.rgb(1.0, 0.6, 0.1)
        case .berry: return Self.rgb(1.0, 0.8, 0.85)
        case .sky: return Self.rgb(1.0, 0.85, 0.3)
        case .lemon: return Self.rgb(1.0, 0.9, 0.3)
        case .midnight: return Self.rgb(1.0, 0.85, 0.4)
        }
    }

    var confetti: [Color] {
        switch self {
        case .ocean: return [.pink, .orange, .yellow, .green, .teal, .blue, .purple]
        case .maroonGold: return [Theme.maroon, Theme.gold, .white, Theme.maroon, Theme.gold]
        case .maroonGoldBlue: return [Theme.maroon, Theme.gold, Theme.blue, .white]
        case .teamMaroon: return [Theme.maroon, Theme.gold, .white, Theme.maroon]
        case .teamBlue: return [Theme.skyBlue, Theme.navy, .white, Theme.skyBlue]
        case .rainbow: return [.red, .orange, .yellow, .green, .blue, .purple, .pink]
        default: return [primary, secondary, highlight, .white, primary]
        }
    }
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
    case league
    case afl
    case soccer
    case cricket
    case netball
    case space
    case dinosaurs
    case sea
    case unicorns
    case dance
    case art

    var id: String { rawValue }

    var label: String {
        switch self {
        case .league: return "Rugby league"
        case .afl: return "AFL"
        case .soccer: return "Soccer"
        case .cricket: return "Cricket"
        case .netball: return "Netball"
        case .space: return "Space"
        case .dinosaurs: return "Dinosaurs"
        case .sea: return "Ocean"
        case .unicorns: return "Unicorns"
        case .dance: return "Dance"
        case .art: return "Art"
        }
    }

    /// The picture for this theme.
    var ball: String {
        switch self {
        case .afl, .league: return "🏉"
        case .soccer: return "⚽️"
        case .cricket: return "🏏"
        case .netball: return "🏐"
        case .space: return "🚀"
        case .dinosaurs: return "🦕"
        case .sea: return "🐠"
        case .unicorns: return "🦄"
        case .dance: return "💃"
        case .art: return "🎨"
        }
    }

    /// What the child flicks in the reward game.
    var playBall: String {
        switch self {
        case .cricket: return "🔴"
        case .space: return "☄️"
        case .dinosaurs: return "🍃"
        case .sea: return "🐟"
        case .unicorns, .dance: return "⭐️"
        case .art: return "🖌️"
        default: return ball
        }
    }

    var figureIcon: String {
        switch self {
        case .league: return "figure.rugby"
        case .afl: return "figure.australian.football"
        case .soccer: return "figure.soccer"
        case .cricket: return "figure.cricket"
        case .netball: return "figure.basketball"
        case .space: return "moon.stars.fill"
        case .dinosaurs: return "lizard.fill"
        case .sea: return "fish.fill"
        case .unicorns: return "sparkles"
        case .dance: return "figure.dance"
        case .art: return "paintpalette.fill"
        }
    }

    /// Footy codes with a field, posts and a kicking game.
    var isFooty: Bool { self == .league || self == .afl || self == .soccer }

    /// Themes that aren't a ball sport: their own world, words and game.
    var isWorld: Bool { WorldWords.words(for: self) != nil && self != .netball }

    /// A light tag on the theme picker. Every theme is open to everyone.
    var tag: String {
        switch self {
        case .league, .afl, .soccer, .cricket, .netball: return "Sport"
        case .space, .dinosaurs, .sea: return "Adventure"
        case .unicorns, .dance, .art: return "Creative"
        }
    }

    /// Colours that suit the theme, offered first.
    var suggestedColors: [ColorTheme] {
        switch self {
        case .league, .afl: return [.teamMaroon, .teamBlue, .maroonGold, .maroonGoldBlue]
        case .soccer: return [.forest, .sky, .lava, .midnight]
        case .cricket: return [.forest, .sky, .midnight, .maroonGold]
        case .netball: return [.berry, .sky, .candy, .mint]
        case .space: return [.galaxy, .midnight, .lava, .sky]
        case .dinosaurs: return [.forest, .lava, .lemon, .mint]
        case .sea: return [.ocean, .mint, .sky, .midnight]
        case .unicorns: return [.rainbow, .candy, .berry, .galaxy]
        case .dance: return [.candy, .berry, .galaxy, .sunset]
        case .art: return [.rainbow, .sunset, .lemon, .mint]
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

    /// Ladder names in the language of each sport. Same stars and unlocks.
    static func levels(for sport: Sport) -> [SeasonLevel] {
        let names: [(String, String)]
        switch sport {
        case .league:
            names = [("Under 8s", "🌱"), ("Juniors", "🥉"), ("Reserve grade", "🥈"), ("First grade", "🥇"),
                     ("Rep team", "🌟"), ("Captain", "🎖️"), ("Premiers", "🏆")]
        case .afl:
            names = [("Auskick", "🌱"), ("Juniors", "🥉"), ("Reserves", "🥈"), ("Seniors", "🥇"),
                     ("State team", "🌟"), ("Captain", "🎖️"), ("Premiers", "🏆")]
        case .soccer:
            return levels
        case .cricket:
            names = [("Backyard", "🌱"), ("Juniors", "🥉"), ("Second XI", "🥈"), ("First XI", "🥇"),
                     ("State squad", "🌟"), ("Captain", "🎖️"), ("Champions", "🏆")]
        default:
            guard let words = WorldWords.words(for: sport) else { return levels }
            names = words.ladder
        }
        return zip(levels, names).map { level, name in
            SeasonLevel(name: name.0, icon: name.1, stars: level.stars, unlocks: level.unlocks)
        }
    }

    static func level(for earned: Int, sport: Sport) -> SeasonLevel {
        levels(for: sport).last { earned >= $0.stars } ?? levels(for: sport)[0]
    }

    static func next(after earned: Int, sport: Sport) -> SeasonLevel? {
        levels(for: sport).first { $0.stars > earned }
    }

    /// The last climb before the top rung: Grand Final week.
    static func isGrandFinalWeek(_ earned: Int) -> Bool {
        guard levels.count >= 2 else { return false }
        return earned >= levels[levels.count - 2].stars && earned < levels[levels.count - 1].stars
    }

    static func isTop(_ level: SeasonLevel) -> Bool {
        level.stars == levels.last?.stars
    }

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
    /// Blank until a grown-up types one (no made-up starter name).
    var childName: String = ""
    var blockMinutes: Int = 6
    var breakMinutes: Int = 2
    var calmPassMinutes: Int = 5
    var parentPIN: String? = nil
    var effects: EffectsLevel = .full
    var soundsOn: Bool = true
    var hapticsOn: Bool = true
    var movementIdeas: [String] = SampleData.movementIdeas
    var colorTheme: ColorTheme = .teamMaroon
    var celebrationStyle: CelebrationStyle = .stars
    /// Words shown in footy celebrations, chosen by the parent.
    var teamCheers: [String] = []
    /// A picture the parent added from Photos, shown as the team badge.
    var badgePhotoID: String? = nil
    var sport: Sport = .league
    var readAloudOn: Bool = true
    /// The highest ladder step this device has celebrated.
    var seenLevelStars: Int = 0
    /// Which job board the child sees.
    var activeBoard: TileBoard = .school
    /// The starter holiday tiles have been added once.
    var holidayBoardSeeded: Bool = false
    /// Rugby league became the main sport once, for older saves.
    var leagueDefaultApplied: Bool = false
    /// Starter weekend tiles have been added once.
    var weekendBoardSeeded: Bool = false
    /// Wake-up alarm on the child's iPad.
    var alarmOn: Bool = false
    /// Wake-up time for each kind of day, keyed by board ("school", "holiday", "weekend").
    var wakeMinutes: [String: Int] = [:]
    var wakeSound: WakeSound = .crowd
    /// The spoken morning briefing: "off", "button" or "auto".
    var briefingMode: BriefingMode = .auto
    /// Commentator calls on each tick.
    var commentatorOn: Bool = true
    /// Read the commentator calls out loud.
    var commentatorVoiceOn: Bool = true
    /// The child's own player, made in "Make your player".
    var avatar: PlayerLook? = nil
    /// Outfits in the wardrobe unlock as stars are earned (off: every outfit is free).
    var wardrobeUsesStars: Bool = false
    /// Open parent mode with Face ID or Touch ID, with the parent PIN as the backup. Kept on each device.
    var faceIDLock: Bool = false
    /// Rewards wait for a grown-up's yes before stars are taken.
    var rewardApproval: Bool = false
    /// Weekend board on Saturday and Sunday by itself (planner holidays always win).
    var autoBoards: Bool = true
    /// Extra features that can be switched on and off.
    var extras = ExtraFeatures()
    /// Pocket money: cents for each star earned.
    var centsPerStar: Int = 10
    /// When the child's world (sport and colours) was last picked, on any device.
    /// The newest pick wins when devices sync, so a parent can set it from their phone.
    var themeSetAt: Date = .distantPast
    /// The child's picture, shared so the iPad and parents' phones show the same one.
    var childIcon: String? = nil
    /// Older versions started every board with the name "Alex". That made-up
    /// name is cleared once, so a board nobody named shows no name.
    var defaultNameCleared: Bool = true
    /// The season: weekly rounds, a ladder that lasts a school term, and player card packs.
    var seasonOn: Bool = true
    /// Rounds (weeks) in a season.
    var seasonRounds: Int = 10
    /// The season ladder step this device has celebrated, as "seasonKey#step".
    var seenSeasonLevel: String = ""
    /// Sounds used to start off. Older saves switch them on once; a later "off" stays off.
    var soundsDefaultApplied: Bool = true
    /// Teen mode: a clean, grown-up board with money and points instead of players and games.
    var teenMode: Bool = false
    /// Teen mode: the teen's own PIN, asked for when her board is picked on a shared iPad.
    var teenPIN: String? = nil
    /// Teen mode: her accent colour.
    var teenAccent: TeenAccent = .ocean
    /// Set when this child was removed on some device, so every device removes them too.
    var removedAt: Date? = nil

    /// The name as typed, without stray spaces. Empty when none is set.
    var trimmedName: String { childName.trimmingCharacters(in: .whitespacesAndNewlines) }
    /// For grown-ups' screens and alerts: the name, or "Your child".
    var parentName: String { trimmedName.isEmpty ? "Your child" : trimmedName }
    /// The same, in the middle of a sentence: the name, or "your child".
    var nameInSentence: String { trimmedName.isEmpty ? "your child" : trimmedName }
    /// For words spoken or shown to the child: the name, or "Champ".
    var spokenName: String { trimmedName.isEmpty ? "Champ" : trimmedName }
    /// "Hi Jackson", or just "Hi" with no name.
    var greeting: String { trimmedName.isEmpty ? "Hi" : "Hi \(trimmedName)" }

    func wakeMinute(for board: TileBoard) -> Int {
        wakeMinutes[board.rawValue] ?? board.defaultWakeMinute
    }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        childName = try c.decodeIfPresent(String.self, forKey: .childName) ?? d.childName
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
        activeBoard = try c.decodeIfPresent(TileBoard.self, forKey: .activeBoard) ?? d.activeBoard
        holidayBoardSeeded = try c.decodeIfPresent(Bool.self, forKey: .holidayBoardSeeded) ?? false
        leagueDefaultApplied = try c.decodeIfPresent(Bool.self, forKey: .leagueDefaultApplied) ?? false
        weekendBoardSeeded = try c.decodeIfPresent(Bool.self, forKey: .weekendBoardSeeded) ?? false
        alarmOn = try c.decodeIfPresent(Bool.self, forKey: .alarmOn) ?? false
        wakeMinutes = try c.decodeIfPresent([String: Int].self, forKey: .wakeMinutes) ?? [:]
        wakeSound = try c.decodeIfPresent(WakeSound.self, forKey: .wakeSound) ?? d.wakeSound
        briefingMode = try c.decodeIfPresent(BriefingMode.self, forKey: .briefingMode) ?? d.briefingMode
        avatar = try c.decodeIfPresent(PlayerLook.self, forKey: .avatar)
        wardrobeUsesStars = try c.decodeIfPresent(Bool.self, forKey: .wardrobeUsesStars) ?? false
        commentatorOn = try c.decodeIfPresent(Bool.self, forKey: .commentatorOn) ?? d.commentatorOn
        commentatorVoiceOn = try c.decodeIfPresent(Bool.self, forKey: .commentatorVoiceOn) ?? d.commentatorVoiceOn
        faceIDLock = try c.decodeIfPresent(Bool.self, forKey: .faceIDLock) ?? false
        rewardApproval = try c.decodeIfPresent(Bool.self, forKey: .rewardApproval) ?? false
        autoBoards = try c.decodeIfPresent(Bool.self, forKey: .autoBoards) ?? true
        extras = try c.decodeIfPresent(ExtraFeatures.self, forKey: .extras) ?? ExtraFeatures()
        centsPerStar = try c.decodeIfPresent(Int.self, forKey: .centsPerStar) ?? d.centsPerStar
        themeSetAt = try c.decodeIfPresent(Date.self, forKey: .themeSetAt) ?? .distantPast
        childIcon = try c.decodeIfPresent(String.self, forKey: .childIcon)
        seasonOn = try c.decodeIfPresent(Bool.self, forKey: .seasonOn) ?? true
        seasonRounds = max(6, min(16, try c.decodeIfPresent(Int.self, forKey: .seasonRounds) ?? 10))
        seenSeasonLevel = try c.decodeIfPresent(String.self, forKey: .seenSeasonLevel) ?? ""
        if !(try c.decodeIfPresent(Bool.self, forKey: .defaultNameCleared) ?? false) {
            if childName == "Alex" { childName = "" }
        }
        defaultNameCleared = true
        soundsDefaultApplied = try c.decodeIfPresent(Bool.self, forKey: .soundsDefaultApplied) ?? false
        teenMode = try c.decodeIfPresent(Bool.self, forKey: .teenMode) ?? false
        teenPIN = try c.decodeIfPresent(String.self, forKey: .teenPIN)
        teenAccent = try c.decodeIfPresent(TeenAccent.self, forKey: .teenAccent) ?? d.teenAccent
        removedAt = try c.decodeIfPresent(Date.self, forKey: .removedAt)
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
    var starEvents: [StarEvent] = []
    var rewards: [Reward] = []
    var claims: [RewardClaim] = []
    var tiles: [RoutineTile] = []
    /// Which board a date uses, when a parent set it in the planner ("yyyy-MM-dd").
    var dayBoards: [String: TileBoard] = [:]
    /// One-off events on dates.
    var events: [PlannerEvent] = []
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
    /// Packing lists for training days, swimming days and so on.
    var kitLists: [KitList] = KitList.starters
    /// Items packed on each date, keyed "yyyy-MM-dd", as "listID:index".
    var kitPacked: [String: [String]] = [:]
    /// Photo proof: date key, then tile id, to the photo's id.
    var tileProofs: [String: [String: String]] = [:]
    /// Pocket money paid out.
    var moneyPaid: [MoneyPayment] = []
    /// Stars count towards pocket money from this date.
    var moneyStart: Date? = nil
    /// Mondays ("yyyy-MM-dd") a parent picked for a season to start, like the first day of term.
    var seasonStarts: [String] = []
    /// Player cards won in the season, opened or still in their pack.
    var seasonCards: [SeasonCard] = []
    /// Best penalty shootout score.
    var shootoutBest: Int = 0
    /// Extra jobs the child can pick for bonus stars.
    var bounties: [Bounty] = []
    /// Bounty jobs done on each date, keyed "yyyy-MM-dd".
    var bountyDone: [String: [UUID]] = [:]
    /// One real reward the stars fill up towards.
    var goalJar: GoalJar? = nil
    /// Money earned from paid jobs (teen mode). Counted from `moneyStart`, paid out with `moneyPaid`.
    var moneyEvents: [MoneyEvent] = []
    /// Teen mode: what she is saving her money for.
    var savingsGoal: SavingsGoal? = nil
    /// When each thing on the board was last changed or removed on any device
    /// (seconds since 1970, by path like "/tiles/<id>"). Used when syncing; see SyncMerge.
    var stamps: [String: Double] = [:]

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        settings = try c.decodeIfPresent(AppSettings.self, forKey: .settings) ?? AppSettings()
        missions = try c.decodeIfPresent([Mission].self, forKey: .missions) ?? []
        templates = try c.decodeIfPresent([String: [PlanItem]].self, forKey: .templates) ?? [:]
        days = try c.decodeIfPresent([String: DayPlan].self, forKey: .days) ?? [:]
        starEvents = try c.decodeIfPresent([StarEvent].self, forKey: .starEvents) ?? []
        rewards = try c.decodeIfPresent([Reward].self, forKey: .rewards) ?? []
        claims = try c.decodeIfPresent([RewardClaim].self, forKey: .claims) ?? []
        dayBoards = try c.decodeIfPresent([String: TileBoard].self, forKey: .dayBoards) ?? [:]
        events = try c.decodeIfPresent([PlannerEvent].self, forKey: .events) ?? []
        tiles = try c.decodeIfPresent([RoutineTile].self, forKey: .tiles) ?? []
        tilesDone = try c.decodeIfPresent([String: [UUID]].self, forKey: .tilesDone) ?? [:]
        lastEdit = try c.decodeIfPresent(Date.self, forKey: .lastEdit) ?? .distantPast
        braveTries = try c.decodeIfPresent([BraveTry].self, forKey: .braveTries) ?? []
        feelingChecks = try c.decodeIfPresent([FeelingCheck].self, forKey: .feelingChecks) ?? []
        cheers = try c.decodeIfPresent([CheerNote].self, forKey: .cheers) ?? []
        cheerSenders = try c.decodeIfPresent([String].self, forKey: .cheerSenders) ?? ["Mum", "Dad"]
        unlockedFacts = try c.decodeIfPresent([Int].self, forKey: .unlockedFacts) ?? []
        kitLists = try c.decodeIfPresent([KitList].self, forKey: .kitLists) ?? KitList.starters
        kitPacked = try c.decodeIfPresent([String: [String]].self, forKey: .kitPacked) ?? [:]
        tileProofs = try c.decodeIfPresent([String: [String: String]].self, forKey: .tileProofs) ?? [:]
        moneyPaid = try c.decodeIfPresent([MoneyPayment].self, forKey: .moneyPaid) ?? []
        moneyStart = try c.decodeIfPresent(Date.self, forKey: .moneyStart)
        seasonStarts = try c.decodeIfPresent([String].self, forKey: .seasonStarts) ?? []
        seasonCards = try c.decodeIfPresent([SeasonCard].self, forKey: .seasonCards) ?? []
        shootoutBest = try c.decodeIfPresent(Int.self, forKey: .shootoutBest) ?? 0
        bounties = try c.decodeIfPresent([Bounty].self, forKey: .bounties) ?? []
        bountyDone = try c.decodeIfPresent([String: [UUID]].self, forKey: .bountyDone) ?? [:]
        goalJar = try c.decodeIfPresent(GoalJar.self, forKey: .goalJar)
        moneyEvents = try c.decodeIfPresent([MoneyEvent].self, forKey: .moneyEvents) ?? []
        savingsGoal = try c.decodeIfPresent(SavingsGoal.self, forKey: .savingsGoal)
        stamps = try c.decodeIfPresent([String: Double].self, forKey: .stamps) ?? [:]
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

    /// The usual plans a parent can set: each weekday, and one for school holidays.
    static let usualPlanNames: [(key: String, name: String)] = weekdayNames + [(AppData.holidayPlanKey, "Holidays")]
}
