import Foundation

/// Kit checklists, photo proof, pocket money, streaks and trophies, and the
/// week in review. Each can be switched off in parent settings.
extension MissionStore {
    var extras: ExtraFeatures { data.settings.extras }

    // MARK: Kit checklists

    var kitLists: [KitList] { data.kitLists }

    /// Packing lists for a date: by weekday, or from a planner event that day.
    func kitLists(on dateKey: String) -> [KitList] {
        guard extras.kitLists, let date = DateKey.date(for: dateKey) else { return [] }
        let weekday = Calendar.current.component(.weekday, from: date)
        let fromEvents = Set(events(on: dateKey).compactMap(\.kitListID))
        return data.kitLists.filter { $0.weekdays.contains(weekday) || fromEvents.contains($0.id) }
    }

    func isPacked(_ list: KitList, item index: Int, dateKey: String) -> Bool {
        data.kitPacked[dateKey]?.contains("\(list.id.uuidString):\(index)") ?? false
    }

    func setPacked(_ list: KitList, item index: Int, packed: Bool, dateKey: String) {
        let key = "\(list.id.uuidString):\(index)"
        let wasAllPacked = isAllPacked(list, dateKey: dateKey)
        change(isEdit: false) { d in
            var items = d.kitPacked[dateKey] ?? []
            items.removeAll { $0 == key }
            if packed { items.append(key) }
            d.kitPacked[dateKey] = items
            let cutoff = DateKey.key(for: Date().addingTimeInterval(-14 * 86_400))
            d.kitPacked = d.kitPacked.filter { $0.key >= cutoff }
        }
        if packed && !wasAllPacked && isAllPacked(list, dateKey: dateKey) {
            awardStar("Packed your \(list.name.lowercased())", key: "\(dateKey)-kit-\(list.id)")
            if !data.settings.teenMode { onTick?("packed the \(list.name.lowercased())") }
        }
    }

    func isAllPacked(_ list: KitList, dateKey: String) -> Bool {
        !list.items.isEmpty && list.items.indices.allSatisfy { isPacked(list, item: $0, dateKey: dateKey) }
    }

    func saveKitList(_ list: KitList) {
        change { d in
            if let index = d.kitLists.firstIndex(where: { $0.id == list.id }) {
                d.kitLists[index] = list
            } else {
                d.kitLists.append(list)
            }
        }
    }

    func deleteKitList(_ id: UUID) {
        change { d in
            d.kitLists.removeAll { $0.id == id }
            for index in d.events.indices where d.events[index].kitListID == id {
                d.events[index].kitListID = nil
            }
        }
    }

    // MARK: Photo proof

    func proofPhotoID(for tile: RoutineTile, dateKey: String) -> String? {
        data.tileProofs[dateKey]?[tile.id.uuidString]
    }

    /// Saves the child's photo for a job and ticks it off.
    @discardableResult
    func addProof(_ photoID: String, for tile: RoutineTile, dateKey: String) -> Bool {
        change(isEdit: false) { d in
            d.tileProofs[dateKey, default: [:]][tile.id.uuidString] = photoID
            // Keep a week of photos.
            let cutoff = DateKey.key(for: Date().addingTimeInterval(-7 * 86_400))
            for key in Array(d.tileProofs.keys) where key < cutoff {
                if let old = d.tileProofs[key] {
                    for id in old.values { PhotoStore.delete(id) }
                }
                d.tileProofs[key] = nil
            }
        }
        onProof?(photoID, tile.title)
        return setTile(tile, done: true, dateKey: dateKey)
    }

    // MARK: Pocket money

    /// Stars earned since pocket money started counting.
    var moneyStars: Int {
        let start = data.moneyStart ?? .distantPast
        return data.starEvents
            .filter { $0.amount > 0 && $0.date >= start && !($0.key?.hasPrefix("refund-") ?? false) }
            .reduce(0) { $0 + $1.amount }
    }

