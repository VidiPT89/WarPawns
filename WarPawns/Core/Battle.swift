import Foundation

struct Vec: Equatable {
    var x: Double
    var y: Double

    static let zero = Vec(x: 0, y: 0)

    static func + (a: Vec, b: Vec) -> Vec { Vec(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Vec, b: Vec) -> Vec { Vec(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Vec, s: Double) -> Vec { Vec(x: a.x * s, y: a.y * s) }
    static func += (a: inout Vec, b: Vec) { a = a + b }
    static func -= (a: inout Vec, b: Vec) { a = a - b }
    static func *= (a: inout Vec, s: Double) { a = a * s }

    var length: Double { (x * x + y * y).squareRoot() }
    func dot(_ o: Vec) -> Double { x * o.x + y * o.y }
    var perpendicular: Vec { Vec(x: -y, y: x) }

    var normalized: Vec {
        let l = length
        return l > 1e-9 ? self * (1 / l) : .zero
    }

    func rotated(_ angle: Double) -> Vec {
        let c = cos(angle), s = sin(angle)
        return Vec(x: x * c - y * s, y: x * s + y * c)
    }

    func lerp(to o: Vec, _ t: Double) -> Vec { self + (o - self) * t }
}

/// Small deterministic generator, so a seed always gives the same rival and launch.
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64

    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }

    mutating func unit() -> Double { Double(next() >> 11) / Double(1 << 53) }
}

enum Physics {
    static let stadiumRadius = 1.0
    static let pawnRadius = 0.09
    static let dt = 1.0 / 60.0
    static let roundTime = 36.0
    /// The deciding round after two draws in a row is shorter.
    static let tiebreakTime = 30.0
    static let launchSpeed = 1.55
    static let minimumLaunch = 0.18
    /// A release inside the round's perfect band adds spin and charges the beast.
    static let perfectWidth = 0.1
    static let perfectSpin = 0.15
    static let perfectCharge = 0.35
    static let maxSpin = 1.25
    /// The floor is a shallow bowl: everything slides back towards the centre.
    static let bowl = 0.85
    /// A spinning pawn drifts sideways on the slope, so it orbits like a real top.
    static let drift = 0.7
    /// Extra push when two spinning pawns grind together.
    static let grind = 0.45
    static let visualTurn = 26.0
    /// How much a clash or a rim hit fills the beast meter.
    static let clashCharge = 0.24
    static let wallCharge = 0.3
    /// Spin a clash takes, scaled by the other pawn's attack over this one's defense.
    static let clashSpin = 0.035
    /// Spin a rim hit takes, per unit of impact.
    static let clashCooldown = 0.15
    static let wallSpin = 0.12
    /// The four pockets on the rim, as angles.
    static let pockets: [Double] = [Double.pi / 4, 3 * Double.pi / 4, 5 * Double.pi / 4, 7 * Double.pi / 4]
    static let pocketWidth = 0.1
    /// A pocket only swallows a pawn that has already lost some spin.
    static let pocketSpin = 0.3
    static let pocketImpact = 0.9

    // Reference numbers for the beasts.
    static let lionPush = 0.9
    static let tidePull = 0.6
    static let tideRelease = 0.8
    static let tideDelay = 0.35
    static let hawkBoost = 0.7
    static let ramHit = 0.8
    static let ramSpinHit = 0.06
    static let wolfBite = 0.12
    static let bearSpin = 0.15
    static let bearBrake = 0.55
    static let foxPulse = 0.4
    static let foxGap = 0.12

    static func eruptionTime(reduceMotion: Bool) -> Double { reduceMotion ? 0.45 : 0.8 }

