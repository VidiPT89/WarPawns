import Foundation

var checks = 0
func check(_ value: @autoclosure () -> Bool, _ message: String) {
    precondition(value(), message)
    checks += 1
}

func near(_ a: Double, _ b: Double, _ tolerance: Double = 1e-6) -> Bool { abs(a - b) <= tolerance }

let lion = PawnBuild.preset(.emberLion)

func expectedLossFor(_ beast: Beast) -> Double {
    let p = PawnBuild.preset(beast)
    let res = max(0.4, Double(p.stats.stamina) / 5)
    return (0.055 / res) * p.tip.spinLoss * Physics.dt
}

// MARK: Stat assembly
check(lion.stats == Stats(attack: 10, defense: 5, stamina: 5, weight: 8), "Lion stats")
check(PawnBuild.preset(.tideSerpent).stats == Stats(attack: 5, defense: 5, stamina: 7, weight: 9), "Serpent stats")
check(PawnBuild.preset(.stormHawk).stats == Stats(attack: 11, defense: 3, stamina: 4, weight: 5), "Hawk stats")
check(PawnBuild.preset(.stoneRam).stats == Stats(attack: 6, defense: 9, stamina: 6, weight: 14), "Ram stats")
check(PawnBuild.preset(.glacierBear).stats == Stats(attack: 5, defense: 10, stamina: 8, weight: 17), "Bear stats")
for beast in Beast.allCases {
    let s = PawnBuild.preset(beast).stats
    check(s.attack >= 1 && s.defense >= 1 && s.stamina >= 1 && s.weight >= 1, "Minimum 1 for \(beast)")
    check(s.attack <= Stats.maximum.attack && s.weight <= Stats.maximum.weight, "Within maximum for \(beast)")
}
for ring in EnergyRing.allCases {
    for disc in ForgeDisc.allCases {
        let s = PawnBuild(ring: ring, core: .dawnStag, disc: disc, tip: .flat).stats
        check(min(s.attack, s.defense, s.stamina, s.weight) >= 1, "Minimum 1 for every build")
    }
}

// MARK: Launch
var battle = Battle(player: lion, rival: PawnBuild.preset(.tideSerpent))
battle.launch(.player, power: 1, angle: 0.35)
battle.launch(.rival, power: 0.55, angle: -0.2)
check(near(battle[.player].vel.length, 1.55), "Launch speed is power × 1.55")
check(near(battle[.player].spin, 1.0), "Full launch spin")
check(near(battle[.rival].spin, 0.55 + 0.55 * 0.45), "Rival launch spin")
check(battle[.player].vel.y < 0 && battle[.rival].vel.y > 0, "Both launch towards the centre")
check(battle[.player].direction == -battle[.rival].direction, "Opposite spin directions")
let clamped = Battle.launchState(power: 2, angle: 9, from: Battle.playerStart)
check(near(clamped.vel.length, 1.55) && near(clamped.spin, 1.0), "Launch is clamped")
for _ in 0..<600 {
    battle.step()
    for side in [Side.player, .rival] {
        check(battle[side].pos.length <= Physics.stadiumRadius - Physics.pawnRadius + 1e-9, "Launch stays inside the stadium")
    }
    if battle.isOver { break }
}

// MARK: Spin loss without contact
var lonely = Battle(player: lion, rival: lion)
lonely[.player].pos = .zero
lonely[.player].spin = 0.8
lonely[.rival].pos = Vec(x: 0, y: -0.6)
lonely[.rival].spin = 0.8
lonely.step()
let expectedLoss = (0.055 / 1.0) * Tip.flat.spinLoss * Physics.dt
check(near(lonely[.player].spin, 0.8 - expectedLoss), "Spin falls by stamina and tip")
let needle = PawnBuild(ring: .ember, core: .tideSerpent, disc: .anchor, tip: .needle)
var slow = Battle(player: needle, rival: lion)
slow[.player].pos = .zero
slow[.player].spin = 0.8
slow[.rival].pos = Vec(x: 0, y: -0.6)
slow[.rival].spin = 0.8
slow.step()
check(near(slow[.player].spin, 0.8 - (0.055 / 2.0) * 0.72 * Physics.dt), "Stamina divides spin loss")

// MARK: Clash
var clash = Battle(player: lion, rival: PawnBuild.preset(.stoneRam))
clash[.player].pos = Vec(x: 0, y: 0.1)
clash[.player].vel = Vec(x: 0, y: -1)
clash[.player].spin = 0.9
clash[.rival].pos = Vec(x: 0, y: -0.07)
clash[.rival].vel = Vec(x: 0, y: 1)
clash[.rival].spin = 0.9
clash.step()
check(clash[.player].spin < 0.9 - 0.01 && clash[.rival].spin < 0.9 - 0.01, "A clash takes spin from both")
check(clash[.player].vel.y > 0 && clash[.rival].vel.y < 0, "A clash pushes them apart")
check(clash[.player].meter > 0 && clash[.rival].meter > 0, "A clash fills both beast meters")
check(clash[.player].spin < clash[.rival].spin, "The defended pawn keeps more spin")
check(clash.drainEvents().contains { if case .clash = $0 { return true }; return false }, "A clash is reported")

// MARK: Ring-out
var edge = Battle(player: lion, rival: lion)
edge[.player].pos = Vec(x: 0.9, y: 0)
edge[.player].vel = Vec(x: 1, y: 0)
edge[.player].spin = 0.1
edge[.rival].pos = Vec(x: -0.5, y: 0)
edge[.rival].spin = 0.8
edge.step()
check(edge.result == RoundResult(winner: .rival, reason: .ringOut), "Low spin at the rim rings out")

var survive = Battle(player: lion, rival: lion)
survive[.player].pos = Vec(x: 0.9, y: 0)
survive[.player].vel = Vec(x: 1, y: 0)
survive[.player].spin = 0.9
survive[.rival].pos = Vec(x: -0.5, y: 0)
survive[.rival].spin = 0.8
survive.step()
check(survive.result == nil, "High spin bounces off the rim")
check(survive[.player].vel.x < 0, "The rim reverses the outward speed")
check(survive[.player].spin < 0.9 - 0.1, "The rim takes spin")

var pocket = Battle(player: lion, rival: lion)
let diagonal = Vec(x: 1, y: 1).normalized
pocket[.player].pos = diagonal * 0.9
pocket[.player].vel = diagonal * 1.2
pocket[.player].spin = 0.25
pocket[.rival].pos = Vec(x: -0.5, y: 0)
pocket[.rival].spin = 0.8
pocket.step()
check(pocket.result == RoundResult(winner: .rival, reason: .ringOut), "A hard hit into a pocket rings out")
var strong = Battle(player: lion, rival: lion)
strong[.player].pos = diagonal * 0.9
strong[.player].vel = diagonal * 1.2
strong[.player].spin = 0.95
strong[.rival].pos = Vec(x: -0.5, y: 0)
strong[.rival].spin = 0.8
strong.step()
check(strong.result == nil, "A pocket does not swallow a pawn at full spin")

