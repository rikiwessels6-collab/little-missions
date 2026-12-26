import SwiftUI
import UIKit

/// Short work blocks (5 to 8 minutes) with a movement break between them.
struct BlockTimerView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette

    let mission: Mission
    let starKeyBase: String
    let onFinish: () -> Void

    enum Phase: Equatable {
        case ready
        case working(end: Date)
        case paused(remaining: TimeInterval)
        case blockDone
        case movement(end: Date)
        case breakDone
    }

    @State private var block = 1
    @State private var phase: Phase = .ready
    @State private var now = Date()
    @State private var movementIdea = ""
    @State private var celebrate = 0

    /// Twice a second, so the seconds count down evenly. Only the counting
    /// phases change anything on screen.
    private let ticker = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    private var blockSeconds: TimeInterval {
        TimeInterval(max(1, mission.blockMinutes ?? store.settings.blockMinutes) * 60)
    }

    private var breakSeconds: TimeInterval {
        TimeInterval(max(1, store.settings.breakMinutes) * 60)
    }

    private var totalBlocks: Int { max(1, mission.blockCount) }

    var body: some View {
        VStack(spacing: 24) {
            BlockDots(total: totalBlocks, current: block, phase: phase)
            Spacer(minLength: 0)
            content
            Spacer(minLength: 0)
        }
        .padding()
        .celebration(trigger: celebrate, confetti: false, star: true)
        .softHaptic(.success, trigger: celebrate, enabled: effects.hapticsOn)
        .onReceive(ticker) { date in
            // Only the counting phases show the time, so only they redraw.
            switch phase {
            case .working(let end):
                now = date
                if date >= end { blockFinished() }
            case .movement(let end):
                now = date
                if date >= end { withAnimation(.spring) { phase = .breakDone } }
            default:
                break
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .ready:
            VStack(spacing: 20) {
                Text("Block \(block) of \(totalBlocks)")
                    .font(.largeTitle.bold())
                Text("Work for \(Int(blockSeconds / 60)) minutes. Then you have a movement break.")
                    .font(.title2)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.secondary)
                Button {
                    now = Date()
                    withAnimation(.spring) { phase = .working(end: Date().addingTimeInterval(blockSeconds)) }
                } label: {
                    Label("Start block \(block)", systemImage: "play.fill")
                }
                .buttonStyle(BigButtonStyle(height: 90))
                .gentleWobble()
            }

        case .working(let end):
            let remaining = max(0, end.timeIntervalSince(now))
            VStack(spacing: 24) {
                TimerRing(progress: 1 - remaining / blockSeconds, color: palette.primary) {
                    VStack {
                        Text(Self.clockText(remaining))
                            .font(.system(size: 64, weight: .heavy, design: .rounded).monospacedDigit())
                            .contentTransition(.numericText(countsDown: true))
                            .animation(effects.animates ? .snappy : nil, value: Self.clockText(remaining))
                            .accessibilityLabel(Self.minutesText(remaining) + " left")
                        Text("left in block \(block)")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }
                Button {
                    withAnimation { phase = .paused(remaining: remaining) }
                } label: {
                    Label("Pause", systemImage: "pause.fill")
                }
                .buttonStyle(BigButtonStyle(color: .gray, height: 64))
            }

        case .paused(let remaining):
            VStack(spacing: 24) {
                TimerRing(progress: 1 - remaining / blockSeconds, color: .gray) {
                    VStack {
                        Text("Paused")
                            .font(.system(size: 40, weight: .bold, design: .rounded))
                        Text(Self.clockText(remaining) + " left")
                            .font(.title3)
                            .foregroundStyle(.secondary)
                    }
                }
                Button {
                    now = Date()
                    withAnimation { phase = .working(end: Date().addingTimeInterval(remaining)) }
                } label: {
                    Label("Keep going", systemImage: "play.fill")
                }
                .buttonStyle(BigButtonStyle(height: 70))
            }

        case .blockDone:
            VStack(spacing: 22) {
                if palette.isFooty {
                    FootyTry()
                } else {
                    BouncyCheck(size: 130)
                }
                Text("Block \(block) is done.")
                    .font(.largeTitle.bold())
                Label("You earned 1 star.", systemImage: "star.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                if block < totalBlocks {
                    Button {
                        movementIdea = store.settings.movementIdeas.randomElement() ?? "Stretch up tall"
                        now = Date()
                        withAnimation(.spring) { phase = .movement(end: Date().addingTimeInterval(breakSeconds)) }
                    } label: {
                        Label("Start my movement break", systemImage: "figure.run")
                    }
                    .buttonStyle(BigButtonStyle(color: .orange, height: 80))
                } else {
                    Button {
                        onFinish()
                    } label: {
                        Label("All blocks are done", systemImage: "flag.checkered")
                    }
                    .buttonStyle(BigButtonStyle(color: .green, height: 80))
                }
            }
            .transition(.scale.combined(with: .opacity))

        case .movement(let end):
            let remaining = max(0, end.timeIntervalSince(now))
            VStack(spacing: 22) {
                Text("Movement break")
                    .font(.largeTitle.bold())
                MovingFigure()
                Text(movementIdea)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                Text(Self.clockText(remaining))
                    .font(.system(size: 52, weight: .heavy, design: .rounded).monospacedDigit())
                    .foregroundStyle(.secondary)
                    .contentTransition(.numericText(countsDown: true))
                    .animation(effects.animates ? .snappy : nil, value: Self.clockText(remaining))
                    .accessibilityLabel(Self.minutesText(remaining) + " left")
                Button("I'm ready for the next block") {
                    withAnimation(.spring) { phase = .breakDone }
                }
                .font(.title3)
            }

        case .breakDone:
            VStack(spacing: 22) {
                Text("Break is over.")
                    .font(.largeTitle.bold())
                Text("Next is block \(block + 1) of \(totalBlocks).")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Button {
                    block += 1
                    now = Date()
                    withAnimation(.spring) { phase = .working(end: Date().addingTimeInterval(blockSeconds)) }
                } label: {
                    Label("Start block \(block + 1)", systemImage: "play.fill")
                }
                .buttonStyle(BigButtonStyle(height: 90))
                .gentleWobble()
            }
        }
    }

    private func blockFinished() {
        store.awardStar("You finished block \(block) of \(mission.title)", key: "\(starKeyBase)-block-\(block)")
        SoundCue.step.play(effects)
        celebrate += 1
        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) { phase = .blockDone }
    }

    /// The time left as a clock, like 4:59, counting down each second.
    static func clockText(_ seconds: TimeInterval) -> String {
        let whole = max(0, Int(seconds.rounded(.up)))
        let secs = whole % 60
        return "\(whole / 60):\(secs < 10 ? "0" : "")\(secs)"
    }

    static func minutesText(_ seconds: TimeInterval) -> String {
        if seconds >= 60 {
            let minutes = Int((seconds / 60).rounded(.up))
            return "\(minutes) minute\(minutes == 1 ? "" : "s")"
        }
        return "Less than 1 minute"
    }
}

