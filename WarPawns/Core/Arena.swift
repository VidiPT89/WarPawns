import Foundation

/// A patch of floor with its own rule. Every zone is drawn, so nothing acts unseen.
struct Zone: Equatable {
    enum Kind: Equatable {
        /// Hot metal: spin drains faster.
        case hot
        /// Roots and moss: the pawn slows down hard.
        case brake
        /// A steady wind that pushes everything the same way.
        case current(Vec)
        /// A ramp that throws the pawn out towards the rim.
        case ramp
        /// A star gate that is open part of the time and boosts whatever crosses it.
        case boost
    }

    var center: Vec
    var radius: Double
    var kind: Kind

    func contains(_ p: Vec) -> Bool { (p - center).length < radius }
}

enum Arena: String, CaseIterable, Codable, Identifiable {
    case training, emberColiseum, glacialRing, tempestCircuit, ancientGrove, neonFoundry, celestialRift

    var id: String { rawValue }

    /// Wins needed before the arena opens. Training is always open.
    var unlockWins: Int {
        switch self {
        case .training, .emberColiseum: return 0
        case .glacialRing: return 1
        case .tempestCircuit: return 3
        case .ancientGrove: return 5
        case .neonFoundry: return 7
        case .celestialRift: return 9
        }
    }

    func isUnlocked(wins: Int) -> Bool { wins >= unlockWins }

    /// Arenas that host matches; training is its own mode.
    static var battleArenas: [Arena] { allCases.filter { $0 != .training } }

    /// Multiplies every tip's drag. Ice is slippery.
    var dragScale: Double {
        switch self {
        case .glacialRing: return 0.45
        default: return 1
        }
    }

    /// Multiplies the rim's bounce. The foundry rim is sprung steel.
    var restitutionScale: Double {
        switch self {
        case .neonFoundry: return 1.3
        default: return 1
        }
    }

    var zones: [Zone] {
        switch self {
        case .training, .glacialRing:
            return []
        case .emberColiseum:
            return [Zone(center: Vec(x: -0.48, y: 0), radius: 0.2, kind: .hot),
                    Zone(center: Vec(x: 0.48, y: 0), radius: 0.2, kind: .hot)]
        case .tempestCircuit:
            return [Zone(center: Vec(x: -0.5, y: 0), radius: 0.3, kind: .current(Vec(x: 0, y: -0.55))),
                    Zone(center: Vec(x: 0.5, y: 0), radius: 0.3, kind: .current(Vec(x: 0, y: 0.55)))]
        case .ancientGrove:
            return (0..<3).map { i in
                let a = Double(i) / 3 * 2 * .pi
                return Zone(center: Vec(x: cos(a) * 0.55, y: sin(a) * 0.55), radius: 0.16, kind: .brake)
            }
        case .neonFoundry:
            return [Zone(center: Vec(x: -0.52, y: 0), radius: 0.17, kind: .ramp),
                    Zone(center: Vec(x: 0.52, y: 0), radius: 0.17, kind: .ramp)]
        case .celestialRift:
            return [Zone(center: .zero, radius: 0.22, kind: .boost)]
        }
    }

    /// Star gates open for 1.6 s out of every 4 s, with a visible warning before.
    static let gateCycle = 4.0
    static let gateOpen = 1.6

    static func gateIsOpen(at time: Double) -> Bool {
        time.truncatingRemainder(dividingBy: gateCycle) >= gateCycle - gateOpen
    }

    /// 0 when closed and far from opening, rising to 1 as the gate opens: drives the warning glow.
    static func gateWarning(at time: Double) -> Double {
        let t = time.truncatingRemainder(dividingBy: gateCycle)
        let opensAt = gateCycle - gateOpen
        if t >= opensAt { return 1 }
        return max(0, 1 - (opensAt - t) / 0.8)
    }

    // Zone strengths.
    static let hotSpin = 2.2
    static let brakeDrag = 3.5
    static let rampPush = 0.9
    static let boostPush = 1.1

    /// Floor tint for each arena.
    var floorHex: (dark: UInt32, light: UInt32) {
        switch self {
        case .training: return (0x22252C, 0xF3EEE5)
        case .emberColiseum: return (0x2A1E1A, 0xF6E6DA)
        case .glacialRing: return (0x1C2A33, 0xE6F2F7)
        case .tempestCircuit: return (0x1E2430, 0xE9EDF3)
        case .ancientGrove: return (0x1C2620, 0xE8F0E4)
        case .neonFoundry: return (0x272219, 0xF4ECDD)
        case .celestialRift: return (0x1F1C2E, 0xEEEAF8)
        }
    }

    var accentHex: UInt32 {
        switch self {
        case .training: return 0xE4B15A
        case .emberColiseum: return 0xE66A24
        case .glacialRing: return 0x55C9F0
        case .tempestCircuit: return 0xB9C6D6
        case .ancientGrove: return 0x6FCF83
        case .neonFoundry: return 0xFFC04A
        case .celestialRift: return 0x9A86F5
        }
    }

    /// The arena for a seed, among those already open.
    static func pick(wins: Int, seed: UInt64) -> Arena {
        let open = battleArenas.filter { $0.isUnlocked(wins: wins) }
        var rng = SeededRandom(seed: seed &+ 0xA5)
        return open[Int(rng.next() % UInt64(open.count))]
    }
}