// MARK: Sleep and time
var sleepy = Battle(player: lion, rival: lion)
sleepy[.player].pos = Vec(x: 0.3, y: 0)
sleepy[.player].spin = 0.0005
sleepy[.rival].pos = Vec(x: -0.3, y: 0)
sleepy[.rival].spin = 0.8
sleepy.step()
check(sleepy.result == RoundResult(winner: .rival, reason: .spinOut), "Spin at zero sleeps")

var timed = Battle(player: PawnBuild.preset(.glacierBear), rival: lion)
timed[.player].pos = Vec(x: 0.4, y: 0)
timed[.player].spin = 1.0
timed[.rival].pos = Vec(x: -0.4, y: 0)
timed[.rival].spin = 1.0
timed.time = Physics.roundTime - Physics.dt / 2
timed.step()
check(timed.result == RoundResult(winner: .player, reason: .timeUp), "At time, more spin takes the round")

var tied = Battle(player: lion, rival: lion)
tied[.player].pos = Vec(x: 0.4, y: 0)
tied[.player].spin = 1.0
tied[.rival].pos = Vec(x: -0.4, y: 0)
tied[.rival].spin = 1.0
tied.time = Physics.roundTime
tied.step()
check(tied.result == RoundResult(winner: nil, reason: .timeUp), "Equal spin at time is a drawn round")

// MARK: Beasts
func duel(_ beast: Beast) -> Battle {
    var b = Battle(player: PawnBuild.preset(beast), rival: lion)
    b[.player].pos = Vec(x: 0, y: 0.3)
    b[.player].vel = Vec(x: 0, y: -0.5)
    b[.player].spin = 0.6
    b[.rival].pos = Vec(x: 0, y: -0.3)
    b[.rival].vel = Vec(x: 0.4, y: 0)
    b[.rival].spin = 0.6
    return b
}

var b1 = duel(.emberLion)
b1.unleash(.player)
check(near(b1[.rival].vel.y, -0.9) && near(b1[.rival].vel.x, 0.4), "Lion shoves the rival away by 0.9")
check(b1[.player].meter == 0 && near(b1[.player].eruption, 0.8), "The meter empties and the beast erupts for 0.8 s")

var b2 = duel(.tideSerpent)
b2[.player].vel = .zero
b2[.player].pos = Vec(x: 0, y: 0.7)
b2.unleash(.player)
check(near(b2[.rival].vel.y, 0.6) && near(b2[.rival].vel.x, 0.4), "Serpent pulls the rival in")
let pulled = b2[.rival].vel
for _ in 0..<Int((Physics.tideDelay / Physics.dt).rounded(.up)) + 1 { b2.step() }
check((b2[.rival].vel - pulled).dot(b2[.rival].pos.normalized) > 0.5, "Serpent gives the rival back to the wall")

var b3 = duel(.stormHawk)
b3.unleash(.player)
check(near(b3[.player].vel.y, -1.2), "Hawk adds 0.7 forward")

var b4 = duel(.stoneRam)
b4.unleash(.player)
check(near(b4[.rival].vel.y, -0.8) && near(b4[.rival].spin, 0.54), "Ram lands one heavy hit where it was going")

var b5 = duel(.duskWolf)
b5.unleash(.player)
check(near(b5[.player].spin, 0.72) && near(b5[.rival].spin, 0.48), "Wolf moves 0.12 spin")

var b6 = duel(.dawnStag)
b6.unleash(.player)
check(b6[.player].shield, "Stag raises a shield")

var b7 = duel(.cinderFox)
b7.unleash(.player)
check(b7[.player].foxPulsesLeft == 2, "Fox fires the first spark at once")
var pulses = b7.drainEvents().filter { $0 == .pulse(side: .player) }.count
for _ in 0..<20 {
    b7.step()
    pulses += b7.drainEvents().filter { $0 == .pulse(side: .player) }.count
}
check(pulses == 3 && b7[.player].foxPulsesLeft == 0, "Fox fires three sparks")

var b8 = duel(.glacierBear)
b8.unleash(.player)
check(near(b8[.player].spin, 0.75) && near(b8[.rival].vel.x, 0.22), "Bear gains 0.15 spin and brakes the rival")

var auto = duel(.emberLion)
auto[.player].meter = 1
auto.step()
check(auto[.player].meter == 0 && auto.drainEvents().contains(.unleash(side: .player, beast: .emberLion)), "A full meter releases the beast")

var reduced = duel(.emberLion)
reduced.reduceMotion = true
reduced.unleash(.player)
check(near(reduced[.player].eruption, 0.45), "Reduce Motion shortens the eruption")

// MARK: Stag shield falls after a hit
var shielded = Battle(player: PawnBuild.preset(.dawnStag), rival: lion)
shielded[.player].shield = true
var bare = Battle(player: PawnBuild.preset(.dawnStag), rival: lion)
for i in 0..<2 {
    var s = i == 0 ? shielded : bare
    s[.player].pos = Vec(x: 0, y: 0.1)
    s[.player].vel = Vec(x: 0, y: -1)
    s[.player].spin = 0.9
    s[.rival].pos = Vec(x: 0, y: -0.07)
    s[.rival].vel = Vec(x: 0, y: 1)
    s[.rival].spin = 0.9
    s.step()
    if i == 0 { shielded = s } else { bare = s }
}
check(!shielded[.player].shield, "The shield falls after one hit")
let drift = expectedLossFor(.dawnStag)
check(near(0.9 - shielded[.player].spin - drift, (0.9 - bare[.player].spin - drift) / 2), "The shielded hit counts half")

// MARK: Best of three
var match = Match(player: lion, difficulty: .rookie, wins: 0, seed: 42)
match.record(RoundResult(winner: .player, reason: .ringOut))
check(!match.isOver, "One round is not a match")
match.record(RoundResult(winner: nil, reason: .timeUp))
check(!match.isOver, "A drawn round counts for nobody")
match.record(RoundResult(winner: .player, reason: .spinOut))
check(match.winner == .player && match.ringOuts == 1, "First to two")
var split = Match(player: lion, difficulty: .rookie, wins: 0, seed: 1)
split.record(RoundResult(winner: .player, reason: .spinOut))
split.record(RoundResult(winner: .rival, reason: .spinOut))
check(!split.isOver, "One all")
split.record(RoundResult(winner: .rival, reason: .ringOut))
check(split.winner == .rival, "The decider")
var level = Match(player: lion, difficulty: .rookie, wins: 0, seed: 1)
level.record(RoundResult(winner: .player, reason: .spinOut))
level.record(RoundResult(winner: .rival, reason: .spinOut))
level.record(RoundResult(winner: nil, reason: .timeUp))
check(!level.isOver, "Level after three goes to sudden death")
var lead = Match(player: lion, difficulty: .rookie, wins: 0, seed: 1)
lead.record(RoundResult(winner: .player, reason: .spinOut))
lead.record(RoundResult(winner: nil, reason: .timeUp))
lead.record(RoundResult(winner: nil, reason: .timeUp))
check(lead.winner == .player, "A lead after three rounds takes it")

