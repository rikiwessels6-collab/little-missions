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
    @State private var timerTile: RoutineTile?
    @State private var timerFinished: RoutineTile?
    @State private var call: String?
    @State private var callID = 0
    @State private var goldenPoint = false
    @State private var playerOfMatch = false
    @State private var kickPart: DayPart?
    @State private var fact: ScienceFact?
    @Namespace private var tileSpace
    @State private var proofTile: RoutineTile?
    @State private var showWeek = false

    private var tiles: [RoutineTile] { store.tiles(for: part) }

    /// True while an overlay or full-screen view covers the board, so the
    /// living background can stop moving and save battery.
    private var backgroundCovered: Bool {
        partDone != nil || kickPart != nil || timerTile != nil || active != nil || showWeek
    }

    private var progress: Double {
        let all = tiles.count
        guard all > 0 else { return 0 }
        return Double(store.doneCount(for: part, dateKey: dateKey)) / Double(all)
    }

    var body: some View {
        ZStack {
            ScrollView {
                VStack(spacing: 18) {
                    BuddyStrip(part: part, dateKey: dateKey)
                    BoardExtras()
                    PartPicker(part: $part, dateKey: dateKey)
                    if part == .morning {
                        GamePlanButton()
                    }
                    StreakChip()
                    ForEach(store.kitLists(on: dateKey).filter { $0.part == part }) { list in
                        KitChecklistCard(list: list, dateKey: dateKey)
                    }
                    if !tiles.isEmpty {
                        FieldProgressCard(done: store.doneCount(for: part, dateKey: dateKey), total: tiles.count, part: part)
                    }
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 12) {
                            ReadAloudButton(text: { ReadAloudText.jobs(store, part: part, dateKey: dateKey) })
                            Spacer()
                            BraveTryButton()
                            RestButton { active = .calmCorner }
                        }
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                ReadAloudButton(text: { ReadAloudText.jobs(store, part: part, dateKey: dateKey) })
                                Spacer()
                                RestButton { active = .calmCorner }
                            }
                            BraveTryButton()
                        }
                    }
                    if store.activeBoard != .school {
                        Label(store.activeBoard == .holiday ? "Holiday jobs" : "Weekend jobs", systemImage: store.activeBoard.icon)
                            .font(.headline)
                            .foregroundStyle(.orange)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if tiles.isEmpty {
                        InfoCard(icon: part.icon, text: "There are no \(part.label(on: store.activeBoard).lowercased()) jobs today.")
                    } else {
                        let toDo = tiles.filter { !store.isTileDone($0.id, dateKey: dateKey) }
                        let finished = tiles.filter { store.isTileDone($0.id, dateKey: dateKey) }
                        let size = TileSizing(left: toDo.count)
                        VStack(alignment: .leading, spacing: 14) {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: size.minimum, maximum: size.maximum), spacing: 16)], spacing: 16) {
                                ForEach(toDo) { tile in
                                    JobTile(tile: tile, done: false, scale: size.scale) {
                                        tap(tile)
                                    } undo: {}
                                    .matchedGeometryEffect(id: tile.id, in: tileSpace)
                                }
                            }
                            if !finished.isEmpty {
                                Label("Done", systemImage: "checkmark.seal.fill")
                                    .font(.headline)
                                    .foregroundStyle(.green)
                                    .padding(.top, 4)
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110, maximum: 150), spacing: 10)], spacing: 10) {
                                    ForEach(finished) { tile in
                                        JobTile(tile: tile, done: true, scale: 0.6) {} undo: {
                                            store.setTile(tile, done: false, dateKey: dateKey)
                                        }
                                        .matchedGeometryEffect(id: tile.id, in: tileSpace)
                                    }
                                }
                            }
                        }
                        .animation(effects.animates ? .spring(response: 0.55, dampingFraction: 0.78) : nil, value: finished.map(\.id))
                        .id(part)
                        .transition(.opacity.combined(with: .scale(scale: 0.97)))
                    }
                    if part == .bedtime {
                        if store.extras.weekReview && Calendar.current.component(.weekday, from: Date()) == 6 {
                            Button {
                                showWeek = true
                            } label: {
                                Label("It's Friday! Watch my week", systemImage: "play.rectangle.fill")
                            }
                            .buttonStyle(BigButtonStyle(color: palette.primary, height: 64))
                            .gentleWobble()
                        }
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

            if let call {
                VStack {
                    CommentatorBanner(text: call)
                        .padding(.top, 8)
                    Spacer()
                }
                .transition(.move(edge: .top).combined(with: .opacity))
                .zIndex(2)
                .allowsHitTesting(false)
            }

            if let done = partDone {
                PartDoneOverlay(part: done, goldenPoint: goldenPoint, playerOfMatch: playerOfMatch,
                                starsToday: store.starsEarned(on: dateKey)) {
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
        .background(LivingStadiumBackground(part: part, progress: progress, paused: backgroundCovered))
        .celebration(trigger: celebrate, confetti: false, star: true)
        .softHaptic(.success, trigger: tileTick, enabled: effects.hapticsOn)
        .fullScreenCover(isPresented: $showWeek) {
            WeekReviewView()
                .environmentObject(store)
                .environment(\.palette, palette)
                .environment(\.effects, effects)
        }
        .sheet(item: $proofTile) { tile in
            ProofPromptView(tile: tile, dateKey: dateKey) { finishedPart in
                afterDone(tile, finishedPart: finishedPart)
            }
            .environmentObject(store)
            .environment(\.effects, effects)
            .environment(\.palette, palette)
            .presentationDetents([.large])
        }
        .fullScreenCover(item: $timerTile, onDismiss: finishTimerTileIfNeeded) { tile in
            TileTimerView(tile: tile) {
                timerFinished = tile
            }
            .environmentObject(store)
            .environment(\.effects, effects)
            .environment(\.palette, palette)
            .tint(palette.primary)
        }
        .fullScreenCover(item: $active, onDismiss: finishMissionTileIfNeeded) { screen in
            Group {
                switch screen {
                case .mission(_, let mission):
                    MissionRunView(mission: mission, planItem: nil, dateKey: dateKey) { finished in
                        if !finished { missionTile = nil }
                    }
                case .rest(_, let minutes):
                    CalmSpaceView(minutes: minutes) {}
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

    private func tap(_ tile: RoutineTile) {
        if store.isTileDone(tile.id, dateKey: dateKey) { return }
        if let mission = store.mission(id: tile.missionID) {
            missionTile = tile
            active = .mission(PlanItem(kind: .mission, title: mission.title, icon: mission.icon, minuteOfDay: 0), mission)
            return
        }
        if tile.timerMinutes != nil {
            timerTile = tile
            return
        }
        if tile.needsPhoto && store.extras.photoProof {
            proofTile = tile
            return
        }
        markDone(tile)
    }

    /// When the child says a timed job is done, tick the tile.
    private func finishTimerTileIfNeeded() {
        guard let tile = timerFinished else { return }
        timerFinished = nil
        markDone(tile)
    }

    private func markDone(_ tile: RoutineTile) {
        let finishedPart = store.setTile(tile, done: true, dateKey: dateKey)
        afterDone(tile, finishedPart: finishedPart)
    }

    /// Cheers, calls and the big moment after a tick.
    private func afterDone(_ tile: RoutineTile, finishedPart: Bool) {
        tileTick += 1
        SoundCue.step.play(effects)
        celebrate += 1
        showCall(for: tile.part)
        if finishedPart {
            goldenPoint = store.awardGoldenPointIfEarly(for: tile.part, dateKey: dateKey)
            playerOfMatch = store.isWholeDayDone(dateKey: dateKey) && store.awardPlayerOfMatch(dateKey: dateKey)
            SoundCue.finish.play(effects)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) {
                withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { partDone = tile.part }
            }
        }
    }

    /// A commentator call for the tick, read aloud when that is turned on.
    private func showCall(for part: DayPart) {
        guard store.settings.commentatorOn else { return }
        let list = store.tiles(for: part)
        let done = list.filter { store.isTileDone($0.id, dateKey: dateKey) }.count
        let text = Footy.call(sport: store.settings.sport, name: store.settings.spokenName, done: done, total: list.count)
        callID += 1
        let id = callID
        withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { call = text }
        if store.settings.commentatorVoiceOn {
            Speaker.shared.speak(text)
        } else {
            UIAccessibility.post(notification: .announcement, argument: text)
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.2) {
            guard id == callID else { return }
            withAnimation(.easeOut(duration: 0.3)) { call = nil }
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

/// How big the job tiles are: big when only a few jobs are left, smaller when there are lots.
struct TileSizing {
    let left: Int

    var minimum: CGFloat {
        switch left {
        case ...1: return 360
        case 2: return 300
        case 3, 4: return 240
        case 5, 6: return 200
        default: return 160
        }
    }
    var maximum: CGFloat { left <= 2 ? 520 : minimum * 1.45 }
    var scale: CGFloat { min(2.0, minimum / 160) }
}

struct JobTile: View {
    let tile: RoutineTile
    let done: Bool
    var scale: CGFloat = 1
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
                        .frame(height: 110 * scale)
                        .saturation(done ? 0.3 : 1)
                        .opacity(done ? 0.55 : 1)
                    if done {
                        BouncyCheck(size: 76 * scale)
                            .transition(.scale(scale: 0.2).combined(with: .opacity))
                    }
                }
                Text(tile.title)
                    .font(.system(size: 20 * max(scale, 0.75), weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .foregroundStyle(done ? .secondary : .primary)
                if tile.isBoss && !done {
                    Label("Grand Final job · double stars", systemImage: "trophy.fill")
                        .font(.caption.weight(.heavy))
                        .foregroundStyle(palette.highlight)
                } else if tile.missionID != nil && !done {
                    Label("Show me the steps", systemImage: "play.circle.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.primary)
                } else if tile.isOneOff && !done {
                    Label("Today only", systemImage: "calendar")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.orange)
                } else if tile.needsPhoto && !done {
                    Label("Snap a photo", systemImage: "camera.fill")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.blue)
                } else if let minutes = tile.timerMinutes, !done {
                    Label("\(minutes) minute timer", systemImage: "timer")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(palette.primary)
                }
            }
            .padding(16 * min(scale, 1.4))
            .frame(maxWidth: .infinity, minHeight: 200 * scale)
            .background(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .fill(done ? Color.green.opacity(0.14) : Theme.cardBackground)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .stroke(done ? Color.green : (tile.isBoss ? palette.highlight : (tile.isOneOff ? Color.orange : palette.primary.opacity(0.25))),
                            lineWidth: tile.isBoss && !done ? 5 : (done || tile.isOneOff ? 3 : 2))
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
        .accessibilityLabel("\(tile.title)\(tile.isBoss ? ", Grand Final job, double stars" : "")\(done ? ", done" : "")")
    }

    @ViewBuilder
    private var picture: some View {
        if let image = PhotoStore.image(tile.photoID, maxPoints: 260) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity)
                .frame(height: 110 * scale)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        } else {
            IconView(icon: tile.icon, size: 72 * scale)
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
                            Text(p.label(on: store.activeBoard)).lineLimit(1).minimumScaleFactor(0.7)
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

/// "I need a rest": opens the calm corner.
struct RestButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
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

// MARK: - All jobs done

struct PartDoneOverlay: View {
    let part: DayPart
    var goldenPoint = false
    var playerOfMatch = false
    var starsToday = 0
    let close: () -> Void
    @EnvironmentObject private var store: MissionStore
    let kick: () -> Void
    let showFact: () -> Void
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var pop = false
    @State private var runIn = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.35).ignoresSafeArea()
                .onTapGesture(perform: close)
            if effects.showsConfetti {
                ConfettiBurst(pieceCount: 120, duration: 2.6).ignoresSafeArea()
            }
            ScrollView {
            VStack(spacing: 18) {
                TryMomentStage(title: Footy.partDoneTitle(sport: palette.sport, part: part))
                CelebrationArt(size: playerOfMatch ? 110 : 130)
                Text(Footy.partDoneLine(sport: palette.sport, part: part, partLabel: part.label(on: store.activeBoard)))
                    .font(.title.bold())
                    .multilineTextAlignment(.center)
                if goldenPoint {
                    GoldenPointBadge(sport: palette.sport)
                        .transition(.scale.combined(with: .opacity))
                }
                if playerOfMatch {
                    PlayerOfMatchCard(sport: palette.sport, name: store.settings.spokenName, starsToday: starsToday)
                }
                Button(action: kick) {
                    Label(Footy.kickButton(sport: palette.sport), systemImage: palette.sport.figureIcon)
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
            .frame(maxWidth: 620)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
            .padding(24)
            .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center)
        }
        .onAppear {
            guard effects.animates else { pop = true; runIn = true; return }
            withAnimation(.spring(response: 0.55, dampingFraction: 0.5)) { pop = true }
            withAnimation(.spring(response: 0.7, dampingFraction: 0.7).delay(0.15)) { runIn = true }
        }
        .softHaptic(.success, trigger: pop, enabled: effects.hapticsOn)
    }
}