/// A ring that fills as time passes.
struct TimerRing<RingLabel: View>: View {
    let progress: Double
    let color: Color
    @ViewBuilder let label: () -> RingLabel

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.15), lineWidth: 26)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: 26, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.5), value: progress)
            label()
        }
        .frame(width: 300, height: 300)
        .padding()
    }
}

struct BlockDots: View {
    let total: Int
    let current: Int
    let phase: BlockTimerView.Phase
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            ForEach(1...total, id: \.self) { i in
                let done = i < current || (i == current && (phase == .blockDone || phase == .breakDone || isMovement))
                Image(systemName: done ? "star.fill" : (i == current ? "circle.inset.filled" : "circle"))
                    .font(.title)
                    .foregroundStyle(done ? palette.highlight : (i == current ? palette.primary : Color.secondary.opacity(0.4)))
                    .contentTransition(.symbolEffect(.replace))
            }
        }
        .padding(.top, 8)
    }

    private var isMovement: Bool {
        if case .movement = phase { return true }
        return false
    }
}

/// A little figure that bounces during the movement break.
struct MovingFigure: View {
    @Environment(\.effects) private var effects

    var body: some View {
        // An endless loop, so only on the Full effects setting.
        if effects.ambientMotion {
            figure
                .phaseAnimator([0.0, 1.0]) { view, phase in
                    view
                        .offset(y: -18 * phase)
                        .rotationEffect(.degrees(-6 + 12 * phase))
                } animation: { _ in
                    .easeInOut(duration: 0.45)
                }
                .frame(height: 160)
        } else {
            figure.frame(height: 160)
        }
    }

    private var figure: some View {
        Image(systemName: "figure.run")
            .font(.system(size: 110))
            .foregroundStyle(.orange)
    }
}
