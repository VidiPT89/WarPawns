import SwiftUI

/// Geometric drawing of pawns, beasts and the stadium. Everything is drawn in Canvas, no images.
enum Art {
    static let goldLine = Color.gold

    // MARK: Colour helpers

    static func mix(_ hex: UInt32, with other: UInt32, _ t: Double) -> Color {
        func c(_ v: UInt32, _ s: UInt32) -> Double { Double((v >> s) & 0xFF) / 255 }
        let r = c(hex, 16) + (c(other, 16) - c(hex, 16)) * t
        let g = c(hex, 8) + (c(other, 8) - c(hex, 8)) * t
        let b = c(hex, 0) + (c(other, 0) - c(hex, 0)) * t
        return Color(red: r, green: g, blue: b)
    }

    static func lighter(_ hex: UInt32, _ t: Double = 0.35) -> Color { mix(hex, with: 0xFFFFFF, t) }
    static func darker(_ hex: UInt32, _ t: Double = 0.4) -> Color { mix(hex, with: 0x000000, t) }

    // MARK: Pawn

    private static func bladeShape(for ring: EnergyRing) -> (count: Int, depth: CGFloat, sharp: CGFloat) {
        switch ring {
        case .ember: return (3, 0.24, 0.8)
        case .tide: return (4, 0.16, 0.2)
        case .storm: return (3, 0.3, 1.0)
        case .stone: return (4, 0.12, 0.1)
        case .dusk: return (3, 0.26, 0.6)
        case .dawn: return (5, 0.14, 0.4)
        case .cinder: return (3, 0.3, 0.9)
        case .glacier: return (6, 0.1, 0.3)
        }
    }

