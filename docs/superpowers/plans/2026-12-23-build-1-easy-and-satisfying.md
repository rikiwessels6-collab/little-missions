# Build 1: easy and satisfying — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make the child's iPad open straight onto the jobs that matter now, make every tick feel good, stop streaks snapping on one missed day, and cut parent settings to the basics.

**Architecture:** Two new Foundation-only logic files (`GentleStreak`, `ToneSynth`) carry the testable logic and are compiled and run by a new CI step on macOS. The SwiftUI changes are confined to the home screen, the jobs board, the sound cue and the parent settings screen.

**Tech Stack:** Swift 5.9, SwiftUI (iOS 17), AudioToolbox system sounds, GitHub Actions (macos-15).

**Spec:** Design review page "Little Missions design review", Build 1 (items 2, 3, 5 and 10). Riki picked it on 23 Dec 2026.

## Global Constraints

- iOS 17 deployment target; code must type-check for both the Swift Playgrounds package and the XcodeGen app.
- No new bundled resources: sounds are synthesised in code (Swift Playgrounds has no resource copy step).
- Sounds respect the silent switch and the parent's Sounds switch.
- Never bring back the energy (spoon) check. No club logos or mascots.
- Rest is never earned and never costs anything; stars are never taken away.
- No TestFlight upload without Riki's new yes.

## Review Focus

1. A child who skips a whole week (holiday not marked): the streak ends, it does not count forever — test `testThreeMissesInAWeekEndsTheRun`.
2. Today not done yet: today is neither a rest day nor a miss — test `testTodayNotDoneDoesNotBreak`.
3. Existing installs with Sounds off: switched on once only; a later "off" stays off — `applyingSoundsDefault` checks the flag.
4. Commentator voice firing on every tick slows a child down: calls only on the first, every second, and the last-but-one tick.
5. CI screenshot args `-startTab today|tomorrow` must still produce a screenshot of the plan.

---

### Task 1: Gentle streaks with rest days

**Files:** Create `LittleMissions.swiftpm/Models/GentleStreak.swift`; Create `scripts/logic-tests/main.swift`; Modify `Models/MissionStore+Extras.swift`, `Models/ParentSummary.swift`, `Views/Child/ExtrasChildViews.swift` (StreakChip → form guide); Modify `.github/workflows/build.yml` (new "Logic tests" step).

**Interfaces — Produces:**
- `enum GentleStreak { static let restDaysPerWeek = 2 }`
- `static func run(today: Date, calendar: Calendar, restDays: Int = 2, played: (Date) -> Bool) -> Int`
- `static func bestRun(days: [(Date, Bool)], calendar: Calendar, restDays: Int = 2) -> Int` (days ascending)
- `enum FormDay { case played, rest, today }`; `static func formGuide(today: Date, calendar: Calendar, count: Int = 7, played: (Date) -> Bool) -> [FormDay]`

- [ ] Write tests: `testPlayedDaysCount` (5 played → 5), `testTwoMissesInAWeekAreRestDays` (Mon–Fri played except Wed, Thu → run counts 3+…, not broken), `testThreeMissesInAWeekEndsTheRun`, `testTodayNotDoneDoesNotBreak`, `testBestRunKeepsLongest`, `testFormGuideMarksToday`.
- [ ] Implement: walk back from today; today undone is skipped; each miss uses one of that calendar week's rest days; a miss beyond `restDays` in one week ends the run.
- [ ] CI step: `xcrun swiftc LittleMissions.swiftpm/Models/GentleStreak.swift LittleMissions.swiftpm/Models/ToneSynth.swift scripts/logic-tests/main.swift -o /tmp/logic && /tmp/logic` must print `All logic tests passed`.
- [ ] Use it for `morningStreak`, `dayStreak`, trophies' best runs and the parent summary; StreakChip shows 7 dots and "N mornings, rest days included".

### Task 2: Proper tick sounds, on by default

**Files:** Create `Models/ToneSynth.swift`; Modify `Views/Shared/Theme.swift` (SoundCue), `Models/Models.swift` (`soundsOn = true`, `soundsDefaultApplied`), `Models/MissionStore.swift` (`applyingSoundsDefault`), `Views/Parent/ParentSettingsView.swift` footer.

**Interfaces — Produces:** `enum ToneSynth { static func wav(samples: [Float], sampleRate: Int) -> Data; static func tick() -> [Float]; static func cheer() -> [Float]; static func pop() -> [Float] }`.

- [ ] Tests: `testWavHeader` (starts "RIFF", "WAVE", byte count = 44 + 2·samples), `testCuesAreShortAndInRange` (each cue < 2 s, all samples in −1…1).
- [ ] SoundCue writes each cue once to Caches as WAV and plays it with `AudioServicesCreateSystemSoundID`/`AudioServicesPlaySystemSound` (obeys the silent switch); falls back to the old system sound ids.
- [ ] Tick haptic becomes a medium impact; commentator calls thinned.

### Task 3: One-tap home

**Files:** Modify `Views/Child/HomeView.swift`, `Views/Child/JobsBoardView.swift`; Create `Views/Child/WhatsNextView.swift`.

- [ ] Remove the three-tab picker; the jobs board is the home screen.
- [ ] Bottom dock (always visible): What's next · I need a rest · I tried something brave. Read-aloud moves beside the player. Game plan button and streak chip leave the board (game plan lives in What's next; streaks in My stars).
- [ ] What's next sheet: Today / Tomorrow switch over `BoardView`, game plan button at the top; picking a part closes it and opens those jobs.
- [ ] Day-part picker made compact.
- [ ] `-startTab today|tomorrow` opens the sheet on that tab.

### Task 4: Parent settings, basics first

**Files:** Modify `Views/Parent/ParentSettingsView.swift`.

- [ ] Main screen: Child name, Sounds and vibration, Rewards need my yes, Parent lock, then "More settings".
- [ ] `MoreSettingsView(settings: Binding<AppSettings>)` holds everything else unchanged.

### Task 5: Review and ship to draft PR

- [ ] Fresh reviewer over the branch; fix findings; push; draft PR; CI green.
