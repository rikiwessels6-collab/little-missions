import SwiftUI

/// Parent settings for the season: on or off, how many rounds, and when seasons start.
struct SeasonSettingsView: View {
    @EnvironmentObject private var store: MissionStore
    @State private var nextStart = Calendar.current.date(byAdding: .day, value: 28, to: Date()) ?? Date()

    var body: some View {
        let round = store.currentRound
        List {
            Section {
                Toggle("Season, rounds and card packs", isOn: setting(\.seasonOn))
            } footer: {
                Text("Each week is a round. Your child wins it by doing most of the day's jobs on all but two of the days that have jobs. A round that isn't won is a draw, never a loss. Each round won opens a card pack, and the ladder climbs with rounds won, so the top comes at the end of the season.")
            }

            if store.settings.seasonOn {
                Section("This week") {
                    LabeledContent("Now", value: round.isPreSeason ? "Pre-season" : "Round \(round.round) of \(round.rounds)")
                    LabeledContent("Days played", value: "\(round.played) of \(round.target) needed")
                    LabeledContent("Ladder", value: "\(store.seasonLevel.icon) \(store.seasonLevel.name)")
                    LabeledContent("Cards won", value: "\(store.data.seasonCards.count)")
                }

                Section {
                    Stepper("Rounds in a season: \(store.settings.seasonRounds)", value: setting(\.seasonRounds), in: 6...16)
                } footer: {
                    Text("Ten rounds is about one school term.")
                }

                Section {
                    ForEach(store.seasonStarts, id: \.self) { key in
                        LabeledContent(startLabel(key), value: DateKey.date(for: key).map { $0.formatted(date: .abbreviated, time: .omitted) } ?? key)
                            .swipeActions {
                                if store.seasonStarts.count > 1 {
                                    Button("Remove", role: .destructive) { store.removeSeasonStart(key) }
                                }
                            }
                    }
                    DatePicker("Next season starts", selection: $nextStart, in: Date()..., displayedComponents: .date)
                    Button("Add this start date") { store.addSeasonStart(nextStart) }
                } header: {
                    Text("Season start dates")
                } footer: {
                    Text("Pick the first day of each school term. Weeks between the end of one season and the next start are pre-season, which still wins cards. With no next date, a new season starts as soon as one ends. Seasons start on a Monday.")
                }
            }
        }
        .navigationTitle("Season")
        .onAppear { store.ensureSeasonStart() }
    }

    private func startLabel(_ key: String) -> String {
        key > SeasonPlay.weekKey(of: Date()) ? "Starts" : "Started"
    }

    private func setting<T>(_ path: WritableKeyPath<AppSettings, T>) -> Binding<T> {
        Binding(
            get: { store.settings[keyPath: path] },
            set: { value in
                var s = store.settings
                s[keyPath: path] = value
                store.updateSettings(s)
            }
        )
    }
}
