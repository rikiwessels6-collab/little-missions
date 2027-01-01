import Foundation
import CloudKit
import CryptoKit
import UserNotifications
import UIKit

/// Links the child's iPad with parents' phones through iCloud.
///
/// The child's iPad owns a private iCloud zone holding the board, and shares
/// that zone with a link (shown as a QR code). Parents who open the link join
/// the share. Every device keeps its own copy and merges changes.
///
/// Only works in the TestFlight / Xcode build, which has the iCloud and push
/// permissions. In Swift Playgrounds it stays switched off.
@MainActor
final class CloudSync: ObservableObject {
    static let shared = CloudSync()

    enum Role: String, Codable {
        case off
        case child
        case parent
    }

    /// How this device is linked: Apple's share link, or the family join code.
    enum Mode: String, Codable {
        case share
        case code
    }

    enum Status: Equatable {
        case idle
        case working(String)
        case failed(String)
    }

    @Published private(set) var role: Role
    @Published private(set) var mode: Mode
    /// The family join code, on the iPad and on linked phones (code mode only).
    @Published private(set) var familyCode: String?
    @Published private(set) var status: Status = .idle
    @Published private(set) var lastSynced: Date?
    @Published private(set) var shareURL: URL?
    @Published private(set) var notificationsAllowed = false
    /// The full text of the last iCloud error, shown on the sharing screen so a screenshot tells us the cause.
    @Published private(set) var lastErrorDetail: String?

    /// True only in builds that have the iCloud permission (set in Info.plist).
    static var isAvailable: Bool {
        Bundle.main.object(forInfoDictionaryKey: "LMCloudSyncEnabled") as? Bool == true
    }

    private static var containerID: String {
        Bundle.main.object(forInfoDictionaryKey: "LMCloudContainer") as? String
            ?? "iCloud.com.boundaryline.littlemissions"
    }

    private lazy var container = CKContainer(identifier: Self.containerID)
    private weak var store: MissionStore?
    private var pushTask: Task<Void, Never>?
    private var isApplyingRemote = false
    /// The silent "something changed" ping is asked for again once each launch,
    /// in case the first ask failed (it was only ever asked for when linking).
    private var subscribedThisLaunch = false
    private var queue: Task<Void, Never>?

    /// The latest copy of each board record this device has seen from iCloud,
    /// keyed by record name. It carries iCloud's version tag, so a save only
    /// goes through if nobody else saved in between (no silent overwrites).
    private var serverBoards: [String: CKRecord] = [:]
    /// A fingerprint of what iCloud holds for each board, so an unchanged board
    /// isn't sent again (each send wakes every linked device).
    private var serverFingerprints: [String: Data] = [:]

    private let zoneName = "Family"

    /// Each child's board has its own record. The first child keeps the old name.
    private func boardRecordName(for profileID: String) -> String {
        profileID == ChildProfile.mainID ? "board" : "board-\(profileID)"
    }

    private func profileID(fromBoardRecord name: String) -> String? {
        if name == "board" { return ChildProfile.mainID }
        guard name.hasPrefix("board-") else { return nil }
        return String(name.dropFirst("board-".count))
    }
    private let defaults = UserDefaults.standard

    private init() {
        role = Role(rawValue: UserDefaults.standard.string(forKey: "sync.role") ?? "") ?? .off
        mode = Mode(rawValue: UserDefaults.standard.string(forKey: "sync.mode") ?? "") ?? .share
        familyCode = UserDefaults.standard.string(forKey: "sync.familyCode")
        if let url = UserDefaults.standard.string(forKey: "sync.shareURL") {
            shareURL = URL(string: url)
        }
        if let date = UserDefaults.standard.object(forKey: "sync.lastSynced") as? Date {
            lastSynced = date
        }
    }

    // MARK: Setup

    func attach(_ store: MissionStore) {
        self.store = store
        guard Self.isAvailable else { return }
        store.onLocalChange = { [weak self] in self?.schedulePush() }
        store.onTick = { [weak self] title in self?.recordTick(title) }
        store.onProof = { [weak self] _, _ in Task { await self?.sendNewPhotos() } }
        store.onProfileSwitch = { [weak self] in self?.syncNow() }
        if role != .off {
            UIApplication.shared.registerForRemoteNotifications()
            Task { await refreshNotificationPermission() }
            syncNow()
        }
    }

    private var zoneID: CKRecordZone.ID? {
        switch role {
        case .off:
            return nil
        case .child:
            return CKRecordZone.ID(zoneName: zoneName, ownerName: CKCurrentUserDefaultName)
        case .parent:
            guard let name = defaults.string(forKey: "sync.zoneName"),
                  let owner = defaults.string(forKey: "sync.zoneOwner") else { return nil }
            return CKRecordZone.ID(zoneName: name, ownerName: owner)
        }
    }

    private var database: CKDatabase {
        role == .parent ? container.sharedCloudDatabase : container.privateCloudDatabase
    }

    private func setRole(_ newRole: Role) {
        if newRole != role { forgetServerCopies() }
        role = newRole
        defaults.set(newRole.rawValue, forKey: "sync.role")
    }

    private func forgetServerCopies() {
        serverBoards.removeAll()
        serverFingerprints.removeAll()
    }

    /// The same board always gives the same bytes (sorted keys, whole seconds).
    private static func fingerprint(_ data: AppData) -> Data? {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return try? encoder.encode(data)
    }

    /// Remembers what iCloud now holds for a board.
    private func noteServerCopy(_ record: CKRecord?, data: AppData?, name: String) {
        if let record { serverBoards[name] = record }
        if let data { serverFingerprints[name] = Self.fingerprint(data) }
    }

    /// True when iCloud already holds exactly this board.
    private func serverHasSame(_ data: AppData, name: String) -> Bool {
        guard let known = serverFingerprints[name], let mine = Self.fingerprint(data) else { return false }
        return known == mine
    }

    private func setMode(_ newMode: Mode) {
        if newMode != mode { forgetServerCopies() }
        mode = newMode
        defaults.set(newMode.rawValue, forKey: "sync.mode")
    }

    // MARK: Child iPad: start and stop sharing

