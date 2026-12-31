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
            // Finish the word being said instead of cutting it off mid-sound.
            synthesizer.stopSpeaking(at: .word)
        }
        let chosen = voice ?? Self.currentVoice
        let spoken = SpeechText.forSpeaking(text)
        guard !spoken.isEmpty else { onFinish?(); return }
        self.onFinish = onFinish
        remaining = 1
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        // Waking the audio first stops the first word being clipped.
        try? session.setActive(true)
        let tuning = Self.tuning(for: chosen)
        let speed = tuning.rate * rate
        // One stream, not a clip per sentence, so the voice keeps its rhythm.
        // Short breaks between sentences (and after "and then"-style lists) give
        // it room to breathe, the way a person reads to a child.
        let utterance: AVSpeechUtterance
        if let ssml = SpeechText.ssml(for: spoken, speed: speed), let fromSSML = AVSpeechUtterance(ssmlRepresentation: ssml) {
            utterance = fromSSML
        } else {
            utterance = AVSpeechUtterance(string: spoken)
            utterance.rate = min(AVSpeechUtteranceMaximumSpeechRate, AVSpeechUtteranceDefaultSpeechRate * speed)
            utterance.pitchMultiplier = tuning.pitch
        }
        utterance.voice = chosen
        utterance.preUtteranceDelay = 0.08
        utterance.postUtteranceDelay = 0.1
        synthesizer.speak(utterance)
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

    /// Natural voices sound best near normal speed; the basic voices a little slower.
    /// Every voice keeps its normal pitch (a raised pitch sounds robotic).
    private static func tuning(for voice: AVSpeechSynthesisVoice?) -> (rate: Float, pitch: Float) {
        guard let voice else { return (0.95, 1.0) }
        if isPersonal(voice) { return (0.95, 1.0) }
        switch voice.quality {
        case .premium, .enhanced: return (0.97, 1.0)
        default: return (0.92, 1.0)
        }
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
                        Text("2. Go to Accessibility, then Spoken Content (called Read & Speak on newer iPads), then Voices.")
                        Text("3. Tap English, then pick a voice marked Premium or Enhanced (Australian sounds great).")
                        Text("4. Tap the download button, then come back here. Little Missions uses it by itself.")
                    }
                    .font(.subheadline)
                    Button {
                        Speaker.shared.speak(sample, voice: Speaker.bestVoice)
                    } label: {
                        Label("Hear the voice it uses now", systemImage: "play.circle.fill")
                    }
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
        // Picks up a voice downloaded in the Settings app while away.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.didBecomeActiveNotification)) { _ in reload() }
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
        if store.isEventItem(now, on: dateKey) {
            text += " Something special today!"
        } else if now.isChange {
            text += " This is different today. \(now.changeNote)"
        }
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
        // Events were said already, in "Coming up".
        let changes = items.filter { $0.isChange && !store.isEventItem($0, on: key) }
        if changes.isEmpty {
            text += "It is a normal \(day). "
        } else {
            text += "Something is different. " + changes.map { "\($0.title) at \($0.timeText). \($0.changeNote)" }.joined(separator: " ") + " "
        }
        let usual = items.filter { !store.isEventItem($0, on: key) }
        if !usual.isEmpty { text += "The plan is: " + list(usual.map { "\($0.title) at \($0.timeText)" }) + "." }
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

/// Turns text written for the screen into text that reads aloud well.
enum SpeechText {
    static func forSpeaking(_ text: String) -> String {
        var out = spokenTimes(in: text)
        out = calmShouting(out)
        out = out.replacingOccurrences(of: "!+", with: "!", options: .regularExpression)
        out = out.replacingOccurrences(of: "\\+(\\d)", with: "plus $1", options: .regularExpression)
        out = out.replacingOccurrences(of: "\\bvs\\b\\.?", with: "versus", options: .regularExpression)
        // Emoji and symbols are for the eyes; the voice would read their names.
        out = String(String.UnicodeScalarView(out.unicodeScalars.filter { keep($0) }))
        out = out.replacingOccurrences(of: "&", with: " and ")
        // Tidy the gaps left behind.
        out = out.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        out = out.replacingOccurrences(of: " ([.,!?:;])", with: "$1", options: .regularExpression)
        return out.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Words written in capitals for the screen ("WIN!", "PREMIERS!") would be
    /// spelled out or shouted. Short sports names stay as letters (AFL, NRL).
    static func calmShouting(_ text: String) -> String {
        let keepAsLetters: Set<String> = ["AFL", "NRL", "OK", "TV", "AM", "PM", "PE", "ID"]
        guard let regex = try? NSRegularExpression(pattern: "\\b[A-Z]{2,}\\b") else { return text }
        let ns = text as NSString
        var result = ""
        var last = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            result += ns.substring(with: NSRange(location: last, length: match.range.location - last))
            let word = ns.substring(with: match.range)
            result += keepAsLetters.contains(word) ? word : String(word.prefix(1)) + word.dropFirst().lowercased()
            last = match.range.location + match.range.length
        }
        result += ns.substring(from: last)
        return result
    }

