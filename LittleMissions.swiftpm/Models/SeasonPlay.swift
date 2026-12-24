import Foundation

// The season: each week is a round, a round is won by playing most days,
// and the ladder climbs with rounds won, so the top comes at the end of a
// school term instead of after two weeks. Nothing is ever lost: a round that
// isn't won is a draw.

/// A player card won for a round.
struct SeasonCard: Identifiable, Codable, Hashable {
    /// "seasonKey-r3" for a season round, "pre-yyyy-MM-dd" for a pre-season week.
    var id: String
    /// The season's first Monday ("yyyy-MM-dd"), or "pre" for pre-season.
    var seasonKey: String
    /// The round number, or 0 in pre-season.
    var round: Int
    /// Which card design (see SeasonPlay.cardDesigns).
    var design: Int
    /// A rare shiny card.
    var shiny: Bool
    var earnedAt: Date
    /// Still in its pack until the child opens it.
    var opened: Bool = false
}

/// One day of a round.
struct RoundDay: Hashable {
    enum State: Hashable {
        case played      // most of the day's jobs done
        case notPlayed   // jobs that day, not enough done (yet)
        case bye         // no jobs that day
        case upcoming    // later this week
    }
    let dateKey: String
    let state: State
}

/// Where a week stands.
struct RoundStatus: Hashable, Identifiable {
    var id: String { weekKey }

    enum Result: Hashable { case won, playing, draw }

    /// The week's Monday ("yyyy-MM-dd").
    let weekKey: String
    /// Nil in pre-season.
    let seasonKey: String?
    /// 1 to the number of rounds, or 0 in pre-season.
    let round: Int
    let rounds: Int
    let days: [RoundDay]
    /// Days played so far.
    let played: Int
    /// Days to play to win the round.
    let target: Int
    let result: Result

    var isPreSeason: Bool { seasonKey == nil }
    var isGrandFinal: Bool { !isPreSeason && round == rounds }
    var cardID: String { isPreSeason ? "pre-\(weekKey)" : "\(seasonKey ?? "")-r\(round)" }
    var daysToGo: Int { max(0, target - played) }
}

/// Which season a week belongs to.
struct SeasonSlot: Hashable {
    /// The season's first Monday, or nil in pre-season.
    let seasonKey: String?
    let round: Int
    let rounds: Int
    /// Counts from 1 across all the seasons played.
    let number: Int
}

