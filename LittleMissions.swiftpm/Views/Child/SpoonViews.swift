import SwiftUI

/// Spoons left today, with a button to do a spoon check.
struct SpoonsCard: View {
    @EnvironmentObject private var store: MissionStore
    let dateKey: String
    let checkNow: () -> Void
    let restNow: () -> Void

    var body: some View {
        let max = store.settings.maxSpoons
        let left = store.spoonsLeft(on: dateKey)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("My spoons")
                    .font(.title2.bold())
                Spacer()
                Button("Check my spoons", action: checkNow)
                    .font(.headline)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .tint(.purple)
            }
            if let left {
                SpoonRow(filled: left, total: max, size: 34)
                if left <= 1 {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Your spoons are low. A rest is a good next step.")
                            .font(.title3.weight(.semibold))
                        Button(action: restNow) {
                            Label("Rest now", systemImage: "leaf.fill")
                        }
                        .buttonStyle(BigButtonStyle(color: Theme.calm, height: 56))
                    }
                    .transition(.opacity.combined(with: .move(edge: .top)))
                }
            } else {
                Text("You have not checked your spoons today.")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: left)
    }
}

/// "How many spoons do you have right now?" The child taps the spoons.
struct SpoonCheckView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.effects) private var effects
    @Environment(\.dismiss) private var dismiss

    let moment: SpoonMoment
    let onSave: (Int) -> Void

    @State private var chosen: Int?
    @State private var saved = false

    var body: some View {
        let max = store.settings.maxSpoons
        VStack(spacing: 28) {
            HStack {
                Spacer()
                Button("Close") { dismiss() }
                    .font(.headline)
            }
            Spacer()
            if saved, let chosen {
                VStack(spacing: 20) {
                    SpoonRow(filled: chosen, total: max, size: 50)
                    Text("Thanks for telling me.")
                        .font(.largeTitle.bold())
                    Text(message(for: chosen, max: max))
                        .font(.title2)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                    Button("Back to my plan") { dismiss() }
                        .buttonStyle(BigButtonStyle())
                        .padding(.top)
                }
                .transition(.scale(scale: 0.9).combined(with: .opacity))
            } else {
                Text("🥄 Spoon check")
                    .font(.largeTitle.bold())
                Text("How many spoons do you have right now?")
                    .font(.title)
                    .multilineTextAlignment(.center)
                Text("Tap a spoon. More spoons means more energy.")
                    .font(.title3)
                    .foregroundStyle(.secondary)

                HStack(spacing: 14) {
                    ForEach(1...max, id: \.self) { n in
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.5)) { chosen = n }
                        } label: {
                            Text("🥄")
                                .font(.system(size: 64))
                                .opacity((chosen ?? 0) >= n ? 1 : 0.25)
                                .scaleEffect((chosen ?? 0) >= n ? 1.1 : 0.9)
                                .rotationEffect(.degrees((chosen ?? 0) >= n ? -12 : 0))
                        }
                        .buttonStyle(SquishyButtonStyle())
                        .accessibilityLabel("\(n) spoon\(n == 1 ? "" : "s")")
                    }
                }
                .padding(.vertical)

                if let chosen {
                    Text("\(chosen) spoon\(chosen == 1 ? "" : "s")")
                        .font(.title.bold())
                        .contentTransition(.numericText())
                }

                Button {
                    guard let chosen else { return }
                    store.recordSpoonCheck(spoons: chosen, moment: moment)
                    onSave(chosen)
                    withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { saved = true }
                } label: {
                    Label("That's how many I have", systemImage: "checkmark")
                }
                .buttonStyle(BigButtonStyle(color: chosen == nil ? .gray : .purple))
                .disabled(chosen == nil)
            }
            Spacer()
        }
        .padding(30)
        .softHaptic(.selection, trigger: chosen, enabled: effects.hapticsOn)
    }

    /// Clear, literal messages. Low energy is never a problem; it means rest.
    private func message(for spoons: Int, max: Int) -> String {
        if spoons <= 1 {
            return "Your spoons are low. Rest is the next thing to do. You can tap \"I need a rest\" on your plan."
        } else if spoons * 2 <= max {
            return "You have some spoons. Take a short rest between big things today."
        } else {
            return "You have lots of spoons. Remember to take your rest breaks."
        }
    }
}

/// A calm space: a slow breathing circle and a quiet timer.
/// Rest is part of the plan. It is never something to earn.
struct CalmSpaceView: View {
    @Environment(\.effects) private var effects
    @Environment(\.dismiss) private var dismiss

    let minutes: Int
    let onFinish: () -> Void

    @State private var end = Date()
    @State private var now = Date()
    @State private var breatheIn = false
    @State private var finished = false

    private let ticker = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.calm.opacity(0.35), Color.blue.opacity(0.15)],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
            VStack(spacing: 30) {
                Text(finished ? "Rest time is finished." : "Rest time")
                    .font(.largeTitle.bold())
                Spacer()
                ZStack {
                    Circle()
                        .fill(Theme.calm.opacity(0.35))
                        .frame(width: 300, height: 300)
                        .scaleEffect(breatheIn ? 1.0 : 0.6)
                    Circle()
                        .fill(Theme.calm)
                        .frame(width: 180, height: 180)
                        .scaleEffect(breatheIn ? 1.0 : 0.7)
                    Text(finished ? "🌿" : (breatheIn ? "Breathe in" : "Breathe out"))
                        .font(.title.bold())
                        .foregroundStyle(.white)
                }
                .frame(height: 320)
                Spacer()
                if finished {
                    Text("Check your plan to see what is next.")
                        .font(.title2)
                    Button("Back to my plan") { complete() }
                        .buttonStyle(BigButtonStyle(color: Theme.calm))
                } else {
                    Text(BlockTimerView.minutesText(max(0, end.timeIntervalSince(now))) + " of rest left")
                        .font(.title2)
                        .foregroundStyle(.secondary)
                    Button("I feel ready") { complete() }
                        .font(.title3)
                }
            }
            .padding(30)
        }
        .onAppear {
            end = Date().addingTimeInterval(TimeInterval(max(1, minutes) * 60))
            UIApplication.shared.isIdleTimerDisabled = true
            breathe()
        }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .onReceive(ticker) { date in
            now = date
            if !finished && date >= end {
                withAnimation(.easeInOut(duration: 1)) { finished = true }
            }
        }
    }

    private func breathe() {
        if effects.animates {
            withAnimation(.easeInOut(duration: 4).repeatForever(autoreverses: true)) {
                breatheIn = true
            }
        } else {
            breatheIn = true
        }
    }

    private func complete() {
        onFinish()
        dismiss()
    }
}