    // Actions: the same costs and cooldowns for the player and the rival.
    static let dashSpeed = 0.75
    static let dashCost = 0.06
    static let dashCooldown = 2.0
    static let guardTime = 0.65
    static let guardCooldown = 3.0
    /// A guarded hit keeps 55% of its force.
    static let guardKeeps = 0.55
    static let guardDrag = 2.2
    /// Taking a hit inside the guard window charges the beast a little.
    static let guardCharge = 0.2
    static let summonCooldown = 8.0
    /// After a guarded hit, a dash within this window is a counter: stronger, free and off cooldown.
    static let counterWindow = 1.0
    static let counterBoost = 1.6
    /// The most a steering finger can push, for the player and the rival alike.
    static let steerLimit = 0.9

    // Integrity: the pawn's body. At zero it breaks apart.
    static let clashDamage = 0.09
    static let wallDamage = 0.04
    static let maxSpinPerHit = 0.25
    static let maxDamagePerHit = 0.3
}

struct Spinner {
    let build: PawnBuild
    let stats: Stats
    var pos: Vec
    var vel: Vec = .zero
    var spin: Double = 0
    var angle: Double = 0
    /// +1 or -1: the player turns one way, the rival the other.
    var direction: Double
    var meter: Double = 0
    var eruption: Double = 0
    var shield = false
    var foxPulsesLeft = 0
    var foxTimer = 0.0
    var tideTimer = 0.0
    var ringedOut = false
    var integrity = 1.0
    var dashCooldown = 0.0
    var guardTimer = 0.0
    var guardCooldown = 0.0
    var summonCooldown = 0.0
    /// Open for a moment after a guarded hit: the next dash is a counter.
    var counterTimer = 0.0

    init(build: PawnBuild, pos: Vec, direction: Double) {
        self.build = build
        self.stats = build.stats
        self.pos = pos
        self.direction = direction
    }

    var resistance: Double { max(0.4, Double(stats.stamina) / 5) }
    var mass: Double { Double(max(1, stats.weight)) }
    var asleep: Bool { spin <= 0 }
    var brokenOut: Bool { integrity <= 0 }
    var isOut: Bool { ringedOut || asleep || brokenOut }
    var guarding: Bool { guardTimer > 0 }
    var canCounter: Bool { counterTimer > 0 && !isOut }
    var canDash: Bool { canCounter || (dashCooldown <= 0 && !isOut && spin > Physics.dashCost) }
    var canGuard: Bool { guardCooldown <= 0 && !isOut }
    var canSummon: Bool { meter >= 1 && summonCooldown <= 0 && !isOut }

    /// Where the pawn is heading, or towards the centre when it stands still.
    var heading: Vec {
        let v = vel.normalized
        return v == .zero ? (Vec.zero - pos).normalized : v
    }
}

enum Side: Int, Codable {
    case player = 0, rival = 1
    var other: Side { self == .player ? .rival : .player }
}

enum RoundReason: String, Codable {
    case ringOut, spinOut, breakOut, timeUp
}

struct RoundResult: Equatable, Codable {
    /// nil is a drawn round, which counts for nobody.
    var winner: Side?
    var reason: RoundReason
}

enum BattleEvent: Equatable {
    case clash(point: Vec, strength: Double)
    case wall(side: Side, point: Vec, strength: Double)
    case unleash(side: Side, beast: Beast)
    case pulse(side: Side)
    case dash(side: Side)
    case guardUp(side: Side)
    case blocked(side: Side)
    case counter(side: Side)
    case roundOver(RoundResult)
}

struct Battle {
    var pawns: [Spinner]
    var time = 0.0
    var result: RoundResult?
    var events: [BattleEvent] = []
    var reduceMotion: Bool
    /// Each side may push its pawn a little: the player with a finger, the rival with its brain.
    var steering: [Vec] = [.zero, .zero]
    /// Without a hand on the button, a full meter releases the beast by itself.
    var autoSummon: [Bool] = [true, true]
    let arena: Arena
    /// Seconds before the round goes to the clock.
    var timeLimit = Physics.roundTime

    /// The player's steering.
    var steer: Vec {
        get { steering[0] }
        set { steering[0] = newValue }
    }
    /// Two pawns in contact clash once, then grind quietly for a moment.
    var clashCooldown = 0.0

