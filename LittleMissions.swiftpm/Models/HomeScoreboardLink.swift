import Foundation

/// Sends a small stars summary to the Home Scoreboard on the wall iPad.
/// Only runs once a grown-up pastes the Home Scoreboard address in Settings.
/// Sends the child's name, star counts and today's mission count, nothing else.
@MainActor
enum HomeScoreboardLink {
    private static let addressKey = "homeScoreboard.address"
    private static var pending: Task<Void, Never>?
    private static var lastSent: String?

    /// Kept on this device only (not synced to the family's other devices).
    static var address: String {
        get { UserDefaults.standard.string(forKey: addressKey) ?? "" }
        set {
            UserDefaults.standard.set(newValue.trimmingCharacters(in: .whitespacesAndNewlines), forKey: addressKey)
            lastSent = nil
        }
    }

    /// Only a Google Apps Script web app address with its key is accepted.
    static func isValid(_ text: String) -> Bool {
        guard let parts = URLComponents(string: text.trimmingCharacters(in: .whitespacesAndNewlines)),
              parts.scheme == "https", parts.host == "script.google.com",
              parts.path.hasPrefix("/macros/s/"),
              let key = parts.queryItems?.first(where: { $0.name == "k" })?.value, !key.isEmpty
        else { return false }
        return true
    }

    /// Called after each save. Waits a few seconds so a burst of ticks sends once.
    static func schedule(from store: MissionStore) {
        let target = address
        guard isValid(target), let url = URL(string: target) else { return }
        let today = DateKey.today
        let tileIDs = DayPart.allCases.flatMap { store.tiles(for: $0).map(\.id) }
        let payload: [String: Any] = [
            "child": store.settings.childName,
            "stars": store.starsToSpend,
            "earnedToday": store.starsEarned(on: today),
            "jobsDone": tileIDs.filter { store.isTileDone($0, dateKey: today) }.count,
            "jobsTotal": tileIDs.count,
        ]
        guard let body = try? JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys]) else { return }
        let signature = String(decoding: body, as: UTF8.self)
        guard signature != lastSent else { return }
        pending?.cancel()
        pending = Task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            guard !Task.isCancelled else { return }
            var request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = body
            request.timeoutInterval = 20
            // Google answers with a redirect after saving; any answer below 400 means it arrived.
            if let (_, response) = try? await URLSession.shared.data(for: request),
               let http = response as? HTTPURLResponse, http.statusCode < 400 {
                lastSent = signature
            }
        }
    }
}
