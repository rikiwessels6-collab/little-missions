import Foundation
import SwiftUI

/// Holds everything the app knows and saves it to a file on this device.
/// No accounts, no internet.
@MainActor
final class MissionStore: ObservableObject {
    @Published private(set) var data: AppData {
        didSet { statsCache.removeAll(keepingCapacity: true) }
    }

    /// Totals worked out from `data` (stars, streaks), kept until `data` changes,
    /// so views can read them on every redraw without scanning the whole history.
    private var statsCache: [String: Int] = [:]
    /// Other children's boards read from disk, kept until they change.
    private var inactiveCache: [String: AppData] = [:]

    /// Bumps when the child earns a star, so views can celebrate.
    @Published var starPulse: Int = 0

    private var fileURL: URL
    private var pendingSave: Task<Void, Never>?

    /// The children on this device. Each has their own board, player and stars.
    @Published private(set) var profiles: [ChildProfile] = []
    /// The child whose board is showing.
    @Published private(set) var profileID: String = ChildProfile.mainID
    /// Goes up when a board for a child who isn't showing changes (the parent app watches it).
    @Published private(set) var boardsRevision = 0
    /// Called after switching child (used by family sync).
    var onProfileSwitch: (() -> Void)?

    /// Called after any change made on this device (used by family sync).
    var onLocalChange: (() -> Void)?
    /// Called when the child ticks something off, with a short description.
    var onTick: ((String) -> Void)?
    /// Called when the child adds a photo for a job (photo id, job title).
    var onProof: ((String, String) -> Void)?

    /// True when this device already had a saved board when the app opened
    /// (an existing install being updated, not a fresh one).
    let hadSavedBoardAtLaunch: Bool

    init() {
        let savedProfiles = Self.loadProfileList()
        let active = UserDefaults.standard.string(forKey: "profiles.active") ?? ChildProfile.mainID
        let id = savedProfiles.contains(where: { $0.id == active }) ? active : ChildProfile.mainID
        profileID = id
        fileURL = Self.fileURL(for: id)
        let saved = Self.loadData(for: id)
        hadSavedBoardAtLaunch = saved != nil || !savedProfiles.isEmpty
        data = saved ?? SampleData.makeAppData()
        profiles = savedProfiles.isEmpty ? [ChildProfile(id: ChildProfile.mainID, name: data.settings.childName)] : savedProfiles
        ensureUpcomingPlans()
    }

    // MARK: Children

    private static var folder: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    static func fileURL(for profileID: String) -> URL {
        profileID == ChildProfile.mainID
            ? folder.appendingPathComponent("little-missions.json")
            : folder.appendingPathComponent("little-missions-\(profileID).json")
    }

    static func loadData(for profileID: String) -> AppData? {
        guard let raw = try? Data(contentsOf: fileURL(for: profileID)),
              let decoded = try? JSONDecoder.app.decode(AppData.self, from: raw) else { return nil }
        return applyingSoundsDefault(applyingLeagueDefault(addingWeekendBoardIfNeeded(addingHolidayBoardIfNeeded(removingRetiredItems(decoded)))))
    }

    private static func loadProfileList() -> [ChildProfile] {
        guard let raw = UserDefaults.standard.data(forKey: "profiles.list"),
              let list = try? JSONDecoder().decode([ChildProfile].self, from: raw) else { return [] }
        return list
    }

    private func saveProfileList() {
        if let raw = try? JSONEncoder().encode(profiles) {
            UserDefaults.standard.set(raw, forKey: "profiles.list")
        }
        UserDefaults.standard.set(profileID, forKey: "profiles.active")
    }

    var activeProfile: ChildProfile? { profiles.first { $0.id == profileID } }

    /// Shows another child's board.
    func switchProfile(to id: String) {
        guard id != profileID, profiles.contains(where: { $0.id == id }) else { return }
        saveNow()
        inactiveCache.removeAll()
        profileID = id
        fileURL = Self.fileURL(for: id)
        data = Self.loadData(for: id) ?? {
            var fresh = SampleData.makeAppData()
            fresh.settings.childName = profiles.first { $0.id == id }?.name ?? "Child"
            return fresh
        }()
        ensureUpcomingPlans()
        saveProfileList()
        saveNow()
        onProfileSwitch?()
    }

