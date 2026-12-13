import SwiftUI

/// Runs the battle engine at a fixed 1/60 s step and draws it with interpolation.
/// It is a reference type so the per-frame work never invalidates SwiftUI views.
final class ArenaDirector {
    var battle: Battle
    var running = false
    /// Paused by the player or by the app leaving the foreground: nothing advances.
    var paused = false {
        // The canvas stops while paused: start the clock again on resume, so the fight does not jump ahead.
        didSet { if oldValue && !paused { lastDate = nil } }
    }
    var brain: OpponentBrain?
    /// Pieces of a pawn that broke apart.
    private(set) var shards: [Shard] = []

    struct Shard {
        var pos: Vec
        var vel: Vec
        var angle: Double
        var spin: Double
        var life: Double
        var color: UInt32
    }
    var onEvents: (([BattleEvent]) -> Void)?

    /// A word that rises from a spot on the floor and fades: Perfect, Smash, Blocked.
    struct Callout {
        var key: String
        var pos: Vec
        /// When set, the word rides above that pawn instead of staying on its spot.
        var side: Side?
        var age: Double
        var color: UInt32
    }
    private(set) var callouts: [Callout] = []
    /// A white burst where the hardest hits land.
    private(set) var flash: (pos: Vec, life: Double)?
    /// A few frames of stillness on a heavy hit, so it lands with weight.
    private var hitStop = 0.0
    /// The decisive moment of a round: the camera leans in and a ringed-out pawn drops off the rim.
    struct Finisher {
        var side: Side
        var from: Vec
        var outward: Vec
        var ringOut: Bool
        var age: Double
    }
    private(set) var finisher: Finisher?

    /// 0 to 1 and back: how far the camera leans in on the finisher.
    var finisherZoom: Double {
        guard let f = finisher, !reduceMotion else { return 0 }
        let a = f.age
        if a < 0.35 { let x = a / 0.35; return 1 - pow(1 - x, 3) }
        if a < 1.05 { return 1 }
        if a < 1.45 { let x = (a - 1.05) / 0.4; return 1 - x * x * (3 - 2 * x) }
        return 0
    }

    /// Clashes above this strength (about the top tenth) freeze, flash and shout.
    static let smashStrength = 3.5

    private var previous: [Vec]
    private var lastDate: Date?
    private var accumulator = 0.0
    private(set) var trails: [[Vec]] = [[], []]
    private(set) var sparks: [Spark] = []
    private(set) var shocks: [Shock] = []
    private(set) var eruptions: [Eruption] = []
    private(set) var shake = 0.0
    private(set) var clock = 0.0
    /// Visual spin of each pawn while it waits on the launcher.
    var windUp: [Double] = [0.15, 0.4]
    let reduceMotion: Bool

    struct Spark {
        var pos: Vec
        var vel: Vec
        var life: Double
        var color: UInt32
    }

    struct Shock {
        var pos: Vec
        var age: Double
        var color: UInt32
        var strength: Double
    }

    struct Eruption {
        var side: Side
        var beast: Beast
        var age: Double
        var duration: Double
    }

    init(battle: Battle, reduceMotion: Bool) {
        self.battle = battle
        self.reduceMotion = reduceMotion
        previous = battle.pawns.map(\.pos)
    }

    func reset(_ battle: Battle) {
        self.battle = battle
        shards.removeAll()
        previous = battle.pawns.map(\.pos)
        trails = [[], []]
        sparks.removeAll()
        shocks.removeAll()
        eruptions.removeAll()
        accumulator = 0
        lastDate = nil
        windUp = [0.15, 0.4]
        shake = 0
        callouts.removeAll()
        flash = nil
        hitStop = 0
        finisher = nil
    }

    func callout(_ key: String, at pos: Vec, color: UInt32) {
        callouts.append(Callout(key: key, pos: pos, side: nil, age: 0, color: color))
    }

    func callout(_ key: String, over side: Side, color: UInt32) {
        callouts.append(Callout(key: key, pos: battle[side].pos, side: side, age: 0, color: color))
    }

