import SwiftUI

/// The picture job board: big tiles for each job, grouped by part of the day.
/// Tap a tile when the job is done.
struct JobsBoardView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    let dateKey: String
    @Binding var part: DayPart

    @State private var celebrate = 0
    @State private var tileTick = 0
    @State private var partDone: DayPart?
    @State private var active: ActiveScreen?
    @State private var missionTile: RoutineTile?
    @State private var kickPart: DayPart?
    @State private var fact: ScienceFact?

    private var tiles: [RoutineTile] { store.tiles(for: part) }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 18) {
                    BuddyStrip(part: part, dateKey: dateKey)
                    PartPicker(part: $part, dateKey: dateKey)
                    EnergyBar(dateKey: dateKey) {
                        active = .spoonCheck(nil)
                    } rest: {
                        active = .calmCorner
                    }
                    HStack {
                        ReadAloudButton(text: { ReadAloudText.jobs(store, part: part, dateKey: dateKey) })
                        Spacer()
                        BraveTryButton()
                    }
                    if tiles.isEmpty {
                        InfoCard(icon: part.icon, text: "There are no \(part.label.lowercased()) jobs today.")
                    } else {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 160, maximum: 240), spacing: 16)], spacing: 16) {
                            ForEach(tiles) { tile in
                                JobTile(tile: tile, done: store.isTileDone(tile.id, dateKey: dateKey)) {
                                    tap(tile)
                                } undo: {
                                    store.setTile(tile, done: false, dateKey: dateKey)
                                }
                            }
                        }
                        .id(part)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                    if part == .bedtime {
                        TomorrowPreviewCard()
                    }
                }
                .padding()
            }
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: part)
            .sheet(item: $fact) { fact in
                FactSheet(fact: fact)
                    .environmentObject(store)
                    .environment(\.palette, palette)
                    .tint(palette.primary)
            }
            .fullScreenCover(item: $kickPart) { kicked in
                KickGameView(bonusKey: "\(dateKey)-kick-\(kicked.rawValue)")
                    .environmentObject(store)
                    .environment(\.effects, effects)
                    .environment(\.palette, palette)
                    .tint(palette.primary)
            }

            if let done = partDone {
                PartDoneOverlay(part: done) {
                    withAnimation(.easeOut(duration: 0.25)) { partDone = nil }
                } kick: {
                    partDone = nil
                    kickPart = done
                } showFact: {
                    partDone = nil
                    fact = ScienceFacts.fact(store.unlockFact(for: done, dateKey: dateKey))
                }
                .transition(.opacity.combined(with: .scale(scale: 0.9)))
                .zIndex(1)
            }
        }
        .celebration(trigger: celebrate, confetti: false, star: true)
        .softHaptic(.success, trigger: tileTick, enabled: effects.hapticsOn)
        .fullScreenCover(item: $active, onDismiss: finishMissionTileIfNeeded) { screen in
            Group {
                switch screen {
                case .mission(_, let mission):
                    MissionRunView(mission: mission, planItem: nil, dateKey: dateKey) { finished in
                        if !finished { missionTile = nil }
                    }
                case .rest(_, let minutes):
                    CalmSpaceView(minutes: minutes) {}
                case .spoonCheck:
                    SpoonCheckView(moment: momentNow) { _ in }
                case .calmCorner:
                    CalmCornerView()
                }
            }
            .environmentObject(store)
            .environment(\.effects, effects)
            .environment(\.palette, palette)
            .tint(palette.primary)
        }
    }

    private var momentNow: SpoonMoment {
        switch DayPart.current() {
        case .morning: return .beforeSchool
        case .afterSchool: return .afterSchool
        case .bedtime: return .evening
        }
    }

    private func tap(_ tile: RoutineTile) {
        if store.isTileDone(tile.id, dateKey: dateKey) { return }
        if let mission = store.mission(id: tile.missionID) {
            missionTile = tile
            active = .mission(PlanItem(kind: .mission, title: mission.title, icon: mission.icon, minuteOfDay: 0), mission)
            return
        }
        markDone(tile)
    }

    private func markDone(_ tile: RoutineTile) {
        let finishedPart = store.setTile(tile, done: true, dateKey: dateKey)
        tileTick += 1
        SoundCue.step.play(effects)
        celebrate += 1
        if finishedPart {
            SoundCue.finish.play(effects)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { partDone = tile.part }
            }
        }
    }

    /// When a tile's mission is finished, tick the tile.
    private func finishMissionTileIfNeeded() {
        guard let tile = missionTile else { return }
        missionTile = nil
        markDone(tile)
    }
}

// MARK: - One tile

struct JobTile: View {
    let tile: RoutineTile
    let done: Bool
    let tap: () -> Void
    let undo: () -> Void

    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var nudge = 0

