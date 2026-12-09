import SwiftUI

/// The opening presentation: stadium lights come up, the app icon lands with a flash and a shine,
/// the tagline and the credits follow. Then it leaves for the home.
struct SplashView: View {
    let finish: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var done = false

    private var duration: Double { reduceMotion ? 2.2 : 3.6 }

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = reduceMotion ? 10 : timeline.date.timeIntervalSince(start)
            content(t: t)
        }
        .background(ArenaBackdrop(accent: Color.ember, intensity: 1))
        .task {
            try? await Task.sleep(for: .seconds(duration))
            leave()
        }
    }

    private func leave() {
        guard !done else { return }
        done = true
        finish()
    }

    @ViewBuilder
    private func content(t: Double) -> some View {
        let land = progress(t, from: 0.15, length: 0.55)
        let overshoot = reduceMotion ? 1 : 1 + 0.12 * sin(min(1, land) * .pi)
        VStack(spacing: 0) {
            HStack {
                Spacer()
                Button(model.t("skip")) { leave() }
                    .font(.rounded(15, .semibold))
                    .foregroundStyle(Color.wpMuted)
                    .frame(minWidth: 64, minHeight: 44)
                    .buttonStyle(PressableStyle())
            }
            .padding(.horizontal, 20)

            Spacer(minLength: 12)

            ZStack {
                // A ring of light that bursts as the icon lands.
                let burst = progress(t, from: 0.55, length: 0.7)
                Circle()
                    .stroke(Color.amber.opacity(0.6 * (1 - burst)), lineWidth: 3)
                    .frame(width: 230 + 160 * burst, height: 230 + 160 * burst)
                    .opacity(reduceMotion ? 0 : (t > 0.55 ? 1 : 0))
                Circle()
                    .fill(RadialGradient(colors: [Color.ember.opacity(0.45), .clear], center: .center, startRadius: 20, endRadius: 200))
                    .frame(width: 400, height: 400)
                    .opacity(land)
                AppLogo(size: 220, glow: true)
                    .overlay(shine(t: t).clipShape(RoundedRectangle(cornerRadius: 220 * 0.2237, style: .continuous)))
                    .scaleEffect((0.55 + 0.45 * land) * overshoot)
                    .opacity(land)
            }
            .frame(height: 330)

            Text(model.t("tagline"))
                .font(.rounded(18, .semibold))
                .foregroundStyle(Color.wpText.opacity(0.9))
                .padding(.top, 18)
                .opacity(progress(t, from: 0.9, length: 0.5))
                .offset(y: (1 - progress(t, from: 0.9, length: 0.5)) * 14)

            Spacer(minLength: 24)

            credits
                .opacity(progress(t, from: 1.3, length: 0.6))
                .offset(y: (1 - progress(t, from: 1.3, length: 0.6)) * 22)
                .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// A diagonal band of light that crosses the icon once.
    private func shine(t: Double) -> some View {
        let p = reduceMotion ? 2 : (t - 0.9) / 0.7
        return GeometryReader { geo in
            LinearGradient(colors: [.clear, .white.opacity(0.55), .clear], startPoint: .leading, endPoint: .trailing)
                .frame(width: geo.size.width * 0.35)
                .rotationEffect(.degrees(20))
                .offset(x: -geo.size.width * 0.5 + CGFloat(p) * geo.size.width * 1.6)
                .opacity(p > 0 && p < 1 ? 1 : 0)
        }
        .allowsHitTesting(false)
    }

    private var credits: some View {
        VStack(spacing: 8) {
            Text(Copy.author)
                .font(.rounded(15, .semibold))
                .foregroundStyle(Color.wpText)
            Link(Copy.site, destination: URL(string: Copy.site)!)
                .font(.rounded(14, .medium))
                .foregroundStyle(Color.ember)
                .frame(minHeight: 28)
            Link(Copy.github, destination: URL(string: Copy.github)!)
                .font(.rounded(14, .medium))
                .foregroundStyle(Color.ember)
                .frame(minHeight: 28)
        }
    }

    private func progress(_ t: Double, from: Double, length: Double) -> Double {
        let x = min(1, max(0, (t - from) / length))
        return 1 - pow(1 - x, 3)
    }
}
