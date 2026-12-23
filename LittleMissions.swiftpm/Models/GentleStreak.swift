import Foundation

/// Streaks that allow rest days, so one sick day or late night never
/// sets a child back to zero. Each calendar week has a few free rest days;
/// only a miss beyond those ends a run. Nothing here is ever taken away.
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

    /// Played days in the current run, counting back from today.
    /// Today counts once it is played; if not, it is skipped, not missed.
    static func run(today: Date, calendar: Calendar, restDays: Int = restDaysPerWeek,
                    maxDays: Int = 400, played: (Date) -> Bool) -> Int {
        var day = calendar.startOfDay(for: today)
        var count = 0
        var restsUsed: [Date: Int] = [:]
        if !played(day) {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { return 0 }
            day = previous
        }
        for _ in 0..<maxDays {
            if played(day) {
                count += 1
            } else {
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

    /// The longest run in a list of days, oldest first, with the same rest-day rule.
    static func bestRun(days: [(date: Date, played: Bool)], calendar: Calendar,
                        restDays: Int = restDaysPerWeek) -> Int {
        var best = 0
        var current = 0
        var restsUsed: [Date: Int] = [:]
        for entry in days {
            if entry.played {
                current += 1
                best = max(best, current)
            } else {
                let week = weekStart(of: entry.date, calendar: calendar)
                let used = (restsUsed[week] ?? 0) + 1
                restsUsed[week] = used
                if used > restDays {
                    // The run ends here; a new one starts after this day.
                    current = 0
                    restsUsed = [week: restDays]
                }
            }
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
