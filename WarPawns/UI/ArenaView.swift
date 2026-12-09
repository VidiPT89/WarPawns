import SwiftUI

/// Runs the battle engine at a fixed 1/60 s step and draws it with interpolation.
/// It is a reference type so the per-frame work never invalidates SwiftUI views.
final class ArenaDirector {
    var battle: Battle
    var running = false
    /// Paused by the player or by the app leaving the foreground: nothing advances.
    var paused = false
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
        shake = 0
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
        case .guardUp, .blocked:
            break
        case .roundOver(let result):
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

    private func updateEffects(_ dt: Double) {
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
        TimelineView(.animation(paused: paused)) { timeline in
            Canvas { context, size in
                let alpha = director.advance(to: timeline.date)
                draw(context, size: size, alpha: alpha)
            }
        }
    }

    private func draw(_ context: GraphicsContext, size: CGSize, alpha: Double) {
        let dark = scheme == .dark
        var g = context
        if director.shake > 0 {
            let amount = CGFloat(director.shake) * 7
            let t = director.clock * 90
            g.translateBy(x: CGFloat(sin(t)) * amount, y: CGFloat(cos(t * 1.3)) * amount)
        }
        let side = min(size.width, size.height)
        let geo = Art.StadiumGeometry(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: side / 2 * 0.97)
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

        // Pawns: the one nearer the bottom is drawn last.
        let order = [0, 1].sorted { director.position($0, alpha).y < director.position($1, alpha).y }
        for i in order {
            let pawn = battle.pawns[i]
            let pos = director.position(i, alpha)
            var pg = g
            if pawn.ringedOut {
                pg.opacity = 0.35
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
            Art.drawPawn(pg, at: geo.point(pos), radius: r, build: pawn.build, angle: pawn.angle,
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
    }
}
