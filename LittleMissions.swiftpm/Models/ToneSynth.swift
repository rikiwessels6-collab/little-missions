import Foundation

/// Little sounds made in code, so the app needs no sound files:
/// a bright "pop" for a tick, a short cheer for finishing a part of the day,
/// and a soft click for picking something.
enum ToneSynth {
    static let sampleRate = 22_050

    /// A 16-bit mono WAV file holding the samples (each -1 to 1).
    static func wav(samples: [Float], sampleRate: Int = ToneSynth.sampleRate) -> Data {
        var data = Data()
        func append(_ text: String) { data.append(contentsOf: Array(text.utf8)) }
        func append32(_ value: UInt32) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        func append16(_ value: UInt16) { withUnsafeBytes(of: value.littleEndian) { data.append(contentsOf: $0) } }
        let byteCount = UInt32(samples.count * 2)
        append("RIFF"); append32(36 + byteCount); append("WAVE")
        append("fmt "); append32(16); append16(1); append16(1)
        append32(UInt32(sampleRate)); append32(UInt32(sampleRate * 2)); append16(2); append16(16)
        append("data"); append32(byteCount)
        for sample in samples {
            let clipped = max(-1, min(1, sample))
            append16(UInt16(bitPattern: Int16(clipped * Float(Int16.max))))
        }
        return data
    }

    /// The tick: a soft low thud under a quick rising two-note chime.
    static func tick() -> [Float] {
        var out = silence(0.32)
        mix(&out, tone(frequency: 140, duration: 0.07, volume: 0.45, decay: 30), at: 0)
        mix(&out, tone(frequency: 880, duration: 0.12, volume: 0.30, decay: 18, overtone: 0.3), at: 0.02)
        mix(&out, tone(frequency: 1320, duration: 0.20, volume: 0.28, decay: 12, overtone: 0.3), at: 0.09)
        return normalized(out, peak: 0.8)
    }

    /// Finishing a part of the day: a rising four-note fanfare over a crowd swell.
    static func cheer() -> [Float] {
        var out = silence(1.4)
        mix(&out, crowd(duration: 1.35, volume: 0.16), at: 0)
        let notes: [Float] = [523.25, 659.25, 783.99, 1046.5]
        for (i, note) in notes.enumerated() {
            let last = i == notes.count - 1
            mix(&out, tone(frequency: note, duration: last ? 0.6 : 0.16, volume: 0.30,
                           decay: last ? 4 : 10, overtone: 0.35), at: Double(i) * 0.12)
        }
        return normalized(out, peak: 0.85)
    }

    /// A soft click for picking something.
    static func pop() -> [Float] {
        var out = silence(0.08)
        mix(&out, tone(frequency: 620, duration: 0.06, volume: 0.30, decay: 55), at: 0)
        return normalized(out, peak: 0.5)
    }

    // MARK: Game sounds

    /// A kick: a soft thump and a rush of air.
    static func whoosh() -> [Float] {
        var out = silence(0.42)
        mix(&out, tone(frequency: 110, duration: 0.08, volume: 0.5, decay: 35), at: 0)
        mix(&out, air(duration: 0.38, volume: 0.35), at: 0.02)
        return normalized(out, peak: 0.75)
    }

    /// A goal: the crowd roars, a stadium horn blasts and a quick fanfare plays.
    static func goal() -> [Float] {
        var out = silence(1.8)
        mix(&out, crowd(duration: 1.75, volume: 0.32), at: 0)
        // Two-note horn, a little buzzy.
        mix(&out, tone(frequency: 392, duration: 0.32, volume: 0.22, decay: 2, overtone: 0.6), at: 0.02)
        mix(&out, tone(frequency: 523.25, duration: 0.5, volume: 0.22, decay: 2.5, overtone: 0.6), at: 0.3)
        let notes: [Float] = [659.25, 783.99, 1046.5, 1318.5]
        for (i, note) in notes.enumerated() {
            mix(&out, tone(frequency: note, duration: i == notes.count - 1 ? 0.55 : 0.14, volume: 0.24,
                           decay: i == notes.count - 1 ? 4 : 11, overtone: 0.3), at: 0.75 + Double(i) * 0.1)
        }
        return normalized(out, peak: 0.88)
    }

    /// A miss or a save: a friendly cartoon boing, never a sad sound.
    static func boing() -> [Float] {
        var out = silence(0.5)
        mix(&out, glide(from: 180, to: 520, duration: 0.45, volume: 0.4, decay: 5, wobble: 9), at: 0)
        return normalized(out, peak: 0.6)
    }