// MARK: Unlocks
let thresholds: [(Int, Beast)] = [(0, .emberLion), (1, .tideSerpent), (2, .stormHawk), (3, .stoneRam), (5, .duskWolf), (6, .dawnStag), (8, .cinderFox), (10, .glacierBear)]
for (wins, beast) in thresholds {
    check(beast.isUnlocked(wins: wins), "\(beast) wakes at \(wins)")
    if wins > 0 { check(!beast.isUnlocked(wins: wins - 1), "\(beast) sleeps before \(wins)") }
}
var progress = Progress()
check(progress.unlocked == [.emberLion], "Only the lion at first")
var won = Match(player: lion, difficulty: .rookie, wins: 0, seed: 3)
won.record(RoundResult(winner: .player, reason: .ringOut))
won.record(RoundResult(winner: .player, reason: .ringOut))
won.bursts = 2
let woke = progress.record(match: won)
check(woke == [.tideSerpent] && progress.wins == 1 && progress.streak == 1, "A win wakes the serpent")
check(progress.ringOuts == 2 && progress.bursts == 2, "Ring-outs and bursts are kept")
check(progress.winsToGo(.stormHawk) == 1, "Wins to go")
var lost = Match(player: lion, difficulty: .rookie, wins: 1, seed: 3)
lost.record(RoundResult(winner: .rival, reason: .spinOut))
lost.record(RoundResult(winner: .rival, reason: .spinOut))
progress.record(match: lost)
check(progress.losses == 1 && progress.streak == 0 && progress.bestStreak == 1, "A loss ends the streak")

// MARK: Saves
progress.forged = PawnBuild(ring: .storm, core: .tideSerpent, disc: .anchor, tip: .rubber)
progress.selected = .forged
let data = progress.encoded()!
check(Progress.decode(data) == progress, "Save round trip")
var object = try! JSONSerialization.jsonObject(with: data) as! [String: Any]
object["somethingFromTheFuture"] = ["a": 1]
object.removeValue(forKey: "bursts")
let mutated = try! JSONSerialization.data(withJSONObject: object)
let loaded = Progress.decode(mutated)
check(loaded.wins == 1 && loaded.bursts == 0 && loaded.forged == progress.forged, "A save survives an unknown field")
check(Progress.decode(Data("not json".utf8)) == Progress(), "A broken save starts fresh")
var cleared = progress
cleared.reset()
check(cleared == Progress() && cleared.isEmpty, "Reset clears progress")

// MARK: Seeds
for seed in [UInt64(1), 7, 99, 123456] {
    let a = Match(player: lion, difficulty: .rival, wins: 4, seed: seed)
    let b = Match(player: lion, difficulty: .rival, wins: 4, seed: seed)
    check(a.rival == b.rival, "The same seed gives the same rival")
    check(a.rivalLaunch(round: 1) == b.rivalLaunch(round: 1), "The same seed gives the same launch")
    check(Difficulty.rival.rivalPool(wins: 4).contains(a.rival.core), "The rival comes from the right pool")
    let launch = a.rivalLaunch(round: 0)
    check(launch.power == 0.72 && abs(launch.angle) <= 0.2, "Rival launch power and angle")
}
check(Difficulty.champion.rivalPool(wins: 7) == [.stoneRam], "Champion falls back to the ram")
check(Difficulty.champion.rivalPool(wins: 10) == [.cinderFox, .glacierBear], "Champion brings the last beasts")
check(Difficulty.suggested(wins: 2) == .rookie && Difficulty.suggested(wins: 6) == .rival && Difficulty.suggested(wins: 7) == .champion, "Suggested level")
let seeds = Set((0..<40).map { Match(player: .preset(.stoneRam), difficulty: .rookie, wins: 0, seed: UInt64($0)).rival.core })
check(seeds.count == 3, "Different seeds reach every rival in the pool")
let lionSeeds = Set((0..<40).map { Match(player: lion, difficulty: .rookie, wins: 0, seed: UInt64($0)).rival.core })
check(lionSeeds == [.tideSerpent, .stormHawk], "Against the lion, the rookie pool leaves out the lion and reaches the other two")

// MARK: Language
check(Lang.initial(preferred: ["pt-PT"]) == .pt && Lang.initial(preferred: ["pt-BR"]) == .pt, "Portuguese device starts in PT-PT")
check(Lang.initial(preferred: ["en-GB"]) == .en && Lang.initial(preferred: []) == .en, "Other devices start in English")
for key in Copy.usedKeys {
    guard let entry = Copy.table[key] else { preconditionFailure("Missing key \(key)") }
    check(!entry.pt.isEmpty && !entry.en.isEmpty, "Both languages for \(key)")
}
for (key, entry) in Copy.table {
    check(!entry.pt.isEmpty && !entry.en.isEmpty, "Both languages for \(key)")
}
check(Copy.winsToGo(3, .pt) == "Faltam 3 vitórias" && Copy.winsToGo(3, .en) == "3 wins to go", "Wins to go text")
for lang in Lang.allCases {
    for beast in Beast.allCases {
        check(!Copy.fullName(beast, lang).isEmpty && !Copy.lore(beast, lang).isEmpty && !Copy.power(beast, lang).isEmpty, "Beast text")
    }
    for ring in EnergyRing.allCases { check(!Copy.name(ring, lang).isEmpty, "Ring text") }
    for disc in ForgeDisc.allCases { check(!Copy.name(disc, lang).isEmpty, "Disc text") }
    for tip in Tip.allCases { check(!Copy.name(tip, lang).isEmpty, "Tip text") }
    for arena in Arena.allCases {
        check(Copy.table["arena" + arena.rawValue.prefix(1).uppercased() + arena.rawValue.dropFirst()] != nil, "Arena name for \(arena)")
        check(Copy.table["brief" + arena.rawValue.prefix(1).uppercased() + arena.rawValue.dropFirst()] != nil, "Arena brief for \(arena)")
    }
    for reason in [RoundReason.ringOut, .spinOut, .breakOut, .timeUp] { check(Copy.table[reason.rawValue] != nil, "Reason text") }
}

// MARK: A full simulated match finishes
for seed in 0..<30 {
    var m = Match(player: PawnBuild.preset(Beast.allCases[seed % 8]), difficulty: .champion, wins: 10, seed: UInt64(seed))
    var guardRounds = 0
    while !m.isOver && guardRounds < 12 {
        var b = Battle(player: m.player, rival: m.rival)
        b.launch(.player, power: 0.4 + Double(seed % 6) * 0.1, angle: Double(seed % 5) * 0.1 - 0.2)
        let r = m.rivalLaunch(round: m.rounds.count)
        b.launch(.rival, power: r.power, angle: r.angle)
        var steps = 0
        while !b.isOver && steps < 3000 { b.step(); steps += 1 }
        check(b.isOver, "Every round ends")
        m.record(b.result!)
        guardRounds += 1
    }
    check(m.isOver, "Every match ends")
}


