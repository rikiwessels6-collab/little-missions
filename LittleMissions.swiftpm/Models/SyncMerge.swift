import Foundation

/// Joins this device's copy of a child's board with another device's copy.
///
/// Every thing on the board (a job, a plan item, a reward, a tick, one setting…)
/// carries the time it was last changed or removed on any device (`AppData.stamps`).
/// When two copies meet, each thing is decided on its own: the newer change wins.
/// So two changes made at the same time to different things both survive, and
/// something taken back (an untick, a deleted job, pay taken back) stays taken back.
///
/// Things with no time yet (older boards, or changes the app makes by itself, like
/// making today's plan) fall back to the old rule: anything only one copy has is kept,
/// and when both differ the copy edited most recently wins. Ties are decided the
/// same way on every device, so all devices always end up with the same board.
///
/// Settings that belong to one device (sounds, PIN, badge photo…) stay as they are.
enum SyncMerge {

    // MARK: Shape of the board

    /// How each part of the board is joined.
    indirect enum Shape {
        /// One value, decided as a whole.
        case atom
        /// A record with named parts, each joined on its own (unknown parts use `other`).
        case fields([String: Shape], other: Shape)
        /// A dictionary whose keys are data (dates, weekdays…), each joined on its own.
        case map(Shape)
        /// A list of things with an "id", each joined on its own; the order is one value.
        case list
        /// A list of plain values (ids, numbers), where each value is there or not.
        case set
    }

    static let boardShape: Shape = .fields([
        "settings": .map(.atom),
        "missions": .list,
        "templates": .map(.list),
        "days": .map(.fields(["items": .list], other: .atom)),
        "starEvents": .list,
        "rewards": .list,
        "claims": .list,
        "tiles": .list,
        "dayBoards": .map(.atom),
        "events": .list,
        "tilesDone": .map(.set),
        "braveTries": .list,
        "feelingChecks": .list,
        "cheers": .list,
        "cheerSenders": .set,
        "unlockedFacts": .set,
        "kitLists": .list,
        "kitPacked": .map(.set),
        "tileProofs": .map(.map(.atom)),
        "moneyPaid": .list,
        "seasonStarts": .set,
        "seasonCards": .list,
        "bounties": .list,
        "bountyDone": .map(.set),
        "moneyEvents": .list,
    ], other: .atom)

    /// Parts that are never joined as data: the times themselves, and the board's edit time.
    static let skippedKeys: Set<String> = ["stamps", "lastEdit"]

    /// Settings that belong to each device and are never shared or stamped.
    static let deviceOnlySettings: Set<String> = [
        "parentPIN", "effects", "soundsOn", "hapticsOn", "badgePhotoID", "celebrationStyle",
        "seenLevelStars", "seenSeasonLevel", "readAloudOn", "alarmOn", "faceIDLock",
    ]

    /// Change times are kept this long, long enough for every device to have seen them.
    static let stampLifetime: TimeInterval = 21 * 86_400

    // MARK: Joining

    static func merge(local: AppData, remote: AppData) -> AppData {
        // Nothing to join: keep this copy, with both sets of times.
        var plainLocal = shareable(local), plainRemote = shareable(remote)
        plainLocal.stamps = [:]
        plainRemote.stamps = [:]
        restoreDeviceSettings(&plainRemote.settings, from: plainLocal.settings)
        plainRemote.lastEdit = plainLocal.lastEdit
        if plainLocal == plainRemote {
            var result = local
            result.lastEdit = max(local.lastEdit, remote.lastEdit)
            result.stamps = local.stamps.merging(remote.stamps, uniquingKeysWith: max)
            return result
        }
        guard let a = tree(local), let b = tree(remote) else {
            return local.lastEdit >= remote.lastEdit ? local : remote
        }
        let context = Context(local: local.stamps, remote: remote.stamps,
                              newer: local.lastEdit == remote.lastEdit ? nil : local.lastEdit > remote.lastEdit)
        let joined = context.node("", a, b, boardShape) as? [String: Any] ?? a
        var result = decode(joined) ?? (local.lastEdit >= remote.lastEdit ? local : remote)

        // Always the best of both.
        result.shootoutBest = max(local.shootoutBest, remote.shootoutBest)
        result.settings.holidayBoardSeeded = local.settings.holidayBoardSeeded || remote.settings.holidayBoardSeeded
        result.settings.weekendBoardSeeded = local.settings.weekendBoardSeeded || remote.settings.weekendBoardSeeded

        // Keep this device's own settings.
        restoreDeviceSettings(&result.settings, from: local.settings)

        result.lastEdit = max(local.lastEdit, remote.lastEdit)
        result.stamps = local.stamps.merging(remote.stamps, uniquingKeysWith: max)
        return result
    }

