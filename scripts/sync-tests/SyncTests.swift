import Foundation

// Sync audit tests: two devices (the family iPad and a parent's phone) each hold a
// copy of a child's board, and SyncMerge.merge joins them, exactly as CloudSync does
// when it pulls, and when iCloud refuses a save because another device saved first.
//
// Each test is a story the family could live through. A FAIL means the family would
// see the problem described. These tests prove gaps; they don't fix anything.
//
// Built and run on an iPad simulator by .github/workflows/sync-tests.yml, with every
// app file except LittleMissionsApp.swift (this file has the @main instead).

@main
struct SyncAudit {
    static var failures = 0
    static var passes = 0

    static func check(_ ok: Bool, _ name: String, _ detail: String) {
        if ok { passes += 1; print("PASS  \(name)") } else { failures += 1; print("GAP   \(name): \(detail)") }
    }

    static let t0 = Date(timeIntervalSince1970: 1_798_000_000)
    static func at(_ seconds: Double) -> Date { t0.addingTimeInterval(seconds) }

    /// Both devices start from the same synced board.
    static func twin() -> (iPad: AppData, phone: AppData) {
        var d = SampleData.makeAppData()
        d.settings.childName = "Test"
        d.lastEdit = at(0)
        return (d, d)
    }

    /// What every device ends up with after both copies have met (either order).
    static func bothWays(_ a: AppData, _ b: AppData) -> (AppData, AppData) {
        (SyncMerge.merge(local: a, remote: b), SyncMerge.merge(local: b, remote: a))
    }

    // MARK: Taking something back

    /// Jackson ticks "Brush teeth" by mistake and unticks it straight away on the iPad.
    /// The phone had already picked up the tick. Next sync, the tick comes back.
    static func untickComesBack() {
        var (iPad, phone) = twin()
        let tile = iPad.tiles[0]
        let key = "2027-01-04"
        iPad.tilesDone[key] = [tile.id]          // ticked, synced to the phone
        phone.tilesDone[key] = [tile.id]
        iPad.tilesDone[key] = []                 // MissionStore.setTile(done: false) removes it
        let (onIPad, onPhone) = bothWays(iPad, phone)
        let back = (onIPad.tilesDone[key] ?? []).contains(tile.id) || (onPhone.tilesDone[key] ?? []).contains(tile.id)
        check(!back, "untick stays unticked", "the untick is undone by the phone's older copy (tilesDone is always combined)")
    }

    /// His sister unticks a paid job (her pay is taken back), but the phone's copy still has the pay.
    static func teenPayUntickComesBack() {
        var (iPad, phone) = twin()
        let pay = MoneyEvent(date: at(10), reason: "Empty dishwasher", cents: 200, key: "2027-01-04-pay-x")
        iPad.moneyEvents = [pay]
        phone.moneyEvents = [pay]
        iPad.moneyEvents.removeAll { $0.key == pay.key }   // Teen.removeMoney
        let (onIPad, _) = bothWays(iPad, phone)
        check(onIPad.moneyEvents.isEmpty, "taken-back pay stays gone", "the $2 comes back from the phone (moneyEvents are always combined)")
    }

    /// A parent taps "Start again" on what's owed (moneyPaid emptied) on the phone.
    static func restartMoneyComesBack() {
        var (iPad, phone) = twin()
        let paid = MoneyPayment(date: at(5), cents: 1500)
        iPad.moneyPaid = [paid]
        phone.moneyPaid = [paid]
        phone.moneyPaid = []                      // MissionStore.restartMoney (a real edit)
        phone.moneyStart = at(100)
        phone.lastEdit = at(100)
        let (_, onPhone) = bothWays(iPad, phone)
        check(onPhone.moneyPaid.isEmpty, "restarting money stays restarted", "the old $15 payment comes back from the iPad's copy")
    }

    /// A plan item marked done by mistake, then undone.
    static func planUndoneComesBack() {
        var (iPad, phone) = twin()
        let key = "2027-01-04"
        let item = PlanItem(kind: .activity, title: "Reading", icon: "📚", minuteOfDay: 16 * 60)
        var plan = DayPlan(dateKey: key, items: [item])
        plan.items[0].isDone = true
        iPad.days[key] = plan
        phone.days[key] = plan
        iPad.days[key]?.items[0].isDone = false
        let (onIPad, _) = bothWays(iPad, phone)
        check(onIPad.days[key]?.items.first?.isDone == false, "undone plan item stays undone", "it shows done again (done on either device always wins)")
    }