    /// Advances the simulation to `date`. Returns the interpolation factor.
    func advance(to date: Date) -> Double {
        defer { lastDate = date }
        guard let last = lastDate else { return 1 }
        var frame = min(0.1, max(0, date.timeIntervalSince(last)))
        if paused { frame = 0 }
        clock += frame
        updateEffects(frame)
        if !running && !battle.isOver {
            // Before the launch the pawns wind up on their spot.
            for i in 0..<2 {
                battle.pawns[i].angle += battle.pawns[i].direction * windUp[i] * Physics.visualTurn * frame
            }
            previous = battle.pawns.map(\.pos)
            return 1
        }
        guard running, !battle.isOver else { return 1 }
        if hitStop > 0 {
            hitStop -= frame
            return accumulator / Physics.dt
        }
        accumulator += frame
        var events: [BattleEvent] = []
        while accumulator >= Physics.dt {
            previous = battle.pawns.map(\.pos)
            brain?.think(&battle)
            battle.step()
            accumulator -= Physics.dt
            for i in 0..<2 {
                trails[i].append(battle.pawns[i].pos)
                if trails[i].count > 16 { trails[i].removeFirst() }
            }
            let fresh = battle.drainEvents()
            fresh.forEach(spawn)
            events += fresh
            if battle.isOver { break }
        }
        if !events.isEmpty { onEvents?(events) }
        return accumulator / Physics.dt
    }

    func position(_ i: Int, _ alpha: Double) -> Vec {
        previous[i].lerp(to: battle.pawns[i].pos, min(1, alpha))
    }

    private func spawn(_ event: BattleEvent) {
        switch event {
        case .clash(let point, let strength):
            let colors = battle.pawns.map { $0.build.ring.beast.colorHex } + [0xF6BD58, 0xFFFFFF]
            let count = Int(8 + min(18, strength * 10))
            for k in 0..<count {
                let a = Double(k) / Double(count) * 2 * .pi + Double.random(in: -0.3...0.3)
                let speed = Double.random(in: 0.5...1.6) * (0.6 + min(1.5, strength))
                sparks.append(Spark(pos: point, vel: Vec(x: cos(a), y: sin(a)) * speed, life: Double.random(in: 0.25...0.55), color: colors[k % colors.count]))
            }
            shocks.append(Shock(pos: point, age: 0, color: 0xF6BD58, strength: min(1.5, strength)))
            if !reduceMotion { shake = max(shake, min(1, strength * 0.45)) }
            if strength >= ArenaDirector.smashStrength {
                callout("smash", at: point, color: 0xFFC04A)
                if !reduceMotion {
                    hitStop = 0.075
                    flash = (point, 0.22)
                }
            }
        case .wall(_, let point, let strength):
            guard strength > 0.15 else { return }
            for k in 0..<Int(4 + strength * 8) {
                let inward = point * -1
                let a = atan2(inward.y, inward.x) + Double.random(in: -0.9...0.9)
                sparks.append(Spark(pos: point * 0.92, vel: Vec(x: cos(a), y: sin(a)) * Double.random(in: 0.3...1.0), life: 0.3, color: k % 2 == 0 ? 0xE4B15A : 0xFFFFFF))
            }
            if !reduceMotion { shake = max(shake, min(0.6, strength * 0.3)) }
        case .unleash(let side, let beast):
            let duration = Physics.eruptionTime(reduceMotion: reduceMotion)
            eruptions.append(Eruption(side: side, beast: beast, age: 0, duration: duration))
            shocks.append(Shock(pos: battle[side].pos, age: 0, color: beast.colorHex, strength: 1.6))
            if !reduceMotion { shake = 1 }
        case .pulse(let side):
            shocks.append(Shock(pos: battle[side].pos, age: 0, color: Beast.cinderFox.colorHex, strength: 0.6))
        case .dash(let side):
            let p = battle[side]
            for k in 0..<8 {
                let a = atan2(-p.vel.y, -p.vel.x) + Double(k - 4) * 0.12
                sparks.append(Spark(pos: p.pos, vel: Vec(x: cos(a), y: sin(a)) * Double.random(in: 0.4...0.9), life: 0.3, color: p.build.core.colorHex))
            }
        case .blocked(let side):
            callout("blocked", over: side, color: 0xE4B15A)
        case .counter(let side):
            let p = battle[side]
            callout("counter", over: side, color: side == .player ? 0xE66A24 : 0xB9C6D6)
            shocks.append(Shock(pos: p.pos, age: 0, color: 0xE66A24, strength: 1.1))
            for k in 0..<14 {
                let a = atan2(-p.vel.y, -p.vel.x) + Double(k - 7) * 0.09
                sparks.append(Spark(pos: p.pos, vel: Vec(x: cos(a), y: sin(a)) * Double.random(in: 0.6...1.3), life: 0.4, color: k % 2 == 0 ? 0xFFC04A : p.build.core.colorHex))
            }
        case .guardUp:
            break
        case .roundOver(let result):
            if let winner = result.winner, result.reason == .ringOut || result.reason == .breakOut {
                let loser = battle[winner.other]
                let n = loser.pos.normalized
                finisher = Finisher(side: winner.other, from: loser.pos, outward: n == .zero ? Vec(x: 0, y: 1) : n, ringOut: result.reason == .ringOut, age: 0)
                if result.reason == .ringOut {
                    for k in 0..<16 {
                        let a = atan2(n.y, n.x) + Double.random(in: -1.2...1.2)
                        sparks.append(Spark(pos: loser.pos, vel: Vec(x: cos(a), y: sin(a)) * Double.random(in: 0.3...1.1), life: Double.random(in: 0.4...0.8), color: k % 3 == 0 ? 0xFFFFFF : loser.build.core.colorHex))
                    }
                    shocks.append(Shock(pos: loser.pos, age: 0, color: loser.build.core.colorHex, strength: 1.3))
                }
            }
            guard result.reason == .breakOut, let winner = result.winner else { break }
            let loser = battle[winner.other]
            for k in 0..<10 {
                let a = Double(k) / 10 * 2 * .pi
                shards.append(Shard(pos: loser.pos, vel: Vec(x: cos(a), y: sin(a)) * Double.random(in: 0.3...0.8),
                                    angle: a, spin: Double.random(in: -12...12), life: 1.4,
                                    color: k % 3 == 0 ? 0xE4B15A : loser.build.ring.beast.colorHex))
            }
            if !reduceMotion { shake = 1 }
        }
    }