    private static func restoreDeviceSettings(_ settings: inout AppSettings, from local: AppSettings) {
        settings.parentPIN = local.parentPIN
        settings.effects = local.effects
        settings.soundsOn = local.soundsOn
        settings.hapticsOn = local.hapticsOn
        settings.badgePhotoID = local.badgePhotoID
        settings.celebrationStyle = local.celebrationStyle
        settings.seenLevelStars = local.seenLevelStars
        settings.seenSeasonLevel = local.seenSeasonLevel
        settings.readAloudOn = local.readAloudOn
        settings.alarmOn = local.alarmOn
        settings.faceIDLock = local.faceIDLock
    }

    private struct Context {
        let local: [String: Double]
        let remote: [String: Double]
        /// True when the local board was edited more recently, nil when both were edited at
        /// the same moment (then a fixed rule decides, the same on every device).
        let newer: Bool?
        /// The newest time anywhere at or under each path, for each side.
        let localMax: [String: Double]
        let remoteMax: [String: Double]

        init(local: [String: Double], remote: [String: Double], newer: Bool?) {
            self.local = local
            self.remote = remote
            self.newer = newer
            localMax = Self.subtreeMax(local)
            remoteMax = Self.subtreeMax(remote)
        }

        static func subtreeMax(_ stamps: [String: Double]) -> [String: Double] {
            var out: [String: Double] = [:]
            for (path, time) in stamps {
                var prefix = ""
                for part in path.split(separator: "/", omittingEmptySubsequences: false) {
                    prefix = prefix.isEmpty && part.isEmpty ? "" : prefix + "/" + String(part)
                    if prefix.isEmpty { continue }
                    out[prefix] = max(out[prefix] ?? 0, time)
                }
            }
            return out
        }

        func node(_ path: String, _ a: Any?, _ b: Any?, _ shape: Shape) -> Any? {
            switch shape {
            case .atom: return atom(path, a, b)
            case .fields(let known, let other):
                return container(path, a, b) { key in known[key] ?? other }
            case .map(let child):
                return container(path, a, b) { _ in child }
            case .list: return list(path, a, b)
            case .set: return set(path, a, b)
            }
        }

        /// One value: the newer change wins; with no times, keep what only one side has,
        /// and let the newer board decide a difference.
        func atom(_ path: String, _ a: Any?, _ b: Any?) -> Any? {
            if a == nil && b == nil { return nil }
            let ta = local[path], tb = remote[path]
            switch (ta, tb) {
            case let (x?, y?) where x != y: return x > y ? a : b
            case (_?, nil): return a
            case (nil, _?): return b
            default:
                guard let a else { return b }
                guard let b else { return a }
                if let na = a as? NSObject, let nb = b as? NSObject, na.isEqual(nb) { return a }
                let ca = canon(a), cb = canon(b)
                if ca == cb { return a }
                if ta == nil, let newer { return newer ? a : b }
                return ca > cb ? a : b  // a tie: the same pick on every device
            }
        }

        /// True when a side that lacks `path` removed it after every change the other side made there.
        func removed(_ path: String, byLocal: Bool) -> Bool {
            guard let gone = (byLocal ? local : remote)[path] else { return false }
            let otherNewest = (byLocal ? remoteMax : localMax)[path] ?? 0
            return gone >= otherNewest
        }

