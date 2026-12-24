import SwiftUI

/// The child's own cartoon player, made in "Make your player".
/// Drawn in the app from these choices. No photos are used.
struct PlayerLook: Codable, Hashable {
    enum HairStyle: String, Codable, CaseIterable, Identifiable {
        case tousled, short, spiky, curly, long, buzz, mohawk
        var id: String { rawValue }
        var label: String {
            switch self {
            case .tousled: return "Messy top"
            case .short: return "Short"
            case .spiky: return "Spiky"
            case .curly: return "Curly"
            case .long: return "Long"
            case .buzz: return "Buzz cut"
            case .mohawk: return "Mohawk"
            }
        }
    }

    enum FaceShape: String, Codable, CaseIterable, Identifiable {
        case round, oval, square
        var id: String { rawValue }
        var label: String { rawValue.capitalized }
    }

    enum Outfit: String, Codable, CaseIterable, Identifiable {
        case footy, tee, hoodie
        var id: String { rawValue }
        var label: String {
            switch self {
            case .footy: return "Footy jumper"
            case .tee: return "Grey T-shirt"
            case .hoodie: return "Brown hoodie"
            }
        }
    }

    enum Hat: String, Codable, CaseIterable, Identifiable {
        case none, cap, beanie
        var id: String { rawValue }
        var label: String {
            switch self {
            case .none: return "No hat"
            case .cap: return "Navy cap"
            case .beanie: return "Blue beanie"
            }
        }
    }

