import SwiftUI

/// Runs a mission: one step at a time, or short blocks with a timer.
struct MissionRunView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.dismiss) private var dismiss

    let mission: Mission
    let planItem: PlanItem?
    let dateKey: String
    /// Called when the screen closes. True if the mission was finished.
    let onClose: (Bool) -> Void

    @State private var finished = false
    @State private var startStarShown = false

    private var starKeyBase: String {
        "\(dateKey)-\(planItem?.id.uuidString ?? mission.id.uuidString)"
    }

    var body: some View {
        ZStack {
            Theme.pageBackground.ignoresSafeArea()
            if finished {
                FinishedView(title: mission.title) {
                    close(finished: true)
                }
                .transition(.scale(scale: 0.8).combined(with: .opacity))
            } else {
                VStack(spacing: 0) {
                    topBar
                    switch mission.style {
                    case .steps:
                        StepRunner(mission: mission, starKeyBase: starKeyBase, onFinish: finish)
                    case .blocks:
                        BlockTimerView(mission: mission, starKeyBase: starKeyBase, onFinish: finish)
                    }
                }
            }

            if startStarShown {
                VStack {
                    Spacer()
                    Label("You had a go. That earns 1 star.", systemImage: "star.fill")
                        .font(.title3.bold())
                        .padding(.horizontal, 20)
                        .padding(.vertical, 12)
                        .background(Theme.star.opacity(0.25), in: Capsule())
                        .padding(.bottom, 40)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: finished)
        .animation(.spring(response: 0.5, dampingFraction: 0.8), value: startStarShown)
        .onAppear {
            // A star for having a go, once per mission per day.
            if store.awardStar("You had a go at \(mission.title)", key: "\(starKeyBase)-start") {
                startStarShown = true
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { startStarShown = false }
            }
        }
    }

    private var topBar: some View {
        HStack {
            IconView(icon: mission.icon, size: 30)
            Text(mission.title)
                .font(.title2.bold())
            Spacer()
            Button {
                close(finished: false)
            } label: {
                Text("Stop for now")
                    .font(.headline)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Theme.cardBackground, in: Capsule())
            }
        }
        .padding()
    }

    private func finish() {
        store.awardStar("You finished \(mission.title)", key: "\(starKeyBase)-finish")
        if let planItem {
            store.setDone(true, itemID: planItem.id, dateKey: dateKey)
        }
        SoundCue.finish.play(effects)
        finished = true
    }

    private func close(finished: Bool) {
        onClose(finished)
        dismiss()
    }
}

// MARK: - One step at a time

struct StepRunner: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects

    let mission: Mission
    let starKeyBase: String
    let onFinish: () -> Void

    @State private var index = 0
    @State private var showHard = false
    @State private var stepTick = 0
    @State private var showTick = false
    @State private var forward = true

    var body: some View {
        if mission.steps.isEmpty {
            VStack(spacing: 24) {
                Spacer()
                IconView(icon: mission.icon, size: 100)
                Text("This mission has no steps yet.")
                    .font(.title.bold())
                Text("Ask a grown-up to add some steps.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Done") { onFinish() }
                    .buttonStyle(BigButtonStyle(color: .green))
                    .padding()
            }
        } else {
            let step = mission.steps[min(index, mission.steps.count - 1)]
            VStack(spacing: 20) {
                StepDots(count: mission.steps.count, current: index)
                Text("Step \(index + 1) of \(mission.steps.count)")
                    .font(.headline)
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)

                ZStack {
                    StepPicture(step: step)
                        .id(step.id)
                        .transition(.asymmetric(
                            insertion: .move(edge: forward ? .trailing : .leading).combined(with: .opacity),
                            removal: .move(edge: forward ? .leading : .trailing).combined(with: .opacity)))
                    if showTick {
                        BouncyCheck(size: 150)
                            .transition(.opacity)
                    }
                }
                .frame(maxHeight: 360)

                Text(step.text)
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal)
                    .id("text-\(step.id)")
                    .transition(.opacity)

                Spacer(minLength: 0)

                Button {
                    stepDone()
                } label: {
                    Label(index == mission.steps.count - 1 ? "Done. That's the last step." : "Done",
                          systemImage: "checkmark")
                }
                .buttonStyle(BigButtonStyle(color: .green, height: 90))
                .disabled(showTick)
                .padding(.horizontal)

                HStack {
                    if index > 0 {
                        Button {
                            forward = false
                            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { index -= 1 }
                        } label: {
                            Label("Back", systemImage: "chevron.left")
                        }
                    }
                    Spacer()
                    Button("This step is hard") { showHard = true }
                }
                .font(.title3)
                .padding(.horizontal, 24)
                .padding(.bottom, 20)
            }
            .softHaptic(.impact(weight: .light), trigger: stepTick, enabled: effects.hapticsOn)
            .sheet(isPresented: $showHard) {
                HardStepSheet(isLastStep: index == mission.steps.count - 1) { skip in
                    showHard = false
                    if skip { advance() }
                }
                .presentationDetents([.medium])
            }
        }
    }

    private func stepDone() {
        stepTick += 1
        SoundCue.step.play(effects)
        guard effects.animates else { advance(); return }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) { showTick = true }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
            withAnimation(.easeOut(duration: 0.2)) { showTick = false }
            advance()
        }
    }

    private func advance() {
        if index >= mission.steps.count - 1 {
            onFinish()
        } else {
            forward = true
            withAnimation(.spring(response: 0.45, dampingFraction: 0.8)) { index += 1 }
        }
    }
}