    static let playerStart = Vec(x: 0, y: 0.62)
    static let rivalStart = Vec(x: 0, y: -0.62)

    init(player: PawnBuild, rival: PawnBuild, arena: Arena = .training, reduceMotion: Bool = false) {
        self.arena = arena
        pawns = [
            Spinner(build: player, pos: Battle.playerStart, direction: 1),
            Spinner(build: rival, pos: Battle.rivalStart, direction: -1),
        ]
        self.reduceMotion = reduceMotion
    }

    subscript(side: Side) -> Spinner {
        get { pawns[side.rawValue] }
        set { pawns[side.rawValue] = newValue }
    }

    var isOver: Bool { result != nil }

    /// Initial speed and spin for a launch of the given power and angle.
    static func launchState(power: Double, angle: Double, from start: Vec) -> (vel: Vec, spin: Double) {
        let p = min(1, max(0, power))
        let a = min(0.35, max(-0.35, angle))
        let towardCentre = (Vec.zero - start).normalized
        return (towardCentre.rotated(a) * (p * Physics.launchSpeed), 0.55 + p * 0.45)
    }

    mutating func launch(_ side: Side, power: Double, angle: Double, perfect: Bool = false) {
        let start = side == .player ? Battle.playerStart : Battle.rivalStart
        let state = Battle.launchState(power: power, angle: angle, from: start)
        self[side].pos = start
        self[side].vel = state.vel
        self[side].spin = state.spin + (perfect ? Physics.perfectSpin : 0)
        if perfect { self[side].meter = min(1, self[side].meter + Physics.perfectCharge) }
    }

    /// The perfect band for a round: 0.1 wide, centred between 0.72 and 0.93, so full power is not always best.
    static func perfectBand(seed: UInt64, round: Int) -> ClosedRange<Double> {
        var rng = SeededRandom(seed: seed &+ UInt64(round + 1) &* 104_729 &+ 0x9E)
        _ = rng.next()
        let centre = 0.72 + rng.unit() * 0.21
        return (centre - Physics.perfectWidth / 2)...(centre + Physics.perfectWidth / 2)
    }

    // MARK: Step

    mutating func step() {
        guard result == nil else { return }
        let dt = Physics.dt
        time += dt
        clashCooldown = max(0, clashCooldown - dt)

        for side in [Side.player, .rival] {
            move(side, dt: dt)
        }
        collide()
        for side in [Side.player, .rival] {
            tickPowers(side, dt: dt)
            if autoSummon[side.rawValue] && self[side].canSummon {
                unleash(side)
            }
        }
        decide()
    }

    private mutating func move(_ side: Side, dt: Double) {
        var p = self[side]
        guard !p.isOut else { return }
        let tip = p.build.tip
        p.dashCooldown = max(0, p.dashCooldown - dt)
        p.guardCooldown = max(0, p.guardCooldown - dt)
        p.guardTimer = max(0, p.guardTimer - dt)
        p.summonCooldown = max(0, p.summonCooldown - dt)
        p.counterTimer = max(0, p.counterTimer - dt)

        // The bowl and the sideways drift of a spinning top.
        p.vel += p.pos * (-Physics.bowl * dt)
        p.vel += p.pos.perpendicular * (p.direction * min(1, p.spin) * Physics.drift * dt)
        p.vel += p.heading * (max(0, min(1, p.spin)) * tip.run * dt)
        let push = steering[side.rawValue]
        if push != .zero {
            let l = push.length
            p.vel += (l > Physics.steerLimit ? push * (Physics.steerLimit / l) : push) * dt
        }

        // The arena's floor.
        var drag = tip.drag * arena.dragScale
        var spinLoss = 1.0
        for zone in arena.zones where zone.contains(p.pos) {
            switch zone.kind {
            case .hot: spinLoss *= Arena.hotSpin
            case .brake: drag *= Arena.brakeDrag
            case .current(let wind): p.vel += wind * dt
            case .ramp: p.vel += p.pos.normalized * (Arena.rampPush * dt)
            case .boost: if Arena.gateIsOpen(at: time) { p.vel += p.heading * (Arena.boostPush * dt) }
            }
        }
        if p.guarding { drag *= Physics.guardDrag }

        p.pos += p.vel * dt
        p.vel *= exp(-drag * dt)
        p.spin -= (0.055 / p.resistance) * tip.spinLoss * spinLoss * dt
        p.angle += p.direction * max(0, p.spin) * Physics.visualTurn * dt

        let limit = Physics.stadiumRadius - Physics.pawnRadius
        let dist = p.pos.length
        if dist > limit {
            let n = p.pos.normalized
            p.pos = n * limit
            let outward = p.vel.dot(n)
            if outward > 0 {
                p.vel -= n * ((1 + min(0.95, tip.restitution * arena.restitutionScale)) * outward)
                let impact = outward
                p.spin -= impact * Physics.wallSpin
                p.integrity = max(0, p.integrity - impact * Physics.wallDamage)
                p.meter = min(1, p.meter + impact * Physics.wallCharge)
                events.append(.wall(side: side, point: n, strength: impact))
                if (p.spin < 0.12 && impact > 0.05) || (impact > Physics.pocketImpact && p.spin < Physics.pocketSpin && Battle.inPocket(n)) {
                    p.ringedOut = true
                }
            }
        }
        self[side] = p
    }

