import SwiftUI

struct CollectionView: View {
    @Environment(AppModel.self) private var model
    @State private var appeared = false
    @State private var open: Beast?

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        ZStack {
            ArenaBackdrop(intensity: 0.35)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenHeader(title: model.t("collection"))
                    Text("\(model.progress.unlocked.count)/\(Beast.allCases.count)")
                        .font(.mono(14))
                        .foregroundStyle(Color.wpMuted)
                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(Array(Beast.allCases.enumerated()), id: \.element) { index, beast in
                            tile(beast)
                                .stagger(index, $appeared)
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 880)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { appeared = true }
        .sheet(item: $open) { beast in
            BeastSheet(beast: beast)
                .environment(model)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
    }

    private func tile(_ beast: Beast) -> some View {
        let unlocked = beast.isUnlocked(wins: model.progress.wins)
        return Button {
            model.play(.tap)
            open = beast
        } label: {
            VStack(spacing: 10) {
                ZStack {
                    if unlocked {
                        Circle()
                            .fill(RadialGradient(colors: [Color.beast(beast).opacity(0.3), .clear], center: .center, startRadius: 4, endRadius: 70))
                        SpinningPawn(build: PawnBuild.preset(beast), speed: 9)
                            .padding(14)
                    } else {
                        BeastArt(beast: beast, silhouette: true, glow: false)
                    }
                }
                .frame(height: 110)
                VStack(spacing: 2) {
                    Text(unlocked ? Copy.name(beast, model.lang) : "???")
                        .font(.rounded(17, .bold))
                        .foregroundStyle(unlocked ? Color.wpText : Color.wpMuted)
                    Text(unlocked ? Copy.kind(beast, model.lang) : Copy.winsToGo(model.progress.winsToGo(beast), model.lang))
                        .font(.rounded(12, .medium))
                        .foregroundStyle(unlocked ? Color.beast(beast) : Color.wpMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Color.wpCard))
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(unlocked ? Color.beast(beast).opacity(0.45) : Color.wpLine, lineWidth: 1)
            )
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(unlocked ? Copy.fullName(beast, model.lang) : model.t("locked"))
        .accessibilityValue(unlocked ? "" : Copy.winsToGo(model.progress.winsToGo(beast), model.lang))
    }
}

/// A beast's page: large art, its words and four bars that fill as it appears.
struct BeastSheet: View {
    let beast: Beast
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var rise = false

    var body: some View {
        let unlocked = beast.isUnlocked(wins: model.progress.wins)
        let stats = PawnBuild.preset(beast).stats
        ZStack {
            ArenaBackdrop(intensity: 0.35)
            ScrollView {
                VStack(spacing: 18) {
                    HStack {
                        Spacer()
                        IconButton(systemName: "xmark", label: model.t("close")) { dismiss() }
                    }
                    ZStack {
                        Circle()
                            .fill(RadialGradient(colors: [Color.beast(beast).opacity(unlocked ? 0.35 : 0.05), .clear], center: .center, startRadius: 10, endRadius: 170))
                        BeastArt(beast: beast, silhouette: !unlocked)
                            .scaleEffect(rise || reduceMotion ? 1 : 0.4)
                            .opacity(rise || reduceMotion ? 1 : 0)
                    }
                    .frame(height: 260)

                    VStack(spacing: 6) {
                        Text(unlocked ? Copy.name(beast, model.lang) : "???")
                            .font(.rounded(32, .heavy))
                            .foregroundStyle(Color.wpText)
                        Text(unlocked ? Copy.kind(beast, model.lang) : Copy.text("locked", model.lang))
                            .font(.rounded(16, .semibold))
                            .foregroundStyle(unlocked ? Color.beast(beast) : Color.wpMuted)
                    }

                    if unlocked {
                        Text(Copy.lore(beast, model.lang))
                            .font(.rounded(17, .regular))
                            .foregroundStyle(Color.wpText.opacity(0.9))
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)

                        HStack(spacing: 8) {
                            Image(systemName: "sparkles")
                            Text(Copy.power(beast, model.lang))
                        }
                        .font(.rounded(14, .semibold))
                        .foregroundStyle(Color.ink)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Capsule().fill(LinearGradient(colors: [.ember, .amber], startPoint: .leading, endPoint: .trailing)))

                        Card {
                            VStack(spacing: 14) {
                                StatBar(label: model.t("attack"), value: stats.attack, maximum: Stats.maximum.attack, tint: Color.beast(beast))
                                StatBar(label: model.t("defense"), value: stats.defense, maximum: Stats.maximum.defense, tint: Color.beast(beast))
                                StatBar(label: model.t("stamina"), value: stats.stamina, maximum: Stats.maximum.stamina, tint: Color.beast(beast))
                                StatBar(label: model.t("weight"), value: stats.weight, maximum: Stats.maximum.weight, tint: Color.beast(beast))
                            }
                        }
                    } else {
                        Text(Copy.winsToGo(model.progress.winsToGo(beast), model.lang))
                            .font(.rounded(17, .semibold))
                            .foregroundStyle(Color.wpMuted)
                            .padding(.top, 6)
                    }
                }
                .padding(20)
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
            }
        }
        .onAppear {
            withAnimation(Motion.pop.delay(0.05)) { rise = true }
            if unlocked {
                model.play(.beast(beast))
            }
        }
    }
}
