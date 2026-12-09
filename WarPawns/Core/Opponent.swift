import Foundation

/// The rival's brain. It sees only what the player sees (positions, speeds, bars, open gates)
/// and acts through the same steering, dash, guard and summon, with the same costs and cooldowns.
struct OpponentBrain {
    enum Mode: String {
        case approach, orbit, attack, evade, recover
    }

    enum Style {
        /// A training dummy: it spins and never acts.
        case passive
        case rated(Difficulty)
    }

    let style: Style
    let side: Side
    private(set) var mode: Mode = .approach
    private var rng: SeededRandom
    private var nextDecision = 0.0
    private var aimError = 0.0
    private var steer: Vec = .zero

    init(style: Style, side: Side = .rival, seed: UInt64) {
        self.style = style
        self.side = side
        rng = SeededRandom(seed: seed &+ 0xB7A1)
    }

    /// Seconds between decisions: a slower brain reacts later.
    private var reaction: Double {
        guard case .rated(let level) = style else { return .infinity }
        switch level {
        case .rookie: return 0.55
        case .rival: return 0.32
        case .champion: return 0.18
        }
    }

    /// How far off its aim can drift, in radians.
    private var sloppiness: Double {
        guard case .rated(let level) = style else { return 0 }
        switch level {
        case .rookie: return 0.7
        case .rival: return 0.32
        case .champion: return 0.1
        }
    }

    private var steerStrength: Double {
        guard case .rated(let level) = style else { return 0 }
        switch level {
        case .rookie: return 0.45
        case .rival: return 0.7
        case .champion: return Physics.steerLimit
        }
    }

    /// Looks at the battle and acts on it. Call before every engine step.
    mutating func think(_ battle: inout Battle) {
        guard case .rated(let level) = style, battle.result == nil else {
            battle.steering[side.rawValue] = .zero
            return
        }
        let me = battle[side]
        let foe = battle[side.other]
        guard !me.isOut else { return }

        if battle.time >= nextDecision {
            nextDecision = battle.time + reaction * (0.8 + rng.unit() * 0.4)
            aimError = (rng.unit() * 2 - 1) * sloppiness
            decide(me: me, foe: foe, level: level, battle: &battle)
        }
        battle.steering[side.rawValue] = steer
    }

    private mutating func decide(me: Spinner, foe: Spinner, level: Difficulty, battle: inout Battle) {
        let toFoe = foe.pos - me.pos
        let distance = toFoe.length
        let closing = (foe.vel - me.vel).dot(toFoe.normalized) < -0.35

        // Pick a mode from what is visible.
        if me.pos.length > 0.72 {
            mode = .recover
        } else if me.spin < foe.spin * 0.7 && me.spin < 0.45 {
            mode = .evade
        } else if distance < 0.35 {
            mode = .attack
        } else if distance < 0.7 && level != .rookie && rng.unit() < 0.35 {
            mode = .orbit
        } else {
            mode = .approach
        }

        let aim = toFoe.normalized.rotated(aimError)
        switch mode {
        case .recover:
            steer = (Vec.zero - me.pos).normalized * steerStrength
        case .evade:
            steer = (me.pos - foe.pos).normalized.rotated(aimError) * steerStrength
        case .orbit:
            steer = aim.perpendicular * (me.direction * steerStrength)
        case .approach, .attack:
            steer = aim * steerStrength
        }

        // A guard against a hit that is visibly coming.
        let guardChance: Double = level == .rookie ? 0.15 : (level == .rival ? 0.45 : 0.75)
        if closing && distance < 0.4 && me.canGuard && rng.unit() < guardChance {
            battle.raiseGuard(side)
        }

        // A counter right after a guarded hit, when the foe is still close.
        let counterChance: Double = level == .rookie ? 0.1 : (level == .rival ? 0.4 : 0.7)
        if me.canCounter && distance < 0.6 && rng.unit() < counterChance {
            battle.dash(side, toward: aim)
            return
        }

        // A dash to close in, or to get back from the rim.
        let dashChance: Double = level == .rookie ? 0.2 : (level == .rival ? 0.4 : 0.6)
        if me.canDash && me.spin > 0.3 {
            if mode == .attack && distance < 0.5 && rng.unit() < dashChance {
                battle.dash(side, toward: aim)
            } else if mode == .recover && rng.unit() < dashChance {
                battle.dash(side, toward: Vec.zero - me.pos)
            }
        }

        // The beast, when it will land: close enough, or right away for self-help beasts.
        if me.canSummon {
            let selfHelp: Set<Beast> = [.stormHawk, .duskWolf, .dawnStag, .glacierBear]
            let wantsRange = !selfHelp.contains(me.build.core)
            let patient = level == .champion
            if !wantsRange || distance < 0.45 || !patient {
                battle.summon(side)
            }
        }
    }
}