    static func inPocket(_ n: Vec) -> Bool {
        var a = atan2(n.y, n.x)
        if a < 0 { a += 2 * Double.pi }
        return Physics.pockets.contains { abs($0 - a) < Physics.pocketWidth }
    }

    private mutating func collide() {
        var a = self[.player], b = self[.rival]
        guard !a.isOut, !b.isOut else { return }
        let delta = b.pos - a.pos
        let dist = delta.length
        let minDist = Physics.pawnRadius * 2
        guard dist < minDist else { return }

        let n = dist > 1e-9 ? delta * (1 / dist) : Vec(x: 0, y: 1)
        let total = a.mass + b.mass
        let overlap = minDist - dist
        a.pos -= n * (overlap * b.mass / total)
        b.pos += n * (overlap * a.mass / total)

        let approach = (b.vel - a.vel).dot(n)
        guard approach < 0 else {
            self[.player] = a
            self[.rival] = b
            return
        }

        let restitution = 0.82
        guard clashCooldown <= 0 else {
            // Still touching after a clash: a plain bounce, no new hit.
            let j = -(1 + restitution) * approach / (1 / a.mass + 1 / b.mass)
            a.vel -= n * (j / a.mass)
            b.vel += n * (j / b.mass)
            self[.player] = a
            self[.rival] = b
            return
        }
        clashCooldown = Physics.clashCooldown

        // Opposite spins grind against each other and push apart harder.
        let grind = (min(1, a.spin) + min(1, b.spin)) * Physics.grind
        let j = (-(1 + restitution) * approach + grind) / (1 / a.mass + 1 / b.mass)
        a.vel -= n * (j / a.mass)
        b.vel += n * (j / b.mass)

        let shock = -approach + grind * 0.5
        let ratioA = Double(b.stats.attack) / Double(max(1, a.stats.defense))
        let ratioB = Double(a.stats.attack) / Double(max(1, b.stats.defense))
        var lossA = shock * Physics.clashSpin * ratioA
        var lossB = shock * Physics.clashSpin * ratioB
        var damageA = shock * Physics.clashDamage * ratioA
        var damageB = shock * Physics.clashDamage * ratioB
        if a.shield { lossA *= 0.5; damageA *= 0.5; a.vel = a.vel * 0.5; a.shield = false }
        if b.shield { lossB *= 0.5; damageB *= 0.5; b.vel = b.vel * 0.5; b.shield = false }
        if a.guarding {
            lossA *= Physics.guardKeeps; damageA *= Physics.guardKeeps; a.vel = a.vel * 0.6
            a.meter = min(1, a.meter + Physics.guardCharge)
            a.counterTimer = Physics.counterWindow
            events.append(.blocked(side: .player))
        }
        if b.guarding {
            lossB *= Physics.guardKeeps; damageB *= Physics.guardKeeps; b.vel = b.vel * 0.6
            b.meter = min(1, b.meter + Physics.guardCharge)
            b.counterTimer = Physics.counterWindow
            events.append(.blocked(side: .rival))
        }
        a.spin -= min(Physics.maxSpinPerHit, lossA)
        b.spin -= min(Physics.maxSpinPerHit, lossB)
        a.integrity = max(0, a.integrity - min(Physics.maxDamagePerHit, damageA))
        b.integrity = max(0, b.integrity - min(Physics.maxDamagePerHit, damageB))
        a.meter = min(1, a.meter + shock * Physics.clashCharge)
        b.meter = min(1, b.meter + shock * Physics.clashCharge)

        self[.player] = a
        self[.rival] = b
        events.append(.clash(point: a.pos.lerp(to: b.pos, 0.5), strength: shock))
    }

