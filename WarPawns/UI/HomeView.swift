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
    /// Today's challenge, kept in state so the tile turns over at midnight and on return to the app.
    @State private var today = DailyChallenge.today()
    @Environment(\.scenePhase) private var scenePhase
    @State private var appeared = false

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                ArenaBackdrop(accent: Color.beast(model.selectedBuild.core), intensity: 0.55)
                GeometryReader { screen in
                // iPad in landscape: wider content and a bigger stadium, so the sides are not left empty.
                let wide = sizeClass == .regular && screen.size.width > screen.size.height
                ScrollView {
                    VStack(spacing: 18) {
                        header
                        playerBar
                        if sizeClass == .regular {
                            HStack(alignment: wide ? .center : .top, spacing: wide ? 48 : 28) {
                                stadium(size: wide ? min(560, screen.size.height * 0.55) : 420)
                                    .frame(maxWidth: .infinity)
                                VStack(spacing: 18) {
                                    if !model.progress.hasLaunched { newHereCard }
                                    menu
                                }
                                .frame(maxWidth: .infinity)
                            }
                            .padding(.top, 12)
                        } else {
                            stadium(size: 290)
                            if !model.progress.hasLaunched { newHereCard }
                            menu
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.bottom, 32)
                    .frame(maxWidth: wide ? 1240 : 920)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: sizeClass == .regular ? screen.size.height : 0, alignment: .center)
                }
                .scrollIndicators(.hidden)
                }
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
        .onAppear {
            appeared = true
            model.music(.menu)
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { refreshDay() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged).receive(on: RunLoop.main)) { _ in
            refreshDay()
        }
    }

    private func refreshDay() {
        let now = DailyChallenge.today()
        if now.day != today.day { today = now }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            AppLogo(size: 44)
            Wordmark(size: 28)
            Spacer()
            IconButton(systemName: "gearshape.fill", label: model.t("settings")) {
                model.play(.tap)
                showSettings = true
            }
            .accessibilityIdentifier("home.settings")
        }
        .padding(.top, 8)
    }

    /// Level, XP to the next level and coins, always in sight. Opens the profile.
    private var playerBar: some View {
        let p = model.progress
        return Button {
            model.play(.tap)
            path.append(.profile)
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    Circle().fill(LinearGradient(colors: [.ember, .amber], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Text("\(p.level)")
                        .font(.rounded(18, .black))
                        .foregroundStyle(Color.ink)
                        .minimumScaleFactor(0.6)
                }
                .frame(width: 40, height: 40)
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Text(String(format: model.t("levelN"), p.level))
                            .font(.rounded(14, .bold))
                            .foregroundStyle(Color.wpText)
                        Spacer()
                        Text(p.level < Economy.maxLevel ? String(format: model.t("xpToNext"), p.xpToNext, p.level + 1) : model.t("maxLevel"))
                            .font(.rounded(11, .semibold))
                            .foregroundStyle(Color.wpMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.wpLine)
                            Capsule()
                                .fill(LinearGradient(colors: [.ember, .amber], startPoint: .leading, endPoint: .trailing))
                                .frame(width: max(6, geo.size.width * CGFloat(p.levelFraction)))
                        }
                    }
                    .frame(height: 6)
                }
                HStack(spacing: 5) {
                    Image(systemName: "circle.hexagongrid.fill")
                        .foregroundStyle(Color.amber)
                    Text("\(p.coins)")
                        .font(.mono(15, .bold))
                        .foregroundStyle(Color.wpText)
                        .contentTransition(.numericText())
                }
                .padding(.horizontal, 10)
                .frame(height: 32)
                .background(Capsule().fill(Color.wpBackground.opacity(0.6)))
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.wpCard.opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.wpLine))
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("home.playerBar")
    }

    private func stadium(size: CGFloat) -> some View {
        let build = model.selectedBuild
        return VStack(spacing: 12) {
            SpinningPawn(build: build, speed: 14, showsStadium: true, orbit: true)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: size)
                .shadow(color: Color.beast(build.core).opacity(0.3), radius: 30, y: 10)
            VStack(spacing: 3) {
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
        if model.progress.dailyDone(today.day) { return model.t("dailyDone") }
        let streak = model.progress.currentDailyStreak(today: today.day)
        let rival = Copy.name(today.rival.core, model.lang)
        return streak > 0 ? "\(rival) · \(String(format: model.t("dailyStreakN"), streak))" : "\(rival) · \(Copy.name(today.arena, model.lang))"
    }

    private var dailyIsNew: Bool { !model.progress.dailyDone(today.day) }

    private var menu: some View {
        VStack(alignment: .leading, spacing: 14) {
            ActionCard(title: model.t("battle"), icon: "bolt.fill", detail: Copy.name(Difficulty.suggested(wins: model.progress.wins), model.lang), primary: true) {
                model.play(.tap); showBattle = true
            }
            .accessibilityIdentifier("home.battle")
            .stagger(0, $appeared)

            sectionTitle(model.t("play"))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ModeTile(title: model.t("campaign"), icon: "flag.checkered", detail: campaignDetail, tint: .ember) {
                    model.play(.tap); path.append(.campaign)
                }
                .accessibilityIdentifier("home.campaign")
                .stagger(1, $appeared)
                ModeTile(title: model.t("tournament"), icon: "crown.fill", detail: tournamentDetail, tint: .gold) {
                    model.play(.tap); path.append(.tournament)
                }
                .accessibilityIdentifier("home.tournament")
                .stagger(2, $appeared)
                ModeTile(title: model.t("daily"), icon: "calendar", detail: dailyDetail, tint: Color(hex: 0x55C9F0), badge: dailyIsNew ? model.t("new") : nil) {
                    model.play(.tap); refreshDay(); daily = today
                }
                .accessibilityIdentifier("home.daily")
                .stagger(3, $appeared)
                ModeTile(title: model.t("training"), icon: "figure.mind.and.body", detail: model.t("trainingDetail"), tint: Color(hex: 0x6FCF83)) {
                    model.play(.tap); showTraining = true
                }
                .accessibilityIdentifier("home.training")
                .stagger(4, $appeared)
            }

            sectionTitle(model.t("arsenal"))
            HStack(spacing: 12) {
                SmallTile(title: model.t("collection"), icon: "square.grid.2x2.fill", detail: "\(model.progress.unlocked.count)/\(Beast.allCases.count)", tint: Color(hex: 0x9A86F5)) {
                    model.play(.tap); path.append(.collection)
                }
                .accessibilityIdentifier("home.collection")
                .stagger(5, $appeared)
                SmallTile(title: model.t("forge"), icon: "hammer.fill", detail: Copy.name(model.progress.forged.core, model.lang), tint: .amber) {
                    model.play(.tap); path.append(.forge)
                }
                .accessibilityIdentifier("home.forge")
                .stagger(6, $appeared)
                SmallTile(title: model.t("profile"), icon: "person.crop.circle.fill", detail: "\(model.progress.achievements.count)/\(Achievement.allCases.count) ★", tint: Color(hex: 0xE5484D)) {
                    model.play(.tap); path.append(.profile)
                }
                .accessibilityIdentifier("home.profile")
                .stagger(7, $appeared)
            }
        }
    }

    private func sectionTitle(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.rounded(12, .heavy))
            .tracking(1.5)
            .foregroundStyle(Color.wpMuted)
            .padding(.top, 4)
            .accessibilityAddTraits(.isHeader)
    }
}