// MARK: Actions
func open(_ beast: Beast = .emberLion, arena: Arena = .training) -> Battle {
    var b = Battle(player: PawnBuild.preset(beast), rival: lion, arena: arena)
    b[.player].pos = Vec(x: 0, y: 0.4)
    b[.player].spin = 0.8
    b[.rival].pos = Vec(x: 0, y: -0.4)
    b[.rival].spin = 0.8
    b.autoSummon = [false, false]
    return b
}

var act = open()
check(act.dash(.player, toward: Vec(x: 1, y: 0)), "Dash fires")
check(near(act[.player].vel.x, Physics.dashSpeed) && near(act[.player].spin, 0.8 - Physics.dashCost), "Dash pushes and costs spin")
check(!act.dash(.player), "Dash waits for its cooldown")
for _ in 0..<Int(Physics.dashCooldown / Physics.dt) + 1 { act.step() }
check(act[.player].canDash, "Dash returns after its cooldown")
check(act.raiseGuard(.player) && act[.player].guarding, "Guard rises")
check(!act.raiseGuard(.player), "Guard waits for its cooldown")
for _ in 0..<Int(Physics.guardTime / Physics.dt) + 2 { act.step() }
check(!act[.player].guarding, "Guard drops after its window")
check(!act.summon(.player), "No summon with an empty meter")
act[.player].meter = 1
check(act.summon(.player) && act[.player].meter == 0, "Summon with a full meter")
act[.player].meter = 1
check(!act.summon(.player), "Summon waits for its cooldown")
var held = open()
held[.player].meter = 1
held.step()
check(held[.player].meter == 1, "Without auto summon the meter waits for the button")
var lowSpin = open()
lowSpin[.player].spin = 0.03
check(!lowSpin.dash(.player), "No dash without spin to pay for it")

// Guarded clash keeps 55%
func clashPair(guarding: Bool) -> Battle {
    var b = open(.stoneRam)
    b[.player].pos = Vec(x: 0, y: 0.1)
    b[.player].vel = Vec(x: 0, y: -1)
    b[.player].spin = 0.9
    b[.rival].pos = Vec(x: 0, y: -0.07)
    b[.rival].vel = Vec(x: 0, y: 1)
    b[.rival].spin = 0.9
    if guarding { b.raiseGuard(.player) }
    b.step()
    return b
}
let guarded = clashPair(guarding: true), open1 = clashPair(guarding: false)
let base = expectedLossFor(.stoneRam)
check(0.9 - guarded[.player].spin - base < (0.9 - open1[.player].spin - base) * 0.7, "A guarded hit loses much less spin")
check(1 - guarded[.player].integrity < (1 - open1[.player].integrity) * 0.7, "A guarded hit takes much less damage")
check(guarded[.player].meter > open1[.player].meter, "A timed guard charges the beast")

// MARK: Integrity and Break-Out
check(open1[.player].integrity < 1 && open1[.rival].integrity < 1, "A clash damages both")
check(1 - open1[.player].integrity <= Physics.maxDamagePerHit + 1e-9, "Damage per hit is capped")
var broken = open()
broken[.rival].integrity = 0.0001
broken[.rival].pos = Vec(x: 0.9, y: 0)
broken[.rival].vel = Vec(x: 1, y: 0)
broken.step()
check(broken.result == RoundResult(winner: .player, reason: .breakOut), "Integrity at zero breaks out")
var finite = open()
finite.launch(.player, power: 1, angle: 0.3)
finite.launch(.rival, power: 1, angle: -0.3)
for _ in 0..<4000 {
    finite.dash(.player); finite.dash(.rival); finite.raiseGuard(.rival)
    finite.step()
    for p in finite.pawns {
        check(p.pos.x.isFinite && p.vel.x.isFinite && p.spin.isFinite && p.integrity >= 0 && p.meter >= 0 && p.meter <= 1, "Values stay finite and in range")
    }
    if finite.isOver { break }
}
var tieSpin = open()
tieSpin[.player].spin = 0.7; tieSpin[.rival].spin = 0.7
tieSpin[.player].integrity = 0.9; tieSpin[.rival].integrity = 0.5
tieSpin.time = Physics.roundTime
tieSpin.step()
check(tieSpin.result?.winner == .player, "At time, equal spin goes to the sounder body")

// MARK: Arenas
for arena in Arena.allCases {
    for zone in arena.zones {
        check(zone.center.length + zone.radius < 1 - Physics.pawnRadius, "\(arena) zones sit inside the floor")
        check(!zone.contains(Battle.playerStart) && !zone.contains(Battle.rivalStart), "\(arena) spawns are clear")
    }
}
check(Arena.battleArenas.filter { $0.isUnlocked(wins: 0) } == [.emberColiseum], "One arena at first")
check(Arena.battleArenas.allSatisfy { $0.isUnlocked(wins: 9) }, "All arenas by nine wins")
for seed in UInt64(0)..<20 { check(Arena.pick(wins: 3, seed: seed).isUnlocked(wins: 3), "Picked arena is open") }
var hot = open(arena: .emberColiseum)
hot[.player].pos = Vec(x: 0.48, y: 0); hot[.player].vel = .zero
var cool = open(arena: .training)
cool[.player].pos = Vec(x: 0.48, y: 0); cool[.player].vel = .zero
hot.step(); cool.step()
check(0.8 - hot[.player].spin > (0.8 - cool[.player].spin) * 2, "Hot metal drains spin faster")
var ice = open(arena: .glacialRing)
ice[.player].vel = Vec(x: 0.5, y: 0); ice[.player].pos = Vec(x: -0.2, y: 0.3)
var floorB = open(arena: .training)
floorB[.player].vel = Vec(x: 0.5, y: 0); floorB[.player].pos = Vec(x: -0.2, y: 0.3)
for _ in 0..<30 { ice.step(); floorB.step() }
check(ice[.player].vel.length > floorB[.player].vel.length, "Ice keeps its speed")
var roots = open(arena: .ancientGrove)
let rootZone = Arena.ancientGrove.zones[0]
roots[.player].pos = rootZone.center; roots[.player].vel = Vec(x: 0.4, y: 0)
var plain = open(arena: .training)
plain[.player].pos = rootZone.center; plain[.player].vel = Vec(x: 0.4, y: 0)
for _ in 0..<5 { roots.step(); plain.step() }
check(roots[.player].vel.length < plain[.player].vel.length, "Roots brake")
check(!Arena.gateIsOpen(at: 0.5) && Arena.gateIsOpen(at: 3.0) && Arena.gateWarning(at: 2.2) > 0, "Star gates open on a visible cycle")

