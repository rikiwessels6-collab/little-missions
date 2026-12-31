import Foundation

// Read-only answers about one child's saved board. The parent app uses these
// to show every child at once, without switching whose board is open.
// MissionStore uses the same functions for the child that is open, so the
// iPad and the phones always agree.

extension AppData {
    /// The starter school jobs every new board begins with.
    private static let starterSchoolTitles: [String] = SampleData.makeAppData().tiles
        .filter { $0.board == .school }.map(\.title)

    /// True for a board nobody has set up or used yet: still the starter jobs, and no stars earned.
    var isStarterBoard: Bool {
        starEvents.isEmpty && tiles.filter { $0.board == .school }.map(\.title) == Self.starterSchoolTitles
    }

    func automaticBoard(for dateKey: String) -> TileBoard {
        guard settings.autoBoards, let date = DateKey.date(for: dateKey) else { return .school }
        let weekday = Calendar.current.component(.weekday, from: date)
        return (weekday == 1 || weekday == 7) ? .weekend : .school
    }

    /// The board a date uses: the planner's choice, or the automatic one.
    func board(for dateKey: String) -> TileBoard {
        dayBoards[dateKey] ?? automaticBoard(for: dateKey)
    }

    /// The key of the holiday plan among the usual plans.
    static let holidayPlanKey = "holiday"

    /// Which usual plan a date copies: its weekday's plan on school days,
    /// the holiday plan on a holiday, and Saturday's plan on a weekday the planner made a weekend.
    func planTemplateKey(for dateKey: String) -> String {
        guard let date = DateKey.date(for: dateKey) else { return "" }
        let weekday = DateKey.weekdayKey(for: date)
        switch board(for: dateKey) {
        case .holiday: return Self.holidayPlanKey
        case .weekend: return (weekday == "1" || weekday == "7") ? weekday : "7"
        case .school: return weekday
        }
    }

    /// A usual plan by key. Until a holiday plan is set up, holidays use Saturday's plan.
    func planTemplate(forKey key: String) -> [PlanItem] {
        if key == Self.holidayPlanKey { return templates[key] ?? templates["7"] ?? [] }
        return templates[key] ?? []
    }

    /// The day's one-off events from the planner, as items on the day's plan, so
    /// "Cricket game, 6:00 pm" shows in Now and Then and in the plan list.
    /// They share the event's id, which is also its job tile's id.
    func eventPlanItems(on dateKey: String) -> [PlanItem] {
        events(on: dateKey).map { event in
            PlanItem(id: event.id, kind: .activity, title: event.title, icon: event.icon,
                     minuteOfDay: event.minuteOfDay ?? Self.usualMinute(for: event.part),
                     isChange: true, changeNote: "Special today",
                     isDone: isTileDone(event.id, dateKey: dateKey))
        }
    }

    /// Where an event with no time sits on the plan.
    static func usualMinute(for part: DayPart) -> Int {
        switch part {
        case .morning: return 9 * 60
        case .afterSchool: return 16 * 60
        case .bedtime: return 18 * 60 + 30
        }
    }

    func events(on dateKey: String) -> [PlannerEvent] {
        events.filter { $0.dateKey == dateKey }
            .sorted { ($0.minuteOfDay ?? 0, $0.title) < ($1.minuteOfDay ?? 0, $1.title) }
    }

    /// The tiles the child sees on a date: that day's board, plus any one-off events.
    func tiles(for part: DayPart, on date: Date = Date()) -> [RoutineTile] {
        let key = DateKey.key(for: date)
        let board = board(for: key)
        let usual = tiles.filter { $0.board == board && $0.part == part && (board != .school || $0.shows(on: date)) }
        let oneOffs = events(on: key).filter { $0.part == part }.map { event in
            RoutineTile(id: event.id, title: event.timeText.map { "\(event.title), \($0)" } ?? event.title,
                        icon: event.icon, part: event.part, board: board, isOneOff: true, isBoss: event.boss)
        }
        return usual + oneOffs
    }

    func isTileDone(_ id: UUID, dateKey: String) -> Bool {
        tilesDone[dateKey]?.contains(id) ?? false
    }

