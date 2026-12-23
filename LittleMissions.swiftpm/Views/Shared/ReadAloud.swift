import SwiftUI
import AVFoundation

/// Reads text out loud, in an Australian voice when the device has one.
@MainActor
final class Speaker: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    static let shared = Speaker()

    @Published private(set) var isSpeaking = false
    private let synthesizer = AVSpeechSynthesizer()

    /// The voice a parent picked on this device. Empty means "best available".
    static let voiceKey = "lm.voiceIdentifier"

    override private init() {
        super.init()
        synthesizer.delegate = self
    }

    /// Called once when all the current text finishes (not when it is stopped).
    private var onFinish: (() -> Void)?
    private var remaining = 0

    /// Speaks the text one sentence at a time with short natural pauses.
    func speak(_ text: String, rate: Float = 1.0, voice: AVSpeechSynthesisVoice? = nil, onFinish: (() -> Void)? = nil) {
        self.onFinish = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let chosen = voice ?? Self.currentVoice
        let sentences = Self.sentences(in: text)
        guard !sentences.isEmpty else { onFinish?(); return }
        self.onFinish = onFinish
        remaining = sentences.count
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        let tuning = Self.tuning(for: chosen)
        for (index, sentence) in sentences.enumerated() {
            let utterance = AVSpeechUtterance(string: sentence)
            utterance.voice = chosen
            utterance.rate = min(AVSpeechUtteranceMaximumSpeechRate, AVSpeechUtteranceDefaultSpeechRate * tuning.rate * rate)
            utterance.pitchMultiplier = tuning.pitch
            utterance.preUtteranceDelay = index == 0 ? 0.05 : 0
            // A short breath after each sentence, longer after a question or an exclamation.
            utterance.postUtteranceDelay = sentence.hasSuffix("!") || sentence.hasSuffix("?") ? 0.35 : 0.25
            synthesizer.speak(utterance)
        }
        isSpeaking = true
    }

    func stop() {
        onFinish = nil
        remaining = 0
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
        releaseAudioSoon()
    }

    /// Lets music or other apps go back to full volume once reading is over.
    private func releaseAudioSoon() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard let self, !self.isSpeaking, !self.synthesizer.isSpeaking else { return }
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    // MARK: Choosing a voice

    /// The parent's pick if it is still on this device, else the best voice installed.
    static var currentVoice: AVSpeechSynthesisVoice? {
        if let id = UserDefaults.standard.string(forKey: voiceKey), !id.isEmpty,
           let picked = AVSpeechSynthesisVoice(identifier: id) {
            return picked
        }
        return bestVoice
    }

    /// Premium first, then Enhanced, then the default; Australian English first.
    static var bestVoice: AVSpeechSynthesisVoice? {
        englishVoices.first ?? AVSpeechSynthesisVoice(language: "en-AU") ?? AVSpeechSynthesisVoice(language: "en-GB")
    }

    /// English voices on this device, best first, without the novelty voices.
    static var englishVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") && !isNovelty($0) && !isPersonal($0) }
            .sorted { score($0) > score($1) }
    }

    /// Personal Voices a parent has made and allowed this app to use.
    static var personalVoices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices().filter { isPersonal($0) }
    }

    static var hasNaturalVoice: Bool {
        englishVoices.contains { $0.quality != .default }
    }

    static func isPersonal(_ voice: AVSpeechSynthesisVoice) -> Bool {
        if #available(iOS 17.0, *) { return voice.voiceTraits.contains(.isPersonalVoice) }
        return false
    }

    static func isNovelty(_ voice: AVSpeechSynthesisVoice) -> Bool {
        if #available(iOS 17.0, *) { return voice.voiceTraits.contains(.isNoveltyVoice) }
        return false
    }

    static func qualityLabel(_ voice: AVSpeechSynthesisVoice) -> String {
        if isPersonal(voice) { return "Personal Voice" }
        switch voice.quality {
        case .premium: return "Premium"
        case .enhanced: return "Enhanced"
        default: return "Basic"
        }
    }

    static func accentLabel(_ voice: AVSpeechSynthesisVoice) -> String {
        switch voice.language {
        case "en-AU": return "Australian"
        case "en-GB": return "British"
        case "en-US": return "American"
        case "en-IE": return "Irish"
        case "en-NZ": return "New Zealand"
        case "en-ZA": return "South African"
        case "en-IN": return "Indian"
        default: return voice.language
        }
    }

    private static func score(_ voice: AVSpeechSynthesisVoice) -> Int {
        let quality: Int
        switch voice.quality {
        case .premium: quality = 300
        case .enhanced: quality = 200
        default: quality = 100
        }
        let accent: Int
        switch voice.language {
        case "en-AU": accent = 30
        case "en-NZ": accent = 20
        case "en-GB", "en-IE": accent = 15
        case "en-US": accent = 10
        default: accent = 0
        }
        return quality + accent
    }

    /// Natural voices sound best near normal speed; the basic voices need a little lift.
    private static func tuning(for voice: AVSpeechSynthesisVoice?) -> (rate: Float, pitch: Float) {
        guard let voice else { return (0.95, 1.05) }
        if isPersonal(voice) { return (0.95, 1.0) }
        switch voice.quality {
        case .premium, .enhanced: return (0.97, 1.0)
        default: return (0.92, 1.08)
        }
    }

    /// Splits text into sentences so each gets its own breath.
    private static func sentences(in text: String) -> [String] {
        var result: [String] = []
        text.enumerateSubstrings(in: text.startIndex..<text.endIndex, options: .bySentences) { sub, _, _, _ in
            if let s = sub?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty { result.append(s) }
        }
        return result.isEmpty && !text.isEmpty ? [text] : result
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.remaining -= 1
            guard self.remaining <= 0 else { return }
            self.remaining = 0
            self.isSpeaking = false
            let finish = self.onFinish
            self.onFinish = nil
            finish?()
            self.releaseAudioSoon()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if !synthesizer.isSpeaking { self.isSpeaking = false }
        }
    }
}

