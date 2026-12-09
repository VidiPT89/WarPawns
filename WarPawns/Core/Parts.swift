import Foundation

/// The eight spirit beasts. Each one is the core of a pawn and the force that leaves its centre.
enum Beast: String, CaseIterable, Codable, Identifiable {
    case emberLion, tideSerpent, stormHawk, stoneRam, duskWolf, dawnStag, cinderFox, glacierBear

    var id: String { rawValue }

    /// Match wins needed before the beast wakes.
    var unlockWins: Int {
        switch self {
        case .emberLion: return 0
        case .tideSerpent: return 1
        case .stormHawk: return 2
        case .stoneRam: return 3
        case .duskWolf: return 5
        case .dawnStag: return 6
        case .cinderFox: return 8
        case .glacierBear: return 10
        }
    }

    var colorHex: UInt32 {
        switch self {
        case .emberLion: return 0xE25B2A
        case .tideSerpent: return 0x2F8FBF
        case .stormHawk: return 0xF0C14A
        case .stoneRam: return 0x8A8175
        case .duskWolf: return 0x7A4E9A
        case .dawnStag: return 0xE7D7A1
        case .cinderFox: return 0xFF7A3C
        case .glacierBear: return 0x8FB8C9
        }
    }

    /// Bonus the core adds: (attack, defense, stamina).
    var coreBonus: (attack: Int, defense: Int, stamina: Int) {
        switch self {
        case .emberLion, .stormHawk, .cinderFox: return (2, 0, 0)
        case .stoneRam, .dawnStag, .glacierBear: return (0, 2, 0)
        case .tideSerpent, .duskWolf: return (0, 0, 2)
        }
    }

    /// The energy ring that shares the beast's element.
    var ring: EnergyRing {
        switch self {
        case .emberLion: return .ember
        case .tideSerpent: return .tide
        case .stormHawk: return .storm
        case .stoneRam: return .stone
        case .duskWolf: return .dusk
        case .dawnStag: return .dawn
        case .cinderFox: return .cinder
        case .glacierBear: return .glacier
        }
    }

    func isUnlocked(wins: Int) -> Bool { wins >= unlockWins }
}

/// Energy ring: attack and weight.
enum EnergyRing: String, CaseIterable, Codable, Identifiable {
    case ember, tide, storm, stone, dusk, dawn, cinder, glacier

    var id: String { rawValue }

    var attack: Int {
        switch self {
        case .ember: return 8
        case .tide: return 5
        case .storm: return 9
        case .stone: return 6
        case .dusk: return 7
        case .dawn: return 4
        case .cinder: return 7
        case .glacier: return 5
        }
    }

    var weight: Int {
        switch self {
        case .ember: return 4
        case .tide: return 5
        case .storm: return 3
        case .stone: return 8
        case .dusk: return 5
        case .dawn: return 4
        case .cinder: return 3
        case .glacier: return 9
        }
    }

    /// The beast whose colour the ring wears.
    var beast: Beast {
        switch self {
        case .ember: return .emberLion
        case .tide: return .tideSerpent
        case .storm: return .stormHawk
        case .stone: return .stoneRam
        case .dusk: return .duskWolf
        case .dawn: return .dawnStag
        case .cinder: return .cinderFox
        case .glacier: return .glacierBear
        }
    }
}

/// Forge disc: defense, stamina and weight.
enum ForgeDisc: String, CaseIterable, Codable, Identifiable {
    case light, balanced, heavy, anchor

    var id: String { rawValue }

    var defense: Int {
        switch self {
        case .light: return 3
        case .balanced: return 5
        case .heavy: return 7
        case .anchor: return 8
        }
    }

    var stamina: Int {
        switch self {
        case .light: return 4
        case .balanced: return 5
        case .heavy: return 6
        case .anchor: return 8
        }
    }

    var weight: Int {
        switch self {
        case .light: return 2
        case .balanced: return 4
        case .heavy: return 6
        case .anchor: return 8
        }
    }
}

/// Performance tip: how the pawn moves on the stadium floor.
enum Tip: String, CaseIterable, Codable, Identifiable {
    case flat, semiFlat, needle, rubber

    var id: String { rawValue }

    var drag: Double {
        switch self {
        case .flat: return 0.35
        case .semiFlat: return 0.7
        case .needle: return 1.5
        case .rubber: return 0.9
        }
    }

