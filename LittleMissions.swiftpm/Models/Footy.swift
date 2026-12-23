import Foundation

/// The words of each sport: commentator calls, what finishing a part of the
/// day is called, the kicking game and the end-of-day award.
/// Original words only: no club, league or player names.
enum Footy {
    // MARK: Set of six

    /// Which tackle the job board is up to. Six tackles, then a try.
    static func tackle(done: Int, total: Int) -> Int {
        guard total > 0 else { return 0 }
        if done >= total { return 6 }
        return min(5, Int((Double(done) / Double(total) * 6).rounded(.down)))
    }

    /// How far down the field the ball is, from 0 to 1.
    static func fieldProgress(done: Int, total: Int) -> Double {
        guard total > 0 else { return 0 }
        return min(1, Double(done) / Double(total))
    }

    // MARK: Commentator calls

    /// A short call when a job is ticked.
    static func call(sport: Sport, name: String, done: Int, total: Int) -> String {
        let finished = done >= total && total > 0
        if let w = WorldWords.words(for: sport) {
            return w.fill((finished ? w.doneCalls : w.tickCalls).randomElement() ?? "", name: name, left: total - done)
        }
        switch sport {
        case .league:
            if finished { return [
                "\(name) is over! What a try!",
                "Down goes the ball. Try to \(name)!",
                "Under the posts! \(name) scores!"
            ].randomElement()! }
            let tackle = max(1, Footy.tackle(done: done, total: total))
            return [
                "Strong carry from \(name). That's tackle \(tackle).",
                "\(name) takes it up! Tackle \(tackle).",
                "Great metres from \(name)! Tackle \(tackle).",
                "\(name) busts through! Tackle \(tackle).",
                "Quick play the ball. Tackle \(tackle), \(name) is on the move."
            ].randomElement()!
        case .afl:
            if finished { return [
                "\(name) kicks it straight through! Goal!",
                "From fifty out, \(name) slots it! Goal!",
                "Right through the middle! Goal to \(name)!"
            ].randomElement()! }
            return [
                "Big mark from \(name)!",
                "\(name) wins the ball and handballs it on!",
                "Lovely kick from \(name), moving it forward.",
                "\(name) takes a strong grab!",
                "Off the pack, \(name) runs into space!"
            ].randomElement()!
        case .soccer:
            if finished { return [
                "\(name) shoots... and scores!",
                "Top corner! Goal to \(name)!"
            ].randomElement()! }
            return [
                "Nice pass from \(name).",
                "\(name) dribbles past one!",
                "\(name) moves it up the field."
            ].randomElement()!
        case .cricket:
            if finished { return [
                "That's fifty for \(name)! Raise the bat!",
                "\(name) brings up the fifty in style!",
                "Fifty up! What an innings from \(name)!"
            ].randomElement()! }
            let runs = Footy.runs(done: done, total: total)
            return [
                "\(name) lofts it... that's SIX! \(runs) runs.",
                "Cracking cover drive from \(name). FOUR! \(runs) runs.",
                "\(name) pulls it to the fence! \(runs) runs.",
                "Quick single, \(name) is running hard. \(runs) runs.",
                "Straight down the ground from \(name)! \(runs) runs."
            ].randomElement()!
        default:
            return "Nice one, \(name)!"
        }
    }

    /// Runs on the board: each part of the day is an innings to fifty.
    static func runs(done: Int, total: Int) -> Int {
        guard total > 0 else { return 0 }
        return min(50, Int((Double(done) / Double(total) * 50).rounded()))
    }

    // MARK: Finishing a part of the day

    static func partDoneTitle(sport: Sport, part: DayPart) -> String {
        if let w = WorldWords.words(for: sport) { return w.title }
        switch sport {
        case .league: return "TRY!"
        case .afl:
            switch part {
            case .morning: return "QUARTER TIME!"
            case .afterSchool: return "HALF TIME!"
            case .bedtime: return "FULL TIME!"
            }
        case .soccer: return "GOAL!"
        case .cricket: return "FIFTY!"
        default: return "DONE!"
        }
    }

    static func partDoneLine(sport: Sport, part: DayPart, partLabel: String) -> String {
        if let w = WorldWords.words(for: sport) { return w.fill(w.line, part: partLabel.lowercased()) }
        switch sport {
        case .league:
            return "You scored with all your \(partLabel.lowercased()) jobs."
        case .afl:
            return "The siren goes. All your \(partLabel.lowercased()) jobs are done."
        case .soccer:
            return "All your \(partLabel.lowercased()) jobs are done."
        case .cricket:
            return "Raise the bat! All your \(partLabel.lowercased()) jobs are done."
        default:
            return "All your \(partLabel.lowercased()) jobs are done."
        }
    }

    // MARK: Kicking game

    static func kickButton(sport: Sport) -> String {
        if let w = WorldWords.words(for: sport) { return w.gameButton }
        switch sport {
        case .league: return "Kick the conversion!"
        case .afl: return "Kick for goal!"
        case .soccer: return "Take a penalty!"
        case .cricket: return "Bowl at the stumps!"
        default: return "Play the bonus game!"
        }
    }

    static func kickTitle(sport: Sport) -> String {
        if let w = WorldWords.words(for: sport) { return w.gameTitle }
        switch sport {
        case .league: return "Conversion kick"
        case .afl: return "Set shot for goal"
        case .soccer: return "Penalty kicks"
        case .cricket: return "Hit the stumps"
        default: return "Bonus game"
        }
    }

    // MARK: Golden point

    static func goldenPointTitle(sport: Sport) -> String {
        if let w = WorldWords.words(for: sport) { return w.early }
        switch sport {
        case .league: return "Golden point!"
        case .afl: return "Before the siren!"
        case .soccer: return "Early goal!"
        case .cricket: return "Quick fifty!"
        default: return "Early finish!"
        }
    }

    // MARK: End of day award

    static func awardTitle(sport: Sport) -> String {
        if let w = WorldWords.words(for: sport) { return w.awardTitle }
        switch sport {
        case .afl: return "Best on ground"
        default: return "Player of the match"
        }
    }

    static func awardLine(sport: Sport, name: String) -> String {
        if let w = WorldWords.words(for: sport) { return w.fill(w.awardLine, name: name) }
        switch sport {
        case .league: return "\(name) ran the whole game today. The crowd is on its feet!"
        case .afl: return "The umpires give \(name) 3 votes. Best on ground!"
        case .soccer: return "\(name) played a blinder today!"
        case .cricket: return "A century for \(name)! Helmet off, bat raised, the crowd is on its feet!"
        default: return "\(name) was brilliant today!"
        }
    }

    static func awardIcon(sport: Sport) -> String {
        if let w = WorldWords.words(for: sport) { return w.awardIcon }
        switch sport {
        case .cricket: return "💯"
        case .afl: return "🥇"
        default: return "🏅"
        }
    }
}