    /// Creates the family zone and a share link. Shown as a QR code.
    func startSharing() {
        guard Self.isAvailable, let store else { return }
        enqueue("Setting up sharing…") { [self] in
            try await self.checkAccount()
            let zoneID = CKRecordZone.ID(zoneName: self.zoneName, ownerName: CKCurrentUserDefaultName)
            let db = self.container.privateCloudDatabase
            _ = try await db.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])

            // Save every child's board first, then share the whole zone.
            let boards = try store.profiles.compactMap { profile -> CKRecord? in
                guard let data = store.storedData(for: profile.id) else { return nil }
                return try self.boardRecord(from: data, profileID: profile.id, zoneID: zoneID)
            }
            try await Self.save(boards, in: db)

            self.setRole(.child)
            self.setMode(.share)
            try await self.ensureShareLink(remake: true)
            try await self.subscribeToChanges()
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    /// Makes sure the iPad has the share link. Fetches the share from iCloud,
    /// and makes it again if it is missing or has no link yet.
    private func ensureShareLink(remake: Bool = false) async throws {
        guard role == .child, let store, let zoneID else { return }
        if shareURL != nil && !remake { return }
        let db = container.privateCloudDatabase
        let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)

        var share: CKShare?
        do {
            share = try await db.record(for: shareID) as? CKShare
        } catch let error as CKError where error.code == .unknownItem || error.code == .zoneNotFound {
            if error.code == .zoneNotFound {
                _ = try await db.modifyRecordZones(saving: [CKRecordZone(zoneID: zoneID)], deleting: [])
                let board = try boardRecord(from: store.data, profileID: store.profileID, zoneID: zoneID)
                try await Self.save([board], in: db)
            }
            share = nil
        }

        if share?.url == nil || share?.publicPermission != .readWrite {
            let toSave = share ?? CKShare(recordZoneID: zoneID)
            toSave[CKShare.SystemFieldKey.title] = (store.settings.trimmedName.isEmpty ? "Little Missions" : "\(store.settings.trimmedName)'s Little Missions") as CKRecordValue
            toSave.publicPermission = .readWrite
            let saved = try await Self.save([toSave], in: db, policy: .allKeys)
            share = saved.first as? CKShare
            // The link is set by iCloud when the share is saved. Read it back if it is still missing.
            if share?.url == nil {
                share = try await db.record(for: shareID) as? CKShare
            }
        }

