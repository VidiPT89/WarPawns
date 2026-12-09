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
    static let wpCardRaised = Color(uiColor: .dynamic(dark: 0x1F232C, light: 0xFFFFFF))
    static let wpText = Color(uiColor: .dynamic(dark: 0xF4EFE6, light: 0x1C1714))
    static let wpMuted = Color(uiColor: .dynamic(dark: 0x9C978E, light: 0x6E655C))
    static let wpLine = Color(uiColor: .dynamic(dark: 0x2A2E38, light: 0xE6DCCB))
    static let wpMetal = Color(uiColor: .dynamic(dark: 0x2B2F37, light: 0xD9D2C6))
    static let wpMetalDeep = Color(uiColor: .dynamic(dark: 0x15171C, light: 0xB9B0A2))
    static let wpFloor = Color(uiColor: .dynamic(dark: 0x1A1D24, light: 0xEDE6D9))
    static let wpGlow = Color(uiColor: .dynamic(dark: 0xE8701F, light: 0xF6BD58))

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

/// The page background: a warm glow behind the stadium.
struct Backdrop: View {
    var body: some View {
        ZStack {
            Color.wpBackground
            RadialGradient(colors: [Color.wpGlow.opacity(0.16), .clear], center: .top, startRadius: 10, endRadius: 520)
            RadialGradient(colors: [Color.gold.opacity(0.08), .clear], center: .bottomTrailing, startRadius: 10, endRadius: 420)
        }
        .ignoresSafeArea()
    }
}
