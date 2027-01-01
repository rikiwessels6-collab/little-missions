import Foundation

// Sync tests: two or three devices (the family iPad and parents' phones) each hold a
// copy of a child's board, and SyncMerge.merge joins them, exactly as CloudSync does
// when it fetches, and when iCloud refuses a save because another device saved first.
//
// Each test is a story the family could live through. Every change is noted the way
// MissionStore.change notes it (SyncMerge.recordChanges), so the stories run the app's
// real code. A GAP line means the family would see the problem described.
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

    /// A change made on a device, noted the way MissionStore.change notes it.
    /// `real` is false for the child's ticks and stars (they don't move the board's edit time).
    static func edit(_ d: inout AppData, at seconds: Double, real: Bool = true, _ body: (inout AppData) -> Void) {
        let before = d
        body(&d)
        SyncMerge.recordChanges(from: before, to: &d, at: at(seconds))
        if real { d.lastEdit = at(seconds) }
    }

    /// What every device ends up with after both copies have met (either order).
    static func bothWays(_ a: AppData, _ b: AppData) -> (AppData, AppData) {
        (SyncMerge.merge(local: a, remote: b), SyncMerge.merge(local: b, remote: a))
    }

    /// The parts every device should agree on (device-only settings left out).
    static func shared(_ d: AppData) -> Data {
        var copy = SyncMerge.shareable(d)
        copy.stamps = [:]
        copy.settings.effects = .full
        copy.settings.soundsOn = true
        copy.settings.hapticsOn = true
        copy.settings.celebrationStyle = .stars
        copy.settings.seenLevelStars = 0
        copy.settings.seenSeasonLevel = ""
        copy.settings.readAloudOn = true
        copy.settings.alarmOn = false
        copy.settings.faceIDLock = false
        let e = JSONEncoder.app
        e.outputFormatting = [.sortedKeys]
        return (try? e.encode(copy)) ?? Data()
    }

    // MARK: Taking something back

    /// Jackson ticks "Brush teeth" by mistake and unticks it straight away on the iPad.
    /// The phone had already picked up the tick.
    static func untickStays() {
        var (iPad, phone) = twin()
        let tile = iPad.tiles[0]
        let key = "2027-01-04"
        edit(&iPad, at: 10, real: false) { $0.tilesDone[key] = [tile.id] }
        phone = SyncMerge.merge(local: phone, remote: iPad)          // the phone has the tick
        edit(&iPad, at: 20, real: false) { $0.tilesDone[key] = [] }  // MissionStore.setTile(done: false)
        let (onIPad, onPhone) = bothWays(iPad, phone)
        let back = (onIPad.tilesDone[key] ?? []).contains(tile.id) || (onPhone.tilesDone[key] ?? []).contains(tile.id)
        check(!back, "untick stays unticked", "the untick is undone by the phone's older copy")
    }

    /// His sister unticks a paid job (her pay is taken back), but the phone's copy still has the pay.
    static func teenPayUntickStays() {
        var (iPad, phone) = twin()
        let pay = MoneyEvent(date: at(10), reason: "Empty dishwasher", cents: 200, key: "2027-01-04-pay-x")
        edit(&iPad, at: 10, real: false) { $0.moneyEvents = [pay] }
        phone = SyncMerge.merge(local: phone, remote: iPad)
        edit(&iPad, at: 20, real: false) { $0.moneyEvents.removeAll { $0.key == pay.key } }   // Teen.removeMoney
        let (onIPad, onPhone) = bothWays(iPad, phone)
        check(onIPad.moneyEvents.isEmpty && onPhone.moneyEvents.isEmpty, "taken-back pay stays gone", "the $2 comes back from the phone")
    }

    /// A parent taps "Start again" on what's owed (moneyPaid emptied) on the phone.
    static func restartMoneyStays() {
        var (iPad, phone) = twin()
        let paid = MoneyPayment(date: at(5), cents: 1500)
        edit(&iPad, at: 5) { $0.moneyPaid = [paid] }
        phone = SyncMerge.merge(local: phone, remote: iPad)
        edit(&phone, at: 100) { $0.moneyPaid = []; $0.moneyStart = at(100) }   // MissionStore.restartMoney
        let (onIPad, onPhone) = bothWays(iPad, phone)
        check(onPhone.moneyPaid.isEmpty && onIPad.moneyPaid.isEmpty, "restarting money stays restarted", "the old $15 payment comes back")
    }

    /// A plan item marked done by mistake, then undone.
    static func planUndoneStays() {
        var (iPad, phone) = twin()
        let key = "2027-01-04"
        let item = PlanItem(kind: .activity, title: "Reading", icon: "📚", minuteOfDay: 16 * 60)
        edit(&iPad, at: 5, real: false) { $0.days[key] = DayPlan(dateKey: key, items: [item]) }
        edit(&iPad, at: 10, real: false) { $0.days[key]?.items[0].isDone = true }
        phone = SyncMerge.merge(local: phone, remote: iPad)
        edit(&iPad, at: 20, real: false) { $0.days[key]?.items[0].isDone = false }
        let (onIPad, onPhone) = bothWays(iPad, phone)
        check(onIPad.days[key]?.items.first?.isDone == false && onPhone.days[key]?.items.first?.isDone == false,
              "undone plan item stays undone", "it shows done again")
    }

    /// Packing list: a bag item unticked comes back ticked.
    static func unpackStays() {
        var (iPad, phone) = twin()
        let key = "2027-01-04"
        edit(&iPad, at: 5, real: false) { $0.kitPacked[key] = ["list:0"] }
        phone = SyncMerge.merge(local: phone, remote: iPad)
        edit(&iPad, at: 10, real: false) { $0.kitPacked[key] = [] }
        let (onIPad, _) = bothWays(iPad, phone)
        check((onIPad.kitPacked[key] ?? []).isEmpty, "unpacked bag item stays unpacked", "it comes back ticked from the phone")
    }

    /// A job deleted on the phone doesn't come back from the iPad's older copy.
    static func deletedJobStaysDeleted() {
        var (iPad, phone) = twin()
        let tile = phone.tiles[1]
        edit(&phone, at: 30) { $0.tiles.removeAll { $0.id == tile.id } }
        edit(&iPad, at: 40, real: false) { $0.starEvents.append(StarEvent(date: at(40), reason: "Tick", amount: 1)) }
        let (onIPad, onPhone) = bothWays(iPad, phone)
        check(!onIPad.tiles.contains { $0.id == tile.id } && !onPhone.tiles.contains { $0.id == tile.id },
              "a deleted job stays deleted", "the job comes back")
    }

    // MARK: Two changes at once

    /// At 4:00:00 Dad adds tonight's cricket game on his phone. At 4:00:30, before the iPad
    /// has fetched that, Jackson changes his player's outfit on the iPad and a reward is added.
    static func simultaneousEditsBothSurvive() {
        var (iPad, phone) = twin()
        let game = PlannerEvent(dateKey: "2027-01-04", title: "Cricket game")
        edit(&phone, at: 60) { $0.events.append(game) }
        edit(&iPad, at: 90) {
            $0.settings.wardrobeUsesStars.toggle()
            $0.rewards.append(Reward(title: "Ice cream", icon: "🍦", cost: 10))
        }
        // iPad saves first. The phone's save is refused, so the phone merges and saves again.
        let onPhone = SyncMerge.merge(local: phone, remote: iPad)
        let onIPad = SyncMerge.merge(local: iPad, remote: onPhone)
        let ok = [onPhone, onIPad].allSatisfy { d in
            d.events.contains { $0.id == game.id } && d.rewards.contains { $0.title == "Ice cream" } && d.settings.wardrobeUsesStars != twin().iPad.settings.wardrobeUsesStars
        }
        check(ok, "phone and iPad edits made close together both survive", "one device's change disappeared")
    }

    /// Mum and Dad both edit on their phones within a minute: Mum adds a job, Dad a reward.
    static func twoParentsAtOnce() {
        var (mum, dad) = twin()
        edit(&mum, at: 10) { $0.tiles.append(RoutineTile(title: "Feed the dog", icon: "🐶", part: .afterSchool)) }
        edit(&dad, at: 20) { $0.rewards.append(Reward(title: "Movie night", icon: "🎬", cost: 20)) }
        let (a, b) = bothWays(mum, dad)
        let ok = [a, b].allSatisfy { d in d.tiles.contains { $0.title == "Feed the dog" } && d.rewards.contains { $0.title == "Movie night" } }
        check(ok, "two parents editing at once both keep their change", "one parent's change was lost")
    }

    /// Both change the same job: the later change wins on every device.
    static func sameThingLaterWins() {
        var (iPad, phone) = twin()
        let id = iPad.tiles[0].id
        edit(&iPad, at: 10) { d in if let i = d.tiles.firstIndex(where: { $0.id == id }) { d.tiles[i].title = "Teeth (iPad)" } }
        edit(&phone, at: 20) { d in if let i = d.tiles.firstIndex(where: { $0.id == id }) { d.tiles[i].title = "Teeth (phone)" } }
        let (a, b) = bothWays(iPad, phone)
        let ok = [a, b].allSatisfy { $0.tiles.first { $0.id == id }?.title == "Teeth (phone)" }
        check(ok, "the later change to the same job wins everywhere", "devices disagree or the earlier change won")
    }

    /// The phone's clock runs 3 minutes slow, and it edits a different job than the iPad.
    static func clockSkew() {
        var (iPad, phone) = twin()
        edit(&iPad, at: 100) { $0.rewards.append(Reward(title: "Park trip", icon: "🛝", cost: 15)) }
        edit(&phone, at: 130 - 180) { $0.tiles.append(RoutineTile(title: "Water plants", icon: "🪴", part: .morning)) }
        let merged = SyncMerge.merge(local: SyncMerge.merge(local: phone, remote: iPad), remote: iPad)
        check(merged.tiles.contains { $0.title == "Water plants" } && merged.rewards.contains { $0.title == "Park trip" },
              "a slow clock doesn't lose a change", "the phone's job is lost because its clock is slow")
    }

    /// After a device has seen a change, its own later change wins, even with a slow clock.
    static func slowClockAfterSeeing() {
        var (iPad, phone) = twin()
        let id = iPad.tiles[0].id
        edit(&iPad, at: 100) { d in if let i = d.tiles.firstIndex(where: { $0.id == id }) { d.tiles[i].title = "iPad name" } }
        phone = SyncMerge.merge(local: phone, remote: iPad)
        edit(&phone, at: 100 - 300) { d in if let i = d.tiles.firstIndex(where: { $0.id == id }) { d.tiles[i].title = "Phone name" } }
        let (a, b) = bothWays(iPad, phone)
        check(a.tiles.first { $0.id == id }?.title == "Phone name" && b.tiles.first { $0.id == id }?.title == "Phone name",
              "a change made after seeing another wins, even with a slow clock", "the older change won")
    }

    /// Both copies carry the same edit time but different plans for today (the Cricket case,
    /// on boards saved by the old version with no change times).
    static func sameEditTimeConverges() {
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
        let hasCricket = onIPad.days[key]?.items.contains { $0.title == "Cricket" && $0.changeNote == "A trip to the Cricket" } == true
        check(shared(onIPad) == shared(onPhone) && hasCricket, "phone and iPad end up with the same day plan, with Cricket",
              "the devices keep different plans")
    }

    /// The old version's lost case: the iPad's copy is newer (it couldn't send), the phone added
    /// Cricket. With the new merge, anything only one copy has is kept.
    static func newerIPadKeepsPhoneItem() {
        var (iPad, phone) = twin()
        let key = "2027-01-01"
        var cricket = PlanItem(kind: .activity, title: "Cricket", icon: "🏏", minuteOfDay: 18 * 60 + 15)
        cricket.isChange = true
        edit(&phone, at: 100) { $0.days[key] = DayPlan(dateKey: key, items: [cricket], source: "holiday") }
        iPad.days[key] = DayPlan(dateKey: key, items: [], source: "holiday")
        edit(&iPad, at: 200) { $0.settings.wardrobeUsesStars.toggle() }
        let (onIPad, _) = bothWays(iPad, phone)
        check(onIPad.days[key]?.items.contains { $0.title == "Cricket" } == true, "a phone's new plan item reaches a newer iPad copy",
              "Cricket is dropped")
    }

    /// Ticks, stars and swaps made on the iPad are never lost to a parent's edit.
    static func ticksSurviveParentEdit() {
        var (iPad, phone) = twin()
        let tile = iPad.tiles[0]
        edit(&iPad, at: 30, real: false) {
            $0.tilesDone["2027-01-04"] = [tile.id]
            $0.starEvents.append(StarEvent(date: at(30), reason: "You did it", amount: 1))
        }
        edit(&phone, at: 40) { $0.events.append(PlannerEvent(dateKey: "2027-01-04", title: "Swimming")) }
        let (a, b) = bothWays(iPad, phone)
        let ok = [a, b].allSatisfy { $0.tilesDone["2027-01-04"]?.contains(tile.id) == true && $0.starEvents.count == iPad.starEvents.count && $0.events.contains { $0.title == "Swimming" } }
        check(ok, "iPad ticks and stars survive a parent's edit", "a tick or star was lost")
    }

    /// A child removed on one device stays removed when another device's copy arrives.
    static func removedChildStaysRemoved() {
        var (iPad, phone) = twin()
        edit(&phone, at: 50) { $0.settings.removedAt = at(50) }
        edit(&iPad, at: 60, real: false) { $0.starEvents.append(StarEvent(date: at(60), reason: "Tick", amount: 1)) }
        let (a, b) = bothWays(iPad, phone)
        check(a.settings.removedAt != nil && b.settings.removedAt != nil, "a removed child stays removed", "the child comes back")
    }

    /// Device-only settings (PIN, sounds, badge photo) are never taken from another device.
    static func deviceSettingsStay() {
        var (iPad, phone) = twin()
        iPad.settings.parentPIN = "1111"
        edit(&phone, at: 10) { $0.settings.soundsOn = false; $0.settings.childName = "Jackson" }
        let onIPad = SyncMerge.merge(local: iPad, remote: SyncMerge.shareable(phone))
        check(onIPad.settings.parentPIN == "1111" && onIPad.settings.soundsOn == true && onIPad.settings.childName == "Jackson",
              "each device keeps its own PIN and sounds, and shared settings still sync", "a device-only setting was copied or a shared one lost")
    }

    // MARK: Many devices, many changes

    /// Three devices make random changes and sync in random pairs. At the end, after everyone
    /// has synced, every device must hold exactly the same board.
    static func randomFamilyConverges() {
        var rng = SeededRandom(seed: 2027)
        var devices = [twin().iPad, twin().iPad, twin().iPad]
        var clock: Double = 0
        var converged = true
        for round in 0..<6 {
            for _ in 0..<60 {
                clock += Double(rng.next(upTo: 5))
                let who = rng.next(upTo: 3)
                let skew = Double(who) * -40   // each device's clock is a bit off
                let choice = rng.next(upTo: 7)
                let key = "2027-01-0\(1 + rng.next(upTo: 5))"
                edit(&devices[who], at: clock + skew, real: choice >= 3) { d in
                    switch choice {
                    case 0:
                        let tile = d.tiles[rng.next(upTo: d.tiles.count)]
                        var ids = d.tilesDone[key] ?? []
                        if ids.contains(tile.id) { ids.removeAll { $0 == tile.id } } else { ids.append(tile.id) }
                        d.tilesDone[key] = ids
                    case 1:
                        d.starEvents.append(StarEvent(date: at(clock), reason: "Star", amount: 1))
                    case 2:
                        if d.moneyEvents.isEmpty || rng.next(upTo: 2) == 0 {
                            d.moneyEvents.append(MoneyEvent(date: at(clock), reason: "Job", cents: 100, key: UUID().uuidString))
                        } else {
                            d.moneyEvents.removeLast()
                        }
                    case 3:
                        d.tiles.append(RoutineTile(title: "Job \(Int(clock))", icon: "⭐", part: .morning))
                    case 4:
                        if d.tiles.count > 3 { d.tiles.remove(at: rng.next(upTo: d.tiles.count)) }
                    case 5:
                        let i = rng.next(upTo: d.tiles.count)
                        d.tiles[i].title = "Renamed \(Int(clock))"
                    default:
                        d.events.append(PlannerEvent(dateKey: key, title: "Event \(Int(clock))"))
                    }
                }
                if rng.next(upTo: 3) == 0 {
                    let a = rng.next(upTo: 3), b = rng.next(upTo: 3)
                    if a != b { devices[a] = SyncMerge.merge(local: devices[a], remote: devices[b]) }
                }
            }
            // Everyone syncs through iCloud: each device merges the shared copy, twice round.
            for _ in 0..<2 {
                for i in 0..<3 {
                    for j in 0..<3 where i != j { devices[i] = SyncMerge.merge(local: devices[i], remote: devices[j]) }
                }
            }
            let first = shared(devices[0])
            if !devices.allSatisfy({ shared($0) == first }) {
                converged = false
                print("      round \(round): devices differ")
            }
        }
        check(converged, "three devices making random changes always end up the same", "devices kept different boards")
    }

    // MARK: Size

    /// One iCloud record can hold 1 MB. A busy but normal year: 12 jobs a day, about 15 stars,
    /// 2 feelings, a cheer, a proof photo most days, and a swap every few days, with every
    /// change noted (the change times are part of the board too).
    static func sizeOverTime() {
        var d = SampleData.makeAppData()
        let tiles = (0..<12).map { RoutineTile(title: "Job \($0) with a normal name", icon: "⭐", part: DayPart.allCases[$0 % DayPart.allCases.count]) }
        d.tiles = tiles
        var sizes: [(Int, Int, Int)] = []
        for dayIndex in 1...730 {
            let date = at(Double(dayIndex) * 86_400)
            let key = DateKey.key(for: date)
            edit(&d, at: Double(dayIndex) * 86_400, real: false) { d in
                d.tilesDone[key] = tiles.map(\.id)
                for (i, t) in tiles.enumerated() {
                    d.starEvents.append(StarEvent(date: date, reason: "You did \(t.title)", amount: 1, key: "\(key)-tile-\(t.id)"))
                    if i < 3 { d.starEvents.append(StarEvent(date: date, reason: "Golden point bonus", amount: 1, key: "\(key)-gp-\(i)")) }
                }
                d.feelingChecks.append(FeelingCheck(date: date, feeling: .happy))
                d.feelingChecks.append(FeelingCheck(date: date, feeling: .tired))
                var cheer = CheerNote(from: "Dad", text: "Great work today mate", date: date)
                cheer.seen = true
                d.cheers.append(cheer)
                d.tileProofs[key] = [tiles[0].id.uuidString: UUID().uuidString]
                if dayIndex % 3 == 0 {
                    d.claims.append(RewardClaim(rewardID: UUID(), title: "Extra screen time", icon: "📺", cost: 10, date: date))
                }
            }
            // Day plans (made by the app, trimmed to 60 days) and old history, like MissionStore.
            d.days[key] = DayPlan(dateKey: key, items: (0..<10).map { PlanItem(kind: .activity, title: "Plan item \($0)", icon: "📌", minuteOfDay: 420 + $0 * 60) })
            let cutoff = DateKey.key(for: date.addingTimeInterval(-60 * 86_400))
            d.days = d.days.filter { $0.key >= cutoff }
            d = MissionStore.trimmingOldHistory(d, now: date)
            if [30, 91, 182, 365, 730].contains(dayIndex) {
                let raw = (try? JSONEncoder.app.encode(SyncMerge.shareable(d)).count) ?? 0
                let sent = (try? SyncMerge.payload(d).count) ?? 0
                sizes.append((dayIndex, raw, sent))
            }
        }
        for (day, raw, sent) in sizes { print("      board after \(day) days: \(raw / 1024) KB, sent to iCloud as \(sent / 1024) KB") }
        let two = sizes.last?.2 ?? 0
        let readBack = (try? SyncMerge.board(fromPayload: SyncMerge.payload(d))) == SyncMerge.shareable(d)
        check(two < 700_000 && readBack, "board stays well under iCloud's 1 MB record limit for 2 years",
              "\(two / 1024) KB sent after two years (read back the same: \(readBack))")
    }

    static func main() {
        print("Little Missions sync tests")
        untickStays()
        teenPayUntickStays()
        restartMoneyStays()
        planUndoneStays()
        unpackStays()
        deletedJobStaysDeleted()
        simultaneousEditsBothSurvive()
        twoParentsAtOnce()
        sameThingLaterWins()
        clockSkew()
        slowClockAfterSeeing()
        sameEditTimeConverges()
        newerIPadKeepsPhoneItem()
        ticksSurviveParentEdit()
        removedChildStaysRemoved()
        deviceSettingsStay()
        randomFamilyConverges()
        sizeOverTime()
        print("\(passes) passed, \(failures) gaps found")
        exit(failures == 0 ? 0 : 1)
    }
}

/// The same "random" changes on every run.
struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next(upTo n: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 33) % UInt64(max(n, 1)))
    }
}
