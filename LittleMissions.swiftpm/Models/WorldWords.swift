import Foundation

/// The words for netball and the themes that aren't a footy code: what a
/// tick is called, the big moment when part of the day is done, the reward
/// game, the award and the ladder. Original words only, no trademarks.
struct WorldWords {
    /// Calls on a tick. "NAME" is the child's name.
    let tickCalls: [String]
    /// Calls when the last job of a part of the day is done.
    let doneCalls: [String]
    /// The big word when part of the day is done.
    let title: String
    /// The line under it. "PART" is the part of the day, in lower case.
    let line: String
    /// The progress card, when nothing is done yet.
    let start: String
    /// The progress card, while going. "LEFT" is how many jobs are left.
    let going: String
    /// The progress card, when all done.
    let finished: String
    let gameButton: String
    let gameTitle: String
    /// Said for a hit in the reward game.
    let hit: String
    let miss: String
    let tryAgain: String
    /// The score in the game. "N" is the number of hits.
    let score: String
    let early: String
    let awardTitle: String
    /// "NAME" is the child's name.
    let awardLine: String
    let awardIcon: String
    /// What the game aims at, drawn big.
    let target: String
    /// Seven ladder steps, low to high.
    let ladder: [(String, String)]

    func fill(_ text: String, name: String = "", part: String = "", left: Int = 0, count: Int = 0) -> String {
        text.replacingOccurrences(of: "NAME", with: name)
            .replacingOccurrences(of: "PART", with: part)
            .replacingOccurrences(of: "LEFT", with: "\(left)")
            .replacingOccurrences(of: "COUNT", with: "\(count)")
    }

    static func words(for sport: Sport) -> WorldWords? {
        switch sport {
        case .netball: return netball
        case .space: return space
        case .dinosaurs: return dinosaurs
        case .sea: return sea
        case .unicorns: return unicorns
        case .dance: return dance
        case .art: return art
        case .league, .afl, .soccer, .cricket: return nil
        }
    }

    static let netball = WorldWords(
        tickCalls: ["Great centre pass from NAME!", "NAME finds space in the circle!", "Lovely catch, NAME!", "NAME intercepts it!", "Quick feet from NAME!"],
        doneCalls: ["NAME shoots... it's in! Goal!", "Swish! Goal to NAME!", "Straight through the ring! Goal, NAME!"],
        title: "GOAL!",
        line: "Swish! All your PART jobs are done.",
        start: "Centre pass! Move it to the circle.",
        going: "LEFT more passes to the circle",
        finished: "Goal!",
        gameButton: "Shoot for goal!",
        gameTitle: "Shooting practice",
        hit: "GOAL!",
        miss: "Off the ring.",
        tryAgain: "Have another shot.",
        score: "Goals: COUNT",
        early: "Quick goal!",
        awardTitle: "Player of the match",
        awardLine: "NAME ran the court all day. What a game!",
        awardIcon: "🏅",
        target: "🥅",
        ladder: [("Fun net", "🌱"), ("Juniors", "🥉"), ("Club team", "🥈"), ("Rep team", "🥇"),
                 ("State team", "🌟"), ("Captain", "🎖️"), ("Champions", "🏆")]
    )

    static let space = WorldWords(
        tickCalls: ["Engines warming up, NAME!", "NAME checks the fuel. All good!", "Systems go, NAME!", "NAME is ready for orbit!", "Mission control loves it, NAME!"],
        doneCalls: ["3, 2, 1... blast off, NAME!", "NAME is in orbit!", "We have lift off! Go NAME!"],
        title: "BLAST OFF!",
        line: "Your rocket is in orbit. All your PART jobs are done.",
        start: "On the launch pad. Countdown starts now!",
        going: "LEFT more to blast off",
        finished: "In orbit!",
        gameButton: "Catch a comet!",
        gameTitle: "Comet catcher",
        hit: "GOT IT!",
        miss: "It zoomed past.",
        tryAgain: "Throw another one.",
        score: "Comets: COUNT",
        early: "Early launch!",
        awardTitle: "Astronaut of the day",
        awardLine: "NAME flew the whole mission today. Mission control is cheering!",
        awardIcon: "👩‍🚀",
        target: "🪐",
        ladder: [("Space cadet", "🌱"), ("Pilot", "🥉"), ("Navigator", "🥈"), ("Moon walker", "🥇"),
                 ("Star explorer", "🌟"), ("Commander", "🎖️"), ("Galaxy hero", "🏆")]
    )

    static let dinosaurs = WorldWords(
        tickCalls: ["Stomp stomp! Nice one, NAME!", "NAME found a fossil!", "A baby dino says thanks, NAME!", "NAME stomps on!", "The herd is following NAME!"],
        doneCalls: ["ROAR! NAME did it!", "The whole valley heard that ROAR, NAME!", "Mighty ROAR from NAME!"],
        title: "ROAR!",
        line: "The dinos are cheering. All your PART jobs are done.",
        start: "The dinos are waking up. Let's stomp!",
        going: "LEFT more stomps to the volcano",
        finished: "ROAR!",
        gameButton: "Feed the dino!",
        gameTitle: "Dino dinner",
        hit: "YUM!",
        miss: "The dino missed it.",
        tryAgain: "Throw another leaf.",
        score: "Leaves eaten: COUNT",
        early: "Early ROAR!",
        awardTitle: "Dino of the day",
        awardLine: "NAME led the herd all day. The biggest ROAR in the valley!",
        awardIcon: "🦖",
        target: "🦖",
        ladder: [("Egg", "🥚"), ("Hatchling", "🥉"), ("Stomper", "🥈"), ("Explorer", "🥇"),
                 ("Fossil finder", "🌟"), ("Herd leader", "🎖️"), ("Dino king", "🏆")]
    )

