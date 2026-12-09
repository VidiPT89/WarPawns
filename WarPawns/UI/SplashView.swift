import SwiftUI

/// The opening presentation: a pawn spins, the ember lion grows out of its centre,
/// the name rises letter by letter and the credits follow. Then it leaves for the home.
struct SplashView: View {
    let finish: () -> Void
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var start = Date()
    @State private var done = false

    private let letters = Array("WARPAWNS")
    private var duration: Double { reduceMotion ? 2.2 : 4.2 }

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = reduceMotion ? 10 : timeline.date.timeIntervalSince(start)
            content(t: t)
        }
        .background(Backdrop())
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

            stadium(t: t)
                .frame(width: 250, height: 250)

            HStack(spacing: -0.6) {
                ForEach(Array(letters.enumerated()), id: \.offset) { index, letter in
                    let p = progress(t, from: 0.3 + Double(index) * 0.125, length: 0.45)
                    Text(String(letter))
                        .font(.rounded(44, .black))
                        .foregroundStyle(LinearGradient(colors: [.amber, .ember], startPoint: .top, endPoint: .bottom))
                        .opacity(p)
                        .offset(y: (1 - p) * 26)
                }
            }
            .padding(.top, 28)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("WarPawns")

            Text(model.t("tagline"))
                .font(.rounded(17, .medium))
                .foregroundStyle(Color.wpText.opacity(0.85))
                .padding(.top, 10)
                .opacity(progress(t, from: 1.2, length: 0.5))

            Spacer(minLength: 24)

            credits
                .opacity(progress(t, from: 1.6, length: 0.6))
                .offset(y: (1 - progress(t, from: 1.6, length: 0.6)) * 22)
                .padding(.bottom, 28)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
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

    /// The mini stadium with the pawn, and the lion growing from its centre between 1.1 s and 2.4 s.
    private func stadium(t: Double) -> some View {
        Canvas { context, size in
            let dark = scheme == .dark
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let geo = Art.StadiumGeometry(center: center, radius: size.width / 2)
            Art.drawStadium(context, geo, dark: dark, pulse: beastScale(t) > 0 ? 0.5 : 0)
            let build = PawnBuild.preset(.emberLion)
            let spinUp = min(1, t / 0.8)
            let angle = reduceMotion ? 0 : t * (4 + 18 * spinUp)
            Art.drawPawn(context, at: center, radius: geo.pawnRadius * 3.1, build: build, angle: angle,
                         spin: reduceMotion ? 0 : spinUp, dark: dark)

            let s = beastScale(t)
            if s > 0.01 {
                var g = context
                if !reduceMotion {
                    // Shock ring as the beast breaks out.
                    let ringP = min(1, max(0, (t - 1.1) / 0.6))
                    let rr = geo.floor * CGFloat(0.2 + ringP * 0.9)
                    g.stroke(Path(ellipseIn: CGRect(x: center.x - rr, y: center.y - rr * geo.squash, width: rr * 2, height: rr * 2 * geo.squash)),
                             with: .color(Color.beast(.emberLion).opacity(0.7 * (1 - ringP))), lineWidth: 3)
                }
                g.opacity = min(1, s * 1.4)
                Art.drawBeast(g, .emberLion, at: CGPoint(x: center.x, y: center.y - CGFloat(s) * 22), size: geo.floor * 1.25 * CGFloat(s), dark: dark)
            }
        }
        .accessibilityHidden(true)
    }

    private func beastScale(_ t: Double) -> Double {
        if reduceMotion { return 0.5 }
        if t < 1.1 { return 0 }
        if t < 1.7 { return easeOut((t - 1.1) / 0.6) }
        if t < 2.4 { return 1 }
        if t < 2.9 { return 1 - easeIn((t - 2.4) / 0.5) }
        return 0
    }

    private func progress(_ t: Double, from: Double, length: Double) -> Double {
        easeOut(min(1, max(0, (t - from) / length)))
    }

    private func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    private func easeIn(_ x: Double) -> Double { x * x * x }
}