    var body: some View {
        Button {
            if done { nudge += 1 } else { tap() }
        } label: {
            VStack(spacing: 10) {
                ZStack {
                    picture
                        .frame(height: 110)
                        .saturation(done ? 0.3 : 1)
                        .opacity(done ? 0.55 : 1)
                    if done {
                        BouncyCheck(size: 76)
                            .transition(.scale(scale: 0.2).combined(with: .opacity))
                    }
                }
                Text(tile.title)
                    .font(.title3.weight(.bold))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(done ? .secondary : .primary)
                if tile.missionID != nil && !done {
                    Label("Show me the steps", systemImage: "play.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.primary)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 200)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(done ? Color.green.opacity(0.14) : Theme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(done ? Color.green : palette.primary.opacity(0.25), lineWidth: done ? 3 : 2)
            )
            .shadow(color: .black.opacity(done ? 0 : 0.08), radius: 8, y: 4)
        }
        .buttonStyle(SquishyButtonStyle())
        .modifier(ShakeEffect(shakes: CGFloat(nudge)))
        .animation(effects.animates ? .spring(response: 0.45, dampingFraction: 0.5) : nil, value: done)
        .animation(.default, value: nudge)
        .contextMenu {
            if done {
                Button("Not done yet", systemImage: "arrow.uturn.backward") { undo() }
            }
        }
        .accessibilityLabel("\(tile.title)\(done ? ", done" : "")")
    }

    @ViewBuilder
    private var picture: some View {
        if let image = PhotoStore.image(tile.photoID) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 110)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            IconView(icon: tile.icon, size: 72)
        }
    }
}

// MARK: - Morning / After school / Bedtime

struct PartPicker: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.palette) private var palette
    @Binding var part: DayPart
    let dateKey: String

    var body: some View {
        HStack(spacing: 10) {
            ForEach(DayPart.allCases) { p in
                let total = store.tiles(for: p).count
                let done = store.doneCount(for: p, dateKey: dateKey)
                let selected = p == part
                Button {
                    part = p
                } label: {
                    VStack(spacing: 6) {
                        HStack(spacing: 6) {
                            Image(systemName: done == total && total > 0 ? "checkmark.circle.fill" : p.icon)
                                .contentTransition(.symbolEffect(.replace))
                            Text(p.label).lineLimit(1).minimumScaleFactor(0.7)
                        }
                        .font(.headline)
                        Text(total == 0 ? "No jobs" : "\(done) of \(total)")
                            .font(.subheadline)
                            .contentTransition(.numericText())
                        ProgressView(value: Double(done), total: Double(max(total, 1)))
                            .tint(done == total && total > 0 ? .green : (selected ? .white : palette.primary))
                    }
                    .foregroundStyle(selected ? .white : .primary)
                    .padding(12)
                    .frame(maxWidth: .infinity)
                    .background(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .fill(selected ? palette.primary : Theme.cardBackground)
                    )
                }
                .buttonStyle(SquishyButtonStyle())
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: part)
    }
}

/// Spoons and a rest button, in one small strip above the tiles.
struct EnergyBar: View {
    @EnvironmentObject private var store: MissionStore
    let dateKey: String
    let check: () -> Void
    let rest: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Button(action: check) {
                HStack(spacing: 8) {
                    if let left = store.spoonsLeft(on: dateKey) {
                        SpoonRow(filled: left, total: store.settings.maxSpoons, size: 22)
                    } else {
                        Text("🥄").font(.title2)
                        Text("Check my spoons").font(.headline)
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Theme.cardBackground, in: Capsule())
            }
            .buttonStyle(SquishyButtonStyle())
            .foregroundStyle(.primary)
            Spacer()
            Button(action: rest) {
                Label("I need a rest", systemImage: "leaf.fill")
                    .font(.headline)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(Theme.calm.opacity(0.3), in: Capsule())
            }
            .buttonStyle(SquishyButtonStyle())
            .foregroundStyle(.primary)
        }
    }
}

// MARK: - All jobs done

struct PartDoneOverlay: View {
    let part: DayPart
    let close: () -> Void
    let kick: () -> Void
    let showFact: () -> Void
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var pop = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
                .onTapGesture(perform: close)
            if effects.showsConfetti {
                ConfettiBurst(pieceCount: 120, duration: 2.6).ignoresSafeArea()
            }
            VStack(spacing: 20) {
                CelebrationArt(size: 220)
                Text("All your \(part.label.lowercased()) jobs are done.")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                Button(action: kick) {
                    Label("Kick for goal!", systemImage: "figure.soccer")
                }
                .buttonStyle(BigButtonStyle(color: .orange, height: 70))
                .frame(maxWidth: 360)
                .gentleWobble()
                Button(action: showFact) {
                    Label("Unlock a science fact", systemImage: "atom")
                }
                .buttonStyle(BigButtonStyle(color: .purple, height: 64))
                .frame(maxWidth: 360)
                Button("Back to my jobs", action: close)
                    .font(.title3)
            }
            .padding(32)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
            .padding(24)
        }
        .onAppear {
            guard effects.animates else { pop = true; return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.5)) { pop = true }
        }
        .softHaptic(.success, trigger: pop, enabled: effects.hapticsOn)
    }
}
