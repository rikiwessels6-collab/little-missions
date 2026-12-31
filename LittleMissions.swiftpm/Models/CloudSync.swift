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
        store.onProof = { [weak self] photoID, _ in self?.uploadProof(photoID) }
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

    /// Fetches the latest board, merges it, and sends the merged copy back.
    func syncNow() {
        guard Self.isAvailable, role != .off else { return }
        enqueue(nil) { [self] in
            if !self.subscribedThisLaunch {
                self.subscribedThisLaunch = true
                if self.mode == .code {
                    try? await self.codeSubscribe()
                } else {
                    try? await self.subscribeToChanges()
                }
            }
            if self.mode == .code {
                try await self.codePull(replaceLocal: false)
                try await self.codePush()
                return
            }
            try await self.pullAndMerge(replaceLocal: false)
            try await self.pushBoard()
            if self.role == .child && self.shareURL == nil {
                try await self.ensureShareLink()
            }
        }
    }

    /// Fetches and merges, and returns when done. For pull to refresh.
    func refresh() async {
        syncNow()
        await queue?.value
    }

    /// Used when a silent push arrives. Returns when the fetch is finished.
    func handleRemoteNotification() async {
        guard Self.isAvailable, role != .off else { return }
        do {
            if mode == .code {
                try await codePull(replaceLocal: false)
                return
            }
            try await pullAndMerge(replaceLocal: false)
        } catch {
            status = .failed(Self.describe(error))
            lastErrorDetail = Self.detail(error)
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
                   let remote = try? JSONDecoder.app.decode(AppData.self, from: raw) {
                    noteServerCopy(record, data: remote, name: record.recordID.recordName)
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

    /// Sends this child's board. If another device saved first, iCloud refuses;
    /// then the two copies are merged and sent again, so nobody's change is lost.
    private func pushBoard() async throws {
        guard let zoneID, let store else { return }
        let name = boardRecordName(for: store.profileID)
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
            guard boardRecordName(for: store.profileID) == name else { return }
            let shareable = SyncMerge.shareable(store.data)
            if serverHasSame(shareable, name: name) {
                markSynced()
                return
            }
            let record = serverBoards[name] ?? CKRecord(recordType: "Board", recordID: recordID)
            record["json"] = try JSONEncoder.app.encode(shareable) as CKRecordValue
            record["updated"] = Date() as CKRecordValue
            do {
                let saved = try await Self.save([record], in: database, policy: .ifServerRecordUnchanged)
                noteServerCopy(saved.first, data: shareable, name: name)
                markSynced()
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
        let remote = (server["json"] as? Data).flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) }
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
        record["json"] = try JSONEncoder.app.encode(SyncMerge.shareable(data)) as CKRecordValue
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
    private func recordTick(_ title: String) {
        if mode == .code {
            codeRecordTick(title)
            return
        }
        guard role == .child, let zoneID else { return }
        let record = CKRecord(recordType: "Tick", recordID: CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID))
        record["title"] = tickText(title) as CKRecordValue
        record["date"] = Date() as CKRecordValue
        let db = container.privateCloudDatabase
        Task {
            _ = try? await db.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys)
            await self.removeOldTicks()
        }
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
                guard case .success(let m) = result, m.record.recordType == "Tick" || m.record.recordType == "Proof",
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
            _ = try await self.fetchCodeBoard(code: code)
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
            let ids = ["code-board", "code-ticks"]
            _ = try? await self.publicDB.modifySubscriptions(saving: [], deleting: ids)
            self.familyCode = nil
            self.defaults.removeObject(forKey: "sync.familyCode")
            self.setRole(.off)
            self.setMode(.share)
        }
    }

    private func fetchCodeBoard(code: String, profileID: String = ChildProfile.mainID) async throws -> AppData {
        let record: CKRecord
        do {
            record = try await publicDB.record(for: boardID(for: code, profileID: profileID))
        } catch let error as CKError where error.code == .unknownItem {
            throw SyncError.wrongCode
        }
        guard let blob = record["blob"] as? Data else { throw SyncError.wrongCode }
        let raw = try Self.unlock(blob, code: code)
        let data = try JSONDecoder.app.decode(AppData.self, from: raw)
        noteServerCopy(record, data: data, name: record.recordID.recordName)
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
            if serverHasSame(shareable, name: name) {
                markSynced()
                return
            }
            let record = serverBoards[name] ?? CKRecord(recordType: "FamilyBoard", recordID: recordID)
            let raw = try JSONEncoder.app.encode(shareable)
            record["family"] = Self.familyID(for: code) as CKRecordValue
            record["blob"] = try Self.lock(raw, code: code) as CKRecordValue
            record["updated"] = Date() as CKRecordValue
            do {
                // Only saves if nobody else saved since this device last looked.
                let saved = try await Self.save([record], in: publicDB, policy: .ifServerRecordUnchanged)
                noteServerCopy(saved.first, data: shareable, name: name)
                markSynced()
                return
            } catch let error as CKError where error.code == .serverRecordChanged && attempt < 2 {
                guard let server = error.serverRecord else { throw error }
                let remote = (server["blob"] as? Data)
                    .flatMap { try? Self.unlock($0, code: code) }
                    .flatMap { try? JSONDecoder.app.decode(AppData.self, from: $0) }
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
        if let response = try? await publicDB.records(matching: query, resultsLimit: 20) {
            for (id, result) in response.matchResults {
                guard id.recordName.hasPrefix(base + "-"), case .success(let record) = result,
                      let blob = record["blob"] as? Data,
                      let raw = try? Self.unlock(blob, code: code),
                      let other = try? JSONDecoder.app.decode(AppData.self, from: raw) else { continue }
                noteServerCopy(record, data: other, name: id.recordName)
                let owner = String(id.recordName.dropFirst(base.count + 1))
                if owner != store.profileID { store.mergeInactive(other, for: owner) }
            }
        }
        let remote = try await fetchCodeBoard(code: code, profileID: store.profileID)
        let merged = replaceLocal
            ? SyncMerge.merge(local: Self.keepingLocalSettings(store.data, into: remote), remote: remote)
            : SyncMerge.merge(local: store.data, remote: remote)
        isApplyingRemote = true
        store.applySynced(merged)
        isApplyingRemote = false
        if role == .parent { try? await codeFetchTicks(code: code) }
        markSynced()
    }

    private func codePush() async throws {
        guard let code = familyCode else { return }
        try await saveCodeBoard(code: code)
    }

    private func codeRecordTick(_ title: String) {
        guard role == .child, let code = familyCode else { return }
        let record = CKRecord(recordType: "FamilyTick")
        record["family"] = Self.familyID(for: code) as CKRecordValue
        record["date"] = Date() as CKRecordValue
        guard let blob = try? Self.lock(Data(tickText(title).utf8), code: code) else { return }
        record["blob"] = blob as CKRecordValue
        let db = publicDB
        Task { _ = try? await db.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys) }
    }

    private func codeFetchTicks(code: String) async throws {
        let lastSeen = defaults.object(forKey: "sync.lastTickSeen") as? Date ?? Date().addingTimeInterval(-3600)
        let predicate = NSPredicate(format: "family == %@ AND date > %@", Self.familyID(for: code), lastSeen as NSDate)
        let query = CKQuery(recordType: "FamilyTick", predicate: predicate)
        let (results, _) = try await publicDB.records(matching: query, resultsLimit: 20)
        var ticks: [(String, Date)] = []
        for (_, result) in results {
            guard case .success(let record) = result,
                  let blob = record["blob"] as? Data,
                  let date = record["date"] as? Date,
                  let raw = try? Self.unlock(blob, code: code),
                  let title = String(data: raw, encoding: .utf8) else { continue }
            ticks.append((title, date))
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
            let ticks = CKQuerySubscription(recordType: "FamilyTick", predicate: NSPredicate(format: "family == %@", family),
                                            subscriptionID: "code-ticks", options: [.firesOnRecordCreation])
            ticks.notificationInfo = info
            subs.append(ticks)
        }
        _ = try await publicDB.modifySubscriptions(saving: subs, deleting: [])
    }

    // MARK: Photo proof

    /// Sends a job's proof photo so linked phones can see it.
    private func uploadProof(_ photoID: String) {
        guard Self.isAvailable, role == .child, let jpeg = PhotoStore.jpegData(photoID) else { return }
        if mode == .code {
            guard let code = familyCode, let blob = try? Self.lock(jpeg, code: code) else { return }
            let record = CKRecord(recordType: "FamilyProof", recordID: CKRecord.ID(recordName: "proof-\(Self.familyID(for: code))-\(photoID)"))
            record["family"] = Self.familyID(for: code) as CKRecordValue
            record["blob"] = blob as CKRecordValue
            record["date"] = Date() as CKRecordValue
            let db = publicDB
            Task { _ = try? await db.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys) }
        } else if let zoneID {
            let record = CKRecord(recordType: "Proof", recordID: CKRecord.ID(recordName: "proof-\(photoID)", zoneID: zoneID))
            record["photo"] = jpeg as CKRecordValue
            record["date"] = Date() as CKRecordValue
            let db = container.privateCloudDatabase
            Task { _ = try? await db.modifyRecords(saving: [record], deleting: [], savePolicy: .allKeys) }
        }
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
                self.status = .failed(Self.describe(error))
                self.lastErrorDetail = Self.detail(error)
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

        var errorDescription: String? {
            switch self {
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
