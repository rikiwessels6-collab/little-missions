import Foundation

/// Streaks that allow rest days, so one sick day or late night never
/// sets a child back to zero. Each calendar week has a few free rest days;
/// only a miss beyond those ends a run. Days with nothing to do (for
/// example a weekend with no morning jobs) are skipped, not missed.
/// Nothing here is ever taken away.
enum GentleStreak {
    /// Free rest days in each calendar week.
    static let restDaysPerWeek = 2

    /// How one day shows in the form guide.
    enum FormDay: Equatable {
        case played
        case rest
        /// Today, not done yet: still to play, not a miss.
        case today
    }

    /// Played days in the run that ends on `today`, counting back.
    /// Today counts once it is played; if not, it is skipped, not missed.
    static func run(today: Date, calendar: Calendar, restDays: Int = restDaysPerWeek,
                    maxDays: Int = 400, notBefore: Date? = nil,
                    scheduled: (Date) -> Bool = { _ in true },
                    played: (Date) -> Bool) -> Int {
        var day = calendar.startOfDay(for: today)
        let earliest = notBefore.map { calendar.startOfDay(for: $0) }
        var count = 0
        var restsUsed: [Date: Int] = [:]
        if !played(day) {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = previous
        }
        for _ in 0..<maxDays {
            if let earliest, day < earliest { break }
            if played(day) {
                count += 1
            } else if scheduled(day) {
                let week = weekStart(of: day, calendar: calendar)
                let used = (restsUsed[week] ?? 0) + 1
                if used > restDays { break }
                restsUsed[week] = used
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return count
    }

    /// The longest run that ended on any day from `start` to `end`, using
    /// the same rule as `run`, so a trophy always agrees with the streak.
    static func bestRun(from start: Date, to end: Date, calendar: Calendar,
                        restDays: Int = restDaysPerWeek,
                        scheduled: (Date) -> Bool = { _ in true },
                        played: (Date) -> Bool) -> Int {
        var best = 0
        var day = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        var guardCount = 0
        while day <= last, guardCount < 800 {
            if played(day) {
                best = max(best, run(today: day, calendar: calendar, restDays: restDays,
                                     notBefore: start, scheduled: scheduled, played: played))
            }
            guard let next = calendar.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
            guardCount += 1
        }
        return best
    }

    /// The last `count` days, oldest first, ending with today.
    static func formGuide(today: Date, calendar: Calendar, count: Int = 7,
                          played: (Date) -> Bool) -> [FormDay] {
        let start = calendar.startOfDay(for: today)
        return (0..<max(count, 1)).reversed().map { offset in
            let day = calendar.date(byAdding: .day, value: -offset, to: start) ?? start
            if played(day) { return .played }
            return offset == 0 ? .today : .rest
        }
    }

    private static func weekStart(of day: Date, calendar: Calendar) -> Date {
        calendar.dateInterval(of: .weekOfYear, for: day)?.start ?? calendar.startOfDay(for: day)
    }
}