// MARK: Opponent
for level in Difficulty.allCases {
    var stuckRounds = 0
    var actions = 0
    for seed in UInt64(0)..<12 {
        var b = Battle(player: PawnBuild.preset(Beast.allCases[Int(seed) % 8]), rival: PawnBuild.preset(Beast.allCases[Int(seed + 3) % 8]), arena: Arena.battleArenas[Int(seed) % 6])
        b.autoSummon = [true, false]
        var brain = OpponentBrain(style: .rated(level), seed: seed)
        b.launch(.player, power: 0.8, angle: 0.1)
        b.launch(.rival, power: level.launchPower, angle: 0)
        var still = 0
        while !b.isOver && b.time < 40 {
            brain.think(&b)
            b.step()
            for e in b.drainEvents() {
                switch e {
                case .dash(.rival), .guardUp(.rival), .unleash(.rival, _): actions += 1
                default: break
                }
            }
            if b[.rival].vel.length < 0.01 && !b[.rival].isOut { still += 1 } else { still = 0 }
            if still > 180 { stuckRounds += 1; break }
        }
        check(b.isOver, "Rounds with a \(level) rival end")
    }
    check(stuckRounds == 0, "A \(level) rival never freezes")
    check(actions > 0, "A \(level) rival uses its actions")
}
var dummy = Battle(player: lion, rival: lion)
var passive = OpponentBrain(style: .passive, seed: 1)
dummy.launch(.player, power: 0.6, angle: 0); dummy.launch(.rival, power: 0.6, angle: 0)
var dummyActs = 0
for _ in 0..<600 { passive.think(&dummy); dummy.step(); dummyActs += dummy.drainEvents().filter { if case .dash(.rival) = $0 { return true }; if case .guardUp(.rival) = $0 { return true }; return false }.count }
check(dummyActs == 0 && dummy.steering[1] == .zero, "A training dummy never acts")

// MARK: Economy and profile
check(Economy.level(for: 0) == 1 && Economy.level(for: 149) == 1 && Economy.level(for: 150) == 2 && Economy.level(for: 450) == 3, "Levels follow the XP curve")
check(Economy.level(for: 10_000_000) == Economy.maxLevel, "Levels stop at the cap")
for l in 1..<Economy.maxLevel { check(Economy.xpFor(level: l + 1) > Economy.xpFor(level: l), "Each level costs more XP") }

func finished(_ winner: Side, ringOutTaken: Bool = false, clean: Bool = true, seed: UInt64 = 1, arena: Arena = .emberColiseum, rival: PawnBuild = .preset(.tideSerpent)) -> Match {
    var m = Match(player: .preset(.emberLion), rival: rival, difficulty: .rookie, seed: seed, arena: arena)
    let other: Side = winner == .player ? .rival : .player
    if !clean { m.record(RoundResult(winner: other, reason: ringOutTaken ? .ringOut : .spinOut)) }
    else if ringOutTaken { m.record(RoundResult(winner: .rival, reason: .ringOut)) }
    m.record(RoundResult(winner: winner, reason: .spinOut))
    m.record(RoundResult(winner: winner, reason: .ringOut))
    return m
}

var prof = Progress()
let win1 = finished(.player)
let r1 = prof.apply(MatchReport(match: win1, battleID: "a", mode: .quick), match: win1)
check(r1.coins == Economy.winCoins && r1.xp == Economy.winXP && prof.coins == Economy.winCoins && prof.wins == 1, "A win pays coins and XP")
check(r1.newAchievements.contains(.firstWin) && prof.achievements.contains(.firstWin), "The first win unlocks its achievement")
check(r1.newBeasts == [.tideSerpent], "A win still wakes beasts")
let again = prof.apply(MatchReport(match: win1, battleID: "a", mode: .quick), match: win1)
check(again.coins == 0 && again.xp == 0 && prof.wins == 1 && prof.coins == Economy.winCoins, "A reward is never paid twice")
let loss1 = finished(.rival)
let r2 = prof.apply(MatchReport(match: loss1, battleID: "b", mode: .quick), match: loss1)
check(r2.coins == Economy.lossCoins && r2.xp == Economy.lossXP && prof.losses == 1 && prof.streak == 0, "A loss still pays a little")
check(r2.newAchievements.isEmpty, "Achievements unlock once")
var levelling = Progress()
levelling.xp = 120
let lv = levelling.apply(MatchReport(match: win1, battleID: "lv", mode: .quick), match: win1)
check(lv.leveledUp && lv.levelBefore == 1 && lv.levelAfter == 2, "Crossing the threshold levels up")

// Trails
var shop = Progress()
check(!shop.buy(.gold) && shop.coins == 0 && !shop.ownedTrails.contains(.gold), "A trail you cannot afford stays in the shop")
shop.coins = 500
check(shop.buy(.gold) && shop.coins == 500 - TrailStyle.gold.cost && shop.trail == .gold, "Buying a trail spends coins and equips it")
check(!shop.buy(.gold) && shop.coins == 500 - TrailStyle.gold.cost, "A trail is bought once")
check(TrailStyle.beast.cost == 0 && Progress().ownedTrails.contains(.beast), "The beast trail is free")

// Saves keep the new fields and tolerate unknown values
var saved = Progress()
saved.xp = 777; saved.coins = 55; saved.campaignStars = ["c1e1": 2]; saved.achievements = [.firstWin]; saved.ownedTrails = [.beast, .frost]; saved.trail = .frost
saved.tournament = Tournament(player: .preset(.emberLion), wins: 0, seed: 4)
let back = Progress.decode(saved.encoded())
check(back.xp == 777 && back.coins == 55 && back.campaignStars["c1e1"] == 2 && back.achievements == [.firstWin] && back.trail == .frost, "Profile fields survive a save")
check(back.tournament == saved.tournament, "A tournament in progress survives a save")
let odd = #"{"wins":1,"achievements":["firstWin","fromTheFuture"],"trail":"plasma","ownedTrails":["frost","nope"],"coins":-5}"#
let oddBack = Progress.decode(odd.data(using: .utf8))
check(oddBack.wins == 1 && oddBack.achievements == [.firstWin] && oddBack.trail == .beast && oddBack.ownedTrails == [.beast, .frost] && oddBack.coins == 0, "Unknown or bad values in a save are skipped")

// MARK: Campaign
check(Campaign.encounters.count == 12 && (0..<Campaign.chapters).allSatisfy { Campaign.inChapter($0).count == 3 && Campaign.inChapter($0).last!.isBoss }, "Four chapters of three with a boss at the end")
check(Set(Campaign.encounters.map(\.id)).count == Campaign.encounters.count, "Encounter ids are unique")
check(Campaign.isUnlocked(Campaign.encounters[0], stars: [:]) && !Campaign.isUnlocked(Campaign.encounters[1], stars: [:]), "Only the first encounter is open at the start")
check(Campaign.isUnlocked(Campaign.encounters[1], stars: ["c1e1": 1]), "A star opens the next encounter")
for e in Campaign.encounters {
    check(e.arena != .training && Copy.table["enc_" + e.id] != nil && Copy.table["rule_" + e.id] != nil, "Encounter \(e.id) has a real arena, a name and a rule card")
}
check(Copy.table["chapter0"] != nil && Copy.table["chapter3"] != nil, "Chapters have names")