    var moneyEarnedCents: Int { moneyStars * data.settings.centsPerStar + data.moneyEventCents }
    var moneyPaidCents: Int { data.moneyPaid.reduce(0) { $0 + $1.cents } }
    var moneyOwedCents: Int { max(0, moneyEarnedCents - moneyPaidCents) }

    func payMoney(_ cents: Int) {
        guard cents > 0 else { return }
        change { d in d.moneyPaid.append(MoneyPayment(date: Date(), cents: cents)) }
    }

    /// Starts counting from today, with nothing owed.
    func restartMoney() {
        change { d in
            d.moneyStart = Date()
            d.moneyPaid = []
        }
    }

    func setCentsPerStar(_ cents: Int) {
        var s = data.settings
        s.centsPerStar = max(0, cents)
        updateSettings(s)
        if data.moneyStart == nil { change { $0.moneyStart = Date() } }
    }

    // MARK: Streaks and trophies

    /// True if every job for that part of a date was done.
    func wasPartDone(_ part: DayPart, on date: Date) -> Bool {
        let key = DateKey.key(for: date)
        let list = tiles(for: part, on: date).filter { !$0.isOneOff }
        return !list.isEmpty && list.allSatisfy { isTileDone($0.id, dateKey: key) }
    }

    func wasWholeDayDone(on date: Date) -> Bool {
        let parts = DayPart.allCases.filter { !tiles(for: $0, on: date).filter { !$0.isOneOff }.isEmpty }
        return !parts.isEmpty && parts.allSatisfy { wasPartDone($0, on: date) }
    }

    /// True if that part of a date had any jobs (days without any are skipped by streaks).
    func hadJobs(_ part: DayPart, on date: Date) -> Bool {
        !tiles(for: part, on: date).filter { !$0.isOneOff }.isEmpty
    }

    func hadAnyJobs(on date: Date) -> Bool {
        DayPart.allCases.contains { hadJobs($0, on: date) }
    }

    /// Mornings with every job done, in a run that allows two rest days a
    /// week (today counts once it's done).
    var morningStreak: Int {
        cachedStat("morningStreak-\(DateKey.today)") {
            GentleStreak.run(today: Date(), calendar: .current,
                             scheduled: { hadJobs(.morning, on: $0) },
                             played: { wasPartDone(.morning, on: $0) })
        }
    }

    /// Days with every job done, in a run that allows two rest days a week.
    var dayStreak: Int {
        cachedStat("dayStreak-\(DateKey.today)") {
            GentleStreak.run(today: Date(), calendar: .current,
                             scheduled: { hadAnyJobs(on: $0) },
                             played: { wasWholeDayDone(on: $0) })
        }
    }

    /// The last seven mornings for the form guide, oldest first.
    var morningForm: [GentleStreak.FormDay] {
        GentleStreak.formGuide(today: Date(), calendar: .current, played: { wasPartDone(.morning, on: $0) })
    }