    var starTotal: Int { starEvents.reduce(0) { $0 + $1.amount } }

    func starsEarned(on dateKey: String) -> Int {
        starEvents.filter { $0.amount > 0 && DateKey.key(for: $0.date) == dateKey && !($0.key?.hasPrefix("refund-") ?? false) }
            .reduce(0) { $0 + $1.amount }
    }

    var claimsToApprove: [RewardClaim] {
        claims.filter { !$0.approved && !$0.declined && !$0.refunded }.sorted { $0.date < $1.date }
    }

    var claimsToGive: [RewardClaim] {
        claims.filter { $0.approved && !$0.declined && !$0.given && !$0.refunded }.sorted { $0.date < $1.date }
    }

    /// Stars earned since pocket money started counting.
    var moneyStars: Int {
        let start = moneyStart ?? .distantPast
        return starEvents
            .filter { $0.amount > 0 && $0.date >= start && !($0.key?.hasPrefix("refund-") ?? false) }
            .reduce(0) { $0 + $1.amount }
    }

    /// Money from paid jobs (teen mode) since pocket money started counting.
    var moneyEventCents: Int {
        let start = moneyStart ?? .distantPast
        return moneyEvents.filter { $0.date >= start }.reduce(0) { $0 + $1.cents }
    }

    var moneyOwedCents: Int {
        max(0, moneyStars * settings.centsPerStar + moneyEventCents - moneyPaid.reduce(0) { $0 + $1.cents })
    }

    /// Photos taken today for jobs, newest first.
    func proofs(on dateKey: String) -> [(tile: RoutineTile, photoID: String)] {
        guard let map = tileProofs[dateKey] else { return [] }
        let all = DayPart.allCases.flatMap { tiles(for: $0, on: DateKey.date(for: dateKey) ?? Date()) }
        return all.compactMap { tile in map[tile.id.uuidString].map { (tile, $0) } }
    }

    /// True if every job for that part of a date was done.
    func wasPartDone(_ part: DayPart, on date: Date) -> Bool {
        let key = DateKey.key(for: date)
        let list = tiles(for: part, on: date).filter { !$0.isOneOff }
        return !list.isEmpty && list.allSatisfy { isTileDone($0.id, dateKey: key) }
    }

    /// Mornings with every job done, in a run that allows two rest days a
    /// week (today counts once it's done).
    var morningStreak: Int {
        GentleStreak.run(today: Date(), calendar: .current,
                         scheduled: { day in !tiles(for: .morning, on: day).filter { !$0.isOneOff }.isEmpty },
                         played: { wasPartDone(.morning, on: $0) })
    }
}

/// One child's day at a glance, for the parent app.
struct ChildDaySummary: Identifiable {
    struct Part: Identifiable {
        let part: DayPart
        let label: String
        let done: Int
        let total: Int
        var id: DayPart { part }
        var isDone: Bool { total > 0 && done == total }
    }

    let id: String
    let name: String
    let icon: String
    let look: PlayerLook?
    let parts: [Part]
    let starsToday: Int
    let starTotal: Int
    let toApprove: Int
    let toGive: Int
    let proofsToday: Int
    let moneyOwedCents: Int?
    let morningStreak: Int?
    let board: TileBoard
    /// Still the starter board, so the guided setup is worth offering.
    let needsSetup: Bool
    /// Teen mode is on for this child.
    let isTeen: Bool
    /// Jobs the teen asked to be paid for, waiting for a yes.
    let payAsks: Int

    var done: Int { parts.reduce(0) { $0 + $1.done } }
    var total: Int { parts.reduce(0) { $0 + $1.total } }
    var progress: Double { total == 0 ? 0 : Double(done) / Double(total) }
    var waiting: Int { toApprove + toGive + payAsks }