        func container(_ path: String, _ a: Any?, _ b: Any?, child: (String) -> Shape) -> Any? {
            if a == nil && b == nil { return nil }
            if a == nil && removed(path, byLocal: true) { return nil }
            if b == nil && removed(path, byLocal: false) { return nil }
            let da = a as? [String: Any] ?? [:]
            let db = b as? [String: Any] ?? [:]
            var out: [String: Any] = [:]
            for key in Set(da.keys).union(db.keys) {
                if path.isEmpty && SyncMerge.skippedKeys.contains(key) { continue }
                let childPath = path + "/" + escape(key)
                if let value = node(childPath, da[key], db[key], child(key)) { out[key] = value }
            }
            return out
        }

        func list(_ path: String, _ a: Any?, _ b: Any?) -> Any? {
            if a == nil && b == nil { return nil }
            if a == nil && removed(path, byLocal: true) { return nil }
            if b == nil && removed(path, byLocal: false) { return nil }
            let la = a as? [Any] ?? [], lb = b as? [Any] ?? []
            func ids(_ list: [Any]) -> [String]? {
                let out = list.compactMap { ($0 as? [String: Any])?["id"].map { "\($0)" } }
                return out.count == list.count ? out : nil
            }
            guard let ia = ids(la), let ib = ids(lb) else { return atom(path, a, b) }
            var ma: [String: Any] = [:], mb: [String: Any] = [:]
            for (id, item) in zip(ia, la) { ma[id] = item }
            for (id, item) in zip(ib, lb) { mb[id] = item }
            var kept: [String: Any] = [:]
            for id in Set(ia).union(ib) {
                if let item = atom(path + "/" + escape(id), ma[id], mb[id]) { kept[id] = item }
            }
            // The order of the newer side first, then anything only the other side has.
            let orderPath = path + "/@order"
            let localOrderWins: Bool = {
                switch (local[orderPath], remote[orderPath]) {
                case let (x?, y?) where x != y: return x > y
                case (_?, nil): return true
                case (nil, _?): return false
                case (nil, nil) where newer != nil: return newer!
                default: return ia.joined(separator: ",") >= ib.joined(separator: ",")
                }
            }()
            let (first, second) = localOrderWins ? (ia, ib) : (ib, ia)
            var seen = Set<String>()
            var out: [Any] = []
            for id in first + second where !seen.contains(id) {
                seen.insert(id)
                if let item = kept[id] { out.append(item) }
            }
            return out
        }

        func set(_ path: String, _ a: Any?, _ b: Any?) -> Any? {
            if a == nil && b == nil { return nil }
            if a == nil && removed(path, byLocal: true) { return nil }
            if b == nil && removed(path, byLocal: false) { return nil }
            var la = a as? [Any] ?? [], lb = b as? [Any] ?? []
            var ka = la.map(canon), kb = lb.map(canon)
            let localKeys = Set(ka), remoteKeys = Set(kb)
            // Either side's order first, picked the same way on every device.
            if ka.joined(separator: ",") < kb.joined(separator: ",") {
                swap(&la, &lb)
                swap(&ka, &kb)
            }
            var out: [Any] = []
            var seen = Set<String>()
            for (key, value) in zip(ka + kb, la + lb) where !seen.contains(key) {
                seen.insert(key)
                let inA: Any? = localKeys.contains(key) ? true : nil
                let inB: Any? = remoteKeys.contains(key) ? true : nil
                if atom(path + "/=" + escape(key), inA, inB) != nil { out.append(value) }
            }
            return out
        }
    }

    // MARK: Noting changes

    /// Notes the time of everything that differs between two versions of a board.
    /// Called for every change made on this device (not for copies from other devices).
    static func recordChanges(from old: AppData, to new: inout AppData, at now: Date = Date()) {
        // Never behind a time this board has already seen, so a change made after seeing
        // another device's change wins even if this device's clock is slow.
        let newest = new.stamps.values.max() ?? 0
        let time = max(now.timeIntervalSince1970, newest + 0.001)
        var stamps = new.stamps
        var changed: [String] = []
        // The big parts are compared directly (fast, even with a year of stars); the rest as JSON.
        let jsonKeys = diffTyped(old, new, into: &changed)
        if !jsonKeys.isEmpty, let a = tree(old, only: jsonKeys), let b = tree(new, only: jsonKeys) {
            diff("", a, b, boardShape, into: &changed)
        }
        for path in changed { stamps[path] = time }
        // Forget old times, so the board stays small.
        let cutoff = now.timeIntervalSince1970 - stampLifetime
        new.stamps = stamps.filter { $0.value >= cutoff }
    }

