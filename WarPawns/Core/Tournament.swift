import Foundation

/// An eight-pawn knockout: quarter-finals, semi-finals and a final, one arena per stage.
/// Entrant 0 is the player. Bouts without the player are simulated by the engine.
struct Tournament: Codable, Equatable {
    struct Entrant: Codable, Equatable {
        var build: PawnBuild
        var level: Difficulty
    }

    let seed: UInt64
    let entrants: [Entrant]
    let arenas: [Arena]
    /// Indices of the pawns still standing at the start of each stage; one more list per finished stage.
    private(set) var stages: [[Int]]
    /// Set once the player has lost a bout.
    private(set) var playerOut = false

    static let stageCount = 3

    init(player: PawnBuild, wins: Int, seed: UInt64) {
        self.seed = seed
        var rng = SeededRandom(seed: seed &+ 0x70E5)
        let pool = Beast.allCases.filter { $0 != player.core }
        var rivals: [Entrant] = []
        // One rotation of the other seven beasts, so every rival is a different one.
        let offset = Int(rng.next() % UInt64(pool.count))
        for i in 0..<7 {
            let beast = pool[(i + offset) % pool.count]
            let level: Difficulty = i < 3 ? .rookie : (i < 6 ? .rival : .champion)
            var build = PawnBuild.preset(beast)
            if rng.unit() < 0.4 { build.tip = Tip.allCases[Int(rng.next() % 4)] }
            if rng.unit() < 0.3 { build.disc = ForgeDisc.allCases[Int(rng.next() % 4)] }
            rivals.append(Entrant(build: build, level: level))
        }
        entrants = [Entrant(build: player, level: .champion)] + rivals
        let open = Arena.battleArenas.filter { $0.isUnlocked(wins: wins) }
        arenas = (0..<Tournament.stageCount).map { open[($0 + Int(seed % 7)) % open.count] }
        // Seeding keeps the champion-level pawn on the far side of the bracket.
        stages = [[0, 1, 2, 4, 3, 5, 6, 7]]
    }

    var stage: Int { stages.count - 1 }
    var isOver: Bool { stages.last?.count == 1 || playerOut }
    var champion: Int? { stages.last?.count == 1 ? stages.last?.first : nil }
    var playerWon: Bool { champion == 0 }

    /// The pairs of the current stage.
    var bouts: [(Int, Int)] {
        let alive = stages.last ?? []
        return stride(from: 0, to: alive.count - 1, by: 2).map { (alive[$0], alive[$0 + 1]) }
    }

    /// The player's rival in the current stage, or nil once out or done.
    var playerRival: Int? {
        guard !isOver else { return nil }
        return bouts.first { $0.0 == 0 }?.1
    }

    var arena: Arena { arenas[min(stage, arenas.count - 1)] }
    var isFinal: Bool { (stages.last?.count ?? 0) == 2 }

    /// Records the player's bout and simulates the others, then moves on a stage.
    mutating func advance(playerWon: Bool) {
        guard !isOver, let alive = stages.last else { return }
        var next: [Int] = []
        for (a, b) in bouts {
            if a == 0 {
                next.append(playerWon ? a : b)
            } else {
                next.append(Tournament.decide(entrants[a], entrants[b], a: a, b: b, seed: seed &+ UInt64(stage * 97 + a * 13 + b), arena: arena))
            }
        }
        if next.count < alive.count { stages.append(next) }
        if !playerWon {
            playerOut = true
            finishWithoutPlayer()
        }
    }

    /// Once the player is out, the rest of the bracket is played out so a champion is crowned.
    private mutating func finishWithoutPlayer() {
        while let alive = stages.last, alive.count > 1 {
            let next = bouts.map { a, b in
                Tournament.decide(entrants[a], entrants[b], a: a, b: b, seed: seed &+ UInt64(stage * 97 + a * 13 + b), arena: arena)
            }
            stages.append(next)
        }
    }

    /// Who wins a bout the player is not in, by a real simulated match.
    static func decide(_ x: Entrant, _ y: Entrant, a: Int, b: Int, seed: UInt64, arena: Arena) -> Int {
        let level = [x.level, y.level].max { $0.rank < $1.rank } ?? .rival
        let match = Match.simulate(x.build, y.build, level: level, seed: seed, arena: arena)
        switch match.winner {
        case .player: return a
        case .rival: return b
        case nil: return seed % 2 == 0 ? a : b
        }
    }

    /// Who reached which stage, for the bracket on screen.
    func reached(_ entrant: Int) -> Int {
        stages.lastIndex { $0.contains(entrant) } ?? 0
    }
}

extension Difficulty {
    var rank: Int {
        switch self {
        case .rookie: return 0
        case .rival: return 1
        case .champion: return 2
        }
    }
}