    /// The longest run in the last 60 days, so a trophy stays won after a
    /// missed day. Each day is looked up once, then the runs are counted.
    private func bestRun(scheduled: (Date) -> Bool, played: (Date) -> Bool) -> Int {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let start = calendar.date(byAdding: .day, value: -59, to: today) else { return 0 }
        var playedDays = Set<Date>()
        var scheduledDays = Set<Date>()
        var day = start
        while day <= today {
            if played(day) { playedDays.insert(day) }
            if scheduled(day) { scheduledDays.insert(day) }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return GentleStreak.bestRun(from: start, to: today, calendar: calendar,
                                    scheduled: { scheduledDays.contains(calendar.startOfDay(for: $0)) },
                                    played: { playedDays.contains(calendar.startOfDay(for: $0)) })
    }

    var trophies: [Trophy] {
        let jobs = data.tilesDone.values.reduce(0) { $0 + $1.count }
        let mornings = bestRun(scheduled: { hadJobs(.morning, on: $0) }, played: { wasPartDone(.morning, on: $0) })
        let days = bestRun(scheduled: { hadAnyJobs(on: $0) }, played: { wasWholeDayDone(on: $0) })
        let brave = data.braveTries.count
        let earned = starsEarned
        let packed = data.kitPacked.values.reduce(0) { $0 + $1.count }
        func make(_ id: String, _ icon: String, _ title: String, _ detail: String, _ value: Int, _ goal: Int) -> Trophy {
            Trophy(id: id, icon: icon, title: title, detail: detail, unlocked: value >= goal,
                   progress: min(1, Double(value) / Double(max(goal, 1))))
        }
        return [
            make("first-job", "⭐️", "First job", "Tick off your first job", jobs, 1),
            make("morning-3", "🔥", "Hat-trick", "3 great mornings, rest days allowed", mornings, 3),
            make("morning-5", "🌅", "Five alive", "5 great mornings, rest days allowed", mornings, 5),
            make("morning-10", "🚀", "Unstoppable", "10 great mornings, rest days allowed", mornings, 10),
            make("day-1", "🏅", "Full day", "Every job done in one day", days, 1),
            make("day-7", "🏆", "Full week", "Every job done on 7 days, rest days allowed", days, 7),
            make("brave-1", "🦁", "Brave heart", "Your first brave try", brave, 1),
            make("brave-5", "💪", "Super brave", "5 brave tries", brave, 5),
            make("jobs-50", "🎯", "Job machine", "50 jobs ticked off", jobs, 50),
            make("stars-100", "🌟", "Star collector", "Earn 100 stars", earned, 100),
            make("packed-10", "🎒", "Packed and ready", "Pack 10 kit items", packed, 10),
            make("stars-250", "👑", "Legend", "Earn 250 stars", earned, 250)
        ]
    }

    // MARK: Week in review

    struct WeekReview {
        var jobs: Int
        var stars: Int
        var fullDays: Int
        var bestDay: String?
        var braveTries: Int
        var morningStreak: Int
        var trophies: [Trophy]
    }

    var weekReview: WeekReview {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: -$0, to: today) }
        let keys = days.map { DateKey.key(for: $0) }
        let jobsByDay = keys.map { data.tilesDone[$0]?.count ?? 0 }
        let best = zip(keys, jobsByDay).max { $0.1 < $1.1 }
        let weekStart = days.last ?? today
        let stars = data.starEvents.filter { $0.amount > 0 && $0.date >= weekStart && !($0.key?.hasPrefix("refund-") ?? false) }
            .reduce(0) { $0 + $1.amount }
        return WeekReview(
            jobs: jobsByDay.reduce(0, +),
            stars: stars,
            fullDays: days.filter { wasWholeDayDone(on: $0) }.count,
            bestDay: (best?.1 ?? 0) > 0 ? best.map { DateKey.dayName(for: $0.0) } : nil,
            braveTries: data.braveTries.filter { $0.date >= weekStart }.count,
            morningStreak: morningStreak,
            trophies: trophies.filter(\.unlocked)
        )
    }

    /// The week, as words to read out.
    func weekReviewSpeech() -> String {
        let w = weekReview
        let name = data.settings.spokenName
        var lines = ["Here's your week, \(name)!"]
        lines.append(w.jobs == 1 ? "You ticked off 1 job." : "You ticked off \(w.jobs) jobs.")
        lines.append(w.stars == 1 ? "You earned 1 star." : "You earned \(w.stars) stars.")
        if w.fullDays > 0 { lines.append(w.fullDays == 1 ? "You finished every job on 1 day." : "You finished every job on \(w.fullDays) days.") }
        if let best = w.bestDay { lines.append("Your best day was \(best).") }
        if w.braveTries > 0 { lines.append(w.braveTries == 1 ? "You were brave once." : "You were brave \(w.braveTries) times.") }
        if w.morningStreak >= 2 { lines.append("That's \(w.morningStreak) great mornings and counting!") }
        lines.append("What a week. Let's go again!")
        return lines.joined(separator: " ")
    }
}