var camp = Progress()
let clean = finished(.player)
let cr = camp.apply(MatchReport(match: clean, battleID: "c1", mode: .campaign("c1e1")), match: clean)
check(cr.stars == 3 && cr.firstClear && camp.campaignStars["c1e1"] == 3 && cr.coins == Economy.winCoins + Economy.campaignClearCoins, "A clean campaign win earns three stars and the first-clear bonus")
let messy = finished(.player, ringOutTaken: true, clean: false)
let cr2 = camp.apply(MatchReport(match: messy, battleID: "c2", mode: .campaign("c1e1")), match: messy)
check(cr2.stars == 1 && !cr2.firstClear && camp.campaignStars["c1e1"] == 3, "Replays keep the best stars and pay no clear bonus again")
let boss = finished(.player)
let br = camp.apply(MatchReport(match: boss, battleID: "c3", mode: .campaign("c1b")), match: boss)
check(br.coins == Economy.winCoins + Economy.bossClearCoins, "A boss pays more on its first clear")
let lostCamp = finished(.rival)
let lr = camp.apply(MatchReport(match: lostCamp, battleID: "c4", mode: .campaign("c1e2")), match: lostCamp)
check(lr.stars == 0 && camp.campaignStars["c1e2"] == 0, "A lost encounter earns no star")
var all = Progress()
for e in Campaign.encounters { all.campaignStars[e.id] = 1 }
all.refreshAchievements()
check(all.achievements.contains(.campaign) && Campaign.next(all.campaignStars) == nil, "Winning every encounter completes the campaign")

// MARK: Tournament
let t0 = Tournament(player: .preset(.emberLion), wins: 0, seed: 11)
check(Set(t0.entrants.map(\.build.core)).count == 8, "Every tournament pawn has a different beast")
check(t0.entrants.count == 8 && t0.bouts.count == 4 && t0.playerRival != nil && !t0.isOver, "Eight pawns, four quarter-finals")
check(t0 == Tournament(player: .preset(.emberLion), wins: 0, seed: 11), "The same seed builds the same bracket")
check(t0.arenas.allSatisfy { $0.isUnlocked(wins: 0) && $0 != .training }, "Tournament arenas are open ones")
var tw = t0
tw.advance(playerWon: true)
check(tw.stage == 1 && tw.bouts.count == 2 && tw.stages[1].contains(0), "Winning moves the player to the semi-finals")
var twCopy = t0
twCopy.advance(playerWon: true)
check(tw == twCopy, "Simulated bouts are deterministic")
tw.advance(playerWon: true)
check(tw.isFinal && tw.bouts.count == 1, "Then to the final")
tw.advance(playerWon: true)
check(tw.isOver && tw.playerWon && tw.champion == 0, "Winning the final crowns the player")
var tl = t0
tl.advance(playerWon: false)
check(tl.isOver && !tl.playerWon && tl.champion != nil && tl.champion != 0 && tl.playerRival == nil, "Losing ends the run and the rest is played out")
var tPay = Progress()
let finalWin = finished(.player)
let tr = tPay.apply(MatchReport(match: finalWin, battleID: "t1", mode: .tournament(isFinal: true)), match: finalWin)
check(tr.coins == Economy.winCoins + Economy.tournamentCoins && tPay.tournamentsWon == 1 && tr.newAchievements.contains(.tournament), "Winning the final pays the tournament prize")

// Simulated matches always end with plausible numbers
for seed in 0..<12 {
    let a = PawnBuild.preset(Beast.allCases[seed % 8]), b = PawnBuild.preset(Beast.allCases[(seed + 3) % 8])
    let m = Match.simulate(a, b, level: Difficulty.allCases[seed % 3], seed: UInt64(seed), arena: Arena.battleArenas[seed % 6])
    check(m.isOver && m.rounds.count >= 2, "Simulated match \(seed) ends")
}
for a in Achievement.allCases { check(Copy.table["ach_" + a.rawValue] != nil && Copy.table["achd_" + a.rawValue] != nil, "Achievement \(a.rawValue) has text") }
for t in TrailStyle.allCases { check(Copy.table["trail_" + t.rawValue] != nil, "Trail \(t.rawValue) has a name") }

// MARK: Draws and the tiebreak
func drawRound() -> RoundResult { RoundResult(winner: nil, reason: .timeUp) }
var dm = Match(player: .preset(.emberLion), rival: .preset(.stoneRam), difficulty: .rookie, seed: 2, arena: .training)
dm.record(drawRound())
check(!dm.isOver && !dm.isTiebreak && dm.nextRoundTime == Physics.roundTime, "One draw changes nothing")
dm.record(drawRound())
check(!dm.isOver && dm.isTiebreak && dm.nextRoundTime == Physics.tiebreakTime, "Two draws in a row bring the tiebreak")
dm.record(drawRound())
check(dm.isOver && dm.isDrawn && dm.winner == nil, "A drawn tiebreak draws the match")
var leadDraw = Match(player: .preset(.emberLion), rival: .preset(.stoneRam), difficulty: .rookie, seed: 2, arena: .training)
leadDraw.record(RoundResult(winner: .player, reason: .spinOut)); leadDraw.record(drawRound()); leadDraw.record(drawRound())
check(leadDraw.winner == .player && !leadDraw.isDrawn, "A leadDraw after three rounds still wins")
var sudden = Match(player: .preset(.emberLion), rival: .preset(.stoneRam), difficulty: .rookie, seed: 2, arena: .training)
sudden.record(drawRound()); sudden.record(RoundResult(winner: .player, reason: .spinOut)); sudden.record(RoundResult(winner: .rival, reason: .spinOut))
check(!sudden.isOver && !sudden.isTiebreak, "Level after three rounds goes to sudden death")
sudden.record(drawRound()); sudden.record(drawRound())
check(sudden.isTiebreak, "Draws in sudden death also bring the tiebreak")
sudden.record(RoundResult(winner: .rival, reason: .ringOut))
check(sudden.winner == .rival, "The tiebreak decides the match")
var drawPay = Progress()
drawPay.streak = 2
let dr = drawPay.apply(MatchReport(match: dm, battleID: "d1", mode: .quick), match: dm)
check(dr.coins == Economy.drawCoins && dr.xp == Economy.drawXP && drawPay.draws == 1 && drawPay.streak == 2 && drawPay.wins == 0 && drawPay.losses == 0, "A drawn match pays the draw reward and keeps the streak")
check(drawPay.apply(MatchReport(match: dm, battleID: "d1", mode: .quick), match: dm).coins == 0, "A draw is paid once too")
let drawCamp = drawPay.apply(MatchReport(match: dm, battleID: "d2", mode: .campaign("c1e1")), match: dm)
check(drawCamp.stars == 0 && (drawPay.campaignStars["c1e1"] ?? 0) == 0, "A drawn encounter earns no star")
var unfinished = Match(player: .preset(.emberLion), rival: .preset(.stoneRam), difficulty: .rookie, seed: 2, arena: .training)
unfinished.record(drawRound())
check(drawPay.apply(MatchReport(match: unfinished, battleID: "u", mode: .quick), match: unfinished).coins == 0, "An unfinished match pays nothing")
var shortRound = Battle(player: lion, rival: lion)
shortRound.timeLimit = Physics.tiebreakTime
shortRound.launch(.player, power: 1, angle: 0); shortRound.launch(.rival, power: 1, angle: 0)
shortRound.time = Physics.tiebreakTime
shortRound.step()
check(shortRound.isOver && shortRound.time < Physics.roundTime, "The tiebreak clock is shorter")