    /// The text as SSML: each sentence on its own with a short breath between,
    /// at a gentle speed (1 is the voice's normal speed). Nil if it can't be built.
    static func ssml(for text: String, speed: Float) -> String? {
        let sentences = splitSentences(text)
        guard !sentences.isEmpty else { return nil }
        let percent = Int((max(0.5, min(1.5, speed)) * 100).rounded())
        let body = sentences.map { "<s>\(escape($0))</s>" }.joined(separator: "<break time=\"180ms\"/>")
        return "<speak><prosody rate=\"\(percent)%\">\(body)</prosody></speak>"
    }

    static func splitSentences(_ text: String) -> [String] {
        var sentences: [String] = []
        var current = ""
        let chars = Array(text)
        for (i, ch) in chars.enumerated() {
            current.append(ch)
            let next = i + 1 < chars.count ? chars[i + 1] : " "
            if (ch == "." || ch == "!" || ch == "?") && (next == " " || next == "\n") {
                let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { sentences.append(trimmed) }
                current = ""
            }
        }
        let rest = current.trimmingCharacters(in: .whitespacesAndNewlines)
        if !rest.isEmpty { sentences.append(rest) }
        return sentences
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
            .replacingOccurrences(of: "\"", with: "&quot;")
    }

    private static func keep(_ scalar: Unicode.Scalar) -> Bool {
        if scalar.properties.isEmojiPresentation { return false }
        if scalar.value == 0xFE0F || scalar.value == 0x200D { return false }
        switch scalar.properties.generalCategory {
        case .otherSymbol, .modifierSymbol: return false
        default: return true
        }
    }

    /// "7:30 AM" becomes "half past seven", "6:45" becomes "quarter to seven".
    static func spokenTimes(in text: String) -> String {
        guard let regex = try? NSRegularExpression(
            pattern: "\\b([01]?\\d|2[0-3]):([0-5]\\d)(\\s?[AaPp]\\.?\\s?[Mm]\\.?)?",
            options: []) else { return text }
        let ns = text as NSString
        var result = ""
        var last = 0
        for match in regex.matches(in: text, range: NSRange(location: 0, length: ns.length)) {
            result += ns.substring(with: NSRange(location: last, length: match.range.location - last))
            let hour = Int(ns.substring(with: match.range(at: 1))) ?? 0
            let minute = Int(ns.substring(with: match.range(at: 2))) ?? 0
            result += words(hour: hour, minute: minute)
            last = match.range.location + match.range.length
        }
        result += ns.substring(from: last)
        return result
    }

    private static let numbers = ["zero", "one", "two", "three", "four", "five", "six", "seven", "eight", "nine",
                                  "ten", "eleven", "twelve", "thirteen", "fourteen", "fifteen", "sixteen",
                                  "seventeen", "eighteen", "nineteen"]
    private static let tens = ["", "", "twenty", "thirty", "forty", "fifty"]

    private static func number(_ n: Int) -> String {
        if n < 20 { return numbers[max(0, n)] }
        let t = tens[min(5, n / 10)]
        return n % 10 == 0 ? t : "\(t) \(numbers[n % 10])"
    }

    private static func words(hour: Int, minute: Int) -> String {
        func clock(_ h: Int) -> String {
            let twelve = h % 12 == 0 ? 12 : h % 12
            return number(twelve)
        }
        switch minute {
        case 0: return "\(clock(hour)) o'clock"
        case 15: return "quarter past \(clock(hour))"
        case 30: return "half past \(clock(hour))"
        case 45: return "quarter to \(clock(hour + 1))"
        case 1..<10: return "\(clock(hour)) oh \(number(minute))"
        default: return "\(clock(hour)) \(number(minute))"
        }
    }
}
