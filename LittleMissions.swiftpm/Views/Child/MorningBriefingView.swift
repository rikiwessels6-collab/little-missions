import SwiftUI

/// When to show the spoken morning briefing.
@MainActor
final class MorningBriefing: ObservableObject {
    static let shared = MorningBriefing()

    @Published var isShowing = false

    private let shownKey = "briefing.lastShown"

    /// Opens the briefing now, for example from the button or the alarm.
    func show() {
        isShowing = true
        UserDefaults.standard.set(DateKey.today, forKey: shownKey)
    }

    /// Plays it by itself once each morning, near wake-up time, if the parent chose that.
    func showIfMorning(_ store: MissionStore, now: Date = Date()) {
        guard store.settings.briefingMode == .auto, !isShowing,
              UserDefaults.standard.string(forKey: shownKey) != DateKey.today,
              CloudSync.shared.role != .parent else { return }
        let start: Date
        let end: Date
        if let wake = WakeAlarm.shared.todaysWakeTime(store) {
            start = wake.addingTimeInterval(-15 * 60)
            end = wake.addingTimeInterval(3 * 3600)
        } else {
            let day = Calendar.current.startOfDay(for: now)
            start = day.addingTimeInterval(5 * 3600)
            end = day.addingTimeInterval(11 * 3600)
        }
        guard now >= start && now <= end else { return }
        show()
    }
}

/// One part of the briefing: a picture and the words read out.
struct BriefingPart: Identifiable {
    let id = UUID()
    let icons: [String]
    let text: String
    var isWelcome = false
}

/// A short, cheerful game plan for the day, read out with pictures.
struct MorningBriefingView: View {
    @EnvironmentObject private var store: MissionStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.palette) private var palette
    @Environment(\.effects) private var effects

    @State private var parts: [BriefingPart] = []
    @State private var current = 0
    @State private var playing = false

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Text("Today's game plan")
                    .font(.largeTitle.bold())
                Spacer()
                Button("Close") { finish() }
                    .font(.headline)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(.thinMaterial, in: Capsule())
            }

            Spacer(minLength: 0)

            PlayerFigure(mood: current == 0 ? .wave : .cheer, size: 170)

            if parts.indices.contains(current) {
                partCard(parts[current])
                    .id(parts[current].id)
                    .transition(.asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                            removal: .move(edge: .leading).combined(with: .opacity)))
            }

            HStack(spacing: 8) {
                ForEach(parts.indices, id: \.self) { index in
                    Capsule()
                        .fill(index <= current ? palette.primary : Color(.tertiarySystemFill))
                        .frame(width: index == current ? 28 : 10, height: 10)
                }
            }
            .animation(.spring(response: 0.4, dampingFraction: 0.8), value: current)

            Spacer(minLength: 0)

            HStack(spacing: 14) {
                Button {
                    play(from: 0)
                } label: {
                    Label("Play again", systemImage: "arrow.counterclockwise")
                }
                .buttonStyle(BigButtonStyle(color: .gray, height: 64))
                Button {
                    finish()
                } label: {
                    Label("Let's kick off!", systemImage: "figure.rugby")
                }
                .buttonStyle(BigButtonStyle(color: .green, height: 64))
            }
            .frame(maxWidth: 560)
        }
        .padding(28)
        .frame(maxWidth: 900)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ThemedPageBackground())
        .onAppear {
            parts = Self.makeParts(store)
            play(from: 0)
        }
        .onDisappear { Speaker.shared.stop() }
    }

    private func partCard(_ part: BriefingPart) -> some View {
        VStack(spacing: 18) {
            if !part.icons.isEmpty {
                HStack(spacing: 14) {
                    ForEach(Array(part.icons.prefix(6).enumerated()), id: \.offset) { _, icon in
                        IconView(icon: icon, size: 54)
                            .frame(width: 84, height: 84)
                            .background(palette.primary.opacity(0.1), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    }
                }
            }
            Text(part.text)
                .font(.title.weight(.semibold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 32, style: .continuous))
    }

    private func play(from index: Int) {
        guard parts.indices.contains(index) else { playing = false; return }
        playing = true
        withAnimation(effects.animates ? .spring(response: 0.5, dampingFraction: 0.85) : nil) { current = index }
        Speaker.shared.speak(parts[index].text, rate: 0.95) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                guard playing, current == index else { return }
                play(from: index + 1)
            }
        }
    }

    private func finish() {
        playing = false
        Speaker.shared.stop()
        dismiss()
    }

    // MARK: The words

    static func makeParts(_ store: MissionStore) -> [BriefingPart] {
        let name = store.settings.spokenName
        let key = DateKey.today
        let board = store.board(for: key)
        let day = DateKey.dayName(for: key)
        var parts: [BriefingPart] = []

        parts.append(BriefingPart(icons: [], text: "Good morning, \(name)! It's \(day).", isWelcome: true))

        switch board {
        case .school: parts.append(BriefingPart(icons: [board.icon], text: "Today is a school day."))
        case .holiday: parts.append(BriefingPart(icons: [board.icon], text: "Today is a holiday. No school today!"))
        case .weekend: parts.append(BriefingPart(icons: [board.icon], text: "It's the weekend. No school today!"))
        }

        let jobs = store.tiles(for: .morning).filter { !store.isTileDone($0.id, dateKey: key) }
        if !jobs.isEmpty {
            let names = jobs.map { $0.title.lowercased() }
            parts.append(BriefingPart(icons: jobs.map(\.icon),
                                      text: "Your morning jobs are \(Self.list(names)). That's \(jobs.count) to score a try."))
        }

        let events = store.events(on: key)
        if !events.isEmpty {
            parts.append(BriefingPart(icons: events.map(\.icon),
                                      text: "Also today: \(Self.list(events.map(\.spokenText)))."))
        }

        if let cheer = store.unseenCheers.first {
            parts.append(BriefingPart(icons: ["💌"], text: "\(cheer.from) sent you a cheer: \(cheer.text)"))
        }

        parts.append(BriefingPart(icons: [store.settings.sport.ball], text: "You've got this. Let's kick off!"))
        return parts
    }

    private static func list(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        default: return items.dropLast().joined(separator: ", ") + " and " + (items.last ?? "")
        }
    }
}

/// The big "Today's game plan" button on the morning board.
struct GamePlanButton: View {
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var briefing = MorningBriefing.shared
    @Environment(\.palette) private var palette
    /// Runs first, for example to close a sheet the game plan can't open over.
    var beforeShow: (() -> Void)? = nil

    var body: some View {
        if store.settings.briefingMode != .off {
            Button {
                if let beforeShow {
                    beforeShow()
                    let shared = briefing
                    Task { @MainActor in
                        try? await Task.sleep(nanoseconds: 500_000_000)
                        shared.show()
                    }
                } else {
                    briefing.show()
                }
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "megaphone.fill")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .frame(width: 52, height: 52)
                        .background(palette.primary, in: Circle())
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Today's game plan")
                            .font(.title3.weight(.heavy))
                        Text("Listen to what's on today")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 36))
                        .foregroundStyle(palette.primary)
                }
                .padding(14)
                .background(Theme.cardBackground, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
            .buttonStyle(SquishyButtonStyle())
            .foregroundStyle(.primary)
        }
    }
}