// MARK: Daily challenge
var lisbon = Calendar(identifier: .gregorian)
lisbon.timeZone = TimeZone(identifier: "Europe/Lisbon")!
var tokyo = Calendar(identifier: .gregorian)
tokyo.timeZone = TimeZone(identifier: "Asia/Tokyo")!
let lateLisbon = lisbon.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 23, minute: 59))!
let earlyLisbon = lisbon.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 0, minute: 1))!
check(DailyChallenge.day(for: earlyLisbon, calendar: lisbon) == DailyChallenge.day(for: lateLisbon, calendar: lisbon) + 1, "The daily challenge turns over at local midnight")
let tokyoNoon = tokyo.date(from: DateComponents(year: 2026, month: 12, day: 9, hour: 12))!
check(DailyChallenge.day(for: tokyoNoon, calendar: tokyo) == DailyChallenge.day(for: lateLisbon, calendar: lisbon), "The same calendar date is the same challenge in every time zone")
check(DailyChallenge.forDay(20_431) == DailyChallenge.forDay(20_431), "A day always brings the same challenge")
var dailyCores = Set<Beast>(), dailyArenas = Set<Arena>(), dailyLevels = Set<Difficulty>()
for day in 20_000..<20_400 {
    let d = DailyChallenge.forDay(day)
    dailyCores.insert(d.rival.core); dailyArenas.insert(d.arena); dailyLevels.insert(d.difficulty)
    check(d.arena != .training && d.rival != PawnBuild.preset(d.rival.core) && d.difficulty != .rookie, "Daily \(day) is a real arena, a mixed build and at least rival level")
}
check(dailyCores.count == Beast.allCases.count && dailyArenas.count == Arena.battleArenas.count && dailyLevels == [.rival, .champion], "Every beast, arena and level comes up over the year")
check(DailyChallenge.forDay(20_430) != DailyChallenge.forDay(20_431), "Consecutive days differ")

var dailyPay = Progress()
let dailyWin = finished(.player)
let dw = dailyPay.apply(MatchReport(match: dailyWin, battleID: "dy1", mode: .daily(day: 100)), match: dailyWin)
check(dw.dailyBonus && dw.coins == Economy.winCoins + Economy.dailyCoins && dw.xp == Economy.winXP + Economy.dailyXP, "The day's first daily win pays the bonus")
check(dailyPay.dailyDone(100) && !dailyPay.dailyDone(101) && dailyPay.dailyStreak == 1 && dailyPay.dailyWins == 1, "The daily win is recorded")
let dw2 = dailyPay.apply(MatchReport(match: dailyWin, battleID: "dy2", mode: .daily(day: 100)), match: dailyWin)
check(!dw2.dailyBonus && dw2.coins == Economy.winCoins && dailyPay.dailyWins == 1, "A second win on the same day pays only the normal win")
let dailyLoss = finished(.rival)
let dl = dailyPay.apply(MatchReport(match: dailyLoss, battleID: "dy3", mode: .daily(day: 101)), match: dailyLoss)
check(!dl.dailyBonus && !dailyPay.dailyDone(101) && dailyPay.dailyStreak == 1, "A daily loss pays no bonus and leaves the streak alone")
_ = dailyPay.apply(MatchReport(match: dailyWin, battleID: "dy4", mode: .daily(day: 101)), match: dailyWin)
check(dailyPay.dailyStreak == 2 && !dailyPay.achievements.contains(.dailyStreak), "The next day extends the streak")
let dw5 = dailyPay.apply(MatchReport(match: dailyWin, battleID: "dy5", mode: .daily(day: 102)), match: dailyWin)
check(dailyPay.dailyStreak == 3 && dw5.newAchievements.contains(.dailyStreak), "Three days in a row unlock Ritual")
check(dailyPay.currentDailyStreak(today: 102) == 3 && dailyPay.currentDailyStreak(today: 103) == 3 && dailyPay.currentDailyStreak(today: 104) == 0, "The streak lapses after a missed day")
_ = dailyPay.apply(MatchReport(match: dailyWin, battleID: "dy6", mode: .daily(day: 105)), match: dailyWin)
check(dailyPay.dailyStreak == 1 && dailyPay.achievements.contains(.dailyStreak), "A gap restarts the streak; the achievement stays")
let oldDaily = dailyPay.apply(MatchReport(match: dailyWin, battleID: "dy7", mode: .daily(day: 103)), match: dailyWin)
check(!oldDaily.dailyBonus && dailyPay.dailyDay == 105, "An older day cannot be paid after a newer one")
let reloadedDaily = Progress.decode(dailyPay.encoded())
check(reloadedDaily.dailyDay == 105 && reloadedDaily.dailyStreak == 1 && reloadedDaily.dailyWins == dailyPay.dailyWins, "The daily state survives a reload")
check(Progress.decode(Data("{\"wins\":3}".utf8)).dailyDay == nil, "An old save has no daily state")
check(Copy.table["ach_dailyStreak"] != nil && Copy.table["achd_dailyStreak"] != nil, "Ritual has a name and a description")

// MARK: Perfect launch
var bandCentres = Set<Int>()
for seed in [UInt64(3), 42, 999, 123_456] {
    for round in 0..<6 {
        let band = Battle.perfectBand(seed: seed, round: round)
        check(abs(band.upperBound - band.lowerBound - Physics.perfectWidth) < 1e-9 && band.lowerBound >= 0.66 && band.upperBound <= 0.99 && band.lowerBound > Physics.minimumLaunch, "Perfect band \(seed)/\(round) sits in the upper part of the meter")
        check(band == Battle.perfectBand(seed: seed, round: round), "The same seed and round give the same band")
        bandCentres.insert(Int((band.lowerBound * 100).rounded()))
    }
}
check(bandCentres.count > 8, "The perfect band moves between rounds and matches")
var normalShot = Battle(player: lion, rival: lion)
var perfectShot = Battle(player: lion, rival: lion)
normalShot.launch(.player, power: 0.8, angle: 0)
perfectShot.launch(.player, power: 0.8, angle: 0, perfect: true)
check(abs(perfectShot[.player].spin - normalShot[.player].spin - Physics.perfectSpin) < 1e-9 && perfectShot[.player].vel == normalShot[.player].vel, "A perfect launch adds spin, not speed")
check(abs(perfectShot[.player].meter - normalShot[.player].meter - Physics.perfectCharge) < 1e-9, "A perfect launch charges the beast")
check(perfectShot[.player].spin <= Physics.maxSpin, "A perfect launch stays under the spin cap")
var fullMeter = Battle(player: lion, rival: lion)
fullMeter[.player].meter = 0.9
fullMeter.launch(.player, power: 1, angle: 0, perfect: true)
check(fullMeter[.player].meter == 1, "The beast meter never overfills")
var perfectCount: [Difficulty: Int] = [:]
for level in Difficulty.allCases {
    for seed in 0..<400 {
        let m = Match(player: lion, rival: lion, difficulty: level, seed: UInt64(seed), arena: .emberColiseum)
        if m.rivalLaunch(round: 0).perfect { perfectCount[level, default: 0] += 1 }
    }
}
check((perfectCount[.rookie] ?? 0) == 0, "A rookie never launches perfectly")
check((60...140).contains(perfectCount[.rival] ?? 0) && (150...250).contains(perfectCount[.champion] ?? 0), "Rivals hit perfect launches about a quarter and champions about half of the time")
var perfectRounds = 0, perfectEnded = 0
for seed in 0..<40 {
    var b = Battle(player: PawnBuild.preset(Beast.allCases[seed % 8]), rival: PawnBuild.preset(Beast.allCases[(seed + 3) % 8]))
    b.launch(.player, power: 0.85, angle: 0.1, perfect: true)
    b.launch(.rival, power: 0.85, angle: -0.1, perfect: seed % 2 == 0)
    var steps = 0
    while !b.isOver && steps < 3000 { b.step(); steps += 1 }
    perfectRounds += 1
    if b.isOver { perfectEnded += 1 }
}
check(perfectEnded == perfectRounds, "Rounds with perfect launches still end")