    private func updateEffects(_ realDt: Double) {
        // While the camera leans in, the sparks and shards drift in slow motion.
        if var f = finisher {
            f.age = min(3, f.age + realDt)
            finisher = f
        }
        let dt = finisherZoom > 0.5 ? realDt * 0.35 : realDt
        for i in sparks.indices {
            sparks[i].pos += sparks[i].vel * dt
            sparks[i].vel *= exp(-3.5 * dt)
            sparks[i].life -= dt
        }
        sparks.removeAll { $0.life <= 0 }
        for i in shocks.indices { shocks[i].age += dt }
        shocks.removeAll { $0.age > 0.5 }
        for i in shards.indices {
            shards[i].pos += shards[i].vel * dt
            shards[i].vel *= exp(-2.2 * dt)
            shards[i].angle += shards[i].spin * dt
            shards[i].life -= dt
        }
        shards.removeAll { $0.life <= 0 }
        for i in callouts.indices { callouts[i].age += dt }
        callouts.removeAll { $0.age > 0.9 }
        if let f = flash { flash = f.life - dt > 0 ? (f.pos, f.life - dt) : nil }
        for i in eruptions.indices { eruptions[i].age += dt }
        eruptions.removeAll { $0.age > $0.duration + 0.25 }
        // The stadium settles in 0.18 s.
        shake = max(0, shake - dt / 0.18)
    }
}

