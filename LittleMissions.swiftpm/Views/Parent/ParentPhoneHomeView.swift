import SwiftUI

/// What a linked parent's phone shows: today's jobs at a glance, with the
/// editors one tap away. No hold gate, because this is the parent's own phone.
struct ParentPhoneHomeView: View {
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var sync = CloudSync.shared

    private var palette: Palette {
        Palette(theme: store.settings.colorTheme, celebration: store.settings.celebrationStyle,
                cheers: store.settings.teamCheers, badgePhotoID: store.settings.badgePhotoID,
                sport: store.settings.sport)
    }

    var body: some View {
        NavigationStack {
            List {
                if case .failed(let text) = sync.status {
                    Section {
                        Label(text, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }

                if store.profiles.count > 1 {
                    Section {
                        Picker("Child", selection: Binding(get: { store.profileID }, set: { store.switchProfile(to: $0) })) {
                            ForEach(store.profiles) { Text("\($0.icon) \($0.name)").tag($0.id) }
                        }
                        .pickerStyle(.segmented)
                    }
                }

                Section {
                    HStack(spacing: 16) {
                        Image(systemName: "star.fill").foregroundStyle(palette.highlight)
                        Text("\(store.starTotal) stars")
                        Spacer()
                        Label(store.activeBoard.label, systemImage: store.activeBoard.icon)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .font(.headline)
                    ForEach(store.claimsToApprove) { claim in
                        ClaimApprovalRow(claim: claim)
                    }
                    if !store.claimsToGive.isEmpty {
                        NavigationLink { RewardsEditorView() } label: {
                            Label("\(store.claimsToGive.count) reward\(store.claimsToGive.count == 1 ? "" : "s") to give", systemImage: "gift.fill")
                                .foregroundStyle(.orange)
                        }
                    }
                } header: {
                    Text("\(store.settings.childName) today")
                }

                ForEach(DayPart.allCases) { part in
                    let tiles = store.tiles(for: part)
                    if !tiles.isEmpty {
                        Section {
                            ForEach(tiles) { tile in
                                let done = store.isTileDone(tile.id, dateKey: DateKey.today)
                                Button {
                                    store.setTile(tile, done: !done, dateKey: DateKey.today)
                                } label: {
                                    HStack(spacing: 12) {
                                        IconView(icon: tile.icon, size: 24).frame(width: 34)
                                        Text(tile.title).foregroundStyle(.primary)
                                        Spacer()
                                        if let proof = store.proofPhotoID(for: tile, dateKey: DateKey.today) {
                                            ProofThumbnail(photoID: proof)
                                        }
                                        Image(systemName: done ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(done ? .green : .secondary)
                                            .font(.title3)
                                    }
                                }
                            }
                        } header: {
                            HStack {
                                Label(part.label(on: store.activeBoard), systemImage: part.icon)
                                Spacer()
                                Text("\(store.doneCount(for: part, dateKey: DateKey.today)) of \(tiles.count)")
                            }
                        }
                    }
                }

                Section {
                    NavigationLink { SendCheerView() } label: { Label("Send a cheer", systemImage: "heart.text.square.fill") }
                }

                Section("Change things") {
                    NavigationLink { JobBoardEditorView() } label: { Label("Job board", systemImage: "square.grid.2x2.fill") }
                    NavigationLink { PlannerView() } label: { Label("Planner: holidays and events", systemImage: "calendar.day.timeline.left") }
                    NavigationLink {
                        PlanEditorView(target: .date(DateKey.today), title: "Today")
                    } label: { Label("Today's plan", systemImage: "calendar") }
                    NavigationLink {
                        PlanEditorView(target: .date(DateKey.tomorrow), title: "Tomorrow")
                    } label: { Label("Tomorrow's plan", systemImage: "calendar.badge.clock") }
                    NavigationLink { ParentHomeView(embedded: true) } label: { Label("Everything else", systemImage: "ellipsis.circle") }
                }

                Section {
                    NavigationLink { FamilySharingView() } label: { Label("Family sharing", systemImage: "person.2.fill") }
                } footer: {
                    if let last = sync.lastSynced {
                        Text("Last synced \(last.formatted(date: .omitted, time: .shortened)). Pull down to refresh.")
                    }
                }
            }
            .navigationTitle("Little Missions")
            .refreshable { sync.syncNow() }
        }
        .environment(\.palette, palette)
        .tint(palette.primary)
    }
}
