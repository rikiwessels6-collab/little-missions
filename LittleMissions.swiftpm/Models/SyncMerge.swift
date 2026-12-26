import Foundation

/// Joins this device's data with another device's copy.
///
/// The copy edited most recently wins for plans, jobs, missions and rewards.
/// Things that only ever get added (ticks, stars, brave tries) are combined,
/// so a tick on the iPad is never lost when a parent edits at the same time.
/// Settings that belong to one device (sounds, colours, PIN, badge photo) stay
/// as they are on this device.
enum SyncMerge {
    static func merge(local: AppData, remote: AppData) -> AppData {
        let localIsNewer = local.lastEdit >= remote.lastEdit
        var result = localIsNewer ? local : remote
        let other = localIsNewer ? remote : local

        // Ticks on the job board: combine both.
        for (key, ids) in other.tilesDone {
            let mine = result.tilesDone[key] ?? []
            result.tilesDone[key] = mine + ids.filter { !mine.contains($0) }
        }

        // Plan items done on either device stay done.
        for (key, otherPlan) in other.days {
            guard var plan = result.days[key] else {
                result.days[key] = otherPlan
                continue
            }
            for item in otherPlan.items where item.isDone {
                if let index = plan.items.firstIndex(where: { $0.id == item.id }), !plan.items[index].isDone {
                    plan.items[index].isDone = true
                    plan.items[index].doneAt = item.doneAt
                }
            }
            result.days[key] = plan
        }

        // Packing ticks and photo proofs: combine.
        for (key, items) in other.kitPacked {
            let mine = result.kitPacked[key] ?? []
            result.kitPacked[key] = mine + items.filter { !mine.contains($0) }
        }
        for (key, proofs) in other.tileProofs {
            result.tileProofs[key, default: [:]].merge(proofs) { mine, _ in mine }
        }
        let moneyIDs = Set(result.moneyEvents.map(\.id))
        result.moneyEvents += other.moneyEvents.filter { !moneyIDs.contains($0.id) }
        let paidIDs = Set(result.moneyPaid.map(\.id))
        result.moneyPaid += other.moneyPaid.filter { !paidIDs.contains($0.id) }
        if result.moneyStart == nil { result.moneyStart = other.moneyStart }

        // Season: cards won and opened on either device, the best shootout, and season starts.
        for card in other.seasonCards {
            if let index = result.seasonCards.firstIndex(where: { $0.id == card.id }) {
                result.seasonCards[index].opened = result.seasonCards[index].opened || card.opened
            } else {
                result.seasonCards.append(card)
            }
        }
        result.shootoutBest = max(result.shootoutBest, other.shootoutBest)
        // Bounty jobs done on either device stay done.
        for (key, ids) in other.bountyDone {
            let mine = result.bountyDone[key] ?? []
            result.bountyDone[key] = mine + ids.filter { !mine.contains($0) }
        }
        // The goal jar handed over on either device stays handed over.
        if var jar = result.goalJar, let otherJar = other.goalJar, jar.startedAt == otherJar.startedAt,
           jar.givenAt == nil, let given = otherJar.givenAt {
            jar.givenAt = given
            result.goalJar = jar
        }

        // Stars: combine by id.
        let starIDs = Set(result.starEvents.map(\.id))
        result.starEvents += other.starEvents.filter { !starIDs.contains($0.id) }

        // Brave tries, feelings and facts: combine.
        let braveIDs = Set(result.braveTries.map(\.id))
        result.braveTries += other.braveTries.filter { !braveIDs.contains($0.id) }
        let feelingIDs = Set(result.feelingChecks.map(\.id))
        result.feelingChecks += other.feelingChecks.filter { !feelingIDs.contains($0.id) }
        result.unlockedFacts += other.unlockedFacts.filter { !result.unlockedFacts.contains($0) }

        // Reward swaps: combine, and given or refunded on either device stays so.
        for claim in other.claims {
            if let index = result.claims.firstIndex(where: { $0.id == claim.id }) {
                if claim.given && !result.claims[index].given {
                    result.claims[index].given = true
                    result.claims[index].givenAt = claim.givenAt
                }
                result.claims[index].refunded = result.claims[index].refunded || claim.refunded
                result.claims[index].approved = result.claims[index].approved || claim.approved
                result.claims[index].declined = result.claims[index].declined || claim.declined
            } else {
                result.claims.append(claim)
            }
        }

        // Cheers: combine, and a cheer seen on either device stays seen.
        for cheer in other.cheers {
            if let index = result.cheers.firstIndex(where: { $0.id == cheer.id }) {
                result.cheers[index].seen = result.cheers[index].seen || cheer.seen
            } else {
                result.cheers.append(cheer)
            }
        }

        // Keep this device's own settings.
        var settings = result.settings
        settings.parentPIN = local.settings.parentPIN
        settings.effects = local.settings.effects
        settings.soundsOn = local.settings.soundsOn
        settings.hapticsOn = local.settings.hapticsOn
        settings.badgePhotoID = local.settings.badgePhotoID
        settings.celebrationStyle = local.settings.celebrationStyle
        settings.seenLevelStars = local.settings.seenLevelStars
        settings.seenSeasonLevel = local.settings.seenSeasonLevel
        // The child's world: whichever device picked it most recently wins
        // (so a parent's guided setup reaches the iPad). Otherwise each device keeps its own.
        let world = remote.settings.themeSetAt > local.settings.themeSetAt ? remote.settings : local.settings
        settings.sport = world.sport
        settings.colorTheme = world.colorTheme
        settings.themeSetAt = world.themeSetAt
        settings.readAloudOn = local.settings.readAloudOn
        settings.holidayBoardSeeded = local.settings.holidayBoardSeeded || remote.settings.holidayBoardSeeded
        settings.weekendBoardSeeded = local.settings.weekendBoardSeeded || remote.settings.weekendBoardSeeded
        // The alarm only rings on the child's iPad, so each device keeps its own switch.
        settings.alarmOn = local.settings.alarmOn
        settings.faceIDLock = local.settings.faceIDLock
        result.settings = settings

        result.lastEdit = max(local.lastEdit, remote.lastEdit)
        return result
    }

    /// The copy that is sent to the family: photos stay on each device,
    /// and the parent PIN is never shared.
    static func shareable(_ data: AppData) -> AppData {
        var copy = data
        copy.settings.parentPIN = nil
        copy.settings.badgePhotoID = nil
        return copy
    }
}
