import SwiftUI

/// A calm space: a slow breathing circle and a quiet timer.
/// Rest is part of the plan. It is never something to earn.
struct CalmSpaceView: View {
    @Environment(\.effects) private var effects
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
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

    /// The breathing circle is the point of this screen, so it breathes on
    /// Full and Calm. It rests at full size with effects off or Reduce Motion.
    private func breathe() {
        if effects.animates && !reduceMotion {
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
