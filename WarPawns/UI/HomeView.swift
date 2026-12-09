import SwiftUI

enum Destination: Hashable {
    case collection, forge, profile, campaign, tournament
}

struct HomeView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.horizontalSizeClass) private var sizeClass
    @State private var path: [Destination] = []
    @State private var showSettings = false
    @State private var showBattle = false
    @State private var showTraining = false
    @State private var daily: DailyChallenge?
    @State private var appeared = false

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Backdrop()
                ScrollView {
                    VStack(spacing: 22) {
                        header
                        if sizeClass == .regular {
                            HStack(alignment: .center, spacing: 28) {
                                stadium.frame(maxWidth: .infinity)
                                VStack(spacing: 14) {
                                    if !model.progress.hasLaunched { newHereCard }
                                    actions(columns: 2)
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .padding(.top, 40)
                        } else {
                            stadium
                            if !model.progress.hasLaunched { newHereCard }
                            actions(columns: 1)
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
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .collection: CollectionView()
                case .forge: ForgeView()
                case .profile: ProfileView()
                case .campaign: CampaignView()
                case .tournament: TournamentView()
                }
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
                .environment(model)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .fullScreenCover(isPresented: $showBattle) {
            BattleView()
                .environment(model)
        }
        .fullScreenCover(item: $daily) { challenge in
            BattleView(kind: .daily(challenge))
                .environment(model)
        }
        .fullScreenCover(isPresented: $showTraining) {
            BattleView(kind: .training)
                .environment(model)
        }
        .onAppear { appeared = true }
    }

    private var header: some View {
        HStack(alignment: .center) {
            Wordmark(size: 30)
            Spacer()
            IconButton(systemName: "gearshape.fill", label: model.t("settings")) {
                model.play(.tap)
                showSettings = true
            }
            .accessibilityIdentifier("home.settings")
        }
        .padding(.top, 8)
    }

    private var stadium: some View {
        let build = model.selectedBuild
        return VStack(spacing: 14) {
            SpinningPawn(build: build, speed: 14, showsStadium: true, orbit: true)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: sizeClass == .regular ? 400 : 330)
                .shadow(color: Color.beast(build.core).opacity(0.25), radius: 30, y: 10)
            VStack(spacing: 4) {
                Text(model.progress.selected == .forged ? model.t("custom") : Copy.name(build.core, model.lang))
                    .font(.rounded(26, .bold))
                    .foregroundStyle(Color.wpText)
                Text(Copy.kind(build.core, model.lang))
                    .font(.rounded(15, .medium))
                    .foregroundStyle(Color.beast(build.core))
                Text(model.t("tagline"))
                    .font(.rounded(13, .medium))
                    .foregroundStyle(Color.wpMuted)
                    .padding(.top, 2)
            }
            .contentTransition(.opacity)
            .animation(Motion.snappy, value: model.lang)
        }
        .padding(.top, 4)
    }

    /// Shown until the first launch: points newcomers to Training without blocking anything.
    private var newHereCard: some View {
        Button {
            model.play(.tap)
            showTraining = true
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "lightbulb.fill")
                    .foregroundStyle(Color.ember)
                Text(model.t("newHere"))
                    .font(.rounded(14, .semibold))
                    .foregroundStyle(Color.wpText)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.rounded(13, .bold))
                    .foregroundStyle(Color.wpMuted)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wpCard))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.ember.opacity(0.5)))
        }
        .buttonStyle(PressableStyle())
        .accessibilityIdentifier("home.newHere")
    }

    private var campaignDetail: String {
        let stars = model.progress.campaignStars
        guard let next = Campaign.next(stars) else { return "★ \(Campaign.totalStars(stars))/\(Campaign.encounters.count * 3)" }
        return "\(String(format: model.t("chapterLabel"), next.chapter + 1)) · \(Copy.name(next, model.lang))"
    }

    private var tournamentDetail: String {
        guard let t = model.progress.tournament, !t.isOver else { return model.t("startTournament") }
        return Copy.stage(t.stage, of: t, model.lang)
    }

    private var dailyDetail: String {
        let today = DailyChallenge.today()
        if model.progress.dailyDone(today.day) { return model.t("dailyDone") }
        let streak = model.progress.currentDailyStreak(today: today.day)
        let rival = Copy.name(today.rival.core, model.lang)
        return streak > 0 ? "\(rival) · \(String(format: model.t("dailyStreakN"), streak))" : "\(rival) · \(Copy.name(today.arena, model.lang))"
    }

    private func actions(columns: Int) -> some View {
        let items: [(String, String, String, () -> Void)] = [
            ("battle", "bolt.fill", Copy.name(Difficulty.suggested(wins: model.progress.wins), model.lang), {
                model.play(.tap); showBattle = true
            }),
            ("campaign", "flag.checkered", campaignDetail, {
                model.play(.tap); path.append(.campaign)
            }),
            ("tournament", "crown.fill", tournamentDetail, {
                model.play(.tap); path.append(.tournament)
            }),
            ("daily", "calendar", dailyDetail, {
                model.play(.tap); daily = DailyChallenge.today()
            }),
            ("training", "figure.mind.and.body", model.t("trainingDetail"), {
                model.play(.tap); showTraining = true
            }),
            ("collection", "square.grid.2x2.fill", "\(model.progress.unlocked.count)/\(Beast.allCases.count)", {
                model.play(.tap); path.append(.collection)
            }),
            ("forge", "hammer.fill", Copy.name(model.progress.forged.core, model.lang), {
                model.play(.tap); path.append(.forge)
            }),
            ("profile", "person.crop.circle.fill", "\(String(format: model.t("levelN"), model.progress.level)) · \(model.progress.coins) \(model.t("coins").lowercased())", {
                model.play(.tap); path.append(.profile)
            }),
        ]
        let grid = Array(repeating: GridItem(.flexible(), spacing: 14), count: columns)
        return LazyVGrid(columns: grid, spacing: 14) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                ActionCard(title: model.t(item.0), icon: item.1, detail: item.2, primary: index == 0, stacked: columns > 1, action: item.3)
                    .accessibilityIdentifier("home.\(item.0)")
                    .stagger(index, $appeared)
            }
        }
    }
}

