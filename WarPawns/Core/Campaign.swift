import Foundation

/// The Spirit Trials: four chapters of three encounters, the third one a boss.
struct Encounter: Identifiable, Equatable {
    let id: String
    let chapter: Int
    let index: Int
    let rival: PawnBuild
    let difficulty: Difficulty
    let arena: Arena
    let isBoss: Bool

    /// Stars: one for the win, one for no ring-out taken, one for a clean 2–0.
    static func stars(for report: MatchReport) -> Int {
        guard report.winner == .player else { return 0 }
        var stars = 1
        if report.ringOutsTaken == 0 { stars += 1 }
        if report.rivalRounds == 0 { stars += 1 }
        return stars
    }
}

enum Campaign {
    static let chapters = 4

    /// Bosses bring builds you can read on their rule card: no hidden stats.
    static let encounters: [Encounter] = [
        Encounter(id: "c1e1", chapter: 0, index: 0, rival: .preset(.tideSerpent), difficulty: .rookie, arena: .emberColiseum, isBoss: false),
        Encounter(id: "c1e2", chapter: 0, index: 1, rival: .preset(.stormHawk), difficulty: .rookie, arena: .emberColiseum, isBoss: false),
        Encounter(id: "c1b", chapter: 0, index: 2, rival: PawnBuild(ring: .ember, core: .emberLion, disc: .heavy, tip: .rubber), difficulty: .rival, arena: .emberColiseum, isBoss: true),
        Encounter(id: "c2e1", chapter: 1, index: 0, rival: .preset(.stoneRam), difficulty: .rival, arena: .glacialRing, isBoss: false),
        Encounter(id: "c2e2", chapter: 1, index: 1, rival: .preset(.duskWolf), difficulty: .rival, arena: .tempestCircuit, isBoss: false),
        Encounter(id: "c2b", chapter: 1, index: 2, rival: PawnBuild(ring: .glacier, core: .glacierBear, disc: .anchor, tip: .rubber), difficulty: .rival, arena: .glacialRing, isBoss: true),
        Encounter(id: "c3e1", chapter: 2, index: 0, rival: .preset(.dawnStag), difficulty: .rival, arena: .ancientGrove, isBoss: false),
        Encounter(id: "c3e2", chapter: 2, index: 1, rival: .preset(.cinderFox), difficulty: .champion, arena: .tempestCircuit, isBoss: false),
        Encounter(id: "c3b", chapter: 2, index: 2, rival: PawnBuild(ring: .dusk, core: .duskWolf, disc: .heavy, tip: .semiFlat), difficulty: .champion, arena: .ancientGrove, isBoss: true),
        Encounter(id: "c4e1", chapter: 3, index: 0, rival: .preset(.stormHawk), difficulty: .champion, arena: .neonFoundry, isBoss: false),
        Encounter(id: "c4e2", chapter: 3, index: 1, rival: .preset(.glacierBear), difficulty: .champion, arena: .celestialRift, isBoss: false),
        Encounter(id: "c4b", chapter: 3, index: 2, rival: PawnBuild(ring: .storm, core: .cinderFox, disc: .heavy, tip: .flat), difficulty: .champion, arena: .celestialRift, isBoss: true),
    ]

    static func encounter(_ id: String) -> Encounter? { encounters.first { $0.id == id } }

    static func inChapter(_ chapter: Int) -> [Encounter] { encounters.filter { $0.chapter == chapter } }

    /// The first encounter is open; each next one opens once the one before has a star.
    static func isUnlocked(_ encounter: Encounter, stars: [String: Int]) -> Bool {
        guard let i = encounters.firstIndex(of: encounter), i > 0 else { return true }
        return (stars[encounters[i - 1].id] ?? 0) > 0
    }

    static func totalStars(_ stars: [String: Int]) -> Int {
        encounters.reduce(0) { $0 + min(3, stars[$1.id] ?? 0) }
    }

    static func isComplete(_ stars: [String: Int]) -> Bool {
        encounters.allSatisfy { (stars[$0.id] ?? 0) > 0 }
    }

    /// The next encounter to play, or nil when every one has been won.
    static func next(_ stars: [String: Int]) -> Encounter? {
        encounters.first { (stars[$0.id] ?? 0) == 0 }
    }
}