/// Parent setting: pick the voice that reads the board, the briefing and the calls.
struct VoiceSettingsView: View {
    @AppStorage(Speaker.voiceKey) private var voiceID = ""
    @State private var voices: [AVSpeechSynthesisVoice] = []
    @State private var personal: [AVSpeechSynthesisVoice] = []
    @State private var personalStatus = ""
    @State private var showAll = false

    private let sample = "G'day! Here's your game plan for today. Brush teeth, pack your bag, and we're ready to roll!"

    var body: some View {
        Form {
            Section {
                voiceRow(title: "Best voice on this iPad", detail: Speaker.bestVoice.map { "\($0.name), \(Speaker.qualityLabel($0))" } ?? "", id: "")
            } footer: {
                Text("Picks the most natural voice installed, Australian first.")
            }

            if !Speaker.hasNaturalVoice {
                Section("Get a more natural voice") {
                    Text("Only the basic voices are on this iPad, which sound robotic. You can download a much better one for free:")
                    VStack(alignment: .leading, spacing: 6) {
                        Text("1. Open the Settings app.")
                        Text("2. Go to Accessibility, then Spoken Content, then Voices.")
                        Text("3. Tap English, then pick a voice marked Premium or Enhanced (Australian sounds great).")
                        Text("4. Tap the download button, then come back here.")
                    }
                    .font(.subheadline)
                }
            }

            Section {
                ForEach(shownVoices, id: \.identifier) { voice in
                    voiceRow(title: voice.name, detail: "\(Speaker.accentLabel(voice)), \(Speaker.qualityLabel(voice))", id: voice.identifier)
                }
                if voices.count > shownVoices.count || showAll {
                    Button(showAll ? "Show fewer voices" : "Show all \(voices.count) voices") { showAll.toggle() }
                }
            } header: {
                Text("English voices")
            } footer: {
                if Speaker.hasNaturalVoice {
                    Text("More voices: Settings app, Accessibility, Spoken Content, Voices, English.")
                }
            }

            Section {
                ForEach(personal, id: \.identifier) { voice in
                    voiceRow(title: voice.name, detail: "Personal Voice", id: voice.identifier)
                }
                Button("Use my Personal Voice") { requestPersonalVoice() }
                if !personalStatus.isEmpty {
                    Text(personalStatus).font(.subheadline).foregroundStyle(.secondary)
                }
            } header: {
                Text("A parent's own voice")
            } footer: {
                Text("Personal Voice lets the app read in your own voice. Make one first in the Settings app: Accessibility, Personal Voice. Recording takes about 15 minutes, then the iPad prepares it overnight while charging. Then tap the button above and allow it.")
            }
        }
        .navigationTitle("Voice")
        .onAppear(perform: reload)
        .onDisappear { Speaker.shared.stop() }
    }

    private var shownVoices: [AVSpeechSynthesisVoice] {
        if showAll { return voices }
        let natural = voices.filter { $0.quality != .default }
        let base = natural.isEmpty ? voices : natural
        return Array(base.prefix(8))
    }

    private func voiceRow(title: String, detail: String, id: String) -> some View {
        HStack(spacing: 12) {
            Button {
                voiceID = id
            } label: {
                HStack {
                    Image(systemName: voiceID == id ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(voiceID == id ? Color.accentColor : .secondary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(.headline)
                        if !detail.isEmpty {
                            Text(detail).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .buttonStyle(.plain)
            Spacer()
            Button {
                let voice = id.isEmpty ? Speaker.bestVoice : AVSpeechSynthesisVoice(identifier: id)
                Speaker.shared.speak(sample, voice: voice)
            } label: {
                Image(systemName: "play.circle.fill").font(.title)
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Play a sample of \(title)")
        }
    }

    private func reload() {
        voices = Speaker.englishVoices
        personal = Speaker.personalVoices
    }

    private func requestPersonalVoice() {
        if #available(iOS 17.0, *) {
            AVSpeechSynthesizer.requestPersonalVoiceAuthorization { status in
                Task { @MainActor in
                    switch status {
                    case .authorized:
                        reload()
                        personalStatus = personal.isEmpty
                            ? "Allowed, but no Personal Voice is ready on this iPad yet."
                            : "Ready. Pick your Personal Voice above."
                    case .denied:
                        personalStatus = "Not allowed. You can turn it on in the Settings app under Little Missions."
                    case .unsupported:
                        personalStatus = "This iPad doesn't support Personal Voice."
                    default:
                        personalStatus = "Personal Voice isn't set up yet."
                    }
                }
            }
        } else {
            personalStatus = "Personal Voice needs iPadOS 17 or later."
        }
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