/// The stadium, seen from above with a soft perspective, with two pawns, trails, sparks and beasts.
struct ArenaCanvas: View {
    let director: ArenaDirector
    var lang: Lang
    var paused = false
    /// The player's trail colour, bought in the profile. Cosmetic only.
    var playerTrail: TrailStyle = .beast
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        GeometryReader { proxy in
            let bleed = min(proxy.size.width, proxy.size.height) * ArenaCanvas.bleed
            TimelineView(.animation(paused: paused)) { timeline in
                Canvas { context, size in
                    let alpha = director.advance(to: timeline.date)
                    draw(context, size: size, inset: bleed, alpha: alpha)
                }
            }
            // The canvas reaches past its frame, so the finisher's zoom and the shake are never cut off.
            .padding(-bleed)
            .allowsHitTesting(false)
        }
    }

    static let bleed: CGFloat = 0.12

    private func draw(_ context: GraphicsContext, size: CGSize, inset: CGFloat, alpha: Double) {
        let dark = scheme == .dark
        var g = context
        if director.shake > 0 {
            let amount = CGFloat(director.shake) * 7
            let t = director.clock * 90
            g.translateBy(x: CGFloat(sin(t)) * amount, y: CGFloat(cos(t * 1.3)) * amount)
        }
        let side = min(size.width, size.height) - inset * 2
        let geo = Art.StadiumGeometry(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: side / 2 * 0.97)
        let zoom = director.finisherZoom
        if zoom > 0, let f = director.finisher {
            // Lean towards the decisive spot, but keep the whole rim in view.
            let focus = geo.point(f.from * 0.6)
            let scale = 1 + 0.2 * CGFloat(zoom)
            g.translateBy(x: focus.x, y: focus.y)
            g.scaleBy(x: scale, y: scale)
            g.translateBy(x: -focus.x, y: -focus.y)
        }
        let erupting = director.eruptions.isEmpty ? 0 : 1.0
        Art.drawStadium(g, geo, dark: dark, pulse: erupting, arena: director.battle.arena, time: director.battle.time)

        let battle = director.battle
        let r = geo.pawnRadius * 1.25

        // Trails in the beast colour, fading out.
        for i in 0..<2 where !battle.pawns[i].isOut || battle.isOver {
            let trail = director.trails[i]
            guard trail.count > 2 else { continue }
            let custom = i == 0 ? playerTrail.colors : nil
            for k in 1..<trail.count {
                let hex = custom.map { $0[min($0.count - 1, k * $0.count / trail.count)] } ?? battle.pawns[i].build.core.colorHex
                var seg = Path()
                seg.move(to: geo.point(trail[k - 1]))
                seg.addLine(to: geo.point(trail[k]))
                let f = Double(k) / Double(trail.count)
                g.stroke(seg, with: .color(Color(hex: hex).opacity(0.5 * f)), style: StrokeStyle(lineWidth: r * CGFloat(0.3 + f * 0.9), lineCap: .round))
            }
        }

        // Shock rings.
        for shock in director.shocks {
            let p = shock.age / 0.5
            let rr = r * CGFloat(1 + p * 4 * shock.strength)
            let c = geo.point(shock.pos)
            g.stroke(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr * geo.squash, width: rr * 2, height: rr * 2 * geo.squash)),
                     with: .color(Color(hex: shock.color).opacity(0.8 * (1 - p))), lineWidth: 2.5 * CGFloat(1 - p) + 0.5)
        }

        // On the floor under each pawn: a glow that grows with spin, and a ring that marks yours.
        for i in 0..<2 {
            let pawn = battle.pawns[i]
            guard !pawn.isOut else { continue }
            let c = geo.point(director.position(i, alpha))
            let spin = director.running ? min(1, max(0, pawn.spin)) : director.windUp[i]
            let glow = r * CGFloat(1.5 + spin * 0.5)
            g.fill(Path(ellipseIn: CGRect(x: c.x - glow, y: c.y - glow * geo.squash, width: glow * 2, height: glow * 2 * geo.squash)),
                   with: .radialGradient(Gradient(colors: [Color(hex: pawn.build.core.colorHex).opacity(0.28 * spin), .clear]),
                                         center: c, startRadius: 0, endRadius: glow))
            let ring = r * 1.32
            let marker = Path(ellipseIn: CGRect(x: c.x - ring, y: c.y - ring * geo.squash + r * 0.18, width: ring * 2, height: ring * 2 * geo.squash))
            if i == 0 {
                let low = director.running && pawn.spin < 0.3
                let beat = low && !director.reduceMotion ? 0.5 + 0.5 * sin(director.clock * 14) : 1
                g.stroke(marker, with: .color((low ? Color(hex: 0xE5484D) : Color.ember).opacity(0.75 * beat)), lineWidth: low ? 2.5 : 1.8)
            } else {
                g.stroke(marker, with: .color((dark ? Color.white : Color.black).opacity(0.18)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 4]))
            }
        }

        // Pawns: the one nearer the bottom is drawn last.
        let order = [0, 1].sorted { director.position($0, alpha).y < director.position($1, alpha).y }
        for i in order {
            let pawn = battle.pawns[i]
            var pos = director.position(i, alpha)
            var pg = g
            var drawRadius = r
            if pawn.ringedOut {
                if let f = director.finisher, f.side.rawValue == i, f.ringOut {
                    // Over the rim and down: it slides out, shrinks as it falls and fades.
                    let t = min(1, f.age / 0.9)
                    let ease = 1 - pow(1 - t, 2)
                    pos = f.from + f.outward * (0.22 * ease)
                    drawRadius = r * CGFloat(1 - 0.4 * ease)
                    pg.opacity = max(0, 1 - t)
                } else {
                    pg.opacity = 0.35
                }
            }
            if pawn.brokenOut { continue }
            if pawn.guarding {
                let c = geo.point(pos)
                let rr = r * 1.7
                pg.stroke(Path(ellipseIn: CGRect(x: c.x - rr, y: c.y - rr * geo.squash, width: rr * 2, height: rr * 2 * geo.squash)),
                          with: .color(Color.amber.opacity(0.9)), style: StrokeStyle(lineWidth: 3, dash: [5, 4]))
            }
            if pawn.shield {
                let c = geo.point(pos)
                pg.stroke(Path(ellipseIn: CGRect(x: c.x - r * 1.5, y: c.y - r * 1.5, width: r * 3, height: r * 3)),
                          with: .color(Color.beast(.dawnStag).opacity(0.9)), lineWidth: 2)
            }
            let spinVisual = director.running ? min(1, max(0, pawn.spin)) : director.windUp[i]
            let wobble = director.running && pawn.spin < 0.3 ? (0.3 - max(0, pawn.spin)) / 0.3 : 0
            Art.drawPawn(pg, at: geo.point(pos), radius: drawRadius, build: pawn.build, angle: pawn.angle,
                         spin: spinVisual, dark: dark, wobble: wobble)
        }

        // Shards of a broken pawn.
        for shard in director.shards {
            let c = geo.point(shard.pos)
            var piece = Path()
            piece.move(to: CGPoint(x: 0, y: -r * 0.55))
            piece.addLine(to: CGPoint(x: r * 0.45, y: r * 0.3))
            piece.addLine(to: CGPoint(x: -r * 0.4, y: r * 0.35))
            piece.closeSubpath()
            var sg = g
            sg.opacity = min(1, shard.life)
            sg.translateBy(x: c.x, y: c.y)
            sg.rotate(by: .radians(shard.angle))
            sg.fill(piece, with: .color(Color(hex: shard.color)))
            sg.stroke(piece, with: .color(.gold), lineWidth: 1)
        }

        // Sparks.
        for spark in director.sparks {
            let c = geo.point(spark.pos)
            let tail = geo.point(spark.pos - spark.vel * 0.04)
            var p = Path()
            p.move(to: tail)
            p.addLine(to: c)
            g.stroke(p, with: .color(Color(hex: spark.color).opacity(min(1, spark.life * 3))), style: StrokeStyle(lineWidth: 2, lineCap: .round))
        }

        // The white burst of a heavy hit.
        if let flash = director.flash {
            let c = geo.point(flash.pos)
            let f = flash.life / 0.22
            let fr = r * CGFloat(2 + (1 - f) * 2.5)
            g.fill(Path(ellipseIn: CGRect(x: c.x - fr, y: c.y - fr, width: fr * 2, height: fr * 2)),
                   with: .radialGradient(Gradient(colors: [.white.opacity(0.9 * f), Color.amber.opacity(0.4 * f), .clear]), center: c, startRadius: 0, endRadius: fr))
        }

        // Beasts leave the centre of their pawn: they grow from 0.2 to 1.7 and fade.
        for eruption in director.eruptions {
            let pawnPos = geo.point(director.position(eruption.side.rawValue, alpha))
            let p = min(1, eruption.age / eruption.duration)
            let scale: Double
            let opacity: Double
            if director.reduceMotion {
                scale = 1.2
                opacity = eruption.age < eruption.duration ? 1 : max(0, 1 - (eruption.age - eruption.duration) / 0.25)
            } else {
                scale = 0.2 + 1.5 * (1 - pow(1 - p, 3))
                opacity = p < 0.65 ? 1 : max(0, 1 - (p - 0.65) / 0.35)
            }
            var bg = context
            bg.opacity = opacity
            let size = r * 4 * CGFloat(scale)
            Art.drawBeast(bg, eruption.beast, at: CGPoint(x: pawnPos.x, y: pawnPos.y - size * 0.25), size: size, dark: dark)

            // The beast name appears once.
            let name = Text(Copy.name(eruption.beast, lang).uppercased())
                .font(.rounded(15, .heavy))
                .foregroundStyle(Color(hex: eruption.beast.colorHex))
            let labelY = max(14, pawnPos.y - size * 0.25 - size * 0.5 - 14)
            bg.draw(name, at: CGPoint(x: pawnPos.x, y: labelY), anchor: .center)
        }

        // Words that rise and fade.
        for callout in director.callouts {
            let c = geo.point(callout.side.map { director.position($0.rawValue, alpha) } ?? callout.pos)
            let t = callout.age / 0.9
            var cg = context
            cg.opacity = t < 0.55 ? 1 : max(0, 1 - (t - 0.55) / 0.45)
            let pop = director.reduceMotion ? 1 : 1 + 0.35 * max(0, 1 - callout.age / 0.12)
            let rise = director.reduceMotion ? 0 : CGFloat(t) * r * 2.2
            let label = Copy.text(callout.key, lang).uppercased()
            let y = max(12, c.y - r * 2 - rise)
            cg.draw(Text(label).font(.rounded(16 * pop, .black)).foregroundStyle(Color.black.opacity(0.5)), at: CGPoint(x: c.x + 1, y: y + 1.5), anchor: .center)
            cg.draw(Text(label).font(.rounded(16 * pop, .black)).foregroundStyle(Color(hex: callout.color)), at: CGPoint(x: c.x, y: y), anchor: .center)
        }
    }
}