    /// A card is revealed: quick glittering notes running upward.
    static func sparkle() -> [Float] {
        var out = silence(0.9)
        let notes: [Float] = [1046.5, 1318.5, 1568.0, 2093.0, 2637.0, 3136.0]
        for (i, note) in notes.enumerated() {
            mix(&out, tone(frequency: note, duration: 0.35, volume: 0.18, decay: 9, overtone: 0.2), at: Double(i) * 0.065)
        }
        mix(&out, tone(frequency: 523.25, duration: 0.7, volume: 0.22, decay: 3.5, overtone: 0.3), at: 0.38)
        return normalized(out, peak: 0.7)
    }

    /// The referee's whistle to start the game: a short trill.
    static func whistle() -> [Float] {
        var out = silence(0.5)
        let count = Int(0.45 * Double(sampleRate))
        let rate = Float(sampleRate)
        let trill = (0..<count).map { i -> Float in
            let t = Float(i) / rate
            let envelope = min(1, t / 0.01) * min(1, (0.45 - t) / 0.06)
            let flutter = 0.6 + 0.4 * sin(2 * Float.pi * 28 * t)
            return 0.3 * envelope * flutter * sin(2 * Float.pi * 2600 * t)
        }
        mix(&out, trill, at: 0)
        return normalized(out, peak: 0.55)
    }

    // MARK: Building blocks

    private static func silence(_ seconds: Double) -> [Float] {
        [Float](repeating: 0, count: Int(seconds * Double(sampleRate)))
    }

    /// A sine tone with a fast attack and an exponential fade.
    private static func tone(frequency: Float, duration: Double, volume: Float,
                             decay: Float, overtone: Float = 0) -> [Float] {
        let count = Int(duration * Double(sampleRate))
        let rate = Float(sampleRate)
        return (0..<count).map { i in
            let t = Float(i) / rate
            let attack = min(1, t / 0.004)
            let envelope = attack * Float(exp(Double(-decay * t)))
            let phase = 2 * Float.pi * frequency * t
            return volume * envelope * (sin(phase) + overtone * sin(2 * phase))
        }
    }

    /// A tone that slides from one pitch to another, with an optional wobble.
    private static func glide(from start: Float, to end: Float, duration: Double, volume: Float,
                              decay: Float, wobble: Float = 0) -> [Float] {
        let count = Int(duration * Double(sampleRate))
        let rate = Float(sampleRate)
        var phase: Float = 0
        return (0..<count).map { i in
            let t = Float(i) / rate
            let x = Float(i) / Float(max(count - 1, 1))
            let frequency = start + (end - start) * x + wobble * 20 * sin(2 * Float.pi * 7 * t)
            phase += 2 * Float.pi * frequency / rate
            let attack = min(1, t / 0.005)
            return volume * attack * Float(exp(Double(-decay * t))) * sin(phase)
        }
    }

    /// A rush of air that rises and falls, for a kick.
    private static func air(duration: Double, volume: Float) -> [Float] {
        let count = Int(duration * Double(sampleRate))
        var seed: UInt32 = 98_765
        var smooth: Float = 0
        return (0..<count).map { i in
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Float(seed >> 8) / Float(1 << 24) * 2 - 1
            let x = Float(i) / Float(max(count - 1, 1))
            // Brighter in the middle of the rush.
            smooth += (noise - smooth) * (0.08 + 0.5 * sin(Float.pi * x))
            return volume * sin(Float.pi * x) * smooth * 2
        }
    }

    /// A soft rumble of noise that swells and fades, like a crowd.
    private static func crowd(duration: Double, volume: Float) -> [Float] {
        let count = Int(duration * Double(sampleRate))
        var seed: UInt32 = 12_345
        var smooth: Float = 0
        return (0..<count).map { i in
            seed = seed &* 1_664_525 &+ 1_013_904_223
            let noise = Float(seed >> 8) / Float(1 << 24) * 2 - 1
            smooth += (noise - smooth) * 0.18
            let x = Float(i) / Float(max(count - 1, 1))
            let envelope = sin(Float.pi * x)
            return volume * envelope * smooth * 2.5
        }
    }

    /// Scales the sound so its loudest point is `peak`.
    private static func normalized(_ sound: [Float], peak: Float) -> [Float] {
        let loudest = sound.reduce(Float(0)) { max($0, abs($1)) }
        guard loudest > 0 else { return sound }
        let scale = peak / loudest
        return sound.map { $0 * scale }
    }

    private static func mix(_ out: inout [Float], _ sound: [Float], at seconds: Double) {
        let start = Int(seconds * Double(sampleRate))
        for (i, sample) in sound.enumerated() where start + i < out.count {
            out[start + i] += sample
        }
    }
}