enum SeasonPlay {
    /// A day counts as played when at least this share of its jobs is done.
    static let playedShare = 0.75

    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.firstWeekday = 2   // Monday
        cal.timeZone = .current
        return cal
    }

    /// The Monday of the week a date is in.
    static func monday(of date: Date) -> Date {
        let cal = calendar
        let start = cal.startOfDay(for: date)
        let weekday = cal.component(.weekday, from: start)   // 1 = Sunday
        let back = (weekday + 5) % 7                          // days since Monday
        return cal.date(byAdding: .day, value: -back, to: start) ?? start
    }

    static func weekKey(of date: Date) -> String { DateKey.key(for: monday(of: date)) }

    static func addWeeks(_ weeks: Int, to key: String) -> String {
        guard let date = DateKey.date(for: key),
              let moved = calendar.date(byAdding: .day, value: 7 * weeks, to: date) else { return key }
        return DateKey.key(for: moved)
    }

    static func weeksBetween(_ from: String, _ to: String) -> Int {
        guard let a = DateKey.date(for: from), let b = DateKey.date(for: to) else { return 0 }
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: a), to: calendar.startOfDay(for: b)).day ?? 0
        return Int((Double(days) / 7).rounded(.down))
    }

    /// Which season and round a week is. Seasons start on the parent's chosen
    /// Mondays; after the last one, a new season starts straight after the
    /// previous one ends. Weeks before a season starts are pre-season.
    static func slot(weekKey: String, starts: [String], rounds: Int) -> SeasonSlot {
        let sorted = Array(Set(starts)).sorted()
        guard let index = sorted.lastIndex(where: { $0 <= weekKey }) else {
            return SeasonSlot(seasonKey: nil, round: 0, rounds: rounds, number: 0)
        }
        let start = sorted[index]
        let weeks = weeksBetween(start, weekKey)
        if index == sorted.count - 1 {
            // After the last chosen start, seasons follow one after another.
            let cycle = weeks / rounds
            return SeasonSlot(seasonKey: addWeeks(cycle * rounds, to: start), round: weeks % rounds + 1,
                              rounds: rounds, number: index + cycle + 1)
        }
        // Another start is chosen later: one season, then pre-season until it.
        if weeks < rounds {
            return SeasonSlot(seasonKey: start, round: weeks + 1, rounds: rounds, number: index + 1)
        }
        return SeasonSlot(seasonKey: nil, round: 0, rounds: rounds, number: index + 1)
    }

    /// Days to play to win a round: every day with jobs, less two byes, and at least one.
    static func target(jobDays: Int) -> Int { max(1, jobDays - 2) }

    /// Rounds won needed for each ladder step (the same steps as the star ladder).
    /// For a 10-round season: 0, 1, 2, 3, 5, 7, 9, so the top comes in Grand Final week.
    static func thresholds(rounds: Int, steps: Int) -> [Int] {
        let base: [Double] = [0, 1, 2, 3, 5, 7, 9]
        let scaled = base.map { Int(($0 * Double(rounds) / 10).rounded()) }
        var result: [Int] = []
        for (index, value) in scaled.prefix(steps).enumerated() {
            let floor = index == 0 ? 0 : (result.last ?? 0) + 1
            result.append(index == 0 ? 0 : max(value, floor))
        }
        while result.count < steps { result.append((result.last ?? 0) + 1) }
        return result
    }

    static func levelIndex(roundsWon: Int, rounds: Int, steps: Int) -> Int {
        let t = thresholds(rounds: rounds, steps: steps)
        return t.lastIndex { roundsWon >= $0 } ?? 0
    }

    // MARK: Cards

    struct CardDesign {
        let title: String
        let line: String
        let icon: String      // SF Symbol
        let pose: PlayerAvatarView.Pose
    }

    static let cardDesigns: [CardDesign] = [
        CardDesign(title: "Super Star", line: "Shines every morning", icon: "star.fill", pose: .cheer),
        CardDesign(title: "Speedster", line: "Quick off the mark", icon: "bolt.fill", pose: .dance),
        CardDesign(title: "Team Player", line: "Always helps out", icon: "hands.clap.fill", pose: .highFive),
        CardDesign(title: "Brave Heart", line: "Has a go at hard things", icon: "heart.fill", pose: .wave),
        CardDesign(title: "High Flyer", line: "Reaches for the sky", icon: "airplane", pose: .dive),
        CardDesign(title: "Iron Will", line: "Never gives up", icon: "shield.fill", pose: .kick),
        CardDesign(title: "Comeback Kid", line: "Bounces back", icon: "arrow.uturn.up", pose: .cheer),
        CardDesign(title: "Big Smile", line: "Makes everyone happy", icon: "face.smiling.fill", pose: .dance)
    ]

    static let grandFinalDesign = CardDesign(title: "Legend", line: "Grand Final hero", icon: "crown.fill", pose: .cheer)

    /// The same card on every device: picked from the card's id.
    static func design(for id: String) -> Int {
        Int(stableHash(id) % UInt64(cardDesigns.count))
    }

    /// About one card in five is shiny, and the Grand Final card always is.
    static func isShiny(id: String, grandFinal: Bool) -> Bool {
        grandFinal || stableHash(id + "-shiny") % 5 == 0
    }

    /// A small hash that is the same on every device (Swift's own changes each launch).
    static func stableHash(_ text: String) -> UInt64 {
        var hash: UInt64 = 1469598103934665603
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 1099511628211
        }
        return hash
    }
}
