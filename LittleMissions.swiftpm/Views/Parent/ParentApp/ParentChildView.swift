import SwiftUI

/// One child's day in full: tick jobs for them, see photos, cheer them on.
struct ParentChildView: View {
    let childID: String

    @EnvironmentObject private var store: MissionStore
    /// Only used to start a sync, so this view doesn't redraw on every sync status change.
    private var sync: CloudSync { CloudSync.shared }
    @Environment(\.palette) private var palette
    @AppStorage("parent.senderName") private var senderName = ""
    @State private var showBonus = false
    @State private var bonusSent = false

    private var summary: ChildDaySummary? {
        guard let profile = store.profiles.first(where: { $0.id == childID }),
              let data = store.storedData(for: childID) else { return nil }
        return ChildDaySummary(profile: profile, data: data)
    }

    var body: some View {
        let summary = self.summary
        return List {
            if let summary {
                Section {
                    HStack(spacing: 16) {
                        ChildFace(look: summary.look, icon: summary.icon, size: 72)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(summary.headline).font(.headline)
                            Text("\(summary.starsToday) star\(summary.starsToday == 1 ? "" : "s") today, \(summary.starTotal) in the jar")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Label(summary.board.label, systemImage: summary.board.icon)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 4)
                    .listRowBackground(Theme.cardBackground)

                    HStack(spacing: 10) {
                        NavigationLink { SendCheerView() } label: {
                            QuickAction(title: "Send a cheer", symbol: "heart.text.square.fill", color: .red)
                        }
                        Button { showBonus = true } label: {
                            QuickAction(title: bonusSent ? "Star sent" : "Bonus star", symbol: "star.fill",
                                        color: Theme.star.blended(with: .orange))
                        }
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
                    .listRowBackground(Color.clear)
                }
            }

            if store.profileID == childID {
                ForEach(DayPart.allCases) { part in
                    let tiles = store.tiles(for: part)
                    if !tiles.isEmpty {
                        Section {
                            ForEach(tiles) { tile in
                                JobTickRow(tile: tile)
                            }
                        } header: {
                            HStack {
                                Label(part.label(on: store.activeBoard), systemImage: part.icon)
                                Spacer()
                                Text("\(store.doneCount(for: part, dateKey: DateKey.today)) of \(tiles.count)")
                                    .monospacedDigit()
                            }
                        } footer: {
                            if part == .bedtime {
                                Text("Ticking a job here counts for \(store.settings.nameInSentence) and adds the star, the same as on the iPad.")
                            }
                        }
                    }
                }

                if store.settings.extras.kitLists {
                    let lists = store.kitLists(on: DateKey.today)
                    if !lists.isEmpty {
                        Section("Bag packed today") {
                            ForEach(lists) { list in
                                HStack {
                                    Image(systemName: store.isAllPacked(list, dateKey: DateKey.today) ? "checkmark.seal.fill" : "bag.fill")
                                        .foregroundStyle(store.isAllPacked(list, dateKey: DateKey.today) ? .green : palette.primary)
                                    Text(list.name)
                                    Spacer()
                                    Text(store.isAllPacked(list, dateKey: DateKey.today) ? "Packed" : "Not yet")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }

                if !store.recentStars.isEmpty {
                    Section("Latest stars") {
                        ForEach(store.recentStars.prefix(6)) { event in
                            HStack {
                                Text(ParentActivity.phrase(event.reason, name: store.settings.parentName))
                                    .font(.subheadline)
                                Spacer()
                                Text(event.amount > 0 ? "+\(event.amount)" : "\(event.amount)")
                                    .font(.subheadline.bold().monospacedDigit())
                                    .foregroundStyle(event.amount > 0 ? Theme.star.blended(with: .orange) : .secondary)
                            }
                        }
                    }
                }
            }
        }
        .navigationTitle(summary?.name ?? "Child")
        .navigationBarTitleDisplayMode(.large)
        .onAppear { store.focus(on: childID) }
        .refreshable { sync.syncNow() }
        .confirmationDialog("Give \(summary?.name ?? "them") a bonus star?", isPresented: $showBonus, titleVisibility: .visible) {
            ForEach(store.cheerSenders, id: \.self) { name in
                Button("From \(name)") { giveBonus(from: name) }
            }
            if store.cheerSenders.isEmpty {
                Button("Give a bonus star") { giveBonus(from: "") }
            }
        } message: {
            Text("It goes straight into the star jar.")
        }
    }

    private func giveBonus(from name: String) {
        store.focus(on: childID)
        store.awardStar(name.isEmpty ? "Bonus star from home" : "Bonus star from \(name)")
        if !name.isEmpty { senderName = name }
        sync.syncNow()
        withAnimation { bonusSent = true }
        UINotificationFeedbackGenerator().notificationOccurred(.success)
    }
}

/// A big rounded button on a child's page.
struct QuickAction: View {
    let title: String
    let symbol: String
    let color: Color

    var body: some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).font(.title2).foregroundStyle(color)
            Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

/// A job with a tick button. Photos the child took show beside it.
struct JobTickRow: View {
    let tile: RoutineTile
    @EnvironmentObject private var store: MissionStore

    var body: some View {
        let done = store.isTileDone(tile.id, dateKey: DateKey.today)
        Button {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
                store.setTile(tile, done: !done, dateKey: DateKey.today)
            }
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            CloudSync.shared.syncNow()
        } label: {
            HStack(spacing: 12) {
                IconView(icon: tile.icon, size: 24).frame(width: 34)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tile.title).foregroundStyle(.primary).strikethrough(done, color: .secondary)
                    if tile.needsPhoto && store.settings.extras.photoProof {
                        Text("Photo needed").font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if let proof = store.proofPhotoID(for: tile, dateKey: DateKey.today) {
                    ProofThumbnail(photoID: proof)
                }
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(done ? .green : .secondary)
                    .font(.title2)
                    .contentTransition(.symbolEffect(.replace))
            }
        }
        .accessibilityLabel("\(tile.title), \(done ? "done" : "not done")")
        .accessibilityHint(done ? "Untick" : "Tick it off")
    }
}