    init(profile: ChildProfile, data: AppData, date: Date = Date()) {
        let key = DateKey.key(for: date)
        needsSetup = data.isStarterBoard
        let board = data.board(for: key)
        id = profile.id
        name = data.settings.parentName
        icon = data.settings.childIcon ?? profile.icon
        look = data.settings.avatar
        self.board = board
        parts = DayPart.allCases.compactMap { part in
            let tiles = data.tiles(for: part, on: date)
            guard !tiles.isEmpty else { return nil }
            return Part(part: part, label: part.label(on: board),
                        done: tiles.filter { data.isTileDone($0.id, dateKey: key) }.count,
                        total: tiles.count)
        }
        starsToday = data.starsEarned(on: key)
        starTotal = data.starTotal
        toApprove = data.claimsToApprove.count
        toGive = data.claimsToGive.count
        let extras = data.settings.extras
        proofsToday = extras.photoProof ? data.proofs(on: key).count : 0
        moneyOwedCents = extras.pocketMoney && (data.settings.centsPerStar > 0 || data.settings.teenMode) ? data.moneyOwedCents : nil
        isTeen = data.settings.teenMode
        payAsks = data.payAsks.count
        morningStreak = extras.trophies ? data.morningStreak : nil
    }

    /// What to say about the day so far.
    var headline: String {
        if total == 0 { return "No jobs on the board today" }
        if done == total { return "Every job done today" }
        let current = DayPart.current()
        if let now = parts.first(where: { $0.part == current }) {
            if now.isDone { return "\(now.label) jobs all done" }
            let left = now.total - now.done
            return "\(left) \(now.label.lowercased()) job\(left == 1 ? "" : "s") to go"
        }
        return "\(done) of \(total) jobs done"
    }
}

/// Something that happened today, for the parent app's feed.
struct ParentActivity: Identifiable {
    enum Kind { case star, reward, brave, cheer, photo }
    let id: String
    let childID: String
    let date: Date
    let kind: Kind
    let text: String
    let stars: Int

    var symbol: String {
        switch kind {
        case .star: return "star.fill"
        case .reward: return "gift.fill"
        case .brave: return "bolt.heart.fill"
        case .cheer: return "heart.text.square.fill"
        case .photo: return "camera.fill"
        }
    }

    /// Today's events for one child, newest first.
    static func today(for profile: ChildProfile, data: AppData, now: Date = Date()) -> [ParentActivity] {
        let name = data.settings.parentName
        let calendar = Calendar.current
        var list: [ParentActivity] = []
        for event in data.starEvents where calendar.isDate(event.date, inSameDayAs: now) {
            if event.reason.hasPrefix("Brave try") {
                list.append(.init(id: "s\(event.id)", childID: profile.id, date: event.date, kind: .brave,
                                  text: "\(name) had a \(event.reason.prefix(1).lowercased() + event.reason.dropFirst())",
                                  stars: event.amount))
            } else if event.amount > 0, !(event.key?.hasPrefix("refund-") ?? false) {
                list.append(.init(id: "s\(event.id)", childID: profile.id, date: event.date, kind: .star,
                                  text: phrase(event.reason, name: name), stars: event.amount))
            }
        }
        for claim in data.claims where calendar.isDate(claim.date, inSameDayAs: now) && !claim.refunded {
            let text: String
            if claim.declined { text = "\(name) asked for \(claim.title) (not this time)" }
            else if !claim.approved { text = "\(name) asked to swap stars for \(claim.title)" }
            else { text = "\(name) swapped \(claim.cost) stars for \(claim.title)" }
            list.append(.init(id: "c\(claim.id)", childID: profile.id, date: claim.date, kind: .reward, text: text, stars: 0))
        }
        for cheer in data.cheers where calendar.isDate(cheer.date, inSameDayAs: now) {
            list.append(.init(id: "h\(cheer.id)", childID: profile.id, date: cheer.date, kind: .cheer,
                              text: "\(cheer.from) sent a cheer: \u{201C}\(cheer.text)\u{201D}\(cheer.seen ? ", seen" : "")",
                              stars: 0))
        }
        return list.sorted { $0.date > $1.date }
    }

    /// "You did Brush teeth" reads "Jackson did Brush teeth".
    static func phrase(_ reason: String, name: String) -> String {
        var text = reason
        if text.hasPrefix("You ") { text = name + " " + text.dropFirst(4) }
        else { return "\(name): \(text)" }
        return text.replacingOccurrences(of: " your ", with: " their ")
    }
}
