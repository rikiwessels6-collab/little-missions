import SwiftUI
import AVFoundation

/// Reads text out loud, in an Australian voice when the device has one.
@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = Speaker()

    @Published private(set) var isSpeaking = false
    private let synthesizer = AVSpeechSynthesizer()

    override private init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Called once when the current text finishes (not when it is stopped).
    private var onFinish: (() -> Void)?

    func speak(_ text: String, rate: Float = 0.9, onFinish: (() -> Void)? = nil) {
        self.onFinish = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        self.onFinish = onFinish
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * rate
        utterance.pitchMultiplier = 1.05
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        synthesizer.speak(utterance)
        isSpeaking = true
    }

    func stop() {
        onFinish = nil
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
    }

    private static var voice: AVSpeechSynthesisVoice? {
        let australian = AVSpeechSynthesisVoice.speechVoices().filter { $0.language == "en-AU" }
        return australian.max { $0.quality.rawValue < $1.quality.rawValue }
            ?? AVSpeechSynthesisVoice(language: "en-AU")
            ?? AVSpeechSynthesisVoice(language: "en-GB")
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.isSpeaking = false
            let finish = self.onFinish
            self.onFinish = nil
            finish?()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in self.isSpeaking = false }
    }
}

/// A "Read it to me" button. Tap again to stop.
struct ReadAloudButton: View {
    let text: () -> String
    var compact = false
    @EnvironmentObject private var store: MissionStore
    @ObservedObject private var speaker = Speaker.shared

    var body: some View {
        if store.settings.readAloudOn {
            Button {
                if speaker.isSpeaking { speaker.stop() } else { speaker.speak(text()) }
            } label: {
                if compact {
                    Image(systemName: speaker.isSpeaking ? "stop.circle.fill" : "speaker.wave.2.circle.fill")
                        .font(.system(size: 40))
                        .symbolEffect(.variableColor.iterative, isActive: speaker.isSpeaking)
                } else {
                    Label(speaker.isSpeaking ? "Stop reading" : "Read it to me",
                          systemImage: speaker.isSpeaking ? "stop.fill" : "speaker.wave.2.fill")
                        .font(.headline)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 10)
                        .background(Theme.cardBackground, in: Capsule())
                }
            }
            .buttonStyle(SquishyButtonStyle())
            .accessibilityLabel(speaker.isSpeaking ? "Stop reading" : "Read it to me")
            .onDisappear { speaker.stop() }
        }
    }
}

/// Words for reading plans and jobs aloud.
@MainActor
enum ReadAloudText {
    static func jobs(_ store: MissionStore, part: DayPart, dateKey: String) -> String {
        let tiles = store.tiles(for: part)
        let left = tiles.filter { !store.isTileDone($0.id, dateKey: dateKey) }.map(\.title)
        if tiles.isEmpty { return "There are no \(part.label(on: store.activeBoard).lowercased()) jobs today." }
        if left.isEmpty { return "All your \(part.label(on: store.activeBoard).lowercased()) jobs are done. Well done." }
        return "\(part.label(on: store.activeBoard)) jobs. Still to do: \(list(left))."
    }

    static func plan(_ store: MissionStore, dateKey: String) -> String {
        guard let now = store.nowItem(for: dateKey) else {
            return "Everything on today's plan is done."
        }
        var text = "Now: \(now.title), at \(now.timeText)."
        if now.isChange { text += " This is different today. \(now.changeNote)" }
        if let then = store.thenItem(for: dateKey) {
            text += " Then: \(then.title), at \(then.timeText)."
        }
        return text
    }

    static func tomorrow(_ store: MissionStore) -> String {
        let key = DateKey.tomorrow
        let items = store.items(for: key)
        let day = DateKey.dayName(for: key)
        let events = store.events(on: key)
        let eventText = events.isEmpty ? "" : "Coming up: " + list(events.map(\.spokenText)) + ". "
        let boardText = "It's a \(store.board(for: key).dayName). "
        guard !items.isEmpty else { return "Tomorrow is \(day). " + boardText + eventText }
        var text = "Tomorrow is \(day). " + boardText + eventText
        let changes = items.filter(\.isChange)
        if changes.isEmpty {
            text += "It is a normal \(day). "
        } else {
            text += "Something is different. " + changes.map { "\($0.title) at \($0.timeText). \($0.changeNote)" }.joined(separator: " ") + " "
        }
        text += "The plan is: " + list(items.map { "\($0.title) at \($0.timeText)" }) + "."
        return text
    }

    static func list(_ items: [String]) -> String {
        switch items.count {
        case 0: return ""
        case 1: return items[0]
        default: return items.dropLast().joined(separator: ", ") + ", and " + (items.last ?? "")
        }
    }
}