    private mutating func tickPowers(_ side: Side, dt: Double) {
        var p = self[side]
        p.eruption = max(0, p.eruption - dt)
        if p.foxPulsesLeft > 0 {
            p.foxTimer -= dt
            if p.foxTimer <= 0 {
                self[side] = p
                foxPulse(side)
                p = self[side]
                p.foxPulsesLeft -= 1
                p.foxTimer = Physics.foxGap
            }
        }
        if p.tideTimer > 0 {
            p.tideTimer -= dt
            if p.tideTimer <= 0 {
                var r = self[side.other]
                let out = r.pos.normalized == .zero ? (r.pos - p.pos).normalized : r.pos.normalized
                r.vel += out * Physics.tideRelease
                self[side.other] = r
            }
        }
        self[side] = p
    }

    private mutating func foxPulse(_ side: Side) {
        var p = self[side]
        let toward = (self[side.other].pos - p.pos).normalized
        p.vel += (toward == .zero ? p.heading : toward) * Physics.foxPulse
        self[side] = p
        events.append(.pulse(side: side))
    }

    // MARK: Actions

    /// A short burst towards `direction`, or straight ahead. Costs spin.
    @discardableResult
    mutating func dash(_ side: Side, toward direction: Vec? = nil) -> Bool {
        var p = self[side]
        guard p.canDash, result == nil else { return false }
        let d = (direction ?? .zero).normalized
        let counter = p.canCounter
        p.vel += (d == .zero ? p.heading : d) * (Physics.dashSpeed * (counter ? Physics.counterBoost : 1))
        if !counter { p.spin -= Physics.dashCost }
        p.dashCooldown = Physics.dashCooldown
        p.counterTimer = 0
        self[side] = p
        events.append(.dash(side: side))
        if counter { events.append(.counter(side: side)) }
        return true
    }

    /// Raises the guard for a short window: hits keep 55% of their force, but the pawn is heavier to move.
    @discardableResult
    mutating func raiseGuard(_ side: Side) -> Bool {
        var p = self[side]
        guard p.canGuard, result == nil else { return false }
        p.guardTimer = Physics.guardTime
        p.guardCooldown = Physics.guardCooldown
        self[side] = p
        events.append(.guardUp(side: side))
        return true
    }

    /// Calls the beast out when the meter is full and the cooldown has passed.
    @discardableResult
    mutating func summon(_ side: Side) -> Bool {
        guard self[side].canSummon, result == nil else { return false }
        unleash(side)
        return true
    }