    private static func diff(_ path: String, _ a: Any?, _ b: Any?, _ shape: Shape, into changed: inout [String]) {
        if a == nil && b == nil { return }
        switch shape {
        case .atom:
            if a == nil || b == nil || canon(a!) != canon(b!) { changed.append(path) }
        case .fields, .map:
            guard let db = b as? [String: Any] else { changed.append(path); return }  // removed
            let da = a as? [String: Any] ?? [:]
            for key in Set(da.keys).union(db.keys) {
                if path.isEmpty && skippedKeys.contains(key) { continue }
                if path == "/settings" && deviceOnlySettings.contains(key) { continue }
                let child: Shape
                if case .fields(let known, let other) = shape { child = known[key] ?? other }
                else if case .map(let inner) = shape { child = inner }
                else { child = .atom }
                diff(path + "/" + escape(key), da[key], db[key], child, into: &changed)
            }
        case .list:
            guard let lb = b as? [Any] else { changed.append(path); return }
            let la = a as? [Any] ?? []
            func byID(_ list: [Any]) -> [(String, Any)]? {
                let out = list.compactMap { item -> (String, Any)? in
                    guard let id = (item as? [String: Any])?["id"] else { return nil }
                    return ("\(id)", item)
                }
                return out.count == list.count ? out : nil
            }
            guard let ea = byID(la), let eb = byID(lb) else {
                if canon(la) != canon(lb) { changed.append(path) }
                return
            }
            let ma = Dictionary(ea, uniquingKeysWith: { x, _ in x })
            let mb = Dictionary(eb, uniquingKeysWith: { x, _ in x })
            for id in Set(ma.keys).union(mb.keys) {
                let va = ma[id], vb = mb[id]
                if va == nil || vb == nil || canon(va!) != canon(vb!) { changed.append(path + "/" + escape(id)) }
            }
            let common = Set(ma.keys).intersection(mb.keys)
            if ea.map(\.0).filter(common.contains) != eb.map(\.0).filter(common.contains) {
                changed.append(path + "/@order")
            }
        case .set:
            guard let lb = b as? [Any] else { changed.append(path); return }
            let la = a as? [Any] ?? []
            let ka = Set(la.map(canon)), kb = Set(lb.map(canon))
            for key in ka.symmetricDifference(kb) { changed.append(path + "/=" + escape(key)) }
        }
    }