    /// Packing list: a bag item unticked comes back ticked.
    static func unpackComesBack() {
        var (iPad, phone) = twin()
        let key = "2027-01-04"
        iPad.kitPacked[key] = ["list:0"]
        phone.kitPacked[key] = ["list:0"]
        iPad.kitPacked[key] = []
        let (onIPad, _) = bothWays(iPad, phone)
        check((onIPad.kitPacked[key] ?? []).isEmpty, "unpacked bag item stays unpacked", "it comes back ticked from the phone")
    }

    // MARK: Two changes at once

    /// At 4:00:00 Dad adds tonight's cricket game on his phone. At 4:00:30, before the iPad
    /// has fetched that, Jackson changes his player's outfit on the iPad (a real edit).
    /// Whichever copy is newer wins everything that isn't a tick or a star.
    static func simultaneousEditsLoseOne() {
        var (iPad, phone) = twin()
        let game = PlannerEvent(dateKey: "2027-01-04", title: "Cricket game")
        phone.events.append(game)
        phone.lastEdit = at(60)
        iPad.settings.wardrobeUsesStars.toggle()   // stands in for an outfit or any settings change
        iPad.rewards.append(Reward(title: "Ice cream", icon: "🍦", cost: 10))
        iPad.lastEdit = at(90)
        // iPad saves first. The phone's save is refused, so the phone merges and saves again.
        let onPhone = SyncMerge.merge(local: phone, remote: iPad)
        let onIPad = SyncMerge.merge(local: iPad, remote: onPhone)
        let gameKept = onPhone.events.contains { $0.id == game.id } && onIPad.events.contains { $0.id == game.id }
        check(gameKept, "phone and iPad edits made close together both survive",
              "Dad's cricket game disappears from both devices because the iPad edit was 30 seconds newer")
    }

    /// Mum and Dad both edit on their phones within a minute: Mum adds a job, Dad a reward.
    static func twoParentsAtOnce() {
        var (mum, dad) = twin()
        mum.tiles.append(RoutineTile(title: "Feed the dog", icon: "🐶", part: .afterSchool))
        mum.lastEdit = at(10)
        dad.rewards.append(Reward(title: "Movie night", icon: "🎬", cost: 20))
        dad.lastEdit = at(20)
        let (a, b) = bothWays(mum, dad)
        let jobKept = a.tiles.contains { $0.title == "Feed the dog" } && b.tiles.contains { $0.title == "Feed the dog" }
        check(jobKept, "two parents editing at once both keep their change", "Mum's new job is lost because Dad's edit came 10 seconds later")
    }

    /// The phone's clock runs 3 minutes slow. Dad edits the job list AFTER the iPad edit,
    /// but his copy is stamped earlier, so his change loses.
    static func clockSkew() {
        var (iPad, phone) = twin()
        iPad.rewards.append(Reward(title: "Park trip", icon: "🛝", cost: 15))
        iPad.lastEdit = at(100)                   // real time 100 s
        phone.tiles.append(RoutineTile(title: "Water plants", icon: "🪴", part: .morning))
        phone.lastEdit = at(130 - 180)            // real time 130 s, clock 3 min slow
        let merged = SyncMerge.merge(local: SyncMerge.merge(local: phone, remote: iPad), remote: iPad)
        check(merged.tiles.contains { $0.title == "Water plants" }, "a later edit wins even when a clock is off",
              "the phone's later job is lost because its clock is slow")
    }

    /// Both copies carry the same edit time but different plans for today (the iPad's own
    /// automatic replan doesn't move the edit time). Each device keeps its own plan for ever.
    static func sameEditTimeNeverConverges() {
        var (iPad, phone) = twin()
        let key = "2027-01-01"
        let dinner = PlanItem(kind: .activity, title: "Dinner", icon: "🍝", minuteOfDay: 17 * 60 + 45)
        iPad.days[key] = DayPlan(dateKey: key, items: [dinner], source: "holiday")
        var cricket = PlanItem(kind: .activity, title: "Cricket", icon: "🏏", minuteOfDay: 18 * 60 + 15)
        cricket.isChange = true
        cricket.changeNote = "A trip to the Cricket"
        phone.days[key] = DayPlan(dateKey: key, items: [dinner, cricket], source: "holiday")
        iPad.lastEdit = at(500)
        phone.lastEdit = at(500)
        let (onIPad, onPhone) = bothWays(iPad, phone)
        let same = onIPad.days[key] == onPhone.days[key]
        let hasCricket = onIPad.days[key]?.items.contains { $0.title == "Cricket" } == true
        check(same && hasCricket, "phone and iPad end up with the same day plan",
              "the phone keeps Cricket and the iPad never gets it, because a tie keeps each device's own copy")
    }

