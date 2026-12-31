import Foundation

// The bounty board (extra jobs the child picks), the big goal jar (one real
// reward that fills with stars), routine packs (a whole routine in one tap)
// and the week's highlights for the match report.

/// An extra job on the bounty board, picked from the parent's list.
struct Bounty: Identifiable, Codable, Hashable {
    var id = UUID()
    var title: String
    var icon: String
    /// Bonus stars, 1 to 5.
    var stars: Int = 2
    /// Teen mode: money it earns, in cents.
    var cents: Int? = nil
}

/// One real reward the child saves up for. It fills with stars earned and
/// takes none away, so the reward shop still works as before.
struct GoalJar: Codable, Hashable {
    var title: String
    var icon: String = "🏆"
    /// Stars to fill the jar.
    var stars: Int = 100
    /// Stars count from this moment.
    var startedAt: Date = Date()
    /// When a grown-up handed the reward over.
    var givenAt: Date? = nil
}

/// A whole routine, added to a board in one tap.
struct RoutinePack: Identifiable {
    let id: String
    let name: String
    let icon: String
    let part: DayPart
    let jobs: [(title: String, icon: String)]

    static let all: [RoutinePack] = [
        RoutinePack(id: "school-morning", name: "School morning", icon: "🎒", part: .morning, jobs: [
            ("Get dressed", "👕"), ("Eat breakfast", "🥣"), ("Brush teeth", "🪥"),
            ("Brush hair", "💇"), ("Shoes on", "👟"), ("Pack bag", "🎒")
        ]),
        RoutinePack(id: "after-school", name: "After school", icon: "🏠", part: .afterSchool, jobs: [
            ("Unpack bag", "🎒"), ("Lunchbox on the bench", "🍱"), ("Have a snack", "🍎"),
            ("Homework", "✏️"), ("Play outside", "⚽️")
        ]),
        RoutinePack(id: "bedtime", name: "Bedtime", icon: "🌙", part: .bedtime, jobs: [
            ("Shower or bath", "🛁"), ("Pyjamas on", "👕"), ("Brush teeth", "🪥"),
            ("Pick tomorrow's clothes", "👖"), ("Read a book", "📚"), ("Lights out", "💡")
        ]),
        RoutinePack(id: "weekend-morning", name: "Weekend morning", icon: "☀️", part: .morning, jobs: [
            ("Make bed", "🛏️"), ("Get dressed", "👕"), ("Eat breakfast", "🥣"),
            ("Brush teeth", "🪥"), ("Help with one job", "🧺")
        ])
    ]
}

/// Ideas for the bounty board, one tap to add.
enum BountyIdeas {
    static let all: [Bounty] = [
        Bounty(title: "Wash the car", icon: "🚗", stars: 3),
        Bounty(title: "Help with the dishes", icon: "🍽️", stars: 2),
        Bounty(title: "Fold the washing", icon: "🧺", stars: 2),
        Bounty(title: "Water the plants", icon: "🪴", stars: 1),
        Bounty(title: "Help in the garden", icon: "🌱", stars: 3),
        Bounty(title: "Feed the pet", icon: "🐾", stars: 1),
        Bounty(title: "Tidy the toy box", icon: "🧸", stars: 1),
        Bounty(title: "Set the table", icon: "🍴", stars: 1)
    ]
}

/// The best bits of a week, for the highlight reel.
struct WeekHighlights {
    var jobsDone = 0
    var stars = 0
    /// The day with the most jobs done, and how many.
    var bestDay: (name: String, jobs: Int)? = nil
    var grandFinalJobs: [String] = []
    var bounties: [String] = []
    var cards: [SeasonCard] = []
    var fairPlay: [CheerNote] = []
    var braveTries: [String] = []
}

extension MissionStore {
    // MARK: Bounty board

    var bounties: [Bounty] { data.bounties }

    func isBountyDone(_ id: UUID, dateKey: String = DateKey.today) -> Bool {
        data.bountyDone[dateKey]?.contains(id) ?? false
    }

