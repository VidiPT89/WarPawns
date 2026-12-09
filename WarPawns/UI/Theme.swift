import SwiftUI
import UIKit

extension UIColor {
    convenience init(hex: UInt32, alpha: CGFloat = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }

    static func dynamic(dark: UInt32, light: UInt32) -> UIColor {
        UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) }
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(uiColor: UIColor(hex: hex, alpha: opacity))
    }

    // Brand colours from ividi.dev.
    static let ember = Color(hex: 0xE8701F)
    static let amber = Color(hex: 0xF6BD58)
    static let ink = Color(hex: 0x12110F)
    static let gold = Color(hex: 0xE4B15A)

    // Two themes with the same hierarchy.
    static let wpBackground = Color(uiColor: .dynamic(dark: 0x0C0E13, light: 0xF6F1E7))
    static let wpCard = Color(uiColor: .dynamic(dark: 0x171A21, light: 0xFFFBF5))
    static let wpText = Color(uiColor: .dynamic(dark: 0xF4EFE6, light: 0x1C1714))
    static let wpMuted = Color(uiColor: .dynamic(dark: 0x9C978E, light: 0x6E655C))
    static let wpLine = Color(uiColor: .dynamic(dark: 0x2A2E38, light: 0xE6DCCB))

    static func beast(_ beast: Beast) -> Color { Color(hex: beast.colorHex) }
}

extension Font {
    static func rounded(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    static func mono(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }
}

enum Motion {
    /// Quick out of the gate, calm on arrival: the feel of something with mass.
    static let snappy = Animation.spring(response: 0.42, dampingFraction: 0.82)
    static let soft = Animation.spring(response: 0.6, dampingFraction: 0.86)
    static let pop = Animation.spring(response: 0.32, dampingFraction: 0.62)
}

/// Pressed state at 0.96, with a soft spring back.
struct PressableStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .brightness(configuration.isPressed ? -0.03 : 0)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// The main call to action: burnt orange to amber, near-black text.
struct PrimaryButton: View {
    let title: String
    var icon: String?
    var enabled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon { Image(systemName: icon).font(.rounded(17, .bold)) }
                Text(title).font(.rounded(18, .bold))
            }
            .foregroundStyle(Color.ink)
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(LinearGradient(colors: [.ember, .amber], startPoint: .leading, endPoint: .trailing))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
            )
            .shadow(color: Color.ember.opacity(enabled ? 0.35 : 0), radius: 16, y: 8)
            .opacity(enabled ? 1 : 0.45)
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
    }
}

struct SecondaryButton: View {
    let title: String
    var icon: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                if let icon { Image(systemName: icon).font(.rounded(16, .semibold)) }
                Text(title).font(.rounded(17, .semibold))
            }
            .foregroundStyle(Color.wpText)
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wpCard))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.wpLine, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
    }
}

/// Round icon button, at least 44 pt.
struct IconButton: View {
    let systemName: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.rounded(17, .semibold))
                .foregroundStyle(Color.wpText)
                .frame(width: 44, height: 44)
                .background(Circle().fill(Color.wpCard))
                .overlay(Circle().strokeBorder(Color.wpLine, lineWidth: 1))
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(label)
    }
}

struct Card<Content: View>: View {
    var padding: CGFloat = 16
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.wpCard))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(Color.wpLine, lineWidth: 1))
    }
}

/// A stat bar that fills when it first appears and animates on change.
struct StatBar: View {
    let label: String
    let value: Int
    let maximum: Int
    var tint: Color = .ember
    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.rounded(14, .medium))
                .foregroundStyle(Color.wpMuted)
                .frame(width: 96, alignment: .leading)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.wpLine)
                    Capsule()
                        .fill(LinearGradient(colors: [tint, .amber], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(6, geo.size.width * CGFloat(shown ? Double(value) / Double(maximum) : 0)))
                }
            }
            .frame(height: 8)
            Text("\(value)")
                .font(.mono(14))
                .foregroundStyle(Color.wpText)
                .frame(width: 26, alignment: .trailing)
                .contentTransition(.numericText())
        }
        .animation(reduceMotion ? nil : Motion.soft, value: value)
        .onAppear {
            if reduceMotion { shown = true } else { withAnimation(Motion.soft.delay(0.08)) { shown = true } }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(value)")
    }
}

/// Lists enter with a short stagger, only on their first appearance.
struct Stagger: ViewModifier {
    let index: Int
    @Binding var appeared: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(appeared || reduceMotion ? 1 : 0)
            .offset(y: appeared || reduceMotion ? 0 : 18)
            .animation(reduceMotion ? nil : Motion.snappy.delay(Double(index) * 0.04), value: appeared)
    }
}

extension View {
    func stagger(_ index: Int, _ appeared: Binding<Bool>) -> some View {
        modifier(Stagger(index: index, appeared: appeared))
    }
}

/// The wordmark: capitals, tight tracking.
struct Wordmark: View {
    var size: CGFloat = 34

    var body: some View {
        Text("WARPAWNS")
            .font(.rounded(size, .black))
            .tracking(-size * 0.02)
            .foregroundStyle(
                LinearGradient(colors: [.amber, .ember], startPoint: .top, endPoint: .bottom)
            )
            .accessibilityLabel("WarPawns")
    }
}

/// The app icon inside the app, with the same rounded corners as on the home screen.
struct AppLogo: View {
    var size: CGFloat = 44
    var glow = false

