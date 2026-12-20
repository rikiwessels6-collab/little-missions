import SwiftUI

/// A small lock. Hold it for 3 seconds to open parent mode.
/// If the parent set a PIN, the PIN is asked for next.
struct ParentGateButton: View {
    @EnvironmentObject private var store: MissionStore
    let onOpen: () -> Void

    @State private var progress: CGFloat = 0
    @State private var askPIN = false

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.cardBackground)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(Color.secondary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Image(systemName: "lock.fill")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
        .frame(width: 48, height: 48)
        .contentShape(Circle())
        .onLongPressGesture(minimumDuration: 3, maximumDistance: 30) {
            progress = 0
            if store.settings.parentPIN?.isEmpty == false {
                askPIN = true
            } else {
                onOpen()
            }
        } onPressingChanged: { pressing in
            if pressing {
                withAnimation(.linear(duration: 3)) { progress = 1 }
            } else {
                withAnimation(.easeOut(duration: 0.2)) { progress = 0 }
            }
        }
        .accessibilityLabel("Parent mode. Hold for 3 seconds.")
        .sheet(isPresented: $askPIN) {
            PINEntryView(expected: store.settings.parentPIN ?? "") {
                askPIN = false
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { onOpen() }
            }
            .presentationDetents([.medium, .large])
        }
    }
}

struct PINEntryView: View {
    let expected: String
    let onSuccess: () -> Void
    @Environment(\.dismiss) private var dismiss

    @State private var entered = ""
    @State private var shake = 0

    var body: some View {
        VStack(spacing: 20) {
            Text("Parent PIN").font(.title.bold())
            HStack(spacing: 14) {
                ForEach(0..<max(expected.count, 4), id: \.self) { i in
                    Circle()
                        .fill(i < entered.count ? Color.primary : Color.secondary.opacity(0.25))
                        .frame(width: 18, height: 18)
                }
            }
            .modifier(ShakeEffect(shakes: CGFloat(shake)))
            .animation(.default, value: shake)

            LazyVGrid(columns: Array(repeating: GridItem(.fixed(80)), count: 3), spacing: 14) {
                ForEach(["1", "2", "3", "4", "5", "6", "7", "8", "9", "", "0", "⌫"], id: \.self) { key in
                    if key.isEmpty {
                        Color.clear.frame(height: 64)
                    } else {
                        Button {
                            tap(key)
                        } label: {
                            Text(key)
                                .font(.title.weight(.semibold))
                                .frame(width: 80, height: 64)
                                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 16))
                        }
                        .buttonStyle(SquishyButtonStyle())
                        .foregroundStyle(.primary)
                    }
                }
            }
            Button("Cancel") { dismiss() }
        }
        .padding()
    }

    private func tap(_ key: String) {
        if key == "⌫" {
            if !entered.isEmpty { entered.removeLast() }
            return
        }
        entered.append(key)
        if entered.count >= expected.count {
            if entered == expected {
                onSuccess()
            } else {
                shake += 1
                entered = ""
            }
        }
    }
}

struct ShakeEffect: GeometryEffect {
    var shakes: CGFloat
    var animatableData: CGFloat {
        get { shakes }
        set { shakes = newValue }
    }

    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(shakes * .pi * 4), y: 0))
    }
}