/// A mode in the home grid: a coloured icon, the name and one line of where you stand.
struct ModeTile: View {
    let title: String
    let icon: String
    let detail: String
    let tint: Color
    var badge: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(LinearGradient(colors: [tint, tint.opacity(0.7)], startPoint: .topLeading, endPoint: .bottomTrailing))
                        Image(systemName: icon)
                            .font(.rounded(18, .bold))
                            .foregroundStyle(Color.ink)
                    }
                    .frame(width: 40, height: 40)
                    .shadow(color: tint.opacity(0.4), radius: 8, y: 3)
                    Spacer()
                    if let badge {
                        Text(badge.uppercased())
                            .font(.rounded(10, .heavy))
                            .tracking(0.5)
                            .foregroundStyle(Color.ink)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(tint))
                    }
                }
                Spacer(minLength: 0)
                Text(title)
                    .font(.rounded(17, .bold))
                    .foregroundStyle(Color.wpText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(detail)
                    .font(.rounded(12, .medium))
                    .foregroundStyle(Color.wpMuted)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 30, alignment: .topLeading)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 140, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(Color.wpCard.opacity(0.94))
                    .overlay(alignment: .topTrailing) {
                        Circle().fill(tint.opacity(0.12)).frame(width: 90, height: 90).offset(x: 30, y: -30)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            )
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(badge != nil ? tint.opacity(0.6) : Color.wpLine))
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(badge.map { "\($0), \(detail)" } ?? detail)
    }
}

/// A smaller tile for the collection, the forge and the profile.
struct SmallTile: View {
    let title: String
    let icon: String
    let detail: String
    let tint: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.rounded(20, .bold))
                    .foregroundStyle(tint)
                    .frame(height: 26)
                Text(title)
                    .font(.rounded(14, .bold))
                    .foregroundStyle(Color.wpText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Text(detail)
                    .font(.rounded(11, .medium))
                    .foregroundStyle(Color.wpMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 6)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wpCard.opacity(0.94)))
            .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.wpLine))
        }
        .buttonStyle(PressableStyle())
        .accessibilityElement(children: .combine)
        .accessibilityLabel(title)
        .accessibilityValue(detail)
    }
}

struct ActionCard: View {
    let title: String
    let icon: String
    let detail: String
    var primary = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            content
            .padding(16)
            .frame(minHeight: 82)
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

    private var content: some View {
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
