import SwiftUI

struct ForgeView: View {
    @Environment(AppModel.self) private var model
    @State private var build = PawnBuild.preset(.emberLion)
    @State private var savedFlash = false
    @State private var appeared = false

    var body: some View {
        ZStack {
            ArenaBackdrop(intensity: 0.35)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenHeader(title: model.t("forge"))

                    ZStack {
                        Circle()
                            .fill(RadialGradient(colors: [Color.beast(build.core).opacity(0.32), .clear], center: .center, startRadius: 10, endRadius: 160))
                        SpinningPawn(build: build, speed: 12)
                            .padding(30)
                    }
                    .frame(height: 240)
                    .frame(maxWidth: .infinity)
                    .animation(Motion.soft, value: build)

                    Card {
                        VStack(spacing: 14) {
                            StatBar(label: model.t("attack"), value: build.stats.attack, maximum: Stats.maximum.attack)
                            StatBar(label: model.t("defense"), value: build.stats.defense, maximum: Stats.maximum.defense)
                            StatBar(label: model.t("stamina"), value: build.stats.stamina, maximum: Stats.maximum.stamina)
                            StatBar(label: model.t("weight"), value: build.stats.weight, maximum: Stats.maximum.weight)
                        }
                    }
                    .stagger(0, $appeared)

                    selector(model.t("ring"), index: 1, items: EnergyRing.allCases, selected: build.ring,
                             title: { Copy.name($0, model.lang) },
                             tint: { Color.beast($0.beast) },
                             detail: { "\(model.t("attack")) \($0.attack) · \(model.t("weight")) \($0.weight)" },
                             locked: { _ in nil }) { build.ring = $0 }

                    selector(model.t("core"), index: 2, items: Beast.allCases, selected: build.core,
                             title: { Copy.name($0, model.lang) },
                             tint: { Color.beast($0) },
                             detail: { Copy.kind($0, model.lang) },
                             locked: { beast in
                                 beast.isUnlocked(wins: model.progress.wins) ? nil : (beast.unlockWins == 1 ? model.t("wakesAtOne") : String(format: model.t("wakesAt"), beast.unlockWins))
                             }) { build.core = $0 }

                    selector(model.t("disc"), index: 3, items: ForgeDisc.allCases, selected: build.disc,
                             title: { Copy.name($0, model.lang) },
                             tint: { _ in .gold },
                             detail: { "\(model.t("defense")) \($0.defense) · \(model.t("stamina")) \($0.stamina)" },
                             locked: { _ in nil }) { build.disc = $0 }

                    selector(model.t("tip"), index: 4, items: Tip.allCases, selected: build.tip,
                             title: { Copy.name($0, model.lang) },
                             tint: { _ in .amber },
                             detail: { tipDetail($0) },
                             locked: { _ in nil }) { build.tip = $0 }

                    PrimaryButton(title: savedFlash ? model.t("saved") : model.t("save"), icon: savedFlash ? "checkmark" : "square.and.arrow.down.fill",
                                  enabled: build != model.progress.forged || savedFlash) {
                        save()
                    }
                    .padding(.top, 6)
                    .animation(Motion.snappy, value: savedFlash)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            build = model.progress.forged
            appeared = true
        }
    }

    private func tipDetail(_ tip: Tip) -> String {
        switch tip {
        case .flat: return model.t("tipFlat")
        case .semiFlat: return model.t("tipSemiFlat")
        case .needle: return model.t("tipNeedle")
        case .rubber: return model.t("tipRubber")
        }
    }

    private func save() {
        model.progress.forged = build
        model.play(.victory)
        model.buzz(.select)
        savedFlash = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.4))
            savedFlash = false
        }
    }

    private func selector<Item: Identifiable & Equatable>(
        _ label: String,
        index: Int,
        items: [Item],
        selected: Item,
        title: @escaping (Item) -> String,
        tint: @escaping (Item) -> Color,
        detail: @escaping (Item) -> String,
        locked: @escaping (Item) -> String?,
        choose: @escaping (Item) -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label.uppercased())
                .font(.rounded(12, .heavy))
                .tracking(1.2)
                .foregroundStyle(Color.wpMuted)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(items) { item in
                        let lock = locked(item)
                        let isOn = item == selected
                        Button {
                            guard lock == nil else { return }
                            model.play(.tap)
                            model.buzz(.select)
                            withAnimation(Motion.snappy) { choose(item) }
                        } label: {
                            HStack(spacing: 10) {
                                Circle()
                                    .fill(lock == nil ? tint(item) : Color.wpLine)
                                    .frame(width: 14, height: 14)
                                    .overlay(Circle().strokeBorder(Color.gold.opacity(0.8), lineWidth: 1))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(title(item))
                                        .font(.rounded(15, .bold))
                                        .foregroundStyle(lock == nil ? (isOn ? Color.ink : Color.wpText) : Color.wpMuted)
                                    Text(lock ?? detail(item))
                                        .font(.rounded(11, .medium))
                                        .foregroundStyle(isOn ? Color.ink.opacity(0.7) : Color.wpMuted)
                                        .lineLimit(1)
                                }
                                if lock != nil {
                                    Image(systemName: "lock.fill").font(.rounded(12, .bold)).foregroundStyle(Color.wpMuted)
                                }
                            }
                            .padding(.horizontal, 14)
                            .frame(minHeight: 54)
                            .background(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .fill(isOn ? AnyShapeStyle(LinearGradient(colors: [.ember, .amber], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(Color.wpCard))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(isOn ? Color.white.opacity(0.3) : Color.wpLine, lineWidth: 1)
                            )
                            .opacity(lock == nil ? 1 : 0.6)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel("\(label): \(title(item))")
                        .accessibilityValue(lock ?? detail(item))
                        .accessibilityAddTraits(isOn ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -20)
        }
        .stagger(index, $appeared)
    }
}