    /// The attack ring outline: hooked blades around a circle.
    static func bladePath(ring: EnergyRing, radius r: CGFloat) -> Path {
        let shape = bladeShape(for: ring)
        let n = shape.count
        var path = Path()
        let steps = 96
        for i in 0...steps {
            let t = Double(i) / Double(steps)
            let a = t * 2 * .pi
            let local = (t * Double(n)).truncatingRemainder(dividingBy: 1)
            // A sawtooth with a soft back: the leading edge rises fast, the back falls slowly.
            let rise = local < 0.18 ? local / 0.18 : 1 - (local - 0.18) / 0.82
            let curve = pow(max(0, rise), Double(1.2 - shape.sharp * 0.7))
            let rr = r * (1 - shape.depth + shape.depth * CGFloat(curve))
            let p = CGPoint(x: cos(a) * rr, y: sin(a) * rr)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    static func drawPawn(
        _ context: GraphicsContext,
        at center: CGPoint,
        radius r: CGFloat,
        build: PawnBuild,
        angle: Double,
        spin: Double = 1,
        dark: Bool,
        silhouette: Bool = false,
        wobble: Double = 0
    ) {
        var g = context
        g.translateBy(x: center.x, y: center.y)

        // Floor shadow.
        var shadow = g
        shadow.addFilter(.blur(radius: r * 0.12))
        let shadowRect = CGRect(x: -r * 0.96, y: -r * 0.8, width: r * 1.92, height: r * 1.92)
        shadow.fill(Path(ellipseIn: shadowRect.offsetBy(dx: r * 0.05, dy: r * 0.12)), with: .color(.black.opacity(dark ? 0.35 : 0.14)))

        if wobble > 0 {
            g.translateBy(x: CGFloat(cos(angle * 0.21)) * r * CGFloat(wobble) * 0.12, y: CGFloat(sin(angle * 0.21)) * r * CGFloat(wobble) * 0.12)
        }

        let ringHex = build.ring.beast.colorHex
        let coreHex = build.core.colorHex

        if silhouette {
            var s = g
            s.rotate(by: .radians(angle))
            s.fill(bladePath(ring: build.ring, radius: r), with: .color(dark ? Color.white.opacity(0.08) : Color.black.opacity(0.1)))
            s.fill(Path(ellipseIn: CGRect(x: -r * 0.3, y: -r * 0.3, width: r * 0.6, height: r * 0.6)), with: .color(dark ? Color.white.opacity(0.06) : Color.black.opacity(0.08)))
            return
        }

        // Motion ghosts: faint copies of the blades trail the spin.
        let speed = min(1, max(0, spin))
        if speed > 0.25 {
            for k in 1...3 {
                var ghost = g
                ghost.rotate(by: .radians(angle - Double(k) * 0.16 * speed))
                ghost.opacity = 0.16 * speed / Double(k)
                ghost.fill(bladePath(ring: build.ring, radius: r), with: .color(lighter(ringHex, 0.2)))
            }
        }

        // Attack ring.
        var ring = g
        ring.rotate(by: .radians(angle))
        let blades = bladePath(ring: build.ring, radius: r)
        ring.fill(blades, with: .linearGradient(
            Gradient(colors: [lighter(ringHex, 0.3), Color(hex: ringHex), darker(ringHex, 0.35)]),
            startPoint: CGPoint(x: -r, y: -r), endPoint: CGPoint(x: r, y: r)))
        ring.stroke(blades, with: .color(goldLine), lineWidth: max(1, r * 0.045))

        // Forge disc with weight notches.
        let discR = r * 0.66
        let disc = Path(ellipseIn: CGRect(x: -discR, y: -discR, width: discR * 2, height: discR * 2))
        let metalLight: Color = dark ? Color(hex: 0x4A505C) : Color(hex: 0xF2EDE4)
        let metalDeep: Color = dark ? Color(hex: 0x1C1F25) : Color(hex: 0xA79E90)
        ring.fill(disc, with: .linearGradient(Gradient(colors: [metalLight, metalDeep]),
                                              startPoint: CGPoint(x: -discR, y: -discR), endPoint: CGPoint(x: discR, y: discR)))
        ring.stroke(disc, with: .color(goldLine.opacity(0.85)), lineWidth: max(0.8, r * 0.03))
        let notches = build.disc.weight
        for i in 0..<notches {
            let a = Double(i) / Double(notches) * 2 * .pi
            let p = CGPoint(x: cos(a) * discR * 0.78, y: sin(a) * discR * 0.78)
            let d = r * 0.07
            ring.fill(Path(ellipseIn: CGRect(x: p.x - d, y: p.y - d, width: d * 2, height: d * 2)), with: .color(metalDeep.opacity(0.9)))
        }

        // Tip marker on the disc: a short gold arc that tells the tip apart.
        let tipArc: Double
        switch build.tip {
        case .flat: tipArc = 1.6
        case .semiFlat: tipArc = 1.1
        case .needle: tipArc = 0.5
        case .rubber: tipArc = 2.2
        }
        var arc = Path()
        arc.addArc(center: .zero, radius: discR * 0.55, startAngle: .radians(0), endAngle: .radians(tipArc), clockwise: false)
        ring.stroke(arc, with: .color(goldLine.opacity(0.8)), style: StrokeStyle(lineWidth: max(1, r * 0.05), lineCap: .round))

        // Beast crystal at the centre: a faceted hexagon.
        let cr = r * 0.34
        var hex = Path()
        for i in 0..<6 {
            let a = Double(i) / 6 * 2 * .pi + .pi / 6
            let p = CGPoint(x: cos(a) * cr, y: sin(a) * cr)
            if i == 0 { hex.move(to: p) } else { hex.addLine(to: p) }
        }
        hex.closeSubpath()
        ring.fill(hex, with: .radialGradient(Gradient(colors: [lighter(coreHex, 0.55), Color(hex: coreHex), darker(coreHex, 0.3)]),
                                             center: CGPoint(x: -cr * 0.3, y: -cr * 0.3), startRadius: 0, endRadius: cr * 1.3))
        ring.stroke(hex, with: .color(goldLine), lineWidth: max(1, r * 0.04))
        var facet = Path()
        facet.move(to: CGPoint(x: 0, y: -cr))
        facet.addLine(to: .zero)
        facet.addLine(to: CGPoint(x: cos(Double.pi / 6) * cr, y: sin(Double.pi / 6) * cr))
        facet.move(to: .zero)
        facet.addLine(to: CGPoint(x: -cos(Double.pi / 6) * cr, y: sin(Double.pi / 6) * cr))
        ring.stroke(facet, with: .color(.white.opacity(0.35)), lineWidth: max(0.6, r * 0.02))

        // A fixed highlight that does not turn, so the metal reads as metal.
        var shine = Path()
        shine.addArc(center: .zero, radius: r * 0.82, startAngle: .degrees(200), endAngle: .degrees(290), clockwise: false)
        g.stroke(shine, with: .color(.white.opacity(dark ? 0.28 : 0.55)), style: StrokeStyle(lineWidth: r * 0.09, lineCap: .round))
    }

    // MARK: Beasts

    /// Draws a beast in a square of side `size` centred on `center`.
    static func drawBeast(
        _ context: GraphicsContext,
        _ beast: Beast,
        at center: CGPoint,
        size: CGFloat,
        silhouette: Bool = false,
        dark: Bool = true,
        glow: Bool = true
    ) {
        var g = context
        g.translateBy(x: center.x, y: center.y)
        let s = size / 2
        let t = CGAffineTransform(scaleX: s, y: s)
        let hex = beast.colorHex
        let line = max(1, size * 0.022)

        let fillMain: GraphicsContext.Shading
        let fillLight: GraphicsContext.Shading
        let fillDark: GraphicsContext.Shading
        let ink: GraphicsContext.Shading
        let stroke: GraphicsContext.Shading
        if silhouette {
            let sil = dark ? Color.white.opacity(0.1) : Color.black.opacity(0.12)
            fillMain = .color(sil); fillLight = .color(sil); fillDark = .color(sil)
            ink = .color(.clear); stroke = .color(dark ? Color.white.opacity(0.14) : Color.black.opacity(0.14))
        } else {
            fillMain = .linearGradient(Gradient(colors: [lighter(hex, 0.18), Color(hex: hex), darker(hex, 0.25)]),
                                       startPoint: CGPoint(x: 0, y: -s), endPoint: CGPoint(x: 0, y: s))
            fillLight = .color(lighter(hex, 0.45))
            fillDark = .color(darker(hex, 0.35))
            ink = .color(Color.ink)
            stroke = .color(goldLine)
        }

        if glow && !silhouette {
            g.fill(Path(ellipseIn: CGRect(x: -s * 1.25, y: -s * 1.25, width: s * 2.5, height: s * 2.5)),
                   with: .radialGradient(Gradient(colors: [Color(hex: hex).opacity(0.45), .clear]), center: .zero, startRadius: 0, endRadius: s * 1.25))
        }

        func fill(_ p: Path, _ shading: GraphicsContext.Shading, outline: Bool = true) {
            let path = p.applying(t)
            g.fill(path, with: shading)
            if outline { g.stroke(path, with: stroke, style: StrokeStyle(lineWidth: line, lineJoin: .round)) }
        }
        func tube(_ p: Path, width: CGFloat, _ shading: GraphicsContext.Shading) {
            let outline = p.strokedPath(StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            fill(outline, shading)
        }
        func dot(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat? = nil, _ shading: GraphicsContext.Shading) {
            let ry = ry ?? rx
            fill(Path(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2)), shading, outline: false)
        }
        func poly(_ pts: [(CGFloat, CGFloat)]) -> Path {
            var p = Path()
            p.move(to: CGPoint(x: pts[0].0, y: pts[0].1))
            for q in pts.dropFirst() { p.addLine(to: CGPoint(x: q.0, y: q.1)) }
            p.closeSubpath()
            return p
        }
        func mirrored(_ p: Path) -> Path { p.applying(CGAffineTransform(scaleX: -1, y: 1)) }

        switch beast {
        case .emberLion:
            // Mane, face, ears.
            var mane = Path()
            let spikes = 14
            for i in 0..<(spikes * 2) {
                let a = Double(i) / Double(spikes * 2) * 2 * .pi - .pi / 2
                let rr: CGFloat = i % 2 == 0 ? 0.98 : 0.74
                let p = CGPoint(x: cos(a) * rr, y: sin(a) * rr + 0.02)
                if i == 0 { mane.move(to: p) } else { mane.addLine(to: p) }
            }
            mane.closeSubpath()
            fill(mane, fillDark)
            dot(-0.4, -0.42, 0.15, nil, fillMain)
            dot(0.4, -0.42, 0.15, nil, fillMain)
            fill(Path(ellipseIn: CGRect(x: -0.56, y: -0.5, width: 1.12, height: 1.12)), fillMain)
            fill(Path(ellipseIn: CGRect(x: -0.3, y: 0.06, width: 0.6, height: 0.42)), fillLight)
            dot(-0.21, -0.1, 0.075, 0.05, ink)
            dot(0.21, -0.1, 0.075, 0.05, ink)
            fill(poly([(-0.11, 0.1), (0.11, 0.1), (0, 0.23)]), ink, outline: false)
            var mouth = Path()
            mouth.move(to: CGPoint(x: 0, y: 0.23))
            mouth.addQuadCurve(to: CGPoint(x: -0.14, y: 0.33), control: CGPoint(x: -0.02, y: 0.33))
            mouth.move(to: CGPoint(x: 0, y: 0.23))
            mouth.addQuadCurve(to: CGPoint(x: 0.14, y: 0.33), control: CGPoint(x: 0.02, y: 0.33))
            g.stroke(mouth.applying(t), with: ink, style: StrokeStyle(lineWidth: line * 0.9, lineCap: .round))

        case .tideSerpent:
            var body = Path()
            body.move(to: CGPoint(x: 0.42, y: -0.62))
            body.addCurve(to: CGPoint(x: -0.1, y: -0.05), control1: CGPoint(x: -0.55, y: -0.85), control2: CGPoint(x: -0.75, y: -0.2))
            body.addCurve(to: CGPoint(x: -0.35, y: 0.82), control1: CGPoint(x: 0.6, y: 0.15), control2: CGPoint(x: 0.5, y: 0.9))
            tube(body, width: 0.26, fillMain)
            // Scales along the back.
            var scales = Path()
            for i in 0..<7 {
                let y = -0.4 + CGFloat(i) * 0.18
                scales.move(to: CGPoint(x: -0.06, y: y))
                scales.addLine(to: CGPoint(x: 0.06, y: y))
            }
            if !silhouette { g.stroke(scales.applying(t), with: fillLight, style: StrokeStyle(lineWidth: line, lineCap: .round)) }
            fill(Path(ellipseIn: CGRect(x: 0.26, y: -0.84, width: 0.5, height: 0.36)), fillMain)
            dot(0.56, -0.7, 0.05, nil, ink)
            var tongue = Path()
            tongue.move(to: CGPoint(x: 0.76, y: -0.64))
            tongue.addLine(to: CGPoint(x: 0.9, y: -0.6))
            tongue.addLine(to: CGPoint(x: 0.97, y: -0.67))
            tongue.move(to: CGPoint(x: 0.9, y: -0.6))
            tongue.addLine(to: CGPoint(x: 0.96, y: -0.52))
            g.stroke(tongue.applying(t), with: silhouette ? .color(.clear) : .color(Color.ember), style: StrokeStyle(lineWidth: line, lineCap: .round))

        case .stormHawk:
            let wing = poly([(0.1, -0.2), (0.55, -0.48), (0.98, -0.62), (0.9, -0.38), (0.98, -0.3), (0.82, -0.12),
                             (0.88, -0.02), (0.66, 0.06), (0.68, 0.16), (0.42, 0.2), (0.1, 0.22)])
            fill(wing, fillMain)
            fill(mirrored(wing), fillMain)
            var feathers = Path()
            for (x, y) in [(0.4, -0.2), (0.6, -0.22), (0.78, -0.3)] as [(CGFloat, CGFloat)] {
                feathers.move(to: CGPoint(x: x - 0.22, y: y + 0.18))
                feathers.addLine(to: CGPoint(x: x, y: y))
            }
            if !silhouette {
                g.stroke(feathers.applying(t), with: fillDark, style: StrokeStyle(lineWidth: line, lineCap: .round))
                g.stroke(mirrored(feathers).applying(t), with: fillDark, style: StrokeStyle(lineWidth: line, lineCap: .round))
            }
            fill(poly([(-0.16, 0.5), (0.16, 0.5), (0.26, 0.88), (0, 0.78), (-0.26, 0.88)]), fillDark)
            fill(Path(ellipseIn: CGRect(x: -0.2, y: -0.42, width: 0.4, height: 1.0)), fillMain)
            fill(Path(ellipseIn: CGRect(x: -0.17, y: -0.72, width: 0.34, height: 0.34)), fillLight)
            fill(poly([(-0.07, -0.47), (0.07, -0.47), (0, -0.32)]), .color(silhouette ? .clear : Color.amber), outline: false)
            dot(-0.07, -0.58, 0.035, nil, ink)
            dot(0.07, -0.58, 0.035, nil, ink)

        case .stoneRam:
            func horn(_ side: CGFloat) -> Path {
                var p = Path()
                let cx = 0.5 * side, cy: CGFloat = -0.18
                let turns = 1.25
                let steps = 40
                for i in 0...steps {
                    let u = Double(i) / Double(steps)
                    let a = -Double.pi / 2 - u * turns * 2 * .pi * Double(side)
                    let rr = 0.4 * (1 - u * 0.72)
                    let pt = CGPoint(x: cx + CGFloat(cos(a) * rr) * side * -1, y: cy + CGFloat(sin(a) * rr))
                    if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
                }
                return p
            }
            tube(horn(1), width: 0.17, fillDark)
            tube(horn(-1), width: 0.17, fillDark)
            var face = Path()
            face.move(to: CGPoint(x: -0.3, y: -0.4))
            face.addLine(to: CGPoint(x: 0.3, y: -0.4))
            face.addQuadCurve(to: CGPoint(x: 0.2, y: 0.55), control: CGPoint(x: 0.36, y: 0.2))
            face.addQuadCurve(to: CGPoint(x: -0.2, y: 0.55), control: CGPoint(x: 0, y: 0.78))
            face.addQuadCurve(to: CGPoint(x: -0.3, y: -0.4), control: CGPoint(x: -0.36, y: 0.2))
            fill(face, fillMain)
            fill(Path(ellipseIn: CGRect(x: -0.2, y: 0.28, width: 0.4, height: 0.3)), fillLight)
            dot(-0.15, -0.08, 0.06, 0.04, ink)
            dot(0.15, -0.08, 0.06, 0.04, ink)
            dot(-0.07, 0.42, 0.03, nil, ink)
            dot(0.07, 0.42, 0.03, nil, ink)

        case .duskWolf:
            let head = poly([(-0.6, 0.72), (-0.66, 0.05), (-0.48, -0.42), (-0.36, -0.95), (-0.1, -0.46), (0.22, -0.32),
                             (0.82, -0.06), (0.94, 0.04), (0.84, 0.16), (0.42, 0.24), (0.52, 0.32), (0.18, 0.4), (0.08, 0.78)])
            fill(head, fillMain)
            fill(poly([(-0.42, -0.42), (-0.34, -0.76), (-0.18, -0.44)]), fillDark, outline: false)
            fill(poly([(-0.6, 0.72), (-0.3, 0.3), (0.08, 0.78)]), fillDark, outline: false)
            fill(poly([(0.06, -0.16), (0.3, -0.18), (0.18, -0.08)]), .color(silhouette ? .clear : Color.amber), outline: false)
            dot(0.92, 0.04, 0.05, nil, ink)
            var jaw = Path()
            jaw.move(to: CGPoint(x: 0.84, y: 0.16))
            jaw.addLine(to: CGPoint(x: 0.44, y: 0.2))
            g.stroke(jaw.applying(t), with: ink, style: StrokeStyle(lineWidth: line, lineCap: .round))

        case .dawnStag:
            func antler(_ side: CGFloat) -> Path {
                var p = Path()
                p.move(to: CGPoint(x: 0.12 * side, y: -0.2))
                p.addQuadCurve(to: CGPoint(x: 0.62 * side, y: -0.95), control: CGPoint(x: 0.6 * side, y: -0.45))
                p.move(to: CGPoint(x: 0.33 * side, y: -0.42))
                p.addLine(to: CGPoint(x: 0.82 * side, y: -0.5))
                p.move(to: CGPoint(x: 0.47 * side, y: -0.62))
                p.addLine(to: CGPoint(x: 0.38 * side, y: -0.92))
                p.move(to: CGPoint(x: 0.56 * side, y: -0.8))
                p.addLine(to: CGPoint(x: 0.9 * side, y: -0.82))
                return p
            }
            tube(antler(1), width: 0.09, fillLight)
            tube(antler(-1), width: 0.09, fillLight)
            let ear = Path(ellipseIn: CGRect(x: 0.2, y: -0.14, width: 0.36, height: 0.16))
                .applying(CGAffineTransform(rotationAngle: 0.35))
            fill(ear, fillMain)
            fill(mirrored(ear), fillMain)
            var face = Path()
            face.move(to: CGPoint(x: -0.24, y: -0.22))
            face.addLine(to: CGPoint(x: 0.24, y: -0.22))
            face.addQuadCurve(to: CGPoint(x: 0.1, y: 0.68), control: CGPoint(x: 0.26, y: 0.4))
            face.addQuadCurve(to: CGPoint(x: -0.1, y: 0.68), control: CGPoint(x: 0, y: 0.8))
            face.addQuadCurve(to: CGPoint(x: -0.24, y: -0.22), control: CGPoint(x: -0.26, y: 0.4))
            fill(face, fillMain)
            fill(poly([(0, -0.14), (0.08, 0.04), (0, 0.22), (-0.08, 0.04)]), fillLight, outline: false)
            dot(-0.13, 0.04, 0.05, 0.035, ink)
            dot(0.13, 0.04, 0.05, 0.035, ink)
            dot(0, 0.62, 0.06, 0.045, ink)

        case .cinderFox:
            var tail = Path()
            tail.move(to: CGPoint(x: 0.2, y: 0.5))
            tail.addQuadCurve(to: CGPoint(x: 0.95, y: 0.15), control: CGPoint(x: 0.85, y: 0.75))
            tail.addQuadCurve(to: CGPoint(x: 0.42, y: 0.32), control: CGPoint(x: 0.75, y: 0.38))
            tail.closeSubpath()
            fill(tail, fillMain)
            fill(poly([(0.95, 0.15), (0.78, 0.36), (0.86, 0.38)]), fillLight, outline: false)
            let ear = poly([(-0.52, -0.18), (-0.46, -0.9), (-0.12, -0.34)])
            fill(ear, fillMain)
            fill(mirrored(ear), fillMain)
            fill(poly([(-0.44, -0.28), (-0.42, -0.7), (-0.22, -0.36)]), fillDark, outline: false)
            fill(mirrored(poly([(-0.44, -0.28), (-0.42, -0.7), (-0.22, -0.36)])), fillDark, outline: false)
            var face = Path()
            face.move(to: CGPoint(x: -0.6, y: -0.2))
            face.addQuadCurve(to: CGPoint(x: 0.6, y: -0.2), control: CGPoint(x: 0, y: -0.48))
            face.addLine(to: CGPoint(x: 0.06, y: 0.56))
            face.addQuadCurve(to: CGPoint(x: -0.06, y: 0.56), control: CGPoint(x: 0, y: 0.6))
            face.closeSubpath()
            fill(face, fillMain)
            fill(poly([(-0.58, -0.16), (-0.08, 0.1), (-0.04, 0.48)]), fillLight, outline: false)
            fill(mirrored(poly([(-0.58, -0.16), (-0.08, 0.1), (-0.04, 0.48)])), fillLight, outline: false)
            fill(poly([(-0.28, -0.08), (-0.12, -0.04), (-0.22, 0.0)]), ink, outline: false)
            fill(mirrored(poly([(-0.28, -0.08), (-0.12, -0.04), (-0.22, 0.0)])), ink, outline: false)
            dot(0, 0.52, 0.06, 0.05, ink)

        case .glacierBear:
            dot(-0.46, -0.44, 0.22, nil, fillMain)
            dot(0.46, -0.44, 0.22, nil, fillMain)
            g.stroke(Path(ellipseIn: CGRect(x: -0.68, y: -0.66, width: 0.44, height: 0.44)).applying(t), with: stroke, lineWidth: line)
            g.stroke(Path(ellipseIn: CGRect(x: 0.24, y: -0.66, width: 0.44, height: 0.44)).applying(t), with: stroke, lineWidth: line)
            dot(-0.46, -0.44, 0.11, nil, fillDark)
            dot(0.46, -0.44, 0.11, nil, fillDark)
            fill(Path(ellipseIn: CGRect(x: -0.64, y: -0.56, width: 1.28, height: 1.24)), fillMain)
            fill(Path(ellipseIn: CGRect(x: -0.27, y: 0.1, width: 0.54, height: 0.4)), fillLight)
            dot(0, 0.2, 0.11, 0.075, ink)
            dot(-0.24, -0.08, 0.055, nil, ink)
            dot(0.24, -0.08, 0.055, nil, ink)
            var frost = Path()
            frost.move(to: CGPoint(x: -0.12, y: -0.4))
            frost.addLine(to: CGPoint(x: 0, y: -0.3))
            frost.addLine(to: CGPoint(x: 0.12, y: -0.4))
            if !silhouette { g.stroke(frost.applying(t), with: .color(.white.opacity(0.7)), style: StrokeStyle(lineWidth: line, lineCap: .round)) }
        }
    }

    // MARK: Stadium

    struct StadiumGeometry {
        let center: CGPoint
        let radius: CGFloat
        let squash: CGFloat = 0.92

        /// Radius of the floor that the engine's unit circle maps onto.
        var floor: CGFloat { radius * 0.86 }

        func point(_ v: Vec) -> CGPoint {
            CGPoint(x: center.x + CGFloat(v.x) * floor, y: center.y + CGFloat(v.y) * floor * squash)
        }

        func vec(_ p: CGPoint) -> Vec {
            Vec(x: Double((p.x - center.x) / floor), y: Double((p.y - center.y) / (floor * squash)))
        }

        var pawnRadius: CGFloat { floor * CGFloat(Physics.pawnRadius) }
    }

    static func drawStadium(_ context: GraphicsContext, _ geo: StadiumGeometry, dark: Bool, pulse: Double = 0, arena: Arena = .training, time: Double = 0) {
        var g = context
        g.translateBy(x: geo.center.x, y: geo.center.y)
        g.scaleBy(x: 1, y: geo.squash)
        let R = geo.radius
        func circle(_ r: CGFloat) -> Path { Path(ellipseIn: CGRect(x: -r, y: -r, width: r * 2, height: r * 2)) }

        let metalHi: Color = dark ? Color(hex: 0x3A3F49) : Color(hex: 0xF4EFE7)
        let metalLo: Color = dark ? Color(hex: 0x111318) : Color(hex: 0xB3A99A)
        let tint = arena.floorHex
        let floorCentre: Color = dark ? Color(hex: tint.dark) : Color(hex: tint.light)
        let floorEdge: Color = dark ? Color(hex: 0x0B0D10) : Color(hex: 0xD8CFBF)

        // Drop shadow under the bowl.
        g.fill(circle(R * 1.02).offsetBy(dx: 0, dy: R * 0.06), with: .color(.black.opacity(dark ? 0.5 : 0.16)))

        // Outer metal ring.
        g.fill(circle(R), with: .linearGradient(Gradient(colors: [metalHi, metalLo]), startPoint: CGPoint(x: 0, y: -R), endPoint: CGPoint(x: 0, y: R)))
        g.stroke(circle(R - 1), with: .color(goldLine.opacity(0.7)), lineWidth: 1.2)

        // Inner metal ring.
        let inner = R * 0.93
        g.fill(circle(inner), with: .linearGradient(Gradient(colors: [metalLo, metalHi]), startPoint: CGPoint(x: 0, y: -R), endPoint: CGPoint(x: 0, y: R)))

        // The bowl floor.
        let floorR = R * 0.89
        g.fill(circle(floorR), with: .radialGradient(Gradient(colors: [floorCentre, floorEdge]), center: CGPoint(x: 0, y: -floorR * 0.15), startRadius: 0, endRadius: floorR))

        // The arena's own light pooled in the middle of the bowl.
        let ambient = Color(hex: arena.accentHex)
        g.fill(circle(floorR), with: .radialGradient(Gradient(colors: [ambient.opacity((dark ? 0.16 : 0.1) + pulse * 0.12), ambient.opacity(dark ? 0.04 : 0.02), .clear]),
                                                     center: .zero, startRadius: 0, endRadius: floorR))

        // Concentric grooves and the gold thread.
        for k in 1...3 {
            g.stroke(circle(floorR * CGFloat(k) / 4), with: .color((dark ? Color.white : Color.black).opacity(0.05)), lineWidth: 1)
        }
        g.stroke(circle(floorR * 0.985), with: .color(goldLine.opacity(0.85 + pulse * 0.15)), lineWidth: 1.4 + pulse * 2)

        // The arena's zones, drawn in engine units on the floor.
        let accent = Color(hex: arena.accentHex)
        func spot(_ z: Zone) -> CGRect {
            let c = CGPoint(x: CGFloat(z.center.x) * geo.floor, y: CGFloat(z.center.y) * geo.floor)
            let r = CGFloat(z.radius) * geo.floor
            return CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)
        }
        if arena == .glacialRing {
            for k in 0..<7 {
                let a = Double(k) / 7 * 2 * .pi + 0.4
                let c = CGPoint(x: cos(a) * floorR * 0.62, y: sin(a) * floorR * 0.62)
                var shard = Path()
                shard.move(to: CGPoint(x: c.x, y: c.y - 9))
                shard.addLine(to: CGPoint(x: c.x + 5, y: c.y))
                shard.addLine(to: CGPoint(x: c.x, y: c.y + 9))
                shard.addLine(to: CGPoint(x: c.x - 5, y: c.y))
                shard.closeSubpath()
                g.fill(shard, with: .color(accent.opacity(0.35)))
            }
            g.fill(circle(floorR), with: .radialGradient(Gradient(colors: [.white.opacity(dark ? 0.06 : 0.3), .clear]), center: CGPoint(x: -floorR * 0.3, y: -floorR * 0.3), startRadius: 0, endRadius: floorR))
        }
        for zone in arena.zones {
            let rect = spot(zone)
            let path = Path(ellipseIn: rect)
            switch zone.kind {
            case .hot:
                g.fill(path, with: .radialGradient(Gradient(colors: [accent.opacity(0.55), accent.opacity(0.08)]), center: CGPoint(x: rect.midX, y: rect.midY), startRadius: 0, endRadius: rect.width / 2))
                g.stroke(path, with: .color(accent.opacity(0.7)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            case .brake:
                g.fill(path, with: .color(accent.opacity(0.16)))
                for k in 0..<5 {
                    var root = Path()
                    let a = Double(k) / 5 * 2 * .pi
                    root.move(to: CGPoint(x: rect.midX, y: rect.midY))
                    root.addQuadCurve(to: CGPoint(x: rect.midX + cos(a) * rect.width * 0.48, y: rect.midY + sin(a) * rect.width * 0.48),
                                      control: CGPoint(x: rect.midX + cos(a + 0.5) * rect.width * 0.3, y: rect.midY + sin(a + 0.5) * rect.width * 0.3))
                    g.stroke(root, with: .color(accent.opacity(0.7)), lineWidth: 1.5)
                }
            case .current(let wind):
                g.fill(path, with: .color(accent.opacity(0.08)))
                let dir = CGPoint(x: wind.normalized.x, y: wind.normalized.y)
                let phase = CGFloat(time.truncatingRemainder(dividingBy: 1))
                for k in -1...1 {
                    let off = (CGFloat(k) * 0.33 + phase * 0.33) * rect.width * 0.8
                    let c = CGPoint(x: rect.midX + dir.x * off, y: rect.midY + dir.y * off)
                    var chevron = Path()
                    let side = CGPoint(x: -dir.y * 8, y: dir.x * 8)
                    chevron.move(to: CGPoint(x: c.x - dir.x * 6 + side.x, y: c.y - dir.y * 6 + side.y))
                    chevron.addLine(to: c)
                    chevron.addLine(to: CGPoint(x: c.x - dir.x * 6 - side.x, y: c.y - dir.y * 6 - side.y))
                    g.stroke(chevron, with: .color(accent.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            case .ramp:
                g.fill(path, with: .linearGradient(Gradient(colors: [accent.opacity(0.05), accent.opacity(0.4)]),
                                                   startPoint: CGPoint(x: rect.midX - CGFloat(zone.center.x.sign == .minus ? -1 : 1) * rect.width / 2, y: rect.midY),
                                                   endPoint: CGPoint(x: rect.midX + CGFloat(zone.center.x.sign == .minus ? -1 : 1) * rect.width / 2, y: rect.midY)))
                g.stroke(path, with: .color(accent.opacity(0.8)), lineWidth: 1.5)
            case .boost:
                let open = Arena.gateIsOpen(at: time)
                let warn = Arena.gateWarning(at: time)
                g.fill(path, with: .radialGradient(Gradient(colors: [accent.opacity(open ? 0.6 : 0.12 + warn * 0.25), .clear]), center: CGPoint(x: rect.midX, y: rect.midY), startRadius: 0, endRadius: rect.width / 2))
                g.stroke(path, with: .color(accent.opacity(open ? 1 : 0.35 + warn * 0.4)), style: StrokeStyle(lineWidth: open ? 3 : 1.5, dash: open ? [] : [3, 5]))
            }
        }

        // Centre mark.
        g.stroke(circle(floorR * 0.08), with: .color(goldLine.opacity(0.4)), lineWidth: 1)

        // Four pockets on the rim.
        for a in Physics.pockets {
            let c = CGPoint(x: cos(a) * R * 0.94, y: sin(a) * R * 0.94)
            var pocket = Path()
            pocket.addArc(center: .zero, radius: R * 0.94, startAngle: .radians(a - 0.11), endAngle: .radians(a + 0.11), clockwise: false)
            g.stroke(pocket, with: .color(.black.opacity(dark ? 0.85 : 0.45)), style: StrokeStyle(lineWidth: R * 0.07, lineCap: .round))
            g.fill(Path(ellipseIn: CGRect(x: c.x - 2, y: c.y - 2, width: 4, height: 4)), with: .color(goldLine.opacity(0.9)))
        }

        // A fixed glint in the upper third.
        var glint = Path()
        glint.addArc(center: .zero, radius: floorR * 0.72, startAngle: .degrees(215), endAngle: .degrees(325), clockwise: false)
        g.stroke(glint, with: .color(.white.opacity(dark ? 0.07 : 0.4)), style: StrokeStyle(lineWidth: floorR * 0.16, lineCap: .round))
    }
}

// MARK: Views

/// A pawn that keeps turning, used on the home, collection and forge screens.
/// With Reduce Motion it turns one slow lap and stops.
struct SpinningPawn: View {
    let build: PawnBuild
    var speed: Double = 9
    var silhouette = false
    var showsStadium = false
    var orbit = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation(paused: silhouette)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSince(start)
                let dark = scheme == .dark
                let side = min(size.width, size.height)
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let angle = reduceMotion ? min(t * 1.2, 2 * .pi) : t * speed
                if showsStadium {
                    let geo = Art.StadiumGeometry(center: center, radius: side / 2 * 0.98)
                    Art.drawStadium(context, geo, dark: dark)
                    var pos = Vec.zero
                    if orbit && !reduceMotion {
                        pos = Vec(x: cos(t * 0.7) * 0.34, y: sin(t * 0.7) * 0.34)
                    }
                    Art.drawPawn(context, at: geo.point(pos), radius: geo.pawnRadius * 3.2, build: build, angle: angle, dark: dark)
                } else {
                    Art.drawPawn(context, at: center, radius: side / 2 * 0.86, build: build, angle: angle, spin: reduceMotion ? 0 : 1, dark: dark, silhouette: silhouette)
                }
            }
        }
        .accessibilityHidden(true)
    }
}

/// A still beast, for the bestiary and badges.
struct BeastArt: View {
    let beast: Beast
    var silhouette = false
    var glow = true
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let side = min(size.width, size.height)
            Art.drawBeast(context, beast, at: CGPoint(x: size.width / 2, y: size.height / 2), size: side * 0.82,
                          silhouette: silhouette, dark: scheme == .dark, glow: glow)
        }
        .accessibilityHidden(true)
    }
}
