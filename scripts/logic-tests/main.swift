import Foundation

// Plain logic tests for the parts of Little Missions that need no screen.
// Run on a Mac (the build check does this):
//   xcrun swiftc LittleMissions.swiftpm/Models/GentleStreak.swift \
//     LittleMissions.swiftpm/Models/ToneSynth.swift scripts/logic-tests/main.swift -o /tmp/logic && /tmp/logic

var failures = 0
func check(_ condition: Bool, _ name: String, _ detail: @autoclosure () -> String = "") {
    if condition { print("PASS \(name)") } else { failures += 1; print("FAIL \(name) \(detail())") }
}

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(identifier: "UTC")!
calendar.firstWeekday = 2 // Monday, as in Australia

func day(_ text: String) -> Date {
    let parts = text.split(separator: "-").map { Int($0)! }
    return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))!
}
func playedSet(_ days: [String]) -> (Date) -> Bool {
    let set = Set(days.map(day))
    return { set.contains(calendar.startOfDay(for: $0)) }
}

// Monday 7 Dec 2026 to Sunday 13 Dec 2026 is one calendar week.
func testPlayedDaysCount() {
    let played = playedSet(["2026-12-07", "2026-12-08", "2026-12-09", "2026-12-10", "2026-12-11"])
    let run = GentleStreak.run(today: day("2026-12-11"), calendar: calendar, played: played)
    check(run == 5, "testPlayedDaysCount", "got \(run)")
}

func testTwoMissesInAWeekAreRestDays() {
    // Wed 16 and Thu 17 missed; Mon 14, Tue 15, Fri 18 played; whole week before played.
    let played = playedSet(["2026-12-07", "2026-12-08", "2026-12-09", "2026-12-10", "2026-12-11",
                            "2026-12-12", "2026-12-13", "2026-12-14", "2026-12-15", "2026-12-18"])
    let run = GentleStreak.run(today: day("2026-12-18"), calendar: calendar, played: played)
    check(run == 10, "testTwoMissesInAWeekAreRestDays", "got \(run)")
}

func testThreeMissesInAWeekEndsTheRun() {
    // Week of 14 Dec: only Fri 18 played after three misses (Tue, Wed, Thu) and Mon played.
    let played = playedSet(["2026-12-07", "2026-12-08", "2026-12-14", "2026-12-18"])
    let run = GentleStreak.run(today: day("2026-12-18"), calendar: calendar, played: played)
    check(run == 1, "testThreeMissesInAWeekEndsTheRun", "got \(run)")
}

func testTodayNotDoneDoesNotBreak() {
    // Mon to Thu played, today Fri not done yet: run is 4, no rest day used for today.
    let played = playedSet(["2026-12-14", "2026-12-15", "2026-12-16", "2026-12-17"])
    let run = GentleStreak.run(today: day("2026-12-18"), calendar: calendar, played: played)
    check(run == 4, "testTodayNotDoneDoesNotBreak", "got \(run)")
}

func testNothingPlayedIsZero() {
    let run = GentleStreak.run(today: day("2026-12-18"), calendar: calendar, played: { _ in false })
    check(run == 0, "testNothingPlayedIsZero", "got \(run)")
}

func testBestRunKeepsLongest() {
    // 6 played, then a week with 3 misses ends it, then 2 played.
    let start = day("2026-12-07")
    let pattern: [Bool] = [true, true, true, true, true, true, false, // week 1: one rest
                           false, false, false, true, true, false, false] // week 2: three misses then 2 played
    let days = pattern.enumerated().map { (date: calendar.date(byAdding: .day, value: $0.offset, to: start)!, played: $0.element) }
    let best = GentleStreak.bestRun(days: days, calendar: calendar)
    check(best == 6, "testBestRunKeepsLongest", "got \(best)")
}

func testFormGuideMarksToday() {
    let played = playedSet(["2026-12-12", "2026-12-14", "2026-12-16"])
    let guide = GentleStreak.formGuide(today: day("2026-12-18"), calendar: calendar, played: played)
    let expected: [GentleStreak.FormDay] = [.played, .rest, .played, .rest, .played, .rest, .today]
    check(guide == expected, "testFormGuideMarksToday", "got \(guide)")
}

func testWavHeader() {
    let samples: [Float] = [0, 0.5, -0.5, 1]
    let data = ToneSynth.wav(samples: samples)
    let bytes = [UInt8](data)
    check(String(bytes: bytes[0..<4], encoding: .ascii) == "RIFF", "testWavHeader RIFF")
    check(String(bytes: bytes[8..<12], encoding: .ascii) == "WAVE", "testWavHeader WAVE")
    check(data.count == 44 + samples.count * 2, "testWavHeader size", "got \(data.count)")
}

func testCuesAreShortAndInRange() {
    for (name, cue) in [("tick", ToneSynth.tick()), ("cheer", ToneSynth.cheer()), ("pop", ToneSynth.pop())] {
        let seconds = Double(cue.count) / Double(ToneSynth.sampleRate)
        let loudest = cue.reduce(Float(0)) { max($0, abs($1)) }
        check(seconds > 0 && seconds < 2, "testCuesAreShort \(name)", "got \(seconds)s")
        check(loudest > 0.1 && loudest <= 1, "testCuesInRange \(name)", "peak \(loudest)")
    }
}

testPlayedDaysCount()
testTwoMissesInAWeekAreRestDays()
testThreeMissesInAWeekEndsTheRun()
testTodayNotDoneDoesNotBreak()
testNothingPlayedIsZero()
testBestRunKeepsLongest()
testFormGuideMarksToday()
testWavHeader()
testCuesAreShortAndInRange()

if failures > 0 {
    print("\(failures) logic test(s) failed")
    exit(1)
}
print("All logic tests passed")