    var spinLoss: Double {
        switch self {
        case .flat: return 1.15
        case .semiFlat: return 1.0
        case .needle: return 0.72
        case .rubber: return 0.9
        }
    }

    /// How hard a spinning pawn keeps running on this tip: flat tips roam, needles hold the centre.
    var run: Double {
        switch self {
        case .flat: return 0.3
        case .semiFlat: return 0.42
        case .needle: return 0.3
        case .rubber: return 0.55
        }
    }

    var restitution: Double {
        switch self {
        case .flat: return 0.55
        case .semiFlat: return 0.6
        case .needle: return 0.45
        case .rubber: return 0.85
        }
    }
}

struct Stats: Equatable {
    var attack: Int
    var defense: Int
    var stamina: Int
    var weight: Int

    static let maximum = Stats(attack: 11, defense: 10, stamina: 10, weight: 17)
}

/// A pawn is the sum of four parts.
struct PawnBuild: Codable, Equatable, Hashable {
    var ring: EnergyRing
    var core: Beast
    var disc: ForgeDisc
    var tip: Tip

    var stats: Stats {
        let bonus = core.coreBonus
        return Stats(
            attack: max(1, ring.attack + bonus.attack),
            defense: max(1, disc.defense + bonus.defense),
            stamina: max(1, disc.stamina + bonus.stamina),
            weight: max(1, ring.weight + disc.weight)
        )
    }

    /// The ready-made pawn for each beast.
    static func preset(_ beast: Beast) -> PawnBuild {
        switch beast {
        case .emberLion: return PawnBuild(ring: .ember, core: .emberLion, disc: .balanced, tip: .flat)
        case .tideSerpent: return PawnBuild(ring: .tide, core: .tideSerpent, disc: .balanced, tip: .needle)
        case .stormHawk: return PawnBuild(ring: .storm, core: .stormHawk, disc: .light, tip: .flat)
        case .stoneRam: return PawnBuild(ring: .stone, core: .stoneRam, disc: .heavy, tip: .rubber)
        case .duskWolf: return PawnBuild(ring: .dusk, core: .duskWolf, disc: .balanced, tip: .semiFlat)
        case .dawnStag: return PawnBuild(ring: .dawn, core: .dawnStag, disc: .heavy, tip: .rubber)
        case .cinderFox: return PawnBuild(ring: .cinder, core: .cinderFox, disc: .light, tip: .flat)
        case .glacierBear: return PawnBuild(ring: .glacier, core: .glacierBear, disc: .anchor, tip: .needle)
        }
    }
}

/// Which pawn the player takes into the stadium.
enum PawnChoice: Hashable, Codable {
    case preset(Beast)
    case forged

    var key: String {
        switch self {
        case .preset(let beast): return beast.rawValue
        case .forged: return "forged"
        }
    }

    init?(key: String) {
        if key == "forged" { self = .forged; return }
        guard let beast = Beast(rawValue: key) else { return nil }
        self = .preset(beast)
    }

    init(from decoder: Decoder) throws {
        let key = try decoder.singleValueContainer().decode(String.self)
        self = PawnChoice(key: key) ?? .preset(.emberLion)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(key)
    }
}

enum Difficulty: String, CaseIterable, Codable, Identifiable {
    case rookie, rival, champion

    var id: String { rawValue }

    var launchPower: Double {
        switch self {
        case .rookie: return 0.55
        case .rival: return 0.72
        case .champion: return 0.86
        }
    }

    /// How often a rival of this level hits a perfect launch.
    var perfectChance: Double {
        switch self {
        case .rookie: return 0
        case .rival: return 0.25
        case .champion: return 0.5
        }
    }

    /// The level the stadium offers for a given number of wins.
    static func suggested(wins: Int) -> Difficulty {
        if wins <= 2 { return .rookie }
        if wins <= 6 { return .rival }
        return .champion
    }

    /// The beasts a rival of this level may bring, given the player's wins.
    func rivalPool(wins: Int) -> [Beast] {
        switch self {
        case .rookie: return [.emberLion, .tideSerpent, .stormHawk]
        case .rival: return [.stoneRam, .duskWolf, .dawnStag]
        case .champion:
            let seen = [Beast.cinderFox, .glacierBear].filter { $0.isUnlocked(wins: wins) }
            return seen.isEmpty ? [.stoneRam] : seen
        }
    }
}
