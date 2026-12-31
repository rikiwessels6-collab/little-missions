import Foundation
import SwiftUI

// Teen mode: a clean, grown-up board for an older child on the shared iPad.
// Real money for paid jobs, points for privileges, her own PIN, and jobs she
// plans herself. Pay she asks for waits for a grown-up's yes; nothing she has
// earned is ever taken away.

/// Her accent colour. Plain colours, no team or character art.
enum TeenAccent: String, Codable, CaseIterable, Identifiable {
    case ocean, sage, lavender, coral, slate, rose

    var id: String { rawValue }

    var label: String {
        switch self {
        case .ocean: return "Ocean"
        case .sage: return "Sage"
        case .lavender: return "Lavender"
        case .coral: return "Coral"
        case .slate: return "Slate"
        case .rose: return "Rose"
        }
    }

    var color: Color {
        switch self {
        case .ocean: return Color(red: 0.13, green: 0.45, blue: 0.78)
        case .sage: return Color(red: 0.33, green: 0.55, blue: 0.43)
        case .lavender: return Color(red: 0.49, green: 0.40, blue: 0.80)
        case .coral: return Color(red: 0.90, green: 0.42, blue: 0.36)
        case .slate: return Color(red: 0.30, green: 0.36, blue: 0.45)
        case .rose: return Color(red: 0.80, green: 0.30, blue: 0.52)
        }
    }
}

/// Money earned from a paid job or a paid extra job.
struct MoneyEvent: Identifiable, Codable, Hashable {
    var id = UUID()
    var date: Date
    var reason: String
    var cents: Int
    /// Stops the same job paying twice on one day.
    var key: String? = nil
}

/// Something she is saving her money for. It only shows progress; it never spends anything.
struct SavingsGoal: Codable, Hashable {
    var title: String
    var icon: String = "🎯"
    var cents: Int
    /// Money counts towards it from this moment.
    var startedAt: Date = Date()
}

/// Starter jobs and privileges for a teen board.
enum TeenStarter {
    static let jobs: [RoutineTile] = [
        RoutineTile(title: "Make bed", icon: "🛏️", part: .morning, board: .school),
        RoutineTile(title: "Pack school bag", icon: "🎒", part: .morning, schoolDaysOnly: true, board: .school),
        RoutineTile(title: "Lunch box to the sink", icon: "🥪", part: .afterSchool, schoolDaysOnly: true, board: .school),
        RoutineTile(title: "Homework or study", icon: "📚", part: .afterSchool, schoolDaysOnly: true, board: .school, timerMinutes: 30),
        RoutineTile(title: "Unpack the dishwasher", icon: "🍽️", part: .afterSchool, board: .school, payCents: 100),
        RoutineTile(title: "Washing in the basket", icon: "🧺", part: .bedtime, board: .school),
        RoutineTile(title: "Phone on the charger by 9", icon: "🔌", part: .bedtime, board: .school)
    ]

    /// For weekends and holidays (the same jobs, on each board).
    static let restDayJobs: [(title: String, icon: String, part: DayPart, cents: Int?)] = [
        ("Make bed", "🛏️", .morning, nil),
        ("Tidy room", "🧹", .afterSchool, 200),
        ("Washing in the basket", "🧺", .bedtime, nil),
        ("Phone on the charger by 10", "🔌", .bedtime, nil)
    ]

    /// A full teen board: school days, weekends and holidays.
    static func board() -> [RoutineTile] {
        let school = jobs.map { (tile: RoutineTile) -> RoutineTile in
            var fresh = tile
            fresh.id = UUID()
            return fresh
        }
        let rest = [TileBoard.weekend, .holiday].flatMap { board in
            restDayJobs.map { RoutineTile(title: $0.title, icon: $0.icon, part: $0.part, board: board, payCents: $0.cents) }
        }
        return school + rest
    }

    static let rewards: [Reward] = [
        Reward(title: "30 minutes extra screen time", icon: "📱", cost: 15),
        Reward(title: "Later bedtime on Friday", icon: "🌙", cost: 20),
        Reward(title: "Pick what's for dinner", icon: "🍕", cost: 20),
        Reward(title: "Friend over", icon: "🧑‍🤝‍🧑", cost: 40),
        Reward(title: "A day off one job", icon: "🛋️", cost: 25)
    ]