    /// Notes changes in the parts that grow (lists of things, ticks by date, day plans)
    /// without JSON. Returns the other changed parts, to be compared as JSON.
    private static func diffTyped(_ a: AppData, _ b: AppData, into changed: inout [String]) -> Set<String> {
        var rest = changedTopLevelKeys(a, b)
        func list<T: Identifiable & Equatable>(_ key: String, _ x: [T], _ y: [T]) {
            guard rest.remove(key) != nil else { return }
            diffList("/" + key, x, y, into: &changed)
        }
        list("missions", a.missions, b.missions)
        list("starEvents", a.starEvents, b.starEvents)
        list("rewards", a.rewards, b.rewards)
        list("claims", a.claims, b.claims)
        list("tiles", a.tiles, b.tiles)
        list("events", a.events, b.events)
        list("braveTries", a.braveTries, b.braveTries)
        list("feelingChecks", a.feelingChecks, b.feelingChecks)
        list("cheers", a.cheers, b.cheers)
        list("kitLists", a.kitLists, b.kitLists)
        list("moneyPaid", a.moneyPaid, b.moneyPaid)
        list("seasonCards", a.seasonCards, b.seasonCards)
        list("bounties", a.bounties, b.bounties)
        list("moneyEvents", a.moneyEvents, b.moneyEvents)
        func setMap(_ key: String, _ x: [String: [String]], _ y: [String: [String]]) {
            guard rest.remove(key) != nil else { return }
            for date in Set(x.keys).union(y.keys) where x[date] != y[date] {
                let path = "/" + key + "/" + escape(date)
                guard let after = y[date] else { changed.append(path); continue }
                let before = Set(x[date] ?? []), now = Set(after)
                for value in before.symmetricDifference(now) { changed.append(path + "/=" + escape("\"" + value + "\"")) }
            }
        }
        setMap("tilesDone", a.tilesDone.mapValues { $0.map(\.uuidString) }, b.tilesDone.mapValues { $0.map(\.uuidString) })
        setMap("bountyDone", a.bountyDone.mapValues { $0.map(\.uuidString) }, b.bountyDone.mapValues { $0.map(\.uuidString) })
        setMap("kitPacked", a.kitPacked, b.kitPacked)
        if rest.remove("tileProofs") != nil {
            for date in Set(a.tileProofs.keys).union(b.tileProofs.keys) where a.tileProofs[date] != b.tileProofs[date] {
                let path = "/tileProofs/" + escape(date)
                guard let after = b.tileProofs[date] else { changed.append(path); continue }
                let before = a.tileProofs[date] ?? [:]
                for tile in Set(before.keys).union(after.keys) where before[tile] != after[tile] {
                    changed.append(path + "/" + escape(tile))
                }
            }
        }
        if rest.remove("days") != nil {
            for date in Set(a.days.keys).union(b.days.keys) where a.days[date] != b.days[date] {
                let path = "/days/" + escape(date)
                guard let after = b.days[date] else { changed.append(path); continue }
                let before = a.days[date]
                if before?.dateKey != after.dateKey { changed.append(path + "/dateKey") }
                if before?.source != after.source { changed.append(path + "/source") }
                diffList(path + "/items", before?.items ?? [], after.items, into: &changed)
            }
        }
        if rest.remove("templates") != nil {
            for day in Set(a.templates.keys).union(b.templates.keys) where a.templates[day] != b.templates[day] {
                let path = "/templates/" + escape(day)
                guard let after = b.templates[day] else { changed.append(path); continue }
                diffList(path, a.templates[day] ?? [], after, into: &changed)
            }
        }
        return rest
    }

    private static func diffList<T: Identifiable & Equatable>(_ path: String, _ a: [T], _ b: [T], into changed: inout [String]) {
        // The usual case (a star or a tick added at the end): only the new ones changed.
        if b.count >= a.count && b.starts(with: a) {
            for item in b.dropFirst(a.count) { changed.append(path + "/" + escape("\(item.id)")) }
            return
        }
        var ma: [String: T] = [:], mb: [String: T] = [:]
        for item in a { ma["\(item.id)"] = item }
        for item in b { mb["\(item.id)"] = item }
        for (id, item) in mb where ma[id] != item { changed.append(path + "/" + escape(id)) }
        for id in ma.keys where mb[id] == nil { changed.append(path + "/" + escape(id)) }
        let ia = a.map { "\($0.id)" }.filter { mb[$0] != nil }
        let ib = b.map { "\($0.id)" }.filter { ma[$0] != nil }
        if ia != ib { changed.append(path + "/@order") }
    }