        guard let url = share?.url else { throw SyncError.noShareLink }
        shareURL = url
        defaults.set(url.absoluteString, forKey: "sync.shareURL")
    }

    /// Pull to refresh on the sharing screen: get the link if it is missing, then sync.
    func refreshShareLink(force: Bool = false) {
        guard Self.isAvailable, role == .child, mode == .share, shareURL == nil || force else { return }
        enqueue("Getting the share link…") { [self] in
            try await self.checkAccount()
            try await self.ensureShareLink(remake: force)
        }
    }

    /// Stops sharing and starts again with a new link, for when the old one is stuck.
    func restartSharing() {
        guard role == .child, let zoneID else { return }
        enqueue("Making a new share link…") { [self] in
            let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
            _ = try? await self.container.privateCloudDatabase.modifyRecords(saving: [], deleting: [shareID])
            self.shareURL = nil
            self.defaults.removeObject(forKey: "sync.shareURL")
            try await self.checkAccount()
            try await self.ensureShareLink(remake: true)
        }
    }

    /// Stops sharing. Parents' phones lose access. The iPad keeps its data.
    func stopSharing() {
        guard role == .child, let zoneID else { return }
        enqueue("Stopping sharing…") { [self] in
            let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
            _ = try? await self.container.privateCloudDatabase.modifyRecords(saving: [], deleting: [shareID])
            self.setRole(.off)
            self.shareURL = nil
            self.defaults.removeObject(forKey: "sync.shareURL")
        }
    }

    // MARK: Parent phone: join and leave

    /// Called when a parent opens the share link and iOS hands it to the app.
    func accept(_ metadata: CKShare.Metadata) {
        guard Self.isAvailable else { return }
        enqueue("Joining…") { [self] in
            _ = try await self.container.accept(metadata)
            let zoneID = metadata.share.recordID.zoneID
            // A new family zone: start fresh, not from another zone's place or copies.
            self.defaults.removeObject(forKey: "sync.token.parent")
            self.forgetServerCopies()
            self.defaults.set(zoneID.zoneName, forKey: "sync.zoneName")
            self.defaults.set(zoneID.ownerName, forKey: "sync.zoneOwner")
            self.defaults.set(Date(), forKey: "sync.lastTickSeen")
            self.setRole(.parent)
            self.setMode(.share)
            try await self.subscribeToChanges()
            UIApplication.shared.registerForRemoteNotifications()
            await self.requestNotificationPermission()
            try await self.pullAndMerge(replaceLocal: true)
        }
    }

    /// Leaves the family share on this phone.
    func leave() {
        guard role == .parent, let zoneID else { return }
        enqueue("Unlinking…") { [self] in
            let shareID = CKRecord.ID(recordName: CKRecordNameZoneWideShare, zoneID: zoneID)
            _ = try? await self.container.sharedCloudDatabase.modifyRecords(saving: [], deleting: [shareID])
            self.setRole(.off)
            self.defaults.removeObject(forKey: "sync.zoneName")
            self.defaults.removeObject(forKey: "sync.zoneOwner")
        }
    }

    // MARK: Syncing

    /// Fetches the latest boards, merges them, and sends back every board that changed.
    /// Then sends any waiting tick alerts and photos, and fetches photos this device lacks.
    func syncNow() {
        guard Self.isAvailable, role != .off else { return }
        enqueue(nil) { [self] in
            self.problems.removeAll()
            self.accountState = try? await self.container.accountStatus()
            if !self.subscribedThisLaunch {
                self.subscribedThisLaunch = true
                do {
                    if self.mode == .code { try await self.codeSubscribe() } else { try await self.subscribeToChanges() }
                } catch {
                    self.subscribedThisLaunch = false
                    self.noteProblem("alerts", error)
                }
            }
            do {
                if self.mode == .code {
                    try await self.codePull(replaceLocal: false)
                } else {
                    try await self.pullAndMerge(replaceLocal: false)
                }
            } catch {
                self.finishedFetch()
                throw error
            }
            self.finishedFetch()
            if self.mode == .code {
                try await self.codePush()
            } else {
                try await self.pushBoards()
                if self.role == .child && self.shareURL == nil {
                    try await self.ensureShareLink()
                }
            }
            await self.sendWaitingTicks()
            await self.sendNewPhotos()
            await self.fetchMissingPhotos()
            if self.problems.isEmpty { self.markSynced() } else { throw SyncError.partly(self.problems) }
        }
    }

    /// Fetches and merges, and returns when done. For pull to refresh.
    func refresh() async {
        syncNow()
        await queue?.value
    }

    /// Used when a silent push arrives: fetch, then send anything waiting.
    /// Returns when finished, so iOS keeps the app awake long enough.
    func handleRemoteNotification() async {
        guard Self.isAvailable, role != .off else { return }
        syncNow()
        await queue?.value
    }

    /// Called when the app goes to the background: sends anything changed in the last
    /// moments (a tick just before the iPad sleeps, a change just before a phone locks),
    /// asking iOS for a little extra time to finish.
    func sendBeforeSleep() {
        guard Self.isAvailable, role != .off else { return }
        let app = UIApplication.shared
        var taskID = UIBackgroundTaskIdentifier.invalid
        taskID = app.beginBackgroundTask(withName: "Little Missions sync") {
            app.endBackgroundTask(taskID)
            taskID = .invalid
        }
        pushTask?.cancel()
        syncNow()
        let waiting = queue
        Task { @MainActor in
            await waiting?.value
            if taskID != .invalid { app.endBackgroundTask(taskID) }
        }
    }

    private func schedulePush() {
        guard role != .off, !isApplyingRemote else { return }
        pushTask?.cancel()
        pushTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard !Task.isCancelled else { return }
            self?.syncNow()
        }
    }

    private func pullAndMerge(replaceLocal: Bool) async throws {
        guard let zoneID, let store else { return }
        var newTicks: [(String, Date)] = []
        var token = loadToken()
        var moreComing = true
        while moreComing {
            let changes = try await database.recordZoneChanges(inZoneWith: zoneID, since: token)
            for (_, result) in changes.modificationResultsByID {
                guard case .success(let modification) = result else { continue }
                let record = modification.record
                if record.recordType == "Board", let raw = record["json"] as? Data,
                   let remote = try? SyncMerge.board(fromPayload: raw) {
                    noteServerCopy(record, data: remote, name: record.recordID.recordName)
                    noteFetched(record.recordID.recordName)
                    let owner = profileID(fromBoardRecord: record.recordID.recordName) ?? ChildProfile.mainID
                    if owner != store.profileID {
                        store.mergeInactive(remote, for: owner)
                        continue
                    }
                    let merged = replaceLocal
                        ? SyncMerge.merge(local: Self.keepingLocalSettings(store.data, into: remote), remote: remote)
                        : SyncMerge.merge(local: store.data, remote: remote)
                    isApplyingRemote = true
                    store.applySynced(merged)
                    isApplyingRemote = false
                } else if record.recordType == "Proof", let jpeg = record["photo"] as? Data {
                    let id = String(record.recordID.recordName.dropFirst("proof-".count))
                    if !PhotoStore.exists(id) { PhotoStore.store(jpeg, id: id) }
                } else if record.recordType == "Tick",
                          let title = record["title"] as? String,
                          let date = record["date"] as? Date {
                    newTicks.append((title, date))
                }
            }
            saveToken(changes.changeToken)
            token = changes.changeToken
            moreComing = changes.moreComing
        }
        notifyAboutTicks(newTicks)
        markSynced()
    }

    /// Sends every child's board that changed (and removed children's boards, so the
    /// removal spreads). One board failing doesn't stop the others.
    private func pushBoards() async throws {
        guard let store else { return }
        var firstError: Error?
        for id in boardIDsToSend() {
            do {
                try await pushBoard(profileID: id)
            } catch {
                firstError = firstError ?? error
                noteProblem(boardRecordName(for: id), error)
            }
        }
        _ = store
        if let firstError { throw firstError }
    }

    /// Sends one child's board. If another device saved first, iCloud refuses;
    /// then the two copies are merged and sent again, so nobody's change is lost.
    private func pushBoard(profileID id: String) async throws {
        guard let zoneID, let store else { return }
        let name = boardRecordName(for: id)
        let recordID = CKRecord.ID(recordName: name, zoneID: zoneID)
        // After a launch this device hasn't seen the record yet (only changes are
        // fetched), so get iCloud's copy first rather than have the save refused.
        if serverBoards[name]?.recordID.zoneID != zoneID {
            serverBoards[name] = nil
            do {
                absorbServerBoard(try await database.record(for: recordID), name: name)
            } catch let error as CKError where error.code == .unknownItem {
                // Not saved yet: the first save makes it.
            }
        }
        for attempt in 0..<3 {
            guard let data = store.storedData(for: id) else { return }
            let shareable = SyncMerge.shareable(data)
            if serverHasSame(shareable, name: name) { noteSent(name); return }
            let record = serverBoards[name] ?? CKRecord(recordType: "Board", recordID: recordID)
            record["json"] = try SyncMerge.payload(data) as CKRecordValue
            record["updated"] = Date() as CKRecordValue
            do {
                let saved = try await Self.save([record], in: database, policy: .ifServerRecordUnchanged)
                noteServerCopy(saved.first, data: shareable, name: name)
                noteSent(name)
                return
            } catch let error as CKError where error.code == .serverRecordChanged && attempt < 2 {
                guard let server = error.serverRecord else { throw error }
                absorbServerBoard(server, name: name)
            }
        }
    }

    /// Takes iCloud's copy of a board: remembers it and merges it into the
    /// right child's board on this device.
    private func absorbServerBoard(_ server: CKRecord, name: String) {
        guard let store else { return }
        let remote = (server["json"] as? Data).flatMap { try? SyncMerge.board(fromPayload: $0) }
        noteServerCopy(server, data: remote, name: name)
        guard let remote else { return }
        let owner = profileID(fromBoardRecord: name) ?? ChildProfile.mainID
        if owner == store.profileID {
            isApplyingRemote = true
            store.applySynced(SyncMerge.merge(local: store.data, remote: remote))
            isApplyingRemote = false
        } else {
            store.mergeInactive(remote, for: owner)
        }
    }

    private func boardRecord(from data: AppData, profileID: String, zoneID: CKRecordZone.ID) throws -> CKRecord {
        let record = CKRecord(recordType: "Board", recordID: CKRecord.ID(recordName: boardRecordName(for: profileID), zoneID: zoneID))
        record["json"] = try SyncMerge.payload(data) as CKRecordValue
        record["updated"] = Date() as CKRecordValue
        return record
    }

    /// When a phone joins, its own starter data should not replace the child's board.
    private static func keepingLocalSettings(_ local: AppData, into remote: AppData) -> AppData {
        var copy = remote
        copy.settings = local.settings
        copy.lastEdit = .distantPast
        return copy
    }

    // MARK: Ticks and notifications

    /// On the child's iPad, each tick is saved so parents' phones can be told.
    /// It waits in a queue until iCloud has it, so a tick made offline still gets told.
    private func recordTick(_ title: String) {
        guard role == .child else { return }
        var waiting = waitingTicks
        waiting.append(WaitingTick(text: tickText(title), date: Date()))
        waitingTicks = Array(waiting.suffix(50))
        Task { await self.sendWaitingTicks() }
    }

    struct WaitingTick: Codable {
        var text: String
        var date: Date
    }

    private var waitingTicks: [WaitingTick] {
        get {
            guard let raw = defaults.data(forKey: "sync.waitingTicks") else { return [] }
            return (try? JSONDecoder.app.decode([WaitingTick].self, from: raw)) ?? []
        }
        set { defaults.set(try? JSONEncoder.app.encode(newValue), forKey: "sync.waitingTicks") }
    }

    private var sendingTicks = false

    /// Sends queued tick alerts. Ones older than a day are dropped (the news is stale).
    func sendWaitingTicks() async {
        guard !sendingTicks, role == .child else { return }
        let fresh = waitingTicks.filter { Date().timeIntervalSince($0.date) < 86_400 }
        guard !fresh.isEmpty else { waitingTicks = []; return }
        sendingTicks = true
        defer { sendingTicks = false }
        var records: [CKRecord] = []
        let db: CKDatabase
        if mode == .code {
            guard let code = familyCode else { return }
            db = publicDB
            for tick in fresh {
                guard let blob = try? Self.lock(Data(tick.text.utf8), code: code) else { continue }
                let record = CKRecord(recordType: "FamilyTick")
                record["family"] = Self.familyID(for: code) as CKRecordValue
                record["date"] = tick.date as CKRecordValue
                record["blob"] = blob as CKRecordValue
                records.append(record)
            }
        } else {
            guard let zoneID else { return }
            db = container.privateCloudDatabase
            for tick in fresh {
                let record = CKRecord(recordType: "Tick", recordID: CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID))
                record["title"] = tick.text as CKRecordValue
                record["date"] = tick.date as CKRecordValue
                records.append(record)
            }
        }
        do {
            try await Self.save(records, in: db, policy: .allKeys)
            let sent = Set(fresh.map(\.date))
            waitingTicks = waitingTicks.filter { !sent.contains($0.date) }
        } catch {
            noteProblem("alerts", error)
        }
        if mode == .code { await removeOldCodeTicks() } else { await removeOldTicks() }
    }

    /// The iPad clears its own tick alerts after a week, once a day.
    private func removeOldCodeTicks() async {
        let key = "sync.lastCodeTickCleanup"
        if let last = defaults.object(forKey: key) as? Date, Date().timeIntervalSince(last) < 86_400 { return }
        guard let code = familyCode else { return }
        defaults.set(Date(), forKey: key)
        let cutoff = Date().addingTimeInterval(-7 * 86_400)
        let query = CKQuery(recordType: "FamilyTick",
                            predicate: NSPredicate(format: "family == %@ AND date < %@", Self.familyID(for: code), cutoff as NSDate))
        guard let response = try? await publicDB.records(matching: query, desiredKeys: ["date"], resultsLimit: 200) else { return }
        let ids = response.matchResults.map(\.0)
        if !ids.isEmpty { _ = try? await publicDB.modifyRecords(saving: [], deleting: ids) }
    }

    private func removeOldTicks() async {
        let key = "sync.lastTickCleanup"
        if let last = defaults.object(forKey: key) as? Date, Date().timeIntervalSince(last) < 86_400 { return }
        defaults.set(Date(), forKey: key)
        guard let zoneID else { return }
        let cutoff = Date().addingTimeInterval(-7 * 86_400)
        // Look through the zone without a query, so no extra iCloud set-up is needed.
        // Only the date is fetched, so old photos aren't downloaded just to delete them.
        var old: [CKRecord.ID] = []
        var token: CKServerChangeToken?
        var moreComing = true
        while moreComing {
            guard let changes = try? await container.privateCloudDatabase.recordZoneChanges(
                inZoneWith: zoneID, since: token, desiredKeys: ["date"]) else { return }
            old += changes.modificationResultsByID.compactMap { id, result -> CKRecord.ID? in
                guard case .success(let m) = result, m.record.recordType == "Tick",
                      let date = m.record["date"] as? Date, date < cutoff else { return nil }
                return id
            }
            token = changes.changeToken
            moreComing = changes.moreComing
        }
        if !old.isEmpty {
            _ = try? await container.privateCloudDatabase.modifyRecords(saving: [], deleting: old)
        }
    }

    private func notifyAboutTicks(_ ticks: [(String, Date)]) {
        guard role == .parent, !ticks.isEmpty else { return }
        let lastSeen = defaults.object(forKey: "sync.lastTickSeen") as? Date ?? .distantPast
        let fresh = ticks.filter { $0.1 > lastSeen }.sorted { $0.1 < $1.1 }
        guard let newest = fresh.last else { return }
        defaults.set(newest.1, forKey: "sync.lastTickSeen")
        // With a family code, iCloud itself shows an alert on the phone for each tick, even
        // when the app is closed. The detailed one is only added while the app is open,
        // so nothing shows twice.
        if mode == .code && UIApplication.shared.applicationState != .active { return }
        for raw in fresh.suffix(5) {
            // Ticks carry the child's name as "Name|what", so phones know which child.
            let parts = raw.0.split(separator: "|", maxSplits: 1).map(String.init)
            let fallback = store?.settings.parentName ?? "Your child"
            let name = parts.count == 2 ? (parts[0].isEmpty ? fallback : parts[0]) : fallback
            let tick = (parts.count == 2 ? parts[1] : raw.0, raw.1)
            let content = UNMutableNotificationContent()
            content.title = "Little Missions"
            if tick.0.hasPrefix("asked to swap stars for ") {
                content.body = "\(name) \(tick.0). Open Little Missions to say yes or not now."
            } else if tick.0.hasPrefix("swapped stars for ") {
                content.body = "\(name) \(tick.0). It is waiting for you to give it."
            } else {
                content.body = "\(name) ticked off \(tick.0)."
            }
            content.sound = .default
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }

    func requestNotificationPermission() async {
        let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge])) ?? false
        notificationsAllowed = granted
    }

    func refreshNotificationPermission() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        notificationsAllowed = settings.authorizationStatus == .authorized
    }

    /// Silent pushes when anything in the family zone changes.
    private func subscribeToChanges() async throws {
        let id = role == .parent ? "shared-changes" : "private-changes"
        let subscription = CKDatabaseSubscription(subscriptionID: id)
        let info = CKSubscription.NotificationInfo()
        info.shouldSendContentAvailable = true
        subscription.notificationInfo = info
        _ = try await database.modifySubscriptions(saving: [subscription], deleting: [])
    }

    // MARK: Family join code

    // The iPad makes a long random code. The board is saved, locked with that
    // code, in the app's shared iCloud area, under a name made from the code.
    // Phones that know the code can find it, read it and change it. A new
    // code moves the board and leaves old phones behind. No Apple share links.

    private static let codeAlphabet = Array("ABCDEFGHJKMNPQRSTUVWXYZ23456789")

    /// 12 characters, about 59 bits, shown as ABCD-EFGH-JKMN.
    static func makeCode() -> String {
        var chars: [Character] = []
        for _ in 0..<12 { chars.append(codeAlphabet.randomElement()!) }
        let s = String(chars)
        return [s.prefix(4), s.dropFirst(4).prefix(4), s.suffix(4)].map(String.init).joined(separator: "-")
    }

    /// Upper case, letters and numbers only, so "abcd efgh-jkmn" works too.
    static func normalized(_ code: String) -> String {
        String(code.uppercased().filter { codeAlphabet.contains($0) })
    }

    /// The link a QR code holds. The iPhone Camera opens it in Little Missions.
    static func joinURL(for code: String) -> URL? {
        URL(string: "littlemissions://join/\(normalized(code))")
    }

    /// Reads a code from a join link, or nil.
    static func code(from url: URL) -> String? {
        guard url.scheme == "littlemissions", url.host == "join" else { return nil }
        let code = normalized(url.lastPathComponent)
        return code.count == 12 ? code : nil
    }

    private static func familyID(for code: String) -> String {
        let digest = SHA256.hash(data: Data(("lm1-family-" + normalized(code)).utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func key(for code: String) -> SymmetricKey {
        SymmetricKey(data: SHA256.hash(data: Data(("lm1-key-" + normalized(code)).utf8)))
    }

    private static func lock(_ data: Data, code: String) throws -> Data {
        guard let combined = try AES.GCM.seal(data, using: key(for: code)).combined else { throw SyncError.wrongCode }
        return combined
    }

    private static func unlock(_ data: Data, code: String) throws -> Data {
        try AES.GCM.open(AES.GCM.SealedBox(combined: data), using: key(for: code))
    }

    private var publicDB: CKDatabase { container.publicCloudDatabase }

    private func boardID(for code: String, profileID: String = ChildProfile.mainID) -> CKRecord.ID {
        let base = "board-" + Self.familyID(for: code)
        return CKRecord.ID(recordName: profileID == ChildProfile.mainID ? base : base + "-" + profileID)
    }

    /// "Name|what", so phones can say which child ticked a job.
    private func tickText(_ title: String) -> String {
        "\((store?.settings.childName ?? "").replacingOccurrences(of: "|", with: " "))|\(title)"
    }

    /// Child's iPad: start linking with a join code (or make a new one).
    func startCodeSharing() {
        guard Self.isAvailable, store != nil else { return }
        enqueue("Making a family code…") { [self] in
            try await self.checkAccount()
            let code = Self.makeCode()
            for profile in self.store?.profiles ?? [] {
                try await self.saveCodeBoard(code: code, profileID: profile.id)
            }
            if let old = self.familyCode, self.mode == .code, self.role == .child {
                _ = try? await self.publicDB.modifyRecords(saving: [], deleting: [self.boardID(for: old)])
            }
            self.familyCode = code
            self.defaults.set(code, forKey: "sync.familyCode")
            self.setRole(.child)
            self.setMode(.code)
            try await self.codeSubscribe()
            UIApplication.shared.registerForRemoteNotifications()
        }
    }

    /// Parent's phone: join with a code that was scanned or typed.
    func join(code raw: String) {
        guard Self.isAvailable else { return }
        let code = Self.normalized(raw)
        enqueue("Joining…") { [self] in
            guard code.count == 12 else { throw SyncError.wrongCode }
            try await self.checkAccount()
            // Check the code finds a board before linking.
            self.forgetServerCopies()
            guard try await self.fetchCodeBoard(code: code) != nil else { throw SyncError.wrongCode }
            self.familyCode = code
            self.defaults.set(code, forKey: "sync.familyCode")
            self.defaults.set(Date(), forKey: "sync.lastTickSeen")
            self.setRole(.parent)
            self.setMode(.code)
            try await self.codePull(replaceLocal: true)
            try await self.codeSubscribe()
            UIApplication.shared.registerForRemoteNotifications()
            await self.requestNotificationPermission()
        }
    }

    /// Stops code linking on this device. On the iPad the board is removed from iCloud, so phones lose access.
    func stopCode() {
        guard mode == .code else { return }
        enqueue("Unlinking…") { [self] in
            if self.role == .child, let code = self.familyCode {
                _ = try? await self.publicDB.modifyRecords(saving: [], deleting: [self.boardID(for: code)])
            }
            let ids = ["code-board", "code-ticks", "code-ticks-alert"]
            _ = try? await self.publicDB.modifySubscriptions(saving: [], deleting: ids)
            self.familyCode = nil
            self.defaults.removeObject(forKey: "sync.familyCode")
            self.setRole(.off)
            self.setMode(.share)
        }
    }

    /// A board from iCloud, or nil when it hasn't been saved yet.
    private func fetchCodeBoard(code: String, profileID: String = ChildProfile.mainID) async throws -> AppData? {
        let record: CKRecord
        do {
            record = try await publicDB.record(for: boardID(for: code, profileID: profileID))
        } catch let error as CKError where error.code == .unknownItem {
            return nil
        }
        guard let blob = record["blob"] as? Data else { throw SyncError.wrongCode }
        let raw = try Self.unlock(blob, code: code)
        let data = try SyncMerge.board(fromPayload: raw)
        noteServerCopy(record, data: data, name: record.recordID.recordName)
        noteFetched(record.recordID.recordName)
        return data
    }

    private func saveCodeBoard(code: String, profileID: String? = nil) async throws {
        guard let store else { return }
        let id = profileID ?? store.profileID
        let recordID = boardID(for: code, profileID: id)
        let name = recordID.recordName
        for attempt in 0..<3 {
            guard let data = store.storedData(for: id) else { return }
            let shareable = SyncMerge.shareable(data)
            if serverHasSame(shareable, name: name) { noteSent(name); return }
            let record = serverBoards[name] ?? CKRecord(recordType: "FamilyBoard", recordID: recordID)
            let raw = try SyncMerge.payload(data)
            record["family"] = Self.familyID(for: code) as CKRecordValue
            record["blob"] = try Self.lock(raw, code: code) as CKRecordValue
            record["updated"] = Date() as CKRecordValue
            do {
                // Only saves if nobody else saved since this device last looked.
                let saved = try await Self.save([record], in: publicDB, policy: .ifServerRecordUnchanged)
                noteServerCopy(saved.first, data: shareable, name: name)
                noteSent(name)
                return
            } catch let error as CKError where error.code == .serverRecordChanged && attempt < 2 {
                guard let server = error.serverRecord else { throw error }
                let remote = (server["blob"] as? Data)
                    .flatMap { try? Self.unlock($0, code: code) }
                    .flatMap { try? SyncMerge.board(fromPayload: $0) }
                noteServerCopy(server, data: remote, name: name)
                guard let remote else { return }
                if id == store.profileID {
                    isApplyingRemote = true
                    store.applySynced(SyncMerge.merge(local: store.data, remote: remote))
                    isApplyingRemote = false
                } else {
                    store.mergeInactive(remote, for: id)
                }
            }
        }
    }

    private func codePull(replaceLocal: Bool) async throws {
        guard let code = familyCode, let store else { return }
        // Other children's boards (found by the family name), then this child's.
        let base = "board-" + Self.familyID(for: code)
        let query = CKQuery(recordType: "FamilyBoard", predicate: NSPredicate(format: "family == %@", Self.familyID(for: code)))
        do {
            let response = try await publicDB.records(matching: query, resultsLimit: 50)
            for (id, result) in response.matchResults {
                guard id.recordName.hasPrefix(base + "-") else { continue }
                do {
                    let record = try result.get()
                    guard let blob = record["blob"] as? Data else { continue }
                    let other = try SyncMerge.board(fromPayload: try Self.unlock(blob, code: code))
                    noteServerCopy(record, data: other, name: id.recordName)
                    noteFetched(id.recordName)
                    let owner = String(id.recordName.dropFirst(base.count + 1))
                    if owner != store.profileID { store.mergeInactive(other, for: owner) }
                } catch {
                    noteProblem(id.recordName, error)
                }
            }
        } catch {
            // The other children's boards couldn't be looked up this time. Say so, but carry on.
            noteProblem("other-boards", error)
        }
        // This child's board. Not saved yet (a child just added here): the push makes it.
        if let remote = try await fetchCodeBoard(code: code, profileID: store.profileID) {
            let merged = replaceLocal
                ? SyncMerge.merge(local: Self.keepingLocalSettings(store.data, into: remote), remote: remote)
                : SyncMerge.merge(local: store.data, remote: remote)
            isApplyingRemote = true
            store.applySynced(merged)
            isApplyingRemote = false
        }
        if role == .parent {
            do { try await codeFetchTicks(code: code) } catch { noteProblem("alerts", error) }
        }
    }

    /// Sends every child's board that changed. One board failing doesn't stop the others.
    private func codePush() async throws {
        guard let code = familyCode else { return }
        var firstError: Error?
        for id in boardIDsToSend() {
            do {
                try await saveCodeBoard(code: code, profileID: id)
            } catch {
                firstError = firstError ?? error
                noteProblem(boardID(for: code, profileID: id).recordName, error)
            }
        }
        if let firstError { throw firstError }
    }

    private func codeFetchTicks(code: String) async throws {
        let lastSeen = defaults.object(forKey: "sync.lastTickSeen") as? Date ?? Date().addingTimeInterval(-3600)
        let predicate = NSPredicate(format: "family == %@ AND date > %@", Self.familyID(for: code), lastSeen as NSDate)
        let query = CKQuery(recordType: "FamilyTick", predicate: predicate)
        query.sortDescriptors = [NSSortDescriptor(key: "date", ascending: true)]
        var ticks: [(String, Date)] = []
        var (results, cursor) = try await publicDB.records(matching: query, resultsLimit: 50)
        var pages = 0
        while true {
            for (_, result) in results {
                guard case .success(let record) = result,
                      let blob = record["blob"] as? Data,
                      let date = record["date"] as? Date,
                      let raw = try? Self.unlock(blob, code: code),
                      let title = String(data: raw, encoding: .utf8) else { continue }
                ticks.append((title, date))
            }
            pages += 1
            guard let next = cursor, pages < 4 else { break }
            (results, cursor) = try await publicDB.records(continuingMatchFrom: next, resultsLimit: 50)
        }
        notifyAboutTicks(ticks)
    }

    /// Silent pushes when the board changes, and on phones when a job is ticked.
    private func codeSubscribe() async throws {
        guard let code = familyCode else { return }
        let family = Self.familyID(for: code)
        let info = CKSubscription.NotificationInfo()
        info.shouldSendContentAvailable = true
        var subs: [CKSubscription] = []
        let board = CKQuerySubscription(recordType: "FamilyBoard", predicate: NSPredicate(format: "family == %@", family),
                                        subscriptionID: "code-board", options: [.firesOnRecordUpdate, .firesOnRecordCreation])
        board.notificationInfo = info
        subs.append(board)
        if role == .parent {
            // A visible alert, so parents hear about a tick even when the app is closed or
            // iOS is saving battery (quiet pings can arrive late or not at all).
            let tickInfo = CKSubscription.NotificationInfo()
            tickInfo.title = "Little Missions"
            tickInfo.alertBody = "Something new on the family iPad. Open Little Missions to see it."
            tickInfo.soundName = "default"
            tickInfo.shouldSendContentAvailable = false
            let ticks = CKQuerySubscription(recordType: "FamilyTick", predicate: NSPredicate(format: "family == %@", family),
                                            subscriptionID: "code-ticks-alert", options: [.firesOnRecordCreation])
            ticks.notificationInfo = tickInfo
            subs.append(ticks)
        }
        // The old quiet tick ping is replaced by the visible one.
        _ = try await publicDB.modifySubscriptions(saving: subs, deleting: role == .parent ? ["code-ticks"] : [])
    }

    // MARK: Photo proof

    /// Photos used on any board (job pictures, mission step pictures, photo proof).
    private func photosInUse() -> Set<String> {
        guard let store else { return [] }
        var ids = Set<String>()
        for id in store.profiles.map(\.id) {
            guard let board = store.storedData(for: id) else { continue }
            ids.formUnion(board.tiles.compactMap(\.photoID))
            ids.formUnion(board.missions.flatMap { $0.steps.compactMap(\.photoID) })
            ids.formUnion(board.tileProofs.values.flatMap { $0.values })
        }
        return ids
    }

    private var sentPhotos: Set<String> {
        get { Set(defaults.stringArray(forKey: "sync.sentPhotos") ?? []) }
        set { defaults.set(Array(newValue), forKey: "sync.sentPhotos") }
    }

    private func photoRecordID(_ photoID: String) -> CKRecord.ID? {
        if mode == .code {
            guard let code = familyCode else { return nil }
            return CKRecord.ID(recordName: "proof-\(Self.familyID(for: code))-\(photoID)")
        }
        guard let zoneID else { return nil }
        return CKRecord.ID(recordName: "proof-\(photoID)", zoneID: zoneID)
    }

    /// Sends photos taken or picked on this device (any device, not just the iPad), a few
    /// at a time. Ones that fail are tried again next time.
    func sendNewPhotos() async {
        var sent = sentPhotos
        let waiting = photosInUse().subtracting(sent).filter { PhotoStore.exists($0) }
        for photoID in waiting.prefix(5) {
            guard let jpeg = PhotoStore.jpegData(photoID), let recordID = photoRecordID(photoID) else { continue }
            let record: CKRecord
            let db: CKDatabase
            if mode == .code {
                guard let code = familyCode, let blob = try? Self.lock(jpeg, code: code) else { continue }
                record = CKRecord(recordType: "FamilyProof", recordID: recordID)
                record["family"] = Self.familyID(for: code) as CKRecordValue
                record["blob"] = blob as CKRecordValue
                db = publicDB
            } else {
                record = CKRecord(recordType: "Proof", recordID: recordID)
                record["photo"] = jpeg as CKRecordValue
                db = database
            }
            record["date"] = Date() as CKRecordValue
            do {
                try await Self.save([record], in: db, policy: .ifServerRecordUnchanged)
                sent.insert(photoID)
            } catch let error as CKError where error.code == .serverRecordChanged {
                sent.insert(photoID)  // Already in iCloud.
            } catch {
                if (try? await db.record(for: recordID)) != nil {
                    sent.insert(photoID)  // Another device already sent it.
                } else {
                    noteProblem("photos", error)
                    break
                }
            }
        }
        sentPhotos = sent
    }

    /// Fetches photos this device doesn't have yet, a few at a time.
    func fetchMissingPhotos() async {
        let missing = photosInUse().filter { !PhotoStore.exists($0) }
        var got = false
        var sent = sentPhotos
        for photoID in missing.prefix(8) {
            guard await fetchProof(photoID) else { continue }
            got = true
            sent.insert(photoID)  // It came from iCloud, so it never needs sending.
        }
        sentPhotos = sent
        if got { store?.photosArrived() }
    }

    /// Gets a proof photo from iCloud when this device doesn't have it yet.
    func fetchProof(_ photoID: String) async -> Bool {
        if PhotoStore.exists(photoID) { return true }
        guard Self.isAvailable, role != .off else { return false }
        do {
            if mode == .code {
                guard let code = familyCode else { return false }
                let record = try await publicDB.record(for: CKRecord.ID(recordName: "proof-\(Self.familyID(for: code))-\(photoID)"))
                guard let blob = record["blob"] as? Data else { return false }
                PhotoStore.store(try Self.unlock(blob, code: code), id: photoID)
            } else {
                guard let zoneID else { return false }
                let record = try await database.record(for: CKRecord.ID(recordName: "proof-\(photoID)", zoneID: zoneID))
                guard let jpeg = record["photo"] as? Data else { return false }
                PhotoStore.store(jpeg, id: photoID)
            }
            return true
        } catch {
            return false
        }
    }

    // MARK: What happened, per board

    /// When each board was last sent and fetched, and any problem, by iCloud record name.
    struct BoardSync: Equatable {
        var sent: Date?
        var fetched: Date?
        var problem: String?
    }

    @Published private(set) var boardSync: [String: BoardSync] = [:]
    /// Problems in the current sync, by board (or "alerts", "photos", "other-boards").
    private var problems: [String: String] = [:]
    /// This device's iCloud account, checked at each sync, to explain refusals plainly.
    private var accountState: CKAccountStatus?

    /// The iCloud record name for a child's board on this device's link.
    func recordName(forChild id: String) -> String? {
        switch mode {
        case .code: return familyCode.map { boardID(for: $0, profileID: id).recordName }
        case .share: return role == .off ? nil : boardRecordName(for: id)
        }
    }

    private func noteFetched(_ name: String) {
        boardSync[name, default: BoardSync()].fetched = Date()
    }

    private func noteSent(_ name: String) {
        boardSync[name, default: BoardSync()].sent = Date()
        boardSync[name]?.problem = nil
    }

    private func noteProblem(_ name: String, _ error: Error) {
        let text = explain(error)
        problems[name] = text
        boardSync[name, default: BoardSync()].problem = text
        lastErrorDetail = Self.detail(error)
    }

    /// After the first fetch this launch, a parent's phone may make today's plans.
    private func finishedFetch() {
        guard let store else { return }
        if store.waitsForFamilyCopy {
            store.waitsForFamilyCopy = false
            store.ensureUpcomingPlans()
        }
    }

    /// Every child's board, and removed children's boards (so the removal reaches everyone).
    private func boardIDsToSend() -> [String] {
        guard let store else { return [] }
        var ids = [store.profileID] + store.profiles.map(\.id).filter { $0 != store.profileID }
        ids += store.removedProfileIDs.filter { !ids.contains($0) && store.storedData(for: $0) != nil }
        return ids
    }

    /// Plain words for an error, using what is known about this device's iCloud account.
    func explain(_ error: Error) -> String {
        if let ck = error as? CKError, ck.code == .permissionFailure || ck.code == .notAuthenticated {
            switch accountState {
            case .noAccount?:
                return "This device isn't signed in to iCloud, so its changes can't be sent. Sign in under Settings, then tap Try again."
            case .restricted?:
                return "iCloud is restricted on this device (often Screen Time on a child's account), so its changes can't be sent."
            case .temporarilyUnavailable?:
                return "iCloud isn't ready on this device yet. Open Settings and check the iCloud account, then tap Try again."
            default:
                return "iCloud won't let this device save. In Settings, tap the name at the top, then iCloud, and check Little Missions is switched on. Then tap Try again."
            }
        }
        return Self.describe(error)
    }

    // MARK: Helpers

    /// Saves records and throws if iCloud refused any of them.
    /// (iCloud can refuse one record without failing the whole call.)
    @discardableResult
    private static func save(_ records: [CKRecord], in db: CKDatabase,
                             policy: CKModifyRecordsOperation.RecordSavePolicy = .changedKeys) async throws -> [CKRecord] {
        let result = try await db.modifyRecords(saving: records, deleting: [], savePolicy: policy)
        var saved: [CKRecord] = []
        for record in records {
            switch result.saveResults[record.recordID] {
            case .success(let savedRecord)?: saved.append(savedRecord)
            case .failure(let error)?: throw error
            case nil: break
            }
        }
        return saved
    }

    /// Every detail of an error, for the screen.
    static func detail(_ error: Error) -> String {
        var parts: [String] = []
        if let ck = error as? CKError {
            parts.append("iCloud error \(ck.code.rawValue) (\(String(describing: ck.code)))")
            parts.append(ck.localizedDescription)
            if let server = ck.userInfo["ServerErrorDescription"] as? String { parts.append(server) }
            if let partial = ck.partialErrorsByItemID {
                for (_, inner) in partial.prefix(3) { parts.append("Item: " + inner.localizedDescription) }
            }
        } else {
            parts.append(error.localizedDescription)
        }
        let ns = error as NSError
        parts.append("\(ns.domain) \(ns.code)")
        return parts.joined(separator: "\n")
    }

    private func checkAccount() async throws {
        let status = try await container.accountStatus()
        guard status == .available else {
            throw SyncError.noAccount
        }
    }

    private func enqueue(_ label: String?, _ work: @escaping @MainActor () async throws -> Void) {
        let previous = queue
        queue = Task { [weak self] in
            await previous?.value
            guard let self else { return }
            if let label { self.status = .working(label) }
            do {
                try await work()
                self.status = .idle
                self.lastErrorDetail = nil
            } catch {
                self.status = .failed(self.explain(error))
                if case SyncError.partly = error {} else { self.lastErrorDetail = Self.detail(error) }
            }
        }
    }

    private func markSynced() {
        lastSynced = Date()
        defaults.set(lastSynced, forKey: "sync.lastSynced")
    }

    private var tokenKey: String { "sync.token.\(role.rawValue)" }

    private func loadToken() -> CKServerChangeToken? {
        guard let raw = defaults.data(forKey: tokenKey) else { return nil }
        return try? NSKeyedUnarchiver.unarchivedObject(ofClass: CKServerChangeToken.self, from: raw)
    }

    private func saveToken(_ token: CKServerChangeToken) {
        if let raw = try? NSKeyedArchiver.archivedData(withRootObject: token, requiringSecureCoding: true) {
            defaults.set(raw, forKey: tokenKey)
        }
    }

    enum SyncError: LocalizedError {
        case noAccount
        case noShareLink
        case wrongCode
        /// Some boards, alerts or photos didn't go (what, in plain words).
        case partly([String: String])

        var errorDescription: String? {
            switch self {
            case .partly(let problems):
                let first = problems.sorted { $0.key < $1.key }.first?.value ?? ""
                return problems.count == 1 ? first : "Some changes didn't go. " + first
            case .noAccount: return "Sign in to iCloud in the Settings app on this device, then try again."
            case .noShareLink: return "iCloud saved the share but did not send back a link. Try again in a moment."
            case .wrongCode: return "That code didn't find a board. Check the code on the child's iPad and try again."
            }
        }
    }

    static func describe(_ error: Error) -> String {
        if let ck = error as? CKError {
            switch ck.code {
            case .networkUnavailable, .networkFailure: return "No internet right now. It will try again later."
            case .notAuthenticated: return "Sign in to iCloud in the Settings app on this device."
            case .quotaExceeded: return "iCloud storage is full."
            case .zoneNotFound, .userDeletedZone, .unknownItem: return "The family link has been removed. Set it up again."
            case .changeTokenExpired:
                UserDefaults.standard.removeObject(forKey: "sync.token.child")
                UserDefaults.standard.removeObject(forKey: "sync.token.parent")
                return "Sync needs a fresh start. It will try again."
            default:
                if ck.localizedDescription.contains("FamilyBoard") || ck.localizedDescription.contains("FamilyTick") {
                    return "iCloud is not set up for family codes yet. It needs the one-off setup step."
                }
                if ck.localizedDescription.contains("Cannot create new type") {
                    return "iCloud is not set up for share links yet. It needs a one-off setup step (see the grey text)."
                }
                return ck.localizedDescription
            }
        }
        return error.localizedDescription
    }
}