    static let bounties: [Bounty] = [
        Bounty(title: "Wash the car", icon: "🚗", stars: 3, cents: 500),
        Bounty(title: "Mow the lawn", icon: "🌱", stars: 3, cents: 500),
        Bounty(title: "Cook dinner one night", icon: "🍳", stars: 4, cents: 400)
    ]
}

extension DayPart {
    /// Names for a teen's day.
    var teenLabel: String {
        switch self {
        case .morning: return "Morning"
        case .afterSchool: return "Afternoon"
        case .bedtime: return "Evening"
        }
    }
}

extension AppData {
    /// Jobs she asked to be paid for, waiting for a grown-up's yes.
    var payAsks: [RoutineTile] {
        guard settings.teenMode else { return [] }
        return tiles.filter { ($0.payAsked ?? 0) > 0 }
    }

    /// Money earned since a savings goal was set.
    func savedCents(for goal: SavingsGoal) -> Int {
        moneyEvents.filter { $0.date >= goal.startedAt }.reduce(0) { $0 + $1.cents }
    }

    /// Money earned this week (Monday on), for her summary.
    var moneyThisWeekCents: Int {
        var calendar = Calendar.current
        calendar.firstWeekday = 2
        let start = calendar.dateInterval(of: .weekOfYear, for: Date())?.start ?? Date()
        return moneyEvents.filter { $0.date >= start }.reduce(0) { $0 + $1.cents }
    }
}

extension MissionStore {
    var isTeen: Bool { data.settings.teenMode }

    /// True if a child's board (open or not) is in teen mode.
    func isTeenBoard(_ childID: String) -> Bool {
        storedData(for: childID)?.settings.teenMode ?? false
    }

    /// Her PIN, if one is set.
    func teenPIN(for childID: String) -> String? {
        guard let pin = storedData(for: childID)?.settings.teenPIN, !pin.isEmpty else { return nil }
        return pin
    }

    // MARK: Switching it on

    /// Turns teen mode on or off for the child whose board is open.
    /// On: the kids' extras that don't suit a teenager are switched off, and a starter
    /// board gets teen jobs and privileges. Nothing earned is removed. Off: the kids'
    /// board comes back as it was (the extras can be switched back on in settings).
    func setTeenMode(_ on: Bool) {
        let mainPIN = profileID == ChildProfile.mainID ? nil : Self.loadData(for: ChildProfile.mainID)?.settings.parentPIN
        let starterBoard = data.isStarterBoard
        let starter = SampleData.makeAppData()
        let restTitles: (AppData) -> [String] = { d in d.tiles.filter { $0.board != .school }.map(\.title) }
        let restBoardsAreStarter = restTitles(data) == restTitles(starter)
        let starterRewards = Set(starter.rewards.map { $0.title })
        change { d in
            d.settings.teenMode = on
            guard on else {
                d.settings.centsPerStar = d.settings.centsPerStar == 0 ? 10 : d.settings.centsPerStar
                return
            }
            // Money comes from paid jobs, not from every star.
            d.settings.centsPerStar = 0
            d.settings.extras.pocketMoney = true
            d.settings.extras.photoProof = false
            if d.moneyStart == nil { d.moneyStart = Date() }
            d.settings.readAloudOn = false
            d.settings.briefingMode = .off
            d.settings.commentatorOn = false
            d.settings.commentatorVoiceOn = false
            d.settings.alarmOn = false
            d.settings.seasonOn = false
            d.settings.effects = .calm
            d.settings.rewardApproval = true
            // Parent mode on her board needs the same PIN as the rest of the iPad.
            if (d.settings.parentPIN ?? "").isEmpty, let mainPIN, !mainPIN.isEmpty {
                d.settings.parentPIN = mainPIN
            }
            for index in d.tiles.indices { d.tiles[index].needsPhoto = false }
            if starterBoard {
                for tile in d.tiles { PhotoStore.delete(tile.photoID) }
                d.tiles = TeenStarter.board()
            } else if restBoardsAreStarter {
                // Jobs were set up for school days, but weekends and holidays are still the kids' starters.
                let teenRest = TeenStarter.board().filter { $0.board != .school }
                d.tiles = d.tiles.filter { $0.board == .school } + teenRest
            }
            if d.rewards.isEmpty || Set(d.rewards.map(\.title)).isSubset(of: starterRewards) {
                d.rewards = TeenStarter.rewards.map { Reward(title: $0.title, icon: $0.icon, cost: $0.cost) }
            }
            if d.bounties.isEmpty {
                d.bounties = TeenStarter.bounties.map { Bounty(title: $0.title, icon: $0.icon, stars: $0.stars, cents: $0.cents) }
            }
        }
    }