    /// Ticks, stars and swaps made on the iPad are never lost to a parent's edit (the 281 fix).
    static func ticksSurviveParentEdit() {
        var (iPad, phone) = twin()
        let tile = iPad.tiles[0]
        iPad.tilesDone["2027-01-04"] = [tile.id]
        iPad.starEvents.append(StarEvent(date: at(30), reason: "You did it", amount: 1))
        phone.events.append(PlannerEvent(dateKey: "2027-01-04", title: "Swimming"))
        phone.lastEdit = at(40)
        let (a, b) = bothWays(iPad, phone)
        let ok = [a, b].allSatisfy { $0.tilesDone["2027-01-04"]?.contains(tile.id) == true && $0.starEvents.count == iPad.starEvents.count && $0.events.contains { $0.title == "Swimming" } }
        check(ok, "iPad ticks and stars survive a parent's edit", "a tick or star was lost")
    }

    /// A holiday marked on the phone reaches the iPad when nothing else changed there.
    static func holidayReachesIPad() {
        var (iPad, phone) = twin()
        phone.events.append(PlannerEvent(dateKey: "2027-01-05", title: "Holiday", icon: "🏖️"))
        phone.lastEdit = at(50)
        iPad.tilesDone["2027-01-04"] = [iPad.tiles[0].id]
        let onIPad = SyncMerge.merge(local: iPad, remote: phone)
        check(onIPad.events.contains { $0.title == "Holiday" }, "a phone change reaches the iPad when the iPad only ticked", "lost")
    }

    // MARK: Size

    /// One iCloud record can hold 1 MB. The whole board travels as one record, and some parts
    /// never get trimmed. A busy but normal year: 12 jobs a day, about 15 stars, 2 feelings,
    /// a cheer, a proof photo tag most days, and a swap twice a week.
    static func sizeOverTime() {
        var d = SampleData.makeAppData()
        let tiles = (0..<12).map { RoutineTile(title: "Job \($0) with a normal name", icon: "⭐", part: DayPart.allCases[$0 % DayPart.allCases.count]) }
        d.tiles = tiles
        var sizes: [(Int, Int)] = []
        for dayIndex in 1...730 {
            let date = at(Double(dayIndex) * 86_400)
            let key = DateKey.key(for: date)
            d.tilesDone[key] = tiles.map(\.id)
            for (i, t) in tiles.enumerated() {
                d.starEvents.append(StarEvent(date: date, reason: "You did \(t.title)", amount: 1, key: "\(key)-tile-\(t.id)"))
                if i < 3 { d.starEvents.append(StarEvent(date: date, reason: "Golden point bonus", amount: 1, key: "\(key)-gp-\(i)")) }
            }
            d.feelingChecks.append(FeelingCheck(date: date, feeling: .happy))
            d.feelingChecks.append(FeelingCheck(date: date, feeling: .tired))
            d.cheers.append(CheerNote(from: "Dad", text: "Great work today mate", date: date))
            d.tileProofs[key] = [tiles[0].id.uuidString: UUID().uuidString]
            if dayIndex % 3 == 0 {
                d.claims.append(RewardClaim(rewardID: UUID(), title: "Extra screen time", icon: "📺", cost: 10, date: date))
            }
            // Day plans are trimmed to 60 days, like MissionStore.ensureUpcomingPlans.
            d.days[key] = DayPlan(dateKey: key, items: (0..<10).map { PlanItem(kind: .activity, title: "Plan item \($0)", icon: "📌", minuteOfDay: 420 + $0 * 60) })
            let cutoff = DateKey.key(for: date.addingTimeInterval(-60 * 86_400))
            d.days = d.days.filter { $0.key >= cutoff }
            if [30, 91, 182, 365, 730].contains(dayIndex) {
                let bytes = (try? JSONEncoder.app.encode(SyncMerge.shareable(d)).count) ?? 0
                sizes.append((dayIndex, bytes))
            }
        }
        for (day, bytes) in sizes { print("      board after \(day) days: \(bytes / 1024) KB") }
        let year = sizes.first { $0.0 == 365 }?.1 ?? 0
        let two = sizes.last?.1 ?? 0
        check(two < 1_000_000, "board stays under iCloud's 1 MB record limit for 2 years",
              "about \(year / 1024) KB after a year and \(two / 1024) KB after two; saves fail once it passes 1 MB")
    }

    static func main() {
        print("Little Missions sync audit")
        untickComesBack()
        teenPayUntickComesBack()
        restartMoneyComesBack()
        planUndoneComesBack()
        unpackComesBack()
        simultaneousEditsLoseOne()
        twoParentsAtOnce()
        clockSkew()
        sameEditTimeNeverConverges()
        ticksSurviveParentEdit()
        holidayReachesIPad()
        sizeOverTime()
        print("\(passes) passed, \(failures) gaps found")
        // Always exit 0: this is an audit that reports gaps, not a gate.
    }
}