struct ActionCard: View {
    let title: String
    let icon: String
    let detail: String
    var primary = false
    var stacked = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            content
            .padding(16)
            .frame(minHeight: stacked ? 150 : 82)
            .background(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .fill(primary ? AnyShapeStyle(LinearGradient(colors: [.ember, .amber], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(Color.wpCard))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 22, style: .continuous)
                    .strokeBorder(primary ? Color.white.opacity(0.25) : Color.wpLine, lineWidth: 1)
            )
            .shadow(color: primary ? Color.ember.opacity(0.3) : .black.opacity(0.06), radius: primary ? 18 : 8, y: primary ? 8 : 3)
        }
        .buttonStyle(PressableStyle())
        .accessibilityLabel(title)
        .accessibilityValue(detail)
    }

    private var iconTile: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(primary ? AnyShapeStyle(Color.ink.opacity(0.14)) : AnyShapeStyle(LinearGradient(colors: [.ember, .amber], startPoint: .topLeading, endPoint: .bottomTrailing)))
            Image(systemName: icon)
                .font(.rounded(20, .bold))
                .foregroundStyle(Color.ink)
        }
        .frame(width: 48, height: 48)
    }

    private var labels: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.rounded(19, .bold))
                .foregroundStyle(primary ? Color.ink : Color.wpText)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Text(detail)
                .font(.rounded(13, .medium))
                .foregroundStyle(primary ? Color.ink.opacity(0.7) : Color.wpMuted)
                .lineLimit(1)
        }
    }

    @ViewBuilder
    private var content: some View {
        if stacked {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    iconTile
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.rounded(15, .bold))
                        .foregroundStyle(primary ? Color.ink.opacity(0.6) : Color.wpMuted)
                }
                Spacer(minLength: 12)
                labels
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            HStack(spacing: 16) {
                iconTile
                labels
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.rounded(15, .bold))
                    .foregroundStyle(primary ? Color.ink.opacity(0.6) : Color.wpMuted)
            }
        }
    }
}

/// Shared top bar for pushed screens.
struct ScreenHeader: View {
    let title: String
    @Environment(\.dismiss) private var dismiss
    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 12) {
            IconButton(systemName: "chevron.left", label: model.t("home")) { dismiss() }
            Text(title)
                .font(.rounded(28, .bold))
                .foregroundStyle(Color.wpText)
            Spacer()
        }
        .padding(.top, 8)
    }
}