    // Starts as a fair-skinned kid with messy brown hair, blue-grey eyes,
    // freckles and a cheeky grin, in a maroon, blue and gold jumper.
    var skin = 0
    var hairColor = 2
    var hairStyle: HairStyle = .tousled
    var eyeColor = 1
    var freckles = true
    var glasses = false
    var face: FaceShape = .oval
    var outfit: Outfit = .footy
    var hat: Hat = .none
    /// True once the child has picked a hat themselves in the builder.
    var hatChosen = false
    var jerseyMain = 0
    var jerseyTrim = 1
    var jerseyAccent = 2
    var number = 7
    var backName = ""
    /// Gear, worn only once it is unlocked on the season ladder.
    var headgear = false
    var colouredBoots = false
    var armband = false
    var goldenBoots = false
    /// One of the ready-made game-style players, or nil for the build-your-own player.
    var character: GameCharacter? = nil
    /// What the game-style player is wearing.
    var wardrobe = GameOutfit()

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PlayerLook()
        skin = try c.decodeIfPresent(Int.self, forKey: .skin) ?? d.skin
        hairColor = try c.decodeIfPresent(Int.self, forKey: .hairColor) ?? d.hairColor
        hairStyle = try c.decodeIfPresent(HairStyle.self, forKey: .hairStyle) ?? d.hairStyle
        eyeColor = try c.decodeIfPresent(Int.self, forKey: .eyeColor) ?? d.eyeColor
        freckles = try c.decodeIfPresent(Bool.self, forKey: .freckles) ?? false
        glasses = try c.decodeIfPresent(Bool.self, forKey: .glasses) ?? false
        face = try c.decodeIfPresent(FaceShape.self, forKey: .face) ?? d.face
        outfit = try c.decodeIfPresent(Outfit.self, forKey: .outfit) ?? d.outfit
        hatChosen = try c.decodeIfPresent(Bool.self, forKey: .hatChosen) ?? false
        // Older players wore a cap or beanie by default, which hid the hair.
        // Hats are off unless the child picked one in the new builder.
        hat = hatChosen ? (try c.decodeIfPresent(Hat.self, forKey: .hat) ?? d.hat) : .none
        jerseyAccent = try c.decodeIfPresent(Int.self, forKey: .jerseyAccent) ?? d.jerseyAccent
        jerseyMain = try c.decodeIfPresent(Int.self, forKey: .jerseyMain) ?? d.jerseyMain
        jerseyTrim = try c.decodeIfPresent(Int.self, forKey: .jerseyTrim) ?? d.jerseyTrim
        number = try c.decodeIfPresent(Int.self, forKey: .number) ?? d.number
        backName = try c.decodeIfPresent(String.self, forKey: .backName) ?? ""
        headgear = try c.decodeIfPresent(Bool.self, forKey: .headgear) ?? false
        colouredBoots = try c.decodeIfPresent(Bool.self, forKey: .colouredBoots) ?? false
        armband = try c.decodeIfPresent(Bool.self, forKey: .armband) ?? false
        goldenBoots = try c.decodeIfPresent(Bool.self, forKey: .goldenBoots) ?? false
        character = try? c.decodeIfPresent(GameCharacter.self, forKey: .character)
        wardrobe = (try? c.decodeIfPresent(GameOutfit.self, forKey: .wardrobe)) ?? GameOutfit()
    }

    // MARK: Colour choices

    static let skinTones: [Color] = [
        Color(red: 1.0, green: 0.87, blue: 0.77), Color(red: 0.96, green: 0.78, blue: 0.64),
        Color(red: 0.87, green: 0.65, blue: 0.48), Color(red: 0.72, green: 0.5, blue: 0.34),
        Color(red: 0.55, green: 0.36, blue: 0.24), Color(red: 0.38, green: 0.25, blue: 0.17)
    ]
    static let hairColors: [Color] = [
        Color(red: 0.1, green: 0.08, blue: 0.07), Color(red: 0.35, green: 0.22, blue: 0.12),
        Color(red: 0.56, green: 0.39, blue: 0.24), Color(red: 0.93, green: 0.78, blue: 0.45),
        Color(red: 0.75, green: 0.32, blue: 0.12), Color(red: 0.6, green: 0.6, blue: 0.62)
    ]
    static let eyeColors: [Color] = [
        Color(red: 0.35, green: 0.22, blue: 0.12), Color(red: 0.42, green: 0.55, blue: 0.64),
        Color(red: 0.2, green: 0.45, blue: 0.75),
        Color(red: 0.3, green: 0.55, blue: 0.3), Color(red: 0.45, green: 0.45, blue: 0.4)
    ]
    static let jerseyColors: [Color] = [
        Theme.maroon, Theme.gold, Theme.skyBlue, Theme.navy,
        Color(red: 0.75, green: 0.1, blue: 0.12), Color(red: 0.1, green: 0.5, blue: 0.25),
        Color(red: 0.1, green: 0.1, blue: 0.12), .white
    ]

    var skinColor: Color { Self.skinTones[safe: skin] }
    var hair: Color { Self.hairColors[safe: hairColor] }
    var eyes: Color { Self.eyeColors[safe: eyeColor] }
    var main: Color { Self.jerseyColors[safe: jerseyMain] }
    var trim: Color { Self.jerseyColors[safe: jerseyTrim] }
    var accent: Color { Self.jerseyColors[safe: jerseyAccent] }

    static let navy = Color(red: 0.08, green: 0.14, blue: 0.32)
    static let hoodieBrown = Color(red: 0.45, green: 0.3, blue: 0.2)
    static let teeGrey = Color(red: 0.62, green: 0.63, blue: 0.65)
    static let tan = Color(red: 0.8, green: 0.68, blue: 0.5)
    static let beanieBlue = Color(red: 0.6, green: 0.78, blue: 0.92)

    /// Top colour, sleeve colour, shorts colour and sock colour for the outfit.
    var topColor: Color {
        switch outfit {
        case .footy: return main
        case .tee: return Self.teeGrey
        case .hoodie: return Self.hoodieBrown
        }
    }
    var sleeveColor: Color {
        switch outfit {
        case .footy: return Self.navy      // a navy long-sleeve under the jumper
        case .tee: return Self.teeGrey
        case .hoodie: return Self.hoodieBrown
        }
    }
    var longSleeves: Bool { outfit != .tee }
    var shortsColor: Color { outfit == .tee ? Self.tan : .black }
    var longSocks: Bool { outfit == .footy }

    // MARK: Gear unlocked on the ladder

    enum Gear: String, CaseIterable, Identifiable {
        case headgear, colouredBoots, armband, goldenBoots
        var id: String { rawValue }

        var label: String {
            switch self {
            case .headgear: return "Headgear"
            case .colouredBoots: return "Bright boots"
            case .armband: return "Captain's armband"
            case .goldenBoots: return "Golden boots"
            }
        }

        var icon: String {
            switch self {
            case .headgear: return "🪖"
            case .colouredBoots: return "👟"
            case .armband: return "🎖️"
            case .goldenBoots: return "✨"
            }
        }

        /// Stars earned needed, matching rungs on the season ladder.
        var stars: Int {
            switch self {
            case .headgear: return 10
            case .colouredBoots: return 30
            case .armband: return 150
            case .goldenBoots: return 250
            }
        }
    }

    func isWearing(_ gear: Gear) -> Bool {
        switch gear {
        case .headgear: return headgear
        case .colouredBoots: return colouredBoots
        case .armband: return armband
        case .goldenBoots: return goldenBoots
        }
    }

    mutating func setWearing(_ gear: Gear, _ on: Bool) {
        switch gear {
        case .headgear: headgear = on
        case .colouredBoots: colouredBoots = on
        case .armband: armband = on
        case .goldenBoots: goldenBoots = on
        }
    }

    /// The look with gear that is not unlocked yet taken off.
    func wearingOnlyUnlocked(starsEarned: Int) -> PlayerLook {
        var copy = self
        for gear in Gear.allCases where starsEarned < gear.stars { copy.setWearing(gear, false) }
        return copy
    }
}

extension Array where Element == Color {
    subscript(safe index: Int) -> Color {
        indices.contains(index) ? self[index] : (first ?? .gray)
    }
}
