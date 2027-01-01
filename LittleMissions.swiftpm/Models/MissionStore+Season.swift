import Foundation

/// The season: weekly rounds, the term-long ladder, card packs and the shootout.
extension MissionStore {
    // MARK: Seasons and rounds

    /// The Mondays seasons start on. The first season starts this week if a
    /// parent hasn't picked a date.
    var seasonStarts: [String] {
        data.seasonStarts.isEmpty ? [SeasonPlay.weekKey(of: Date())] : data.seasonStarts
    }

    /// Saves this week as the first season's start, so it stays put.
    func ensureSeasonStart() {
        guard data.seasonStarts.isEmpty else { return }
        change(isEdit: false, auto: true) { $0.seasonStarts = [SeasonPlay.weekKey(of: Date())] }
    }

    var seasonRounds: Int { data.settings.seasonRounds }

    func seasonSlot(weekKey: String) -> SeasonSlot {
        SeasonPlay.slot(weekKey: weekKey, starts: seasonStarts, rounds: seasonRounds)
    }

    /// One week's round: which days were played and whether it's won.
    func roundStatus(weekKey: String, now: Date = Date()) -> RoundStatus {
        let cal = SeasonPlay.calendar
        let slot = seasonSlot(weekKey: weekKey)
        let today = cal.startOfDay(for: now)
        let monday = DateKey.date(for: weekKey) ?? SeasonPlay.monday(of: now)
        var days: [RoundDay] = []
        for offset in 0..<7 {
            guard let date = cal.date(byAdding: .day, value: offset, to: monday) else { continue }
            let key = DateKey.key(for: date)
            let jobs = DayPart.allCases.flatMap { data.tiles(for: $0, on: date) }
            let state: RoundDay.State
            if jobs.isEmpty {
                state = .bye
            } else {
                let done = jobs.filter { data.isTileDone($0.id, dateKey: key) }.count
                let needed = Int((Double(jobs.count) * SeasonPlay.playedShare).rounded(.up))
                if done >= max(1, needed) {
                    state = .played
                } else {
                    state = cal.startOfDay(for: date) > today ? .upcoming : .notPlayed
                }
            }
            days.append(RoundDay(dateKey: key, state: state))
        }
        let jobDays = days.filter { $0.state != .bye }.count
        let played = days.filter { $0.state == .played }.count
        let target = SeasonPlay.target(jobDays: jobDays)
        let weekOver = (cal.date(byAdding: .day, value: 7, to: monday) ?? monday) <= today
        let result: RoundStatus.Result = jobDays > 0 && played >= target ? .won : (weekOver ? .draw : .playing)
        return RoundStatus(weekKey: weekKey, seasonKey: slot.seasonKey, round: slot.round, rounds: slot.rounds,
                           days: days, played: played, target: target, result: result)
    }

    var currentRound: RoundStatus { roundStatus(weekKey: SeasonPlay.weekKey(of: Date())) }

    /// Last week's round, for the match report after the week ends.
    var lastRound: RoundStatus { roundStatus(weekKey: SeasonPlay.addWeeks(-1, to: SeasonPlay.weekKey(of: Date()))) }

    /// Rounds won so far in a season.
    func roundsWon(seasonKey: String) -> Int {
        cachedStat("roundsWon-\(seasonKey)-\(DateKey.today)") {
            let thisWeek = SeasonPlay.weekKey(of: Date())
            var won = 0
            var week = seasonKey
            for _ in 0..<seasonRounds {
                guard week <= thisWeek else { break }
                if seasonSlot(weekKey: week).seasonKey == seasonKey && roundStatus(weekKey: week).result == .won { won += 1 }
                week = SeasonPlay.addWeeks(1, to: week)
            }
            return won
        }
    }

    /// The ladder step in this season, counted in rounds won. Pre-season stays on the first step.
    var seasonLevelIndex: Int {
        guard let key = currentRound.seasonKey else { return 0 }
        return SeasonPlay.levelIndex(roundsWon: roundsWon(seasonKey: key), rounds: seasonRounds,
                                     steps: Season.levels(for: data.settings.sport).count)
    }