    /// The child did an extra job: bonus stars, once a day for each job.
    @discardableResult
    func doBounty(_ bounty: Bounty, dateKey: String = DateKey.today) -> Bool {
        guard !isBountyDone(bounty.id, dateKey: dateKey) else { return false }
        change(isEdit: false) { d in
            var ids = d.bountyDone[dateKey] ?? []
            ids.append(bounty.id)
            d.bountyDone[dateKey] = ids
        }
        if data.settings.teenMode, let cents = bounty.cents, cents > 0 {
            addMoney(cents, reason: "Extra job: \(bounty.title)", key: "\(dateKey)-bounty-\(bounty.id)")
            onTick?("did an extra job: \(bounty.title)")
        }
        return awardStar("Bounty: \(bounty.title)", amount: max(1, min(5, bounty.stars)), key: "\(dateKey)-bounty-\(bounty.id)")
    }

    func saveBounty(_ bounty: Bounty) {
        change { d in
            if let index = d.bounties.firstIndex(where: { $0.id == bounty.id }) {
                d.bounties[index] = bounty
            } else {
                d.bounties.append(bounty)
            }
        }
    }

    func deleteBounties(_ ids: [UUID]) {
        change { $0.bounties.removeAll { ids.contains($0.id) } }
    }

    // MARK: Goal jar

    var goalJar: GoalJar? { data.goalJar }

    /// Stars earned since the jar was set, up to its size.
    var goalJarStars: Int {
        guard let jar = data.goalJar else { return 0 }
        return cachedStat("goalJar-\(jar.startedAt.timeIntervalSinceReferenceDate)") {
            data.starEvents
                .filter { $0.amount > 0 && $0.date >= jar.startedAt && !($0.key?.hasPrefix("refund-") ?? false) }
                .reduce(0) { $0 + $1.amount }
        }
    }

    var goalJarFull: Bool {
        guard let jar = data.goalJar else { return false }
        return goalJarStars >= jar.stars
    }

    func setGoalJar(_ jar: GoalJar?) {
        change { $0.goalJar = jar }
    }

    func markGoalJarGiven() {
        change(isEdit: false) { d in d.goalJar?.givenAt = Date() }
    }

    // MARK: Routine packs

    /// Adds a pack's jobs to a board, skipping any already there. Returns how many were added.
    @discardableResult
    func addRoutinePack(_ pack: RoutinePack, board: TileBoard) -> Int {
        let existing = Set(allTiles(for: pack.part, board: board).map { $0.title.lowercased() })
        let new = pack.jobs.filter { !existing.contains($0.title.lowercased()) }
        guard !new.isEmpty else { return 0 }
        change { d in
            for job in new {
                d.tiles.append(RoutineTile(title: job.title, icon: job.icon, part: pack.part, board: board))
            }
        }
        return new.count
    }

    // MARK: Highlights

    func highlights(for status: RoundStatus) -> WeekHighlights {
        var h = WeekHighlights()
        let keys = status.days.map(\.dateKey)
        guard let first = keys.first.flatMap({ DateKey.date(for: $0) }),
              let end = Calendar.current.date(byAdding: .day, value: 7, to: first) else { return h }
        var best: (String, Int)? = nil
        for key in keys {
            let count = data.tilesDone[key]?.count ?? 0
            h.jobsDone += count
            h.stars += starsEarned(on: key)
            if count > 0 && count > (best?.1 ?? 0) { best = (DateKey.dayName(for: key), count) }
            for id in data.bountyDone[key] ?? [] {
                if let bounty = data.bounties.first(where: { $0.id == id }) { h.bounties.append(bounty.title) }
            }
        }
        h.bestDay = best.map { (name: $0.0, jobs: $0.1) }
        let inWeek: (Date) -> Bool = { $0 >= first && $0 < end }
        h.grandFinalJobs = data.starEvents
            .filter { inWeek($0.date) && $0.reason.hasPrefix("Grand Final job: ") }
            .map { String($0.reason.dropFirst("Grand Final job: ".count)) }
        h.cards = data.seasonCards.filter { inWeek($0.earnedAt) }
        h.fairPlay = data.cheers.filter { inWeek($0.date) && $0.fairPlayStars > 0 }
        h.braveTries = data.braveTries.filter { inWeek($0.date) }.map(\.what)
        return h
    }
}