    static let sea = WorldWords(
        tickCalls: ["Splash! Nice one, NAME!", "A dolphin waves at NAME!", "NAME found a shell!", "Bubbles for NAME!", "The fish are following NAME!"],
        doneCalls: ["NAME found the treasure!", "Treasure chest open! Go NAME!", "Splash! NAME reached the reef!"],
        title: "SPLASH!",
        line: "You found the treasure. All your PART jobs are done.",
        start: "Dive in! The treasure is waiting.",
        going: "LEFT more to the treasure",
        finished: "Treasure!",
        gameButton: "Feed the whale!",
        gameTitle: "Fish toss",
        hit: "GULP!",
        miss: "It swam away.",
        tryAgain: "Throw another fish.",
        score: "Fish: COUNT",
        early: "Early splash!",
        awardTitle: "Ocean explorer of the day",
        awardLine: "NAME swam the whole reef today. The dolphins are doing flips!",
        awardIcon: "🐬",
        target: "🐳",
        ladder: [("Tadpole", "🌱"), ("Snorkeller", "🥉"), ("Diver", "🥈"), ("Reef ranger", "🥇"),
                 ("Deep diver", "🌟"), ("Captain", "🎖️"), ("Ocean legend", "🏆")]
    )

    static let unicorns = WorldWords(
        tickCalls: ["Sparkle! Nice one, NAME!", "A rainbow for NAME!", "NAME found some glitter!", "The unicorn is smiling at NAME!", "Magic steps from NAME!"],
        doneCalls: ["Rainbow magic! Go NAME!", "NAME made a double rainbow!", "Sparkles everywhere for NAME!"],
        title: "SPARKLE!",
        line: "Rainbow magic! All your PART jobs are done.",
        start: "The rainbow is waiting. Let's make magic!",
        going: "LEFT more to the rainbow",
        finished: "Rainbow!",
        gameButton: "Catch a star!",
        gameTitle: "Star catcher",
        hit: "MAGIC!",
        miss: "It floated away.",
        tryAgain: "Throw another star.",
        score: "Stars: COUNT",
        early: "Early magic!",
        awardTitle: "Star of the day",
        awardLine: "NAME made magic all day. The whole sky is sparkling!",
        awardIcon: "🌈",
        target: "🌈",
        ladder: [("Sparkle", "🌱"), ("Glitter", "🥉"), ("Rainbow", "🥈"), ("Shooting star", "🥇"),
                 ("Moonbeam", "🌟"), ("Unicorn rider", "🎖️"), ("Magic legend", "🏆")]
    )

    static let dance = WorldWords(
        tickCalls: ["Great move, NAME!", "NAME is on the beat!", "Big spin from NAME!", "The crowd claps for NAME!", "Fancy footwork, NAME!"],
        doneCalls: ["Ta-da! NAME takes a bow!", "Standing ovation for NAME!", "What a show, NAME!"],
        title: "TA-DA!",
        line: "Take a bow! All your PART jobs are done.",
        start: "Music on! Let's dance.",
        going: "LEFT more moves to the big finish",
        finished: "Ta-da!",
        gameButton: "Catch a star!",
        gameTitle: "Spotlight stars",
        hit: "BRAVO!",
        miss: "Out of the spotlight.",
        tryAgain: "Throw another star.",
        score: "Stars: COUNT",
        early: "Early encore!",
        awardTitle: "Star of the show",
        awardLine: "NAME danced all day. The crowd wants an encore!",
        awardIcon: "🌟",
        target: "🔦",
        ladder: [("First steps", "🌱"), ("Twirler", "🥉"), ("Groover", "🥈"), ("Show dancer", "🥇"),
                 ("Lead dancer", "🌟"), ("Choreographer", "🎖️"), ("Superstar", "🏆")]
    )

    static let art = WorldWords(
        tickCalls: ["Splat! Nice one, NAME!", "A new colour for NAME!", "NAME adds a brush stroke!", "Beautiful, NAME!", "NAME's painting is growing!"],
        doneCalls: ["A masterpiece by NAME!", "NAME's painting goes on the wall!", "Gallery ready! Go NAME!"],
        title: "MASTERPIECE!",
        line: "Hang it on the wall! All your PART jobs are done.",
        start: "Blank canvas. Let's paint!",
        going: "LEFT more strokes to finish",
        finished: "Masterpiece!",
        gameButton: "Paint the canvas!",
        gameTitle: "Paint splat",
        hit: "SPLAT!",
        miss: "Missed the canvas.",
        tryAgain: "Flick another brush.",
        score: "Splats: COUNT",
        early: "Early masterpiece!",
        awardTitle: "Artist of the day",
        awardLine: "NAME painted all day. Everyone wants to see the gallery!",
        awardIcon: "🖼️",
        target: "🖼️",
        ladder: [("Doodler", "🌱"), ("Sketcher", "🥉"), ("Painter", "🥈"), ("Designer", "🥇"),
                 ("Gallery artist", "🌟"), ("Art captain", "🎖️"), ("Master artist", "🏆")]
    )
}