var perfectMatch = finished(.player)
perfectMatch.perfects = 2
var perfectProfile = Progress()
_ = perfectProfile.apply(MatchReport(match: perfectMatch, battleID: "pf", mode: .quick), match: perfectMatch)
check(perfectProfile.perfectLaunches == 2 && Progress.decode(perfectProfile.encoded()).perfectLaunches == 2, "Perfect launches are counted in the profile and saved")
check(Copy.table["perfect"] != nil && Copy.table["smash"] != nil && Copy.table["blocked"] != nil, "Callouts have words in both languages")

// MARK: Counter dash
var counterBattle = Battle(player: lion, rival: PawnBuild.preset(.stoneRam))
counterBattle.autoSummon = [false, false]
counterBattle.launch(.player, power: 0.8, angle: 0); counterBattle.launch(.rival, power: 0.8, angle: 0)
check(!counterBattle[.player].canCounter, "No counter before a guarded hit")
counterBattle[.player].counterTimer = Physics.counterWindow
counterBattle[.player].dashCooldown = Physics.dashCooldown
let spinBeforeCounter = counterBattle[.player].spin
let velBeforeCounter = counterBattle[.player].vel
check(counterBattle[.player].canDash, "A counter ignores the dash cooldown")
check(counterBattle.dash(.player, toward: Vec(x: 1, y: 0)), "The counter dash goes off")
check(counterBattle[.player].spin == spinBeforeCounter, "A counter costs no spin")
check(abs((counterBattle[.player].vel - velBeforeCounter).length - Physics.dashSpeed * Physics.counterBoost) < 1e-9, "A counter is stronger than a dash")
check(counterBattle[.player].counterTimer == 0 && !counterBattle[.player].canDash, "A counter is used once and then the cooldown applies")
let counterEvents = counterBattle.drainEvents()
check(counterEvents.contains(.counter(side: .player)) && counterEvents.contains(.dash(side: .player)), "A counter reports itself")
var plainDash = Battle(player: lion, rival: lion)
plainDash.launch(.player, power: 0.8, angle: 0); plainDash.launch(.rival, power: 0.8, angle: 0)
let plainSpin = plainDash[.player].spin
_ = plainDash.dash(.player)
check(abs(plainDash[.player].spin - (plainSpin - Physics.dashCost)) < 1e-9 && !plainDash.drainEvents().contains(.counter(side: .player)), "A normal dash still costs spin and is no counter")
var windowBattle = Battle(player: lion, rival: lion)
windowBattle.launch(.player, power: 0.8, angle: 0); windowBattle.launch(.rival, power: 0.8, angle: 0)
windowBattle[.player].counterTimer = 0.05
for _ in 0..<6 { windowBattle.step() }
check(!windowBattle[.player].canCounter, "The counter window closes")
// A guarded clash opens the window for the guard, not for the attacker.
var guardedClash = Battle(player: lion, rival: lion)
guardedClash.autoSummon = [false, false]
guardedClash[.player].pos = Vec(x: 0, y: 0.07); guardedClash[.player].spin = 1
guardedClash[.rival].pos = Vec(x: 0, y: -0.07); guardedClash[.rival].spin = 1
guardedClash[.player].vel = Vec(x: 0, y: -0.8); guardedClash[.rival].vel = Vec(x: 0, y: 0.8)
_ = guardedClash.raiseGuard(.player)
var sawBlock = false
for _ in 0..<20 where !sawBlock { guardedClash.step(); sawBlock = guardedClash.drainEvents().contains(.blocked(side: .player)) }
check(sawBlock && guardedClash[.player].canCounter && !guardedClash[.rival].canCounter, "A guarded hit opens the counter for the guard only")
var counteredByAI = 0
for seed in 0..<60 {
    var b = Battle(player: lion, rival: PawnBuild.preset(Beast.allCases[seed % 8]))
    b.autoSummon = [false, false]
    b.launch(.player, power: 0.9, angle: 0.05); b.launch(.rival, power: 0.9, angle: -0.05)
    var brain = OpponentBrain(style: .rated(.champion), seed: UInt64(seed))
    var steps = 0
    while !b.isOver && steps < 3000 { brain.think(&b); b.step(); steps += 1
        if b.drainEvents().contains(.counter(side: .rival)) { counteredByAI += 1 } }
}
check(counteredByAI > 0, "A champion rival uses the counter")
var counterProfile = Progress()
var counterMatch = finished(.player)
counterMatch.counters = 1
let counterReward = counterProfile.apply(MatchReport(match: counterMatch, battleID: "ctr", mode: .quick), match: counterMatch)
check(counterProfile.counters == 1 && counterReward.newAchievements.contains(.counterStrike) && Progress.decode(counterProfile.encoded()).counters == 1, "Counters are counted, saved and unlock Quick Reply")

for (key, pair) in Copy.table {
    let marks = ["%d", "%@", "%.1f"]
    for mark in marks {
        check(pair.pt.components(separatedBy: mark).count == pair.en.components(separatedBy: mark).count, "\(key) has the same \(mark) placeholders in both languages")
    }
}

// A quick battle never puts the player's own beast on the other side, at any level or seed.
for difficulty in Difficulty.allCases {
    for mine in Beast.allCases {
        for wins in [0, 3, 20] {
            for seed in UInt64(0)..<40 {
                let match = Match(player: .preset(mine), difficulty: difficulty, wins: wins, seed: seed)
                check(match.rival.core != mine, "\(difficulty) rival differs from \(mine) (wins \(wins), seed \(seed))")
            }
        }
    }
}
check(Match.rivalBeast(difficulty: .champion, wins: 0, seed: 1, avoiding: .stoneRam) != .stoneRam, "A one-beast champion pool falls back to another beast")
check(Match.rivalBeast(difficulty: .rookie, wins: 0, seed: 7) == Match.rivalBeast(difficulty: .rookie, wins: 0, seed: 7), "The rival is still picked from the seed")

print("All \(checks) checks passed.")