    /// Top-level parts that differ, so a tick doesn't mean turning the whole board into JSON.
    private static func changedTopLevelKeys(_ a: AppData, _ b: AppData) -> Set<String> {
        var keys = Set<String>()
        if a.settings != b.settings { keys.insert("settings") }
        if a.missions != b.missions { keys.insert("missions") }
        if a.templates != b.templates { keys.insert("templates") }
        if a.days != b.days { keys.insert("days") }
        if a.starEvents != b.starEvents { keys.insert("starEvents") }
        if a.rewards != b.rewards { keys.insert("rewards") }
        if a.claims != b.claims { keys.insert("claims") }
        if a.tiles != b.tiles { keys.insert("tiles") }
        if a.dayBoards != b.dayBoards { keys.insert("dayBoards") }
        if a.events != b.events { keys.insert("events") }
        if a.tilesDone != b.tilesDone { keys.insert("tilesDone") }
        if a.braveTries != b.braveTries { keys.insert("braveTries") }
        if a.feelingChecks != b.feelingChecks { keys.insert("feelingChecks") }
        if a.cheers != b.cheers { keys.insert("cheers") }
        if a.cheerSenders != b.cheerSenders { keys.insert("cheerSenders") }
        if a.unlockedFacts != b.unlockedFacts { keys.insert("unlockedFacts") }
        if a.kitLists != b.kitLists { keys.insert("kitLists") }
        if a.kitPacked != b.kitPacked { keys.insert("kitPacked") }
        if a.tileProofs != b.tileProofs { keys.insert("tileProofs") }
        if a.moneyPaid != b.moneyPaid { keys.insert("moneyPaid") }
        if a.moneyStart != b.moneyStart { keys.insert("moneyStart") }
        if a.seasonStarts != b.seasonStarts { keys.insert("seasonStarts") }
        if a.seasonCards != b.seasonCards { keys.insert("seasonCards") }
        if a.shootoutBest != b.shootoutBest { keys.insert("shootoutBest") }
        if a.bounties != b.bounties { keys.insert("bounties") }
        if a.bountyDone != b.bountyDone { keys.insert("bountyDone") }
        if a.goalJar != b.goalJar { keys.insert("goalJar") }
        if a.moneyEvents != b.moneyEvents { keys.insert("moneyEvents") }
        if a.savingsGoal != b.savingsGoal { keys.insert("savingsGoal") }
        return keys
    }

    // MARK: JSON helpers

    private static func tree(_ data: AppData, only keys: Set<String>? = nil) -> [String: Any]? {
        guard let raw = try? JSONEncoder.app.encode(data),
              var object = try? JSONSerialization.jsonObject(with: raw) as? [String: Any] else { return nil }
        if let keys { object = object.filter { keys.contains($0.key) } }
        return object
    }

    private static func decode(_ object: [String: Any]) -> AppData? {
        guard let raw = try? JSONSerialization.data(withJSONObject: object) else { return nil }
        return try? JSONDecoder.app.decode(AppData.self, from: raw)
    }

    /// The same value always gives the same text (sorted keys), on every device.
    static func canon(_ value: Any) -> String {
        if let s = value as? String { return "\"" + s + "\"" }
        if JSONSerialization.isValidJSONObject(value),
           let raw = try? JSONSerialization.data(withJSONObject: value, options: [.sortedKeys, .fragmentsAllowed]) {
            return String(decoding: raw, as: UTF8.self)
        }
        if let raw = try? JSONSerialization.data(withJSONObject: [value], options: [.sortedKeys]) {
            return String(decoding: raw, as: UTF8.self)
        }
        return "\(value)"
    }

    private static func escape(_ key: String) -> String {
        key.replacingOccurrences(of: "/", with: "\u{2215}")
    }

    // MARK: What is sent

    /// The copy that is sent to the family: photos stay on each device,
    /// and the parent PIN is never shared.
    static func shareable(_ data: AppData) -> AppData {
        var copy = data
        copy.settings.parentPIN = nil
        copy.settings.badgePhotoID = nil
        return copy
    }

    /// Boards bigger than this are squeezed before sending, so they stay well under
    /// iCloud's 1 MB limit for one record. (Smaller boards go as plain JSON, which every
    /// version of the app can read.)
    static let squeezeAbove = 400_000
    private static let squeezedMark = Data("LMZ1".utf8)

    /// The bytes sent to iCloud for a board.
    static func payload(_ data: AppData) throws -> Data {
        let raw = try JSONEncoder.app.encode(shareable(data))
        guard raw.count > squeezeAbove else { return raw }
        let squeezed = try (raw as NSData).compressed(using: .zlib) as Data
        return squeezedMark + squeezed
    }

    /// Reads bytes from iCloud, squeezed or not.
    static func board(fromPayload payload: Data) throws -> AppData {
        var raw = payload
        if payload.starts(with: squeezedMark) {
            raw = try (payload.dropFirst(squeezedMark.count) as NSData).decompressed(using: .zlib) as Data
        }
        return try JSONDecoder.app.decode(AppData.self, from: raw)
    }
}