    /// The beast leaves the centre of the pawn and applies its force.
    mutating func unleash(_ side: Side) {
        var p = self[side]
        var r = self[side.other]
        p.meter = 0
        p.summonCooldown = Physics.summonCooldown
        p.eruption = Physics.eruptionTime(reduceMotion: reduceMotion)
        let away = (r.pos - p.pos).normalized == .zero ? r.pos.normalized : (r.pos - p.pos).normalized

        switch p.build.core {
        case .emberLion:
            r.vel += away * Physics.lionPush
        case .tideSerpent:
            r.vel += away * (-Physics.tidePull)
            p.tideTimer = Physics.tideDelay
        case .stormHawk:
            p.vel += p.heading * Physics.hawkBoost
        case .stoneRam:
            r.vel += p.heading * Physics.ramHit
            r.spin -= Physics.ramSpinHit
        case .duskWolf:
            let bite = min(Physics.wolfBite, max(0, r.spin))
            r.spin -= bite
            p.spin = min(Physics.maxSpin, p.spin + bite)
        case .dawnStag:
            p.shield = true
        case .cinderFox:
            p.foxPulsesLeft = 3
            p.foxTimer = 0
        case .glacierBear:
            p.spin = min(Physics.maxSpin, p.spin + Physics.bearSpin)
            r.vel *= Physics.bearBrake
        }
        self[side] = p
        self[side.other] = r
        events.append(.unleash(side: side, beast: p.build.core))

        // The fox's first spark leaves at once.
        if p.build.core == .cinderFox {
            tickPowers(side, dt: 0)
        }
    }

    private static func reason(_ p: Spinner) -> RoundReason {
        if p.ringedOut { return .ringOut }
        if p.brokenOut { return .breakOut }
        return .spinOut
    }

    private mutating func decide() {
        let a = self[.player], b = self[.rival]
        var outcome: RoundResult?
        if a.isOut && b.isOut {
            // Both fell in the same step: a pawn still on the floor holds on, then more spin, then more body.
            if a.ringedOut != b.ringedOut {
                outcome = RoundResult(winner: a.ringedOut ? .rival : .player, reason: .ringOut)
            } else {
                // The reason is how the loser fell.
                let winner = Battle.compare(a, b)
                outcome = RoundResult(winner: winner, reason: Battle.reason(winner == .player ? b : a))
            }
        } else if a.isOut {
            outcome = RoundResult(winner: .rival, reason: Battle.reason(a))
        } else if b.isOut {
            outcome = RoundResult(winner: .player, reason: Battle.reason(b))
        } else if time >= timeLimit - 1e-9 {
            outcome = RoundResult(winner: Battle.compare(a, b), reason: .timeUp)
        }
        if let outcome {
            result = outcome
            events.append(.roundOver(outcome))
        }
    }

    /// Spin first, then integrity; level on both is a draw.
    static func compare(_ a: Spinner, _ b: Spinner) -> Side? {
        if abs(a.spin - b.spin) > 1e-6 { return a.spin > b.spin ? .player : .rival }
        if abs(a.integrity - b.integrity) > 1e-6 { return a.integrity > b.integrity ? .player : .rival }
        return nil
    }

    mutating func drainEvents() -> [BattleEvent] {
        defer { events.removeAll(keepingCapacity: true) }
        return events
    }
}

/// A match: first to two rounds; after three rounds the leader wins, otherwise sudden death.
/// Drawn rounds count for nobody. Two draws in a row bring a shorter tiebreak round,
/// and if that one is drawn too, the match is drawn.
struct Match {
    let player: PawnBuild
    let rival: PawnBuild
    let difficulty: Difficulty
    let seed: UInt64
    let arena: Arena
    var rounds: [RoundResult] = []
    var ringOuts = 0
    var bursts = 0
    /// The player's perfect launches in this match.
    var perfects = 0
    /// The player's counter dashes in this match.
    var counters = 0

    init(player: PawnBuild, difficulty: Difficulty, wins: Int, seed: UInt64, arena: Arena = .emberColiseum) {
        self.player = player
        self.difficulty = difficulty
        self.seed = seed
        self.arena = arena
        self.rival = PawnBuild.preset(Match.rivalBeast(difficulty: difficulty, wins: wins, seed: seed, avoiding: player.core))
    }

    /// A match against a known rival, as in the campaign and the tournament.
    init(player: PawnBuild, rival: PawnBuild, difficulty: Difficulty, seed: UInt64, arena: Arena) {
        self.player = player
        self.rival = rival
        self.difficulty = difficulty
        self.seed = seed
        self.arena = arena
    }