    /// The same names and pictures as the star ladder, so every theme keeps its words.
    var seasonLevel: SeasonLevel {
        let levels = Season.levels(for: data.settings.sport)
        return levels[min(seasonLevelIndex, levels.count - 1)]
    }

    /// The rounds won needed for each ladder step this season.
    var seasonThresholds: [Int] {
        SeasonPlay.thresholds(rounds: seasonRounds, steps: Season.levels(for: data.settings.sport).count)
    }

    var seasonLevelSeenKey: String { "\(currentRound.seasonKey ?? "pre")#\(seasonLevelIndex)" }

    /// A new season ladder step not celebrated yet on this device.
    var unseenSeasonLevel: SeasonLevel? {
        guard seasonLevelIndex > 0, data.settings.seenSeasonLevel != seasonLevelSeenKey else { return nil }
        // Only celebrate climbing, not a new season starting again at the bottom.
        let seen = data.settings.seenSeasonLevel.split(separator: "#")
        if seen.count == 2, String(seen[0]) == (currentRound.seasonKey ?? "pre"),
           let step = Int(seen[1]), step >= seasonLevelIndex { return nil }
        return seasonLevel
    }

    // MARK: Cards

    var unopenedCards: [SeasonCard] {
        data.seasonCards.filter { !$0.opened }.sorted { $0.earnedAt < $1.earnedAt }
    }

    var openedCards: [SeasonCard] {
        data.seasonCards.filter(\.opened).sorted { $0.earnedAt > $1.earnedAt }
    }

    /// Adds a card pack for each round won this week or last week that has no card yet.
    func awardSeasonCards() {
        guard data.settings.seasonOn else { return }
        let thisWeek = SeasonPlay.weekKey(of: Date())
        let weeks = [SeasonPlay.addWeeks(-1, to: thisWeek), thisWeek]
        var newCards: [SeasonCard] = []
        for week in weeks {
            let status = roundStatus(weekKey: week)
            guard status.result == .won, !data.seasonCards.contains(where: { $0.id == status.cardID }) else { continue }
            newCards.append(SeasonCard(id: status.cardID, seasonKey: status.seasonKey ?? "pre", round: status.round,
                                       design: SeasonPlay.design(for: status.cardID),
                                       shiny: SeasonPlay.isShiny(id: status.cardID, grandFinal: status.isGrandFinal),
                                       earnedAt: Date()))
        }
        guard !newCards.isEmpty else { return }
        change(isEdit: false) { d in
            for card in newCards where !d.seasonCards.contains(where: { $0.id == card.id }) {
                d.seasonCards.append(card)
            }
        }
    }

    func openCard(_ id: String) {
        change(isEdit: false) { d in
            if let index = d.seasonCards.firstIndex(where: { $0.id == id }) { d.seasonCards[index].opened = true }
        }
    }

    func cardDesign(_ card: SeasonCard) -> SeasonPlay.CardDesign {
        if card.shiny && card.round > 0 && card.round == seasonRounds { return SeasonPlay.grandFinalDesign }
        return SeasonPlay.cardDesigns[card.design % SeasonPlay.cardDesigns.count]
    }

    // MARK: Shootout

    /// True once every job today is done: the penalty shootout opens.
    var shootoutOpen: Bool { isWholeDayDone(dateKey: DateKey.today) }

    /// Saves a shootout score. True when it's a new best.
    @discardableResult
    func recordShootout(_ goals: Int) -> Bool {
        guard goals > data.shootoutBest else { return false }
        change(isEdit: false) { $0.shootoutBest = goals }
        return true
    }

    // MARK: Parent settings

    func addSeasonStart(_ date: Date) {
        let key = SeasonPlay.weekKey(of: date)
        change { d in
            if d.seasonStarts.isEmpty { d.seasonStarts = [SeasonPlay.weekKey(of: Date())] }
            if !d.seasonStarts.contains(key) { d.seasonStarts.append(key) }
            d.seasonStarts.sort()
        }
    }

    func removeSeasonStart(_ key: String) {
        change { d in
            d.seasonStarts.removeAll { $0 == key }
            if d.seasonStarts.isEmpty { d.seasonStarts = [SeasonPlay.weekKey(of: Date())] }
        }
    }
}