    var body: some View {
        Image("AppLogo")
            .resizable()
            .interpolation(.high)
            .aspectRatio(1, contentMode: .fit)
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous).strokeBorder(Color.white.opacity(0.14), lineWidth: max(0.5, size / 120)))
            .shadow(color: glow ? Color.ember.opacity(0.45) : .black.opacity(0.25), radius: glow ? size * 0.18 : size * 0.06, y: glow ? 0 : size * 0.03)
            .accessibilityLabel("WarPawns")
    }
}

/// A stadium at night behind the arena: spotlights in the arena colour and a cool counter light,
/// bulbs along the stands and a crowd in silhouette. Drawn once, nothing animates.
struct ArenaBackdrop: View {
    var accent: Color = .ember
    /// 0 is a quiet page, 1 is a full stadium.
    var intensity: Double = 1
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let dark = scheme == .dark
            let w = size.width, h = size.height
            let rect = CGRect(origin: .zero, size: size)
            context.fill(Path(rect), with: .linearGradient(
                Gradient(colors: dark ? [Color(hex: 0x0D1018), Color(hex: 0x14110F), Color(hex: 0x0B0C10)] : [Color(hex: 0xEDE6DA), Color(hex: 0xF6F1E8), Color(hex: 0xE9E1D3)]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
            let k = intensity

            // Two spotlights: cool from the left, the arena colour from the right.
            func cone(from top: CGPoint, to bottom: CGPoint, spread: CGFloat, color: Color, alpha: Double) {
                var p = Path()
                p.move(to: CGPoint(x: top.x - 8, y: top.y))
                p.addLine(to: CGPoint(x: top.x + 8, y: top.y))
                p.addLine(to: CGPoint(x: bottom.x + spread, y: bottom.y))
                p.addLine(to: CGPoint(x: bottom.x - spread, y: bottom.y))
                p.closeSubpath()
                context.fill(p, with: .linearGradient(Gradient(colors: [color.opacity(alpha), .clear]), startPoint: top, endPoint: bottom))
            }
            let coneAlpha = (dark ? 0.22 : 0.16) * k
            cone(from: CGPoint(x: w * 0.12, y: -10), to: CGPoint(x: w * 0.42, y: h * 0.62), spread: w * 0.22, color: Color(hex: 0x55C9F0), alpha: coneAlpha)
            cone(from: CGPoint(x: w * 0.88, y: -10), to: CGPoint(x: w * 0.58, y: h * 0.62), spread: w * 0.22, color: accent, alpha: coneAlpha * 1.2)
            cone(from: CGPoint(x: w * 0.5, y: -10), to: CGPoint(x: w * 0.5, y: h * 0.5), spread: w * 0.12, color: .white, alpha: coneAlpha * 0.35)

            // Bulbs along the top of the stands, soft and out of focus.
            let bulbY = h * 0.07
            for i in 0..<9 {
                let x = w * (0.06 + Double(i) * 0.11)
                let r: CGFloat = i % 3 == 1 ? 9 : 6
                let warm = Double(i) / 8
                let tint = dark ? Color(hex: warm > 0.5 ? 0xFFC88A : 0xBFE6FF) : Color(hex: warm > 0.5 ? 0xE6A55A : 0x7FB7D6)
                context.fill(Path(ellipseIn: CGRect(x: x - r * 2.2, y: bulbY - r * 2.2, width: r * 4.4, height: r * 4.4)),
                             with: .radialGradient(Gradient(colors: [tint.opacity(0.35 * k), .clear]), center: CGPoint(x: x, y: bulbY), startRadius: 0, endRadius: r * 2.2))
                context.fill(Path(ellipseIn: CGRect(x: x - r / 2, y: bulbY - r / 2, width: r, height: r)), with: .color(tint.opacity(0.8 * k)))
            }

            // The crowd: rows of heads and shoulders, soft and out of focus, darker towards the front.
            var crowdLayer = context
            crowdLayer.addFilter(.blur(radius: 2.5))
            var rng = SeededRandom(seed: 0xC40D)
            for row in 0..<3 {
                let baseY = h * (0.15 + Double(row) * 0.045)
                let step: CGFloat = 13 + CGFloat(row) * 3
                var x: CGFloat = -step * CGFloat(rng.unit())
                var crowd = Path()
                while x < w + step {
                    let head = step * 0.32
                    let lift = CGFloat(rng.unit()) * 4
                    crowd.addEllipse(in: CGRect(x: x - head, y: baseY - head * 2.6 - lift, width: head * 2, height: head * 2))
                    crowd.addRoundedRect(in: CGRect(x: x - step * 0.48, y: baseY - head * 0.9 - lift, width: step * 0.96, height: step), cornerSize: CGSize(width: head, height: head))
                    x += step
                }
                let shade = dark ? Color.black.opacity(0.14 + Double(row) * 0.07) : Color(hex: 0x6B5E4E).opacity(0.05 + Double(row) * 0.025)
                crowdLayer.fill(crowd, with: .color(shade.opacity(k)))
            }

            // A warm pool where the stadium sits, and a vignette at the edges.
            context.fill(Path(rect), with: .radialGradient(Gradient(colors: [accent.opacity((dark ? 0.14 : 0.08) * k), .clear]),
                                                         center: CGPoint(x: w / 2, y: h * 0.42), startRadius: 0, endRadius: max(w, h) * 0.55))
            context.fill(Path(rect), with: .radialGradient(Gradient(colors: [.clear, .black.opacity(dark ? 0.45 : 0.1)]),
                                                         center: CGPoint(x: w / 2, y: h * 0.45), startRadius: min(w, h) * 0.45, endRadius: max(w, h) * 0.8))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

