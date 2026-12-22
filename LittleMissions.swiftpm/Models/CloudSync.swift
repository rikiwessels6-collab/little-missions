import Foundation
import CloudKit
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

    enum Status: Equatable {
        case idle
        case working(String)
        case failed(String)
    }

    @Published private(set) var role: Role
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
    private var queue: Task<Void, Never>?

    private let zoneName = "Family"
    private let boardRecordName = "board"
    private let defaults = UserDefaults.standard

    private init() {
        role = Role(rawValue: UserDefaults.standard.string(forKey: "sync.role") ?? "") ?? .off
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
        role = newRole
        defaults.set(newRole.rawValue, forKey: "sync.role")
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

            // Save the board first, then share the whole zone.
            let board = try self.boardRecord(from: store.data, zoneID: zoneID)
            try await Self.save([board], in: db)

            self.setRole(.child)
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
                let board = try boardRecord(from: store.data, zoneID: zoneID)
                try await Self.save([board], in: db)
            }
            share = nil
        }

        if share?.url == nil || share?.publicPermission != .readWrite {
            let toSave = share ?? CKShare(recordZoneID: zoneID)
            toSave[CKShare.SystemFieldKey.title] = "\(store.settings.childName)'s Little Missions" as CKRecordValue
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
        guard Self.isAvailable, role == .child, shareURL == nil || force else { return }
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
            self.defaults.set(zoneID.zoneName, forKey: "sync.zoneName")
            self.defaults.set(zoneID.ownerName, forKey: "sync.zoneOwner")
            self.defaults.set(Date(), forKey: "sync.lastTickSeen")
            self.setRole(.parent)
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
            try await self.pullAndMerge(replaceLocal: false)
            try await self.pushBoard()
            if self.role == .child && self.shareURL == nil {
                try await self.ensureShareLink()
            }
        }
    }

    /// Used when a silent push arrives. Returns when the fetch is finished.
    func handleRemoteNotification() async {
        guard Self.isAvailable, role != .off else { return }
        do {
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
        let token = loadToken()
        let changes = try await database.recordZoneChanges(inZoneWith: zoneID, since: token)
        var newTicks: [(String, Date)] = []
        for (_, result) in changes.modificationResultsByID {
            guard case .success(let modification) = result else { continue }
            let record = modification.record
            if record.recordType == "Board", let raw = record["json"] as? Data,
               let remote = try? JSONDecoder.app.decode(AppData.self, from: raw) {
                let merged = replaceLocal
                    ? SyncMerge.merge(local: Self.keepingLocalSettings(store.data, into: remote), remote: remote)
                    : SyncMerge.merge(local: store.data, remote: remote)
                isApplyingRemote = true
                store.applySynced(merged)
                isApplyingRemote = false
            } else if record.recordType == "Tick",
                      let title = record["title"] as? String,
                      let date = record["date"] as? Date {
                newTicks.append((title, date))
            }
        }
        saveToken(changes.changeToken)
        if changes.moreComing {
            try await pullAndMerge(replaceLocal: false)
        }
        notifyAboutTicks(newTicks)
        markSynced()
    }

    private func pushBoard() async throws {
        guard let zoneID, let store else { return }
        let record = try boardRecord(from: store.data, zoneID: zoneID)
        try await Self.save([record], in: database)
        markSynced()
    }

    private func boardRecord(from data: AppData, zoneID: CKRecordZone.ID) throws -> CKRecord {
        let record = CKRecord(recordType: "Board", recordID: CKRecord.ID(recordName: boardRecordName, zoneID: zoneID))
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
        guard role == .child, let zoneID else { return }
        let record = CKRecord(recordType: "Tick", recordID: CKRecord.ID(recordName: UUID().uuidString, zoneID: zoneID))
        record["title"] = title as CKRecordValue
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
        guard let changes = try? await container.privateCloudDatabase.recordZoneChanges(inZoneWith: zoneID, since: nil) else { return }
        let old = changes.modificationResultsByID.compactMap { id, result -> CKRecord.ID? in
            guard case .success(let m) = result, m.record.recordType == "Tick",
                  let date = m.record["date"] as? Date, date < cutoff else { return nil }
            return id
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
        let name = store?.settings.childName ?? "Your child"
        for tick in fresh.suffix(5) {
            let content = UNMutableNotificationContent()
            content.title = "Little Missions"
            content.body = tick.0.hasPrefix("swapped stars for ")
                ? "\(name) \(tick.0). It is waiting for you to give it."
                : "\(name) ticked off \(tick.0)."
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

        var errorDescription: String? {
            switch self {
            case .noAccount: return "Sign in to iCloud in the Settings app on this device, then try again."
            case .noShareLink: return "iCloud saved the share but did not send back a link. Try again in a moment."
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
                if ck.localizedDescription.contains("Cannot create new type") {
                    return "iCloud is not set up for share links yet. It needs a one-off setup step (see the grey text)."
                }
                return ck.localizedDescription
            }
        }
        return error.localizedDescription
    }
}