struct StepPicture: View {
    let step: MissionStep
    @Environment(\.palette) private var palette

    var body: some View {
        if let image = PhotoStore.image(step.photoID) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .shadow(radius: 6, y: 3)
                .padding(.horizontal, 30)
        } else {
            IconView(icon: step.icon, size: 150)
                .frame(width: 260, height: 260)
                .background(palette.primary.opacity(0.12), in: Circle())
        }
    }
}

struct StepDots: View {
    let count: Int
    let current: Int
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 10) {
            ForEach(0..<count, id: \.self) { i in
                Capsule()
                    .fill(i < current ? Color.green : (i == current ? palette.primary : Color.secondary.opacity(0.25)))
                    .frame(width: i == current ? 36 : 14, height: 14)
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.7), value: current)
        .padding(.top, 8)
        .accessibilityHidden(true)
    }
}

struct HardStepSheet: View {
    let isLastStep: Bool
    let choose: (_ skip: Bool) -> Void

    var body: some View {
        VStack(spacing: 18) {
            Text("💪").font(.system(size: 60))
                .padding(.top, 20)
            Text("This step is hard. That is OK.")
                .font(.title.bold())
                .multilineTextAlignment(.center)
            Text("You can ask a grown-up for help.")
                .font(.title3)
                .foregroundStyle(.secondary)
            Spacer()
            Button("Try this step again") { choose(false) }
                .buttonStyle(BigButtonStyle(height: 64))
            Button(isLastStep ? "Finish for now" : "Go to the next step") { choose(true) }
                .buttonStyle(BigButtonStyle(color: .gray, height: 64))
        }
        .padding()
    }
}

// MARK: - Finished

struct FinishedView: View {
    let title: String
    let close: () -> Void
    @Environment(\.effects) private var effects
    @Environment(\.palette) private var palette
    @State private var pop = false

    var body: some View {
        ZStack {
            if effects.showsConfetti {
                ConfettiBurst(pieceCount: 110, duration: 2.6)
                    .ignoresSafeArea()
            }
            VStack(spacing: 24) {
                Spacer()
                if palette.isFooty {
                    FootyGoal(size: 240)
                } else {
                    ZStack {
                        ForEach(0..<5, id: \.self) { i in
                            Image(systemName: "star.fill")
                                .font(.system(size: 34))
                                .foregroundStyle(palette.highlight)
                                .offset(y: pop ? -110 : 0)
                                .rotationEffect(.degrees(Double(i) * 72))
                                .opacity(pop ? 1 : 0)
                        }
                        Image(systemName: "star.fill")
                            .font(.system(size: 130))
                            .foregroundStyle(palette.highlight)
                            .shadow(color: palette.highlight.opacity(0.5), radius: 16)
                            .scaleEffect(pop ? 1 : 0.2)
                            .rotationEffect(.degrees(pop ? 0 : -90))
                    }
                    .frame(height: 280)
                }
                Text("You finished \(title).")
                    .font(.largeTitle.bold())
                    .multilineTextAlignment(.center)
                Label("You earned 1 star.", systemImage: "star.fill")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Back to my plan", action: close)
                    .buttonStyle(BigButtonStyle())
                    .padding()
            }
            .padding()
        }
        .onAppear {
            guard effects.animates else { pop = true; return }
            withAnimation(.spring(response: 0.6, dampingFraction: 0.5)) { pop = true }
        }
        .softHaptic(.success, trigger: pop, enabled: effects.hapticsOn)
    }
}
