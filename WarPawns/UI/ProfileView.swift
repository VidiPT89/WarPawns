import SwiftUI

/// Level, Spirit Coins, records, achievements and the trail shop.
struct ProfileView: View {
    @Environment(AppModel.self) private var model
    @State private var appeared = false

    private let columns = [GridItem(.adaptive(minimum: 150), spacing: 14)]

    var body: some View {
        let p = model.progress
        let items: [(String, String, Int)] = [
            ("wins", "trophy.fill", p.wins),
            ("losses", "xmark.shield.fill", p.losses),
            ("draws", "equal.circle.fill", p.draws),
            ("ringOuts", "circle.dashed", p.ringOuts),
            ("bursts", "sparkles", p.bursts),
            ("bestStreak", "flame.fill", p.bestStreak),
            ("streak", "bolt.fill", p.streak),
            ("campaignStars", "star.fill", Campaign.totalStars(p.campaignStars)),
            ("tournamentsWon", "crown.fill", p.tournamentsWon),
            ("dailyWins", "calendar", p.dailyWins),
            ("perfectLaunches", "star.circle.fill", p.perfectLaunches),
            ("counters", "arrow.uturn.forward.circle.fill", p.counters),
        ]
        ZStack {
            ArenaBackdrop(intensity: 0.35)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenHeader(title: model.t("profile"))

                    levelCard(p)
                        .stagger(0, $appeared)

                    if p.isEmpty {
                        VStack(spacing: 14) {
                            SpinningPawn(build: model.selectedBuild, speed: 3)
                                .frame(width: 120, height: 120)
                                .opacity(0.8)
                            Text(model.t("emptyRecords"))
                                .font(.rounded(17, .medium))
                                .foregroundStyle(Color.wpMuted)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                        .stagger(0, $appeared)
                    } else {
                        winRate(p)
                            .stagger(1, $appeared)
                    }

                    LazyVGrid(columns: columns, spacing: 14) {
                        ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                            Card {
                                VStack(alignment: .leading, spacing: 10) {
                                    Image(systemName: item.1)
                                        .font(.rounded(18, .bold))
                                        .foregroundStyle(Color.ember)
                                    Text("\(item.2)")
                                        .font(.mono(34, .bold))
                                        .foregroundStyle(Color.wpText)
                                        .contentTransition(.numericText())
                                    Text(model.t(item.0))
                                        .font(.rounded(14, .medium))
                                        .foregroundStyle(Color.wpMuted)
                                        .lineLimit(1)
                                        .minimumScaleFactor(0.8)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .stagger(index + 1, $appeared)
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(model.t(item.0))
                            .accessibilityValue("\(item.2)")
                        }
                    }

                    sectionTitle(model.t("achievements"), detail: "\(p.achievements.count)/\(Achievement.allCases.count)")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 12)], spacing: 12) {
                        ForEach(Achievement.allCases) { achievement in
                            achievementRow(achievement, earned: p.achievements.contains(achievement))
                        }
                    }

                    sectionTitle(model.t("trails"), detail: nil)
                    Text(model.t("trailsHint"))
                        .font(.rounded(14, .medium))
                        .foregroundStyle(Color.wpMuted)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                        ForEach(TrailStyle.allCases) { style in
                            trailCard(style, p)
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
    }

    private func sectionTitle(_ title: String, detail: String?) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.rounded(20, .bold))
                .foregroundStyle(Color.wpText)
            Spacer()
            if let detail {
                Text(detail)
                    .font(.mono(14, .medium))
                    .foregroundStyle(Color.wpMuted)
            }
        }
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func levelCard(_ p: Progress) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .center, spacing: 14) {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [.ember, .amber], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Text("\(p.level)")
                            .font(.mono(24, .bold))
                            .foregroundStyle(Color.ink)
                    }
                    .frame(width: 58, height: 58)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(String(format: model.t("levelN"), p.level))
                            .font(.rounded(20, .bold))
                            .foregroundStyle(Color.wpText)
                        Text(p.level >= Economy.maxLevel ? model.t("maxLevel") : String(format: model.t("xpToNext"), p.xpToNext, p.level + 1))
                            .font(.rounded(13, .medium))
                            .foregroundStyle(Color.wpMuted)
                    }
                    Spacer(minLength: 0)
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 5) {
                            Image(systemName: "circle.hexagongrid.fill").foregroundStyle(Color.amber)
                            Text("\(p.coins)")
                                .font(.mono(20, .bold))
                                .foregroundStyle(Color.wpText)
                                .contentTransition(.numericText())
                        }
                        Text(model.t("spiritCoins"))
                            .font(.rounded(11, .medium))
                            .foregroundStyle(Color.wpMuted)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(model.t("spiritCoins"))
                    .accessibilityValue("\(p.coins)")
                }
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.wpLine)
                        Capsule()
                            .fill(LinearGradient(colors: [.ember, .amber], startPoint: .leading, endPoint: .trailing))
                            .frame(width: max(6, geo.size.width * CGFloat(appeared ? p.levelFraction : 0)))
                            .animation(Motion.soft.delay(0.1), value: appeared)
                    }
                }
                .frame(height: 8)
                .accessibilityHidden(true)
                Text(model.t("earnHint"))
                    .font(.rounded(12, .medium))
                    .foregroundStyle(Color.wpMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func achievementRow(_ achievement: Achievement, earned: Bool) -> some View {
        HStack(spacing: 12) {
            ZStack {
                Circle().fill(earned ? AnyShapeStyle(LinearGradient(colors: [.ember, .amber], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.wpLine))
                Image(systemName: earned ? achievement.symbol : "lock.fill")
                    .font(.rounded(16, .bold))
                    .foregroundStyle(earned ? Color.ink : Color.wpMuted)
            }
            .frame(width: 42, height: 42)
            VStack(alignment: .leading, spacing: 2) {
                Text(Copy.name(achievement, model.lang))
                    .font(.rounded(15, .bold))
                    .foregroundStyle(earned ? Color.wpText : Color.wpMuted)
                Text(Copy.detail(achievement, model.lang))
                    .font(.rounded(13, .medium))
                    .foregroundStyle(Color.wpMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wpCard))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(earned ? Color.ember.opacity(0.5) : Color.wpLine))
        .accessibilityElement(children: .combine)
        .accessibilityValue(earned ? "✓" : model.t("locked"))
    }

    private func trailCard(_ style: TrailStyle, _ p: Progress) -> some View {
        let owned = p.ownedTrails.contains(style)
        let inUse = p.trail == style
        let affordable = p.coins >= style.cost
        let colors = (style.colors ?? [p.forged.core.colorHex, model.selectedBuild.core.colorHex]).map { Color(hex: $0) }
        return Button {
            if owned {
                guard !inUse else { return }
                model.play(.tap)
                model.buzz(.select)
                model.progress.trail = style
            } else if affordable {
                model.play(.tap)
                model.buzz(.beast)
                withAnimation(Motion.snappy) { _ = model.progress.buy(style) }
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                Capsule()
                    .fill(LinearGradient(colors: colors.count > 1 ? colors : colors + colors, startPoint: .leading, endPoint: .trailing))
                    .frame(height: 12)
                    .overlay(alignment: .trailing) {
                        Circle().fill(Color.wpText).frame(width: 16, height: 16).offset(x: 2)
                    }
                Text(Copy.name(style, model.lang))
                    .font(.rounded(15, .bold))
                    .foregroundStyle(Color.wpText)
                HStack(spacing: 4) {
                    if inUse {
                        Image(systemName: "checkmark.circle.fill")
                        Text(model.t("equipped"))
                    } else if owned {
                        Text(model.t("equip"))
                    } else {
                        Image(systemName: "circle.hexagongrid.fill")
                        Text("\(style.cost) · \(model.t("buy"))")
                    }
                }
                .font(.rounded(13, .semibold))
                .foregroundStyle(inUse ? Color.ember : (owned || affordable ? Color.wpText : Color.wpMuted))
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wpCard))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(inUse ? Color.ember : Color.wpLine, lineWidth: inUse ? 2 : 1))
            .opacity(owned || affordable ? 1 : 0.6)
        }
        .buttonStyle(PressableStyle())
        .disabled(!owned && !affordable)
        .accessibilityLabel(Copy.name(style, model.lang))
        .accessibilityValue(inUse ? model.t("equipped") : owned ? model.t("equip") : "\(style.cost) \(model.t("coins"))")
    }

    private func winRate(_ p: Progress) -> some View {
        let total = p.wins + p.losses
        let rate = total == 0 ? 0 : Double(p.wins) / Double(total)
        return Card {
            HStack(spacing: 18) {
                ZStack {
                    Circle().stroke(Color.wpLine, lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: appeared ? rate : 0)
                        .stroke(LinearGradient(colors: [.ember, .amber], startPoint: .top, endPoint: .bottom), style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .animation(Motion.soft.delay(0.1), value: appeared)
                    Text("\(Int((rate * 100).rounded()))%")
                        .font(.mono(18, .bold))
                        .foregroundStyle(Color.wpText)
                }
                .frame(width: 86, height: 86)
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(p.wins)–\(p.losses)")
                        .font(.mono(28, .bold))
                        .foregroundStyle(Color.wpText)
                    Text("\(model.t("wins")) – \(model.t("losses"))")
                        .font(.rounded(14, .medium))
                        .foregroundStyle(Color.wpMuted)
                }
                Spacer()
            }
        }
    }
}