    /// Adds a child with the starter board. Returns the new id.
    @discardableResult
    func addProfile(name: String, icon: String = "🙂") -> String {
        let id = UUID().uuidString
        var fresh = SampleData.makeAppData()
        fresh.settings.childName = name
        fresh.settings.avatar = nil
        fresh.lastEdit = Date()
        if let raw = try? JSONEncoder.app.encode(fresh) {
            try? raw.write(to: Self.fileURL(for: id), options: [.atomic])
        }
        profiles.append(ChildProfile(id: id, name: name, icon: icon))
        saveProfileList()
        onLocalChange?()
        return id
    }

    func setProfileIcon(_ icon: String, for id: String) {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[index].icon = icon
        saveProfileList()
        // Shared with the family, so the other devices show the same picture.
        if id == profileID, data.settings.childIcon != icon {
            change { $0.settings.childIcon = icon }
        }
    }

    /// Removes a child and their board from this device. The first child stays.
    func removeProfile(_ id: String) {
        guard id != ChildProfile.mainID else { return }
        if id == profileID { switchProfile(to: ChildProfile.mainID) }
        profiles.removeAll { $0.id == id }
        inactiveCache[id] = nil
        try? FileManager.default.removeItem(at: Self.fileURL(for: id))
        saveProfileList()
    }

    /// Another child's saved board (for sync). The active child's comes from `data`.
    func storedData(for id: String) -> AppData? {
        if id == profileID { return data }
        if let cached = inactiveCache[id] { return cached }
        let loaded = Self.loadData(for: id)
        inactiveCache[id] = loaded
        return loaded
    }

    /// A board for a child who isn't showing, merged with a copy from another device.
    func mergeInactive(_ remote: AppData, for id: String) {
        guard id != profileID else { return }
        let merged = storedData(for: id).map { SyncMerge.merge(local: $0, remote: remote) } ?? remote
        if let raw = try? JSONEncoder.app.encode(merged) {
            try? raw.write(to: Self.fileURL(for: id), options: [.atomic])
        }
        inactiveCache[id] = merged
        boardsRevision += 1
        let name = merged.settings.childName
        if let index = profiles.firstIndex(where: { $0.id == id }) {
            let icon = merged.settings.childIcon ?? profiles[index].icon
            if profiles[index].name != name || profiles[index].icon != icon {
                profiles[index].name = name
                profiles[index].icon = icon
                saveProfileList()
            }
        } else {
            profiles.append(ChildProfile(id: id, name: name, icon: merged.settings.childIcon ?? "🙂"))
            saveProfileList()
        }
    }

    /// Keeps the child's name on the profile list in step with settings.
    func syncProfileName() {
        guard let index = profiles.firstIndex(where: { $0.id == profileID }) else { return }
        let icon = data.settings.childIcon ?? profiles[index].icon
        guard profiles[index].name != data.settings.childName || profiles[index].icon != icon else { return }
        profiles[index].name = data.settings.childName
        profiles[index].icon = icon
        saveProfileList()
    }

    // MARK: Saving

    /// `isEdit` is false for automatic changes (like making today's plan),
    /// so they do not win over a real edit made on another device.
    func change(isEdit: Bool = true, _ edit: (inout AppData) -> Void) {
        edit(&data)
        if isEdit { data.lastEdit = Date() }
        scheduleSave()
        onLocalChange?()
    }

