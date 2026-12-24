import SwiftUI

/// A timer for one job: a ring that shrinks as the minutes pass,
/// so the child can see how long is left without asking.
/// It is a guide, never a race: "I'm done" works at any time.
struct TileTimerView: View {
    let tile: RoutineTile
    let onDone: () -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    @State private var totalSeconds: Double = 300
    @State private var startedAt: Date?
    /// Seconds already used before the last pause.
    @State private var usedBefore: Double = 0
    @State private var timeUp = false
    @State private var endCue = 0
    @State private var tapTick = 0

    private var running: Bool { startedAt != nil }

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Label("Back to my jobs", systemImage: "chevron.left")
                        .font(.title3.weight(.semibold))
                }
                Spacer()
            }

            Text(tile.title)
                .font(.largeTitle.bold())
                .multilineTextAlignment(.center)

            // Built once per body pass, not on every tick, so the photo is
            // not looked up twice a second. It moves with the job while the
            // timer runs (a toothbrush scrubbing, soapy hands...).
            let motion = JobMotion.forJob(title: tile.title, icon: tile.icon)
            let photo = Group {
                if tile.photoID == nil && JobSceneView.hasScene(motion) {
                    JobSceneView(motion: motion, active: running, size: 150)
                } else {
                    JobMotionView(motion: motion, active: running, size: 96) { picture }
                }
            }
            // Only ticks while the timer runs: before Start, while paused and
            // after the time is up nothing on the ring changes.
            TimelineView(.animation(minimumInterval: 0.5, paused: !running)) { context in
                let left = secondsLeft(at: context.date)
                ZStack {
                    Circle()
                        .stroke(palette.primary.opacity(0.15), lineWidth: 26)
                    Circle()
                        .trim(from: 0, to: max(0.0001, left / totalSeconds))
                        .stroke(timeUp ? Color.green : palette.primary,
                                style: StrokeStyle(lineWidth: 26, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(effects.animates ? .linear(duration: 0.5) : nil, value: left)
                    VStack(spacing: 6) {
                        photo
                        if running || usedBefore > 0 {
                            Text(BlockTimerView.clockText(left))
                                .font(.system(size: 46, weight: .heavy, design: .rounded).monospacedDigit())
                                .contentTransition(.numericText(countsDown: true))
                                .animation(effects.animates ? .snappy : nil, value: BlockTimerView.clockText(left))
                                .accessibilityHidden(true)
                        }
                        Text(caption(left: left))
                            .font(.title3.weight(.semibold))
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                            .contentTransition(.numericText())
                    }
                    .padding(44)
                }
                .frame(maxWidth: 420, maxHeight: 420)
                .onChange(of: left <= 0) { _, isUp in
                    if isUp && running && !timeUp { finishTime() }
                }
            }
            .background(
                Circle()
                    .fill(Color.green.opacity(timeUp ? 0.12 : 0))
                    .scaleEffect(1.15)
                    .animation(.easeInOut(duration: 1.2), value: timeUp)
            )

            Spacer(minLength: 0)

            VStack(spacing: 14) {
                Button {
                    tapTick += 1
                    onDone()
                    dismiss()
                } label: {
                    Label("I'm done!", systemImage: "checkmark.circle.fill")
                }
                .buttonStyle(BigButtonStyle(color: .green, height: 80))

                if timeUp {
                    Button {
                        addTime(minutes: 2)
                    } label: {
                        Label("I need 2 more minutes", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(BigButtonStyle(height: 64))
                } else if running {
                    Button {
                        pause()
                    } label: {
                        Label("Pause", systemImage: "pause.circle.fill")
                    }
                    .buttonStyle(BigButtonStyle(color: .gray, height: 64))
                } else {
                    Button {
                        start()
                    } label: {
                        Label(usedBefore > 0 ? "Keep going" : "Start the timer", systemImage: "play.circle.fill")
                    }
                    .buttonStyle(BigButtonStyle(height: 64))
                }
            }
            .frame(maxWidth: 420)
        }
        .padding(28)
        .background(Theme.pageBackground.ignoresSafeArea())
        .softHaptic(.success, trigger: endCue, enabled: effects.hapticsOn)
        .softHaptic(.impact(weight: .light), trigger: tapTick, enabled: effects.hapticsOn)
        .onAppear {
            totalSeconds = Double(max(1, tile.timerMinutes ?? 5) * 60)
        }
    }

    @ViewBuilder
    private var picture: some View {
        if let image = PhotoStore.image(tile.photoID, maxPoints: 200) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 120, height: 120)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        } else {
            IconView(icon: tile.icon, size: 96)
        }
    }

    private func secondsLeft(at date: Date) -> Double {
        let used = usedBefore + (startedAt.map { date.timeIntervalSince($0) } ?? 0)
        return max(0, totalSeconds - used)
    }

    private func caption(left: Double) -> String {
        if timeUp { return "The time is up. Are you done?" }
        if !running && usedBefore == 0 { return "\(Int(totalSeconds / 60)) minutes" }
        if left < 60 { return "Less than a minute left" }
        let minutes = Int((left / 60).rounded(.up))
        return "About \(minutes) minute\(minutes == 1 ? "" : "s") left"
    }

    private func start() {
        tapTick += 1
        startedAt = Date()
    }

    private func pause() {
        tapTick += 1
        if let startedAt { usedBefore += Date().timeIntervalSince(startedAt) }
        startedAt = nil
    }

    private func addTime(minutes: Int) {
        tapTick += 1
        usedBefore = 0
        totalSeconds = Double(minutes * 60)
        timeUp = false
        startedAt = Date()
    }

    private func finishTime() {
        if let startedAt { usedBefore += Date().timeIntervalSince(startedAt) }
        startedAt = nil
        timeUp = true
        endCue += 1
        SoundCue.step.play(effects)
    }
}