    /// Plays a whole match with no screen: both pawns are steered by brains of the given level.
    /// The tournament uses it for the bouts the player is not in, so they are real fights.
    static func simulate(_ a: PawnBuild, _ b: PawnBuild, level: Difficulty, seed: UInt64, arena: Arena) -> Match {
        var match = Match(player: a, rival: b, difficulty: level, seed: seed, arena: arena)
        var safety = 0
        while !match.isOver && safety < 12 {
            var battle = Battle(player: a, rival: b, arena: arena)
            battle.autoSummon = [false, false]
            battle.timeLimit = match.nextRoundTime
            let round = UInt64(match.rounds.count)
            var left = OpponentBrain(style: .rated(level), side: .player, seed: seed &+ round &* 31)
            var right = OpponentBrain(style: .rated(level), side: .rival, seed: seed &+ round &* 37 &+ 5)
            var rng = SeededRandom(seed: seed &+ round &* 104_729)
            battle.launch(.player, power: level.launchPower - 0.1 + rng.unit() * 0.15, angle: -0.2 + rng.unit() * 0.4)
            battle.launch(.rival, power: level.launchPower - 0.1 + rng.unit() * 0.15, angle: -0.2 + rng.unit() * 0.4)
            var steps = 0
            while !battle.isOver && steps < Int(battle.timeLimit / Physics.dt) + 60 {
                left.think(&battle)
                right.think(&battle)
                battle.step()
                steps += 1
            }
            if let result = battle.result { match.record(result) }
            safety += 1
        }
        return match
    }

    /// The rival's beast for a quick battle. Never the player's own beast, so the two pawns and names always differ.
    static func rivalBeast(difficulty: Difficulty, wins: Int, seed: UInt64, avoiding mine: Beast? = nil) -> Beast {
        var pool = difficulty.rivalPool(wins: wins).filter { $0 != mine }
        if pool.isEmpty { pool = Beast.allCases.filter { $0 != mine && $0.isUnlocked(wins: wins) } }
        if pool.isEmpty { pool = Beast.allCases.filter { $0 != mine } }
        var rng = SeededRandom(seed: seed)
        return pool[Int(rng.next() % UInt64(pool.count))]
    }

    /// The rival's launch for a round: power by level, angle from the seed.
    func rivalLaunch(round: Int) -> (power: Double, angle: Double, perfect: Bool) {
        var rng = SeededRandom(seed: seed &+ UInt64(round + 1) &* 7919)
        _ = rng.next()
        let angle = -0.2 + rng.unit() * 0.4
        return (difficulty.launchPower, angle, rng.unit() < difficulty.perfectChance)
    }

    /// The player's perfect band for the next round.
    var perfectBand: ClosedRange<Double> { Battle.perfectBand(seed: seed, round: rounds.count) }

    var playerWins: Int { rounds.filter { $0.winner == .player }.count }
    var rivalWins: Int { rounds.filter { $0.winner == .rival }.count }

    var winner: Side? {
        if playerWins >= 2 { return .player }
        if rivalWins >= 2 { return .rival }
        if rounds.count >= 3 && playerWins != rivalWins {
            return playerWins > rivalWins ? .player : .rival
        }
        return nil
    }

    /// Drawn rounds at the end of the list.
    var trailingDraws: Int { rounds.reversed().prefix { $0.winner == nil }.count }
    /// The next round is the tiebreak.
    var isTiebreak: Bool { winner == nil && trailingDraws == 2 }
    var nextRoundTime: Double { isTiebreak ? Physics.tiebreakTime : Physics.roundTime }
    var isDrawn: Bool { winner == nil && trailingDraws >= 3 }
    var isOver: Bool { winner != nil || isDrawn }

    mutating func record(_ result: RoundResult) {
        rounds.append(result)
        if result.winner == .player && result.reason == .ringOut { ringOuts += 1 }
    }
}