    /// Replaces the data with a version merged with another device's copy.
    func applySynced(_ merged: AppData) {
        let merged = Self.removingRetiredItems(merged)
        guard merged != data else { return }
        data = merged
        scheduleSave()
        syncProfileName()
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        pendingSave = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            self?.saveNow()
        }
    }

    func saveNow() {
        guard let raw = try? JSONEncoder.app.encode(data) else { return }
        try? raw.write(to: fileURL, options: [.atomic])
        syncProfileName()
        refreshWidget()
    }

    /// Drops plan items of kinds the app no longer uses (like the old energy check).
    static func removingRetiredItems(_ input: AppData) -> AppData {
        var d = input
        func keep(_ item: PlanItem) -> Bool {
            item.kind != .retired && item.icon != "\u{1F944}" && !item.title.lowercased().contains("spoon")
        }
        for (key, items) in d.templates {
            d.templates[key] = items.filter(keep)
        }
        for (key, plan) in d.days {
            d.days[key] = DayPlan(dateKey: plan.dateKey, items: plan.items.filter(keep))
        }
        d.tiles.removeAll { $0.icon == "\u{1F944}" || $0.title.lowercased().contains("spoon") }
        d.events.removeAll { $0.icon == "\u{1F944}" || $0.title.lowercased().contains("spoon") }
        return d
    }

    /// Add the starter weekend tiles once.
    static func addingWeekendBoardIfNeeded(_ input: AppData) -> AppData {
        var d = input
        guard !d.settings.weekendBoardSeeded else { return d }
        if !d.tiles.contains(where: { $0.board == .weekend }) {
            d.tiles += SampleData.weekendTiles()
        }
        d.settings.weekendBoardSeeded = true
        return d
    }

    /// Older saves had one board only: add the starter holiday tiles once.
    static func addingHolidayBoardIfNeeded(_ input: AppData) -> AppData {
        var d = input
        guard !d.settings.holidayBoardSeeded else { return d }
        if !d.tiles.contains(where: { $0.board == .holiday }) {
            d.tiles += SampleData.holidayTiles()
        }
        d.settings.holidayBoardSeeded = true
        return d
    }

    /// Rugby league is the main sport now. Older saves that still had the
    /// old AFL default switch once; a later pick of AFL stays.
    static func applyingLeagueDefault(_ input: AppData) -> AppData {
        var d = input
        guard !d.settings.leagueDefaultApplied else { return d }
        if d.settings.sport == .afl { d.settings.sport = .league }
        if d.settings.colorTheme == .ocean { d.settings.colorTheme = .teamMaroon }
        d.settings.leagueDefaultApplied = true
        return d
    }

    /// Tick sounds are on by default now. Older saves, made when they were
    /// off to start with, switch them on once; a later "off" stays off.
    static func applyingSoundsDefault(_ input: AppData) -> AppData {
        var d = input
        guard !d.settings.soundsDefaultApplied else { return d }
        d.settings.soundsOn = true
        d.settings.soundsDefaultApplied = true
        return d
    }

    // MARK: Settings

    var settings: AppSettings { data.settings }

    func updateSettings(_ settings: AppSettings) {
        change { d in
            var settings = settings
            if settings.sport != d.settings.sport || settings.colorTheme != d.settings.colorTheme {
                settings.themeSetAt = Date()
            }
            d.settings = settings
        }
    }

    // MARK: Day plans

    /// Makes sure today and tomorrow have plans, copied from the weekday plan.
    func ensureUpcomingPlans() {
        let calendar = Calendar.current
        for offset in 0...1 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: Date()) else { continue }
            let key = DateKey.key(for: date)
            if data.days[key] == nil {
                let template = data.templates[DateKey.weekdayKey(for: date)] ?? []
                // Same ids on every device, so ticks match up when syncing.
                let items = template.map { $0.copy(forDate: key) }
                change(isEdit: false) { $0.days[key] = DayPlan(dateKey: key, items: Self.sorted(items)) }
            }
        }
        // Keep the file small: drop plans older than 60 days.
        let cutoff = DateKey.key(for: calendar.date(byAdding: .day, value: -60, to: Date()) ?? Date())
        let old = data.days.keys.filter { $0 < cutoff }
        if !old.isEmpty {
            change(isEdit: false) { d in old.forEach { d.days.removeValue(forKey: $0) } }
        }
    }

    func items(for dateKey: String) -> [PlanItem] {
        data.days[dateKey]?.items ?? []
    }

    func templateItems(for weekdayKey: String) -> [PlanItem] {
        data.templates[weekdayKey] ?? []
    }

    func changes(for dateKey: String) -> [PlanItem] {
        items(for: dateKey).filter { $0.isChange }
    }

    /// What to show as "Now": the latest unfinished thing whose time has come,
    /// or else the next unfinished thing. Earlier unfinished things are skipped
    /// quietly, so the board never dwells on what was missed.
    func nowItem(for dateKey: String) -> PlanItem? {
        let open = items(for: dateKey).filter { !$0.isDone }
        guard dateKey == DateKey.today else { return open.first }
        let minute = TimeFormat.minuteOfDay(from: Date())
        return open.last { $0.minuteOfDay <= minute } ?? open.first
    }

    func thenItem(for dateKey: String) -> PlanItem? {
        guard let now = nowItem(for: dateKey) else { return nil }
        return items(for: dateKey).first { !$0.isDone && $0.minuteOfDay > now.minuteOfDay && $0.id != now.id }
    }

    func setDone(_ done: Bool, itemID: UUID, dateKey: String) {
        if done, let item = items(for: dateKey).first(where: { $0.id == itemID }), !item.isDone,
           item.kind == .mission || item.kind == .activity {
            onTick?(item.title)
        }
        change { d in
            guard var plan = d.days[dateKey],
                  let index = plan.items.firstIndex(where: { $0.id == itemID }) else { return }
            plan.items[index].isDone = done
            plan.items[index].doneAt = done ? Date() : nil
            d.days[dateKey] = plan
        }
    }

    /// Saves an item into a date plan (dateKey) or a weekday plan (weekdayKey).
    func saveItem(_ item: PlanItem, in target: PlanTarget) {
        change { d in
            var items = Self.items(in: target, data: d)
            if let index = items.firstIndex(where: { $0.id == item.id }) {
                items[index] = item
            } else {
                items.append(item)
            }
            Self.setItems(Self.sorted(items), in: target, data: &d)
        }
    }

    func deleteItems(_ ids: Set<UUID>, in target: PlanTarget) {
        change { d in
            let items = Self.items(in: target, data: d).filter { !ids.contains($0.id) }
            Self.setItems(items, in: target, data: &d)
        }
    }

    func items(in target: PlanTarget) -> [PlanItem] {
        Self.items(in: target, data: data)
    }

    /// Replaces a date's plan with a fresh copy of its weekday plan.
    func resetFromTemplate(dateKey: String) {
        guard let date = DateKey.date(for: dateKey) else { return }
        let template = data.templates[DateKey.weekdayKey(for: date)] ?? []
        change { $0.days[dateKey] = DayPlan(dateKey: dateKey, items: Self.sorted(template.map { $0.freshCopy() })) }
    }

    /// Copies one weekday plan to other weekdays.
    func copyTemplate(from weekdayKey: String, to others: [String]) {
        let source = data.templates[weekdayKey] ?? []
        change { d in
            for key in others where key != weekdayKey {
                d.templates[key] = source.map { $0.freshCopy() }
            }
        }
    }

    private static func items(in target: PlanTarget, data: AppData) -> [PlanItem] {
        switch target {
        case .date(let key): return data.days[key]?.items ?? []
        case .weekday(let key): return data.templates[key] ?? []
        }
    }

    private static func setItems(_ items: [PlanItem], in target: PlanTarget, data: inout AppData) {
        switch target {
        case .date(let key): data.days[key] = DayPlan(dateKey: key, items: items)
        case .weekday(let key): data.templates[key] = items
        }
    }

    static func sorted(_ items: [PlanItem]) -> [PlanItem] {
        items.enumerated()
            .sorted { a, b in
                a.element.minuteOfDay == b.element.minuteOfDay
                    ? a.offset < b.offset
                    : a.element.minuteOfDay < b.element.minuteOfDay
            }
            .map { $0.element }
    }

    // MARK: Missions

    var missions: [Mission] { data.missions }

    func mission(id: UUID?) -> Mission? {
        guard let id else { return nil }
        return data.missions.first { $0.id == id }
    }

    func saveMission(_ mission: Mission) {
        change { d in
            if let index = d.missions.firstIndex(where: { $0.id == mission.id }) {
                d.missions[index] = mission
            } else {
                d.missions.append(mission)
            }
        }
    }

    func deleteMission(id: UUID) {
        let photos = mission(id: id)?.steps.compactMap { $0.photoID } ?? []
        photos.forEach { PhotoStore.delete($0) }
        change { $0.missions.removeAll { $0.id == id } }
    }

    // MARK: Job board

    /// The board today uses.
    var activeBoard: TileBoard { board(for: DateKey.today) }

    /// The board a date uses: the planner's choice, or school on weekdays and weekend on Saturday and Sunday.
    func board(for dateKey: String) -> TileBoard { data.board(for: dateKey) }

    func automaticBoard(for dateKey: String) -> TileBoard { data.automaticBoard(for: dateKey) }

    func isBoardChosen(for dateKey: String) -> Bool { data.dayBoards[dateKey] != nil }

    /// Sets the board for dates. Nil goes back to the automatic choice.
    func setBoard(_ board: TileBoard?, for dateKeys: [String]) {
        change { d in
            for key in dateKeys { d.dayBoards[key] = board }
            // Forget choices for dates long gone.
            let cutoff = DateKey.key(for: Date().addingTimeInterval(-30 * 86_400))
            d.dayBoards = d.dayBoards.filter { $0.key >= cutoff }
        }
    }

    /// The tiles the child sees on a date: that day's board, plus any one-off events.
    func tiles(for part: DayPart, on date: Date = Date()) -> [RoutineTile] { data.tiles(for: part, on: date) }

    // MARK: Planner events

    func events(on dateKey: String) -> [PlannerEvent] { data.events(on: dateKey) }

    func saveEvent(_ event: PlannerEvent) {
        change { d in
            if let index = d.events.firstIndex(where: { $0.id == event.id }) {
                d.events[index] = event
            } else {
                d.events.append(event)
            }
            let cutoff = DateKey.key(for: Date().addingTimeInterval(-30 * 86_400))
            d.events.removeAll { $0.dateKey < cutoff }
        }
    }

    func deleteEvent(id: UUID) {
        change { $0.events.removeAll { $0.id == id } }
    }

    func allTiles(for part: DayPart, board: TileBoard) -> [RoutineTile] {
        data.tiles.filter { $0.board == board && $0.part == part }
    }


    func isTileDone(_ id: UUID, dateKey: String) -> Bool { data.isTileDone(id, dateKey: dateKey) }

    func doneCount(for part: DayPart, dateKey: String) -> Int {
        tiles(for: part).filter { isTileDone($0.id, dateKey: dateKey) }.count
    }

    func isPartDone(_ part: DayPart, dateKey: String) -> Bool {
        let list = tiles(for: part)
        return !list.isEmpty && list.allSatisfy { isTileDone($0.id, dateKey: dateKey) }
    }

    /// Marks a tile done or not done. Returns true if that finished the whole part of the day.
    @discardableResult
    func setTile(_ tile: RoutineTile, done: Bool, dateKey: String) -> Bool {
        let wasPartDone = isPartDone(tile.part, dateKey: dateKey)
        change { d in
            var ids = d.tilesDone[dateKey] ?? []
            ids.removeAll { $0 == tile.id }
            if done { ids.append(tile.id) }
            d.tilesDone[dateKey] = ids
        }
        let teen = data.settings.teenMode
        let pay = tile.isOneOff ? 0 : (tile.payCents ?? 0)
        if done {
            awardStar(tile.isBoss ? "Grand Final job: \(tile.title)" : "You did \(tile.title)",
                      amount: tile.isBoss ? 2 : 1, key: "\(dateKey)-tile-\(tile.id)")
            if teen && pay > 0 {
                addMoney(pay, reason: tile.title, key: "\(dateKey)-pay-\(tile.id)")
            }
            // Teen mode keeps her day to herself: only paid jobs tell the family's phones.
            if !teen || pay > 0 { onTick?(tile.title) }
        } else if teen && pay > 0 {
            // A tick taken back the same day was a slip, so its pay goes too (if not paid out yet).
            removeMoney(key: "\(dateKey)-pay-\(tile.id)")
        }
        let nowPartDone = isPartDone(tile.part, dateKey: dateKey)
        // Tick the matching job board item on the plan.
        if nowPartDone != wasPartDone {
            for item in items(for: dateKey) where item.kind == .jobs && item.jobPart == tile.part {
                setDone(nowPartDone, itemID: item.id, dateKey: dateKey)
            }
        }
        return nowPartDone && !wasPartDone
    }

    func saveTile(_ tile: RoutineTile) {
        change { d in
            if let index = d.tiles.firstIndex(where: { $0.id == tile.id }) {
                if d.tiles[index].photoID != tile.photoID { PhotoStore.delete(d.tiles[index].photoID) }
                d.tiles[index] = tile
            } else {
                d.tiles.append(tile)
            }
        }
    }

    func deleteTiles(_ ids: [UUID]) {
        data.tiles.filter { ids.contains($0.id) }.forEach { PhotoStore.delete($0.photoID) }
        change { $0.tiles.removeAll { ids.contains($0.id) } }
    }

    /// Reorders tiles within one part of the day.
    func moveTiles(in part: DayPart, board: TileBoard, from offsets: IndexSet, to destination: Int) {
        change { d in
            var partTiles = d.tiles.filter { $0.part == part && $0.board == board }
            partTiles.move(fromOffsets: offsets, toOffset: destination)
            let others = d.tiles.filter { !($0.part == part && $0.board == board) }
            d.tiles = others + partTiles
        }
    }

    // MARK: Stars

    var starTotal: Int { cachedStat("starTotal") { data.starEvents.reduce(0) { $0 + $1.amount } } }

    /// All stars ever earned (swapping stars for rewards does not move you down the ladder).
    var starsEarned: Int {
        cachedStat("starsEarned") {
            data.starEvents.filter { $0.amount > 0 && !($0.key?.hasPrefix("refund-") ?? false) }.reduce(0) { $0 + $1.amount }
        }
    }

    /// A ladder step reached but not celebrated yet on this device.
    var unseenLevel: SeasonLevel? {
        if data.settings.seasonOn { return unseenSeasonLevel }
        let level = Season.level(for: starsEarned, sport: data.settings.sport)
        return level.stars > data.settings.seenLevelStars ? level : nil
    }

    func markLevelSeen() {
        var s = data.settings
        if s.seasonOn {
            s.seenSeasonLevel = seasonLevelSeenKey
        } else {
            s.seenLevelStars = Season.level(for: starsEarned).stars
        }
        data.settings = s
        scheduleSave()
    }

    var recentStars: [StarEvent] {
        Array(data.starEvents.sorted { $0.date > $1.date }.prefix(30))
    }

    /// Adds a star. If a key is given, it is only added once.
    @discardableResult
    func awardStar(_ reason: String, amount: Int = 1, key: String? = nil) -> Bool {
        if let key, data.starEvents.contains(where: { $0.key == key }) { return false }
        change { $0.starEvents.append(StarEvent(date: Date(), reason: reason, amount: amount, key: key)) }
        if amount > 0 { starPulse += 1 }
        return true
    }

    // MARK: Footy bonuses

    /// The time a part of the day counts as "early" until: the start of the
    /// next thing on today's plan, or a usual time if the plan has none.
    func goldenPointDeadline(for part: DayPart, dateKey: String) -> Int {
        let list = items(for: dateKey).sorted { $0.minuteOfDay < $1.minuteOfDay }
        if let index = list.firstIndex(where: { $0.kind == .jobs && $0.jobPart == part }),
           index + 1 < list.count {
            return list[index + 1].minuteOfDay
        }
        switch part {
        case .morning: return 8 * 60 + 30
        case .afterSchool: return 17 * 60 + 30
        case .bedtime: return 20 * 60
        }
    }

    /// A bonus star for finishing a part of the day before its deadline. Once a day each.
    @discardableResult
    func awardGoldenPointIfEarly(for part: DayPart, dateKey: String, now: Date = Date()) -> Bool {
        guard dateKey == DateKey.today else { return false }
        let comps = Calendar.current.dateComponents([.hour, .minute], from: now)
        let minute = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        guard minute < goldenPointDeadline(for: part, dateKey: dateKey) else { return false }
        return awardStar("\(Footy.goldenPointTitle(sport: data.settings.sport)) Finished \(part.label(on: activeBoard).lowercased()) jobs early",
                         key: "\(dateKey)-golden-\(part.rawValue)")
    }

    /// All of today's parts with jobs are done.
    func isWholeDayDone(dateKey: String) -> Bool {
        let parts = DayPart.allCases.filter { !tiles(for: $0).isEmpty }
        return !parts.isEmpty && parts.allSatisfy { isPartDone($0, dateKey: dateKey) }
    }

    /// The end-of-day award, given once a day. Returns true if given now.
    @discardableResult
    func awardPlayerOfMatch(dateKey: String) -> Bool {
        awardStar("\(Footy.awardTitle(sport: data.settings.sport))", amount: 3, key: "\(dateKey)-potm")
    }

    /// How many end-of-day awards have been won.
    var playerOfMatchCount: Int {
        data.starEvents.filter { $0.key?.hasSuffix("-potm") ?? false }.count
    }

    /// Stars earned on one day.
    func starsEarned(on dateKey: String) -> Int {
        cachedStat("starsOn-\(dateKey)") {
            guard let start = DateKey.date(for: dateKey),
                  let end = Calendar.current.date(byAdding: .day, value: 1, to: start) else { return 0 }
            return data.starEvents
                .filter { $0.amount > 0 && $0.date >= start && $0.date < end && !($0.key?.hasPrefix("refund-") ?? false) }
                .reduce(0) { $0 + $1.amount }
        }
    }

    /// A total from `statsCache`, worked out once per change to `data`.
    func cachedStat(_ key: String, _ compute: () -> Int) -> Int {
        if let value = statsCache[key] { return value }
        let value = compute()
        statsCache[key] = value
        return value
    }

    // MARK: Brave tries

    var braveTryCount: Int { data.braveTries.count }

    var recentBraveTries: [BraveTry] { data.braveTries.sorted { $0.date > $1.date } }

    func recordBraveTry(_ what: String) {
        change { $0.braveTries.append(BraveTry(date: Date(), what: what)) }
        awardStar("Brave try: \(what)", amount: 2)
        onTick?("a brave try (\(what))")
    }

    // MARK: Feelings

    func recordFeeling(_ feeling: Feeling) {
        change { $0.feelingChecks.append(FeelingCheck(date: Date(), feeling: feeling)) }
    }

    var recentFeelings: [FeelingCheck] { data.feelingChecks.sorted { $0.date > $1.date } }

    // MARK: Cheers from home

    var cheerSenders: [String] { data.cheerSenders }

    var unseenCheer: CheerNote? {
        data.cheers.filter { !$0.seen }.sorted { $0.date < $1.date }.first
    }

    var recentCheers: [CheerNote] { data.cheers.sorted { $0.date > $1.date } }

    var unseenCheers: [CheerNote] { recentCheers.filter { !$0.seen } }

    func sendCheer(from: String, text: String) {
        let clean = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(140))
        guard !clean.isEmpty, data.cheerSenders.contains(from) else { return }
        change { $0.cheers.append(CheerNote(from: from, text: clean, date: Date())) }
    }

    /// A fair play award: extra stars for a good choice, with a cheer the child
    /// sees on their board. It never takes stars away. The stars count toward
    /// the season ladder and the wardrobe unlocks like any other.
    func awardFairPlay(_ text: String, stars: Int, from: String) {
        let clean = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
        guard !clean.isEmpty else { return }
        let amount = min(3, max(1, stars))
        awardStar("Fair play: \(clean)", amount: amount)
        change { $0.cheers.append(CheerNote(from: from, text: clean, date: Date(), fairPlayStars: amount)) }
    }

    func markCheerSeen(_ id: UUID) {
        change { d in
            if let index = d.cheers.firstIndex(where: { $0.id == id }) { d.cheers[index].seen = true }
        }
    }

    func setCheerSenders(_ names: [String]) {
        change { $0.cheerSenders = names }
    }

    // MARK: Science facts

    var unlockedFacts: [Int] { data.unlockedFacts }

    /// Unlocks today's fact for a part of the day. Returns its number.
    @discardableResult
    func unlockFact(for part: DayPart, dateKey: String) -> Int {
        let number = ScienceFacts.number(for: part, dateKey: dateKey)
        if !data.unlockedFacts.contains(number) {
            change { $0.unlockedFacts.append(number) }
        }
        return number
    }

    // MARK: Rewards

    var rewards: [Reward] { data.rewards.sorted { $0.cost < $1.cost } }

    var nextReward: Reward? {
        rewards.first { $0.cost > starTotal } ?? rewards.last
    }

    func saveReward(_ reward: Reward) {
        change { d in
            if let index = d.rewards.firstIndex(where: { $0.id == reward.id }) {
                d.rewards[index] = reward
            } else {
                d.rewards.append(reward)
            }
        }
    }

    func deleteReward(id: UUID) {
        change { $0.rewards.removeAll { $0.id == id } }
    }

    /// The child swaps stars for a reward. A grown-up then gives it.
    @discardableResult
    func buyReward(_ reward: Reward, needsApproval: Bool? = nil) -> RewardClaim? {
        guard starTotal - starsOnHold >= reward.cost else { return nil }
        let waits = needsApproval ?? data.settings.rewardApproval
        let claim = RewardClaim(rewardID: reward.id, title: reward.title, icon: reward.icon, cost: reward.cost, date: Date(), approved: !waits)
        change { d in
            if !waits {
                d.starEvents.append(StarEvent(date: Date(), reason: "Swapped for \(reward.title)", amount: -reward.cost, key: "claim-\(claim.id)"))
            }
            d.claims.append(claim)
        }
        onTick?(waits ? "asked to swap stars for \(reward.title)" : "swapped stars for \(reward.title)")
        return claim
    }

    /// Stars the child can still swap: the total minus any set aside for rewards waiting for a yes.
    var starsToSpend: Int { max(0, starTotal - starsOnHold) }

    /// Stars set aside for rewards that wait for a grown-up's yes.
    var starsOnHold: Int { claimsToApprove.reduce(0) { $0 + $1.cost } }

    /// Rewards the child asked for, waiting for a grown-up's yes.
    var claimsToApprove: [RewardClaim] {
        data.claims.filter { !$0.approved && !$0.declined && !$0.refunded }.sorted { $0.date < $1.date }
    }

    /// A grown-up says yes: the stars are taken and the reward is ready to give.
    func approveClaim(_ id: UUID) {
        guard let claim = data.claims.first(where: { $0.id == id }), !claim.approved, !claim.declined else { return }
        change { d in
            if let index = d.claims.firstIndex(where: { $0.id == id }) { d.claims[index].approved = true }
            d.starEvents.append(StarEvent(date: Date(), reason: "Swapped for \(claim.title)", amount: -claim.cost, key: "claim-\(claim.id)"))
        }
    }

    /// A grown-up says not this time. No stars are taken.
    func declineClaim(_ id: UUID) {
        change { d in
            if let index = d.claims.firstIndex(where: { $0.id == id }) { d.claims[index].declined = true }
        }
    }

    /// A grown-up swaps stars for a reward and gives it straight away.
    func giveReward(_ reward: Reward) {
        if let claim = buyReward(reward, needsApproval: false) { markClaimGiven(claim.id) }
    }

    /// Rewards swapped for, still waiting for a grown-up.
    var claimsToGive: [RewardClaim] {
        data.claims.filter { $0.approved && !$0.given && !$0.refunded && !$0.declined }.sorted { $0.date < $1.date }
    }

    var recentGivenClaims: [RewardClaim] {
        Array(data.claims.filter { $0.given }.sorted { ($0.givenAt ?? $0.date) > ($1.givenAt ?? $1.date) }.prefix(10))
    }

    func markClaimGiven(_ id: UUID) {
        change { d in
            if let index = d.claims.firstIndex(where: { $0.id == id }) {
                d.claims[index].given = true
                d.claims[index].givenAt = Date()
            }
        }
    }

    /// Cancels a swap and gives the stars back. The ladder does not move.
    func refundClaim(_ id: UUID) {
        guard let claim = data.claims.first(where: { $0.id == id }), claim.approved, !claim.given, !claim.refunded else { return }
        change { d in
            if let index = d.claims.firstIndex(where: { $0.id == id }) { d.claims[index].refunded = true }
            d.starEvents.append(StarEvent(date: Date(), reason: "Stars back for \(claim.title)", amount: claim.cost, key: "refund-\(claim.id)"))
        }
    }

    // MARK: Start again

    func resetEverything() {
        PhotoStore.deleteAll()
        data = SampleData.makeAppData()
        ensureUpcomingPlans()
        saveNow()
    }
}

enum PlanTarget: Hashable {
    case date(String)
    case weekday(String)

    var isDate: Bool {
        if case .date = self { return true }
        return false
    }
}

extension JSONEncoder {
    static var app: JSONEncoder {
        let e = JSONEncoder()
        e.dateEncodingStrategy = .iso8601
        return e
    }
}

extension JSONDecoder {
    static var app: JSONDecoder {
        let d = JSONDecoder()
        d.dateDecodingStrategy = .iso8601
        return d
    }
}