    func setTeenPIN(_ pin: String?) {
        let clean = pin?.filter(\.isNumber)
        change { $0.settings.teenPIN = (clean?.count ?? 0) >= 4 ? clean : nil }
    }

    func setTeenAccent(_ accent: TeenAccent) {
        change { $0.settings.teenAccent = accent }
    }

    // MARK: Money

    /// Adds money earned. With a key it is only added once.
    func addMoney(_ cents: Int, reason: String, key: String? = nil) {
        guard cents > 0 else { return }
        if let key, data.moneyEvents.contains(where: { $0.key == key }) { return }
        change(isEdit: false) { $0.moneyEvents.append(MoneyEvent(date: Date(), reason: reason, cents: cents, key: key)) }
    }

    /// Takes back money for a tick she undid herself the same day.
    func removeMoney(key: String) {
        guard data.moneyEvents.contains(where: { $0.key == key }) else { return }
        change(isEdit: false) { $0.moneyEvents.removeAll { $0.key == key } }
    }

    var recentMoney: [MoneyEvent] {
        Array(data.moneyEvents.sorted { $0.date > $1.date }.prefix(20))
    }

    func setSavingsGoal(_ goal: SavingsGoal?) {
        change { $0.savingsGoal = goal }
    }

    // MARK: Her own jobs

    /// Saves a job she added or changed. Pay she asks for waits for a yes;
    /// an agreed pay stays as it was until a grown-up changes it.
    func saveTeenJob(_ tile: RoutineTile, askCents: Int) {
        var job = tile
        job.addedByTeen = data.tiles.first(where: { $0.id == tile.id })?.addedByTeen ?? true
        let agreed = job.payCents ?? 0
        job.payAsked = askCents > 0 && askCents != agreed ? askCents : nil
        if askCents == 0 { job.payAsked = nil }
        saveTile(job)
        if let asked = job.payAsked {
            onTick?("asked for \(Money.text(asked)) for \(job.title)")
        }
    }

    /// Moves a job to another part of the day.
    func moveTeenJob(_ tile: RoutineTile, to part: DayPart) {
        guard var job = data.tiles.first(where: { $0.id == tile.id }), job.part != part else { return }
        job.part = part
        change { d in
            d.tiles.removeAll { $0.id == job.id }
            d.tiles.append(job)
        }
    }

    // MARK: A grown-up's answer

    /// Yes: the job now pays what she asked.
    func approvePay(tileID: UUID) {
        change { d in
            guard let index = d.tiles.firstIndex(where: { $0.id == tileID }), let asked = d.tiles[index].payAsked else { return }
            d.tiles[index].payCents = asked
            d.tiles[index].payAsked = nil
        }
    }

    /// Not this time: the job stays, at the pay it had before.
    func declinePay(tileID: UUID) {
        change { d in
            guard let index = d.tiles.firstIndex(where: { $0.id == tileID }) else { return }
            d.tiles[index].payAsked = nil
        }
    }

    /// Asks for a privilege. Teen asks always wait for a grown-up's yes.
    @discardableResult
    func askForReward(_ reward: Reward) -> RewardClaim? {
        buyReward(reward, needsApproval: true)
    }

    // MARK: Sharing the iPad

    private static let lastKidKey = "teen.lastKidProfile"

    /// Remembers the board that was showing before hers, so she can hand the iPad back.
    func noteLeavingKidsBoard() {
        if !isTeen { UserDefaults.standard.set(profileID, forKey: Self.lastKidKey) }
    }

    /// The board to go back to: the last kids' board, or the first one that isn't a teen's.
    var handBackProfileID: String? {
        let others = profiles.filter { $0.id != profileID && !isTeenBoard($0.id) }
        if let last = UserDefaults.standard.string(forKey: Self.lastKidKey), others.contains(where: { $0.id == last }) {
            return last
        }
        return others.first?.id
    }

    /// Goes back to a kids' board, so a younger child never opens the iPad on hers.
    func handBack() {
        guard isTeen, let id = handBackProfileID else { return }
        switchProfile(to: id)
    }
}
