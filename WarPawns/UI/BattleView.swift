import SwiftUI

/// Where a battle comes from: a quick match, training, a campaign encounter, a tournament bout or the daily challenge.
enum BattleKind: Equatable {
    case quick, training
    case campaign(Encounter)
    case tournament(rival: PawnBuild, level: Difficulty, arena: Arena, isFinal: Bool, stage: String)
    case daily(DailyChallenge)
}

/// Battle: choose, count down, launch with the ripcord, fight with dash, guard and summon, result.
/// In training the rival is an idle dummy, rounds loop and nothing is recorded.
struct BattleView: View {
    enum Phase: Equatable {
        case pick, intro, countdown(Int), ripcord, fight, banner(RoundResult), result
    }

    var kind: BattleKind = .quick
    /// Called once when the match is decided, before the result screen.
    var onFinish: ((Match) -> Void)? = nil
    /// Called when the player quits a match that has started and is not decided. Set only where quitting counts as a loss.
    var onForfeit: (() -> Void)? = nil

    private var training: Bool { kind == .training }
    private var isQuick: Bool { kind == .quick }

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver

    @State private var phase: Phase = .pick
    @State private var choice: PawnChoice = .preset(.emberLion)
    @State private var difficulty: Difficulty = .rookie
    @State private var arena: Arena = .emberColiseum
    @State private var seed: UInt64 = UInt64.random(in: 1...UInt64.max)
    @State private var match: Match?
    @State private var director: ArenaDirector?
    @State private var newBeasts: [Beast] = []
    @State private var reward: Reward?
    @State private var blocks = 0
    @State private var arenaStatus = ""
    @State private var pickAppeared = false
    @State private var paused = false
    @State private var goFlash = false
    @State private var tutorialStep = 0
    /// Bumps on every new round, so stale timers from a previous round do nothing.
    @State private var roundToken = 0

    // Ripcord.
    @State private var pull: CGSize = .zero
    @State private var pulling = false
    @State private var lastClashBuzz = Date.distantPast

    private let maxPull: CGFloat = 210

    var body: some View {
        ZStack {
            ArenaBackdrop(accent: Color(hex: arena.accentHex), intensity: phase == .pick || phase == .result ? 0.45 : 1)
            switch phase {
            case .pick:
                pickScreen
                    .transition(.asymmetric(insertion: .move(edge: .leading).combined(with: .opacity), removal: .opacity))
            case .result:
                resultScreen
                    .transition(.scale(scale: 0.94).combined(with: .opacity))
            default:
                stadiumScreen
                    .transition(.opacity)
            }
            if paused { pauseOverlay.transition(.opacity).zIndex(2) }
        }
        .animation(reduceMotion ? nil : Motion.snappy, value: phase)
        .animation(Motion.snappy, value: paused)
        .onAppear {
            choice = model.progress.selected
            difficulty = Difficulty.suggested(wins: model.progress.wins)
            arena = training ? .training : Arena.pick(wins: model.progress.wins, seed: seed)
            switch kind {
            case .campaign(let encounter):
                difficulty = encounter.difficulty
                arena = encounter.arena
            case .tournament(_, let level, let stageArena, _, _):
                difficulty = level
                arena = stageArena
            case .daily(let daily):
                difficulty = daily.difficulty
                arena = daily.arena
            default:
                break
            }
            if !available.contains(choice), let first = available.first { choice = first }
            pickAppeared = true
        }
        .onDisappear {
            // Stop everything this battle started: pending countdowns, the simulation and its event callback.
            roundToken += 1
            director?.running = false
            director?.onEvents = nil
            model.music(.menu)
        }
        .onChange(of: phase) { _, newPhase in announce(newPhase) }
        .onChange(of: paused) { _, value in model.sounds.duck(value) }
        .onChange(of: scenePhase) { _, newPhase in
            // Leaving the foreground pauses the battle; coming back waits for the player.
            guard newPhase != .active else { return }
            // A pull cut short by the system never reaches onEnded: drop it.
            if pulling {
                pulling = false
                pull = .zero
                director?.windUp[0] = 0.15
            }
            if isLive { setPaused(true) }
        }
    }

    private var isLive: Bool {
        switch phase {
        case .intro, .ripcord, .fight, .countdown: return true
        default: return false
        }
    }

    private func setPaused(_ value: Bool) {
        paused = value
        director?.paused = value
        if value { director?.battle.steer = .zero }
    }

    // MARK: Pick

    private var available: [PawnChoice] {
        let all = model.progress.unlocked.map { PawnChoice.preset($0) } + [.forged]
        // Against a set rival, keep its beast out of the player's hands, so a bout is never a mirror.
        guard let rivalCore = fixedRival?.core else { return all }
        let other = all.filter { model.progress.build(for: $0).core != rivalCore }
        return other.isEmpty ? all : other
    }

    /// The rival when the mode sets it (campaign, tournament, daily).
    private var fixedRival: PawnBuild? {
        switch kind {
        case .campaign(let encounter): return encounter.rival
        case .tournament(let rival, _, _, _, _): return rival
        case .daily(let daily): return daily.rival
        case .quick, .training: return nil
        }
    }

    private var rivalBuild: PawnBuild {
        switch kind {
        case .campaign(let encounter): return encounter.rival
        case .tournament(let rival, _, _, _, _): return rival
        case .daily(let daily): return daily.rival
        default: return PawnBuild.preset(Match.rivalBeast(difficulty: difficulty, wins: model.progress.wins, seed: seed, avoiding: model.progress.build(for: choice).core))
        }
    }

    private var pickTitle: String {
        switch kind {
        case .quick: return model.t("choosePawn")
        case .training: return model.t("training")
        case .campaign: return model.t("campaign")
        case .tournament(_, _, _, _, let stage): return stage
        case .daily: return model.t("daily")
        }
    }

    private func label(_ choice: PawnChoice) -> String {
        switch choice {
        case .preset(let beast): return Copy.name(beast, model.lang)
        case .forged: return model.t("custom")
        }
    }

    private var pickScreen: some View {
        let build = model.progress.build(for: choice)
        return VStack(spacing: 0) {
            HStack {
                IconButton(systemName: "xmark", label: model.t("home")) { dismiss() }
                    .accessibilityIdentifier("battle.close")
                Spacer()
                Text(pickTitle)
                    .font(.rounded(18, .bold))
                    .foregroundStyle(Color.wpText)
                Spacer()
                Color.clear.frame(width: 44, height: 44)
            }
            .padding(.horizontal, 20)
            .padding(.top, 8)

            ScrollView {
                VStack(spacing: 18) {
                    if training {
                        Label(model.t("trainingDetail"), systemImage: "figure.mind.and.body")
                            .font(.rounded(15, .semibold))
                            .foregroundStyle(Color.wpMuted)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(14)
                            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.wpCard))
                            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.wpLine))
                    } else {
                        if case .campaign(let encounter) = kind { encounterCard(encounter) }
                        if case .daily(let daily) = kind { dailyCard(daily) }
                        rivalCard
                    }

                    ZStack {
                        Circle()
                            .fill(RadialGradient(colors: [Color.beast(build.core).opacity(0.35), .clear], center: .center, startRadius: 10, endRadius: 170))
                        SpinningPawn(build: build, speed: 13)
                            .padding(34)
                            .id(choice)
                            .transition(.scale(scale: 0.7).combined(with: .opacity))
                    }
                    .frame(height: 210)
                    .animation(Motion.pop, value: choice)

                    VStack(spacing: 4) {
                        Text(label(choice))
                            .font(.rounded(28, .bold))
                            .foregroundStyle(Color.wpText)
                        Text(Copy.power(build.core, model.lang))
                            .font(.rounded(14, .medium))
                            .foregroundStyle(Color.beast(build.core))
                    }
                    .contentTransition(.opacity)

                    pawnRow

                    if isQuick {
                        arenaRow

                        VStack(alignment: .leading, spacing: 8) {
                            Text(model.t("rivalLevel"))
                                .font(.rounded(13, .semibold))
                                .foregroundStyle(Color.wpMuted)
                            Picker(model.t("rivalLevel"), selection: $difficulty) {
                                ForEach(Difficulty.allCases) { level in
                                    Text(Copy.name(level, model.lang)).tag(level)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: difficulty) { _, _ in model.buzz(.select) }
                        }
                    }
                }
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 20)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)

            PrimaryButton(title: model.t("ripcord"), icon: "arrow.down.to.line") {
                startMatch()
            }
            .accessibilityIdentifier("battle.start")
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
            .frame(maxWidth: 640)
        }
    }

    private var rivalCard: some View {
        HStack(spacing: 12) {
            SpinningPawn(build: rivalBuild, speed: -10)
                .frame(width: 58, height: 58)
            VStack(alignment: .leading, spacing: 2) {
                Text((isQuick ? Copy.name(difficulty, model.lang) : "\(Copy.name(difficulty, model.lang)) · \(Copy.name(arena, model.lang))").uppercased())
                    .font(.rounded(12, .heavy))
                    .tracking(1)
                    .foregroundStyle(Color.ember)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(Copy.fullName(rivalBuild.core, model.lang))
                    .font(.rounded(16, .semibold))
                    .foregroundStyle(Color.wpText)
            }
            Spacer()
            Text("VS")
                .font(.rounded(20, .black))
                .foregroundStyle(Color.wpMuted)
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.wpCard))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.wpLine))
        .animation(Motion.snappy, value: rivalBuild)
        .accessibilityElement(children: .combine)
    }

    /// The pawns in a row: the chosen one at 1, the others at 0.86.
    private var pawnRow: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 12) {
                    ForEach(Array(available.enumerated()), id: \.element) { index, item in
                        Button {
                            model.play(.tap)
                            model.buzz(.select)
                            withAnimation(Motion.pop) { choice = item }
                            withAnimation { proxy.scrollTo(item, anchor: .center) }
                        } label: {
                            pawnChip(item)
                        }
                        .buttonStyle(PressableStyle())
                        .scaleEffect(item == choice ? 1 : 0.86)
                        .id(item)
                        .stagger(index, $pickAppeared)
                        .accessibilityLabel(label(item))
                        .accessibilityAddTraits(item == choice ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 6)
            }
            .scrollIndicators(.hidden)
            .onAppear { proxy.scrollTo(choice, anchor: .center) }
        }
        .padding(.horizontal, -20)
    }

    private func encounterCard(_ encounter: Encounter) -> some View {
        let best = model.progress.campaignStars[encounter.id] ?? 0
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("\(String(format: model.t("chapterLabel"), encounter.chapter + 1)) · \(Copy.chapter(encounter.chapter, model.lang))".uppercased())
                    .font(.rounded(11, .heavy))
                    .tracking(1)
                    .foregroundStyle(Color.wpMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Spacer()
                StarRow(stars: best)
            }
            HStack(spacing: 8) {
                Text(Copy.name(encounter, model.lang))
                    .font(.rounded(20, .bold))
                    .foregroundStyle(Color.wpText)
                if encounter.isBoss { BossTag(text: model.t("boss")) }
            }
            Text(Copy.rule(encounter, model.lang))
                .font(.rounded(14, .medium))
                .foregroundStyle(Color.wpMuted)
                .fixedSize(horizontal: false, vertical: true)
            Text(model.t("starsHint"))
                .font(.rounded(12, .medium))
                .foregroundStyle(Color.amber)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.wpCard))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(encounter.isBoss ? Color.ember.opacity(0.6) : Color.wpLine))
        .accessibilityElement(children: .combine)
    }

    private func dailyCard(_ daily: DailyChallenge) -> some View {
        let done = model.progress.dailyDone(daily.day)
        let streak = model.progress.currentDailyStreak(today: daily.day)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(dailyDate(daily.day).uppercased(), systemImage: "calendar")
                    .font(.rounded(11, .heavy))
                    .tracking(1)
                    .foregroundStyle(Color.wpMuted)
                Spacer()
                if streak > 0 {
                    Text(String(format: model.t("dailyStreakN"), streak))
                        .font(.rounded(12, .bold))
                        .foregroundStyle(Color.amber)
                }
            }
            Text(done ? model.t("dailyDone") : String(format: model.t("dailyIntro"), Economy.dailyCoins, Economy.dailyXP))
                .font(.rounded(14, .medium))
                .foregroundStyle(done ? Color.amber : Color.wpMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.wpCard))
        .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(done ? Color.amber.opacity(0.6) : Color.wpLine))
        .accessibilityElement(children: .combine)
    }

    /// The challenge's calendar date, in the app's language.
    private func dailyDate(_ day: Int) -> String {
        var style = Date.FormatStyle(date: .long, time: .omitted)
        style.locale = Locale(identifier: model.lang == .pt ? "pt_PT" : "en_GB")
        style.timeZone = TimeZone(identifier: "UTC") ?? .current
        return Date(timeIntervalSince1970: Double(day) * 86_400).formatted(style)
    }

    private var arenaRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(model.t("arena"))
                .font(.rounded(13, .semibold))
                .foregroundStyle(Color.wpMuted)
            ScrollView(.horizontal) {
                HStack(spacing: 10) {
                    ForEach(Arena.battleArenas) { item in
                        let open = item.isUnlocked(wins: model.progress.wins)
                        let selected = item == arena
                        Button {
                            guard open else { return }
                            model.play(.tap)
                            model.buzz(.select)
                            withAnimation(Motion.snappy) { arena = item }
                        } label: {
                            VStack(alignment: .leading, spacing: 6) {
                                ArenaThumb(arena: item, locked: !open)
                                    .frame(width: 120, height: 66)
                                Text(Copy.name(item, model.lang))
                                    .font(.rounded(13, .bold))
                                    .foregroundStyle(open ? Color.wpText : Color.wpMuted)
                                    .lineLimit(1)
                                Text(open ? Copy.brief(item, model.lang) : arenaLock(item))
                                    .font(.rounded(11, .medium))
                                    .foregroundStyle(Color.wpMuted)
                                    .lineLimit(2)
                                    .frame(width: 120, height: 30, alignment: .topLeading)
                            }
                            .padding(10)
                            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.wpCard))
                            .overlay(
                                RoundedRectangle(cornerRadius: 16, style: .continuous)
                                    .strokeBorder(selected ? Color(hex: item.accentHex) : Color.wpLine, lineWidth: selected ? 2 : 1)
                            )
                            .opacity(open ? 1 : 0.6)
                        }
                        .buttonStyle(PressableStyle())
                        .accessibilityLabel(Copy.name(item, model.lang))
                        .accessibilityValue(open ? Copy.brief(item, model.lang) : arenaLock(item))
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 2)
            }
            .scrollIndicators(.hidden)
            .padding(.horizontal, -20)
        }
    }

    private func arenaLock(_ arena: Arena) -> String {
        arena.unlockWins == 1 ? model.t("arenaWakesAtOne") : String(format: model.t("arenaWakesAt"), arena.unlockWins)
    }

    private func pawnChip(_ item: PawnChoice) -> some View {
        let build = model.progress.build(for: item)
        let selected = item == choice
        return VStack(spacing: 6) {
            SpinningPawn(build: build, speed: selected ? 12 : 4)
                .frame(width: 64, height: 64)
            Text(label(item))
                .font(.rounded(12, .semibold))
                .foregroundStyle(selected ? Color.wpText : Color.wpMuted)
                .lineLimit(1)
        }
        .frame(width: 92, height: 112)
        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wpCard))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(selected ? Color.ember : Color.wpLine, lineWidth: selected ? 2 : 1)
        )
    }

    // MARK: Match flow

    private func startMatch() {
        model.play(.tap)
        if !training { model.progress.selected = choice }
        let player = model.progress.build(for: choice)
        switch kind {
        case .quick:
            match = Match(player: player, difficulty: difficulty, wins: model.progress.wins, seed: seed, arena: arena)
        case .training:
            match = Match(player: player, difficulty: difficulty, wins: model.progress.wins, seed: seed, arena: .training)
        case .campaign, .tournament, .daily:
            match = Match(player: player, rival: rivalBuild, difficulty: difficulty, seed: seed, arena: arena)
        }
        if let match { model.music(.arena(match.arena)) }
        newBeasts = []
        reward = nil
        blocks = 0
        tutorialStep = training ? max(tutorialStep, 0) : tutorialStep
        prepareRound()
    }

    private func prepareRound() {
        guard let match else { return }
        var battle = Battle(player: match.player, rival: match.rival, arena: match.arena, reduceMotion: reduceMotion)
        battle.autoSummon = [false, false]
        if !training { battle.timeLimit = match.nextRoundTime }
        let brain = OpponentBrain(style: training ? .passive : .rated(match.difficulty), seed: match.seed &+ UInt64(match.rounds.count))
        if let director {
            director.reset(battle)
            director.running = false
        } else {
            director = ArenaDirector(battle: battle, reduceMotion: reduceMotion)
        }
        director?.brain = brain
        director?.paused = false
        director?.onEvents = { events in
            DispatchQueue.main.async { handle(events) }
        }
        pull = .zero
        arenaStatus = roundTitle(match)
        roundToken += 1
        runCountdown(token: roundToken)
    }

    private func roundTitle(_ match: Match) -> String {
        match.isTiebreak && !training ? model.t("tiebreak") : "\(model.t("round")) \(match.rounds.count + 1)"
    }

    /// 3, 2, 1, then the launcher opens with a flash.
    private func runCountdown(token: Int) {
        let intro = !training && (match?.rounds.isEmpty ?? false)
        phase = intro ? .intro : .countdown(3)
        Task { @MainActor in
            if intro {
                model.play(.launch)
                repeat {
                    try? await Task.sleep(for: .seconds(reduceMotion ? 1.0 : 1.6))
                } while paused && token == roundToken
                guard token == roundToken else { return }
            }
            for n in [3, 2, 1] {
                phase = .countdown(n)
                model.play(.tap)
                repeat {
                    try? await Task.sleep(for: .seconds(reduceMotion ? 0.3 : 0.45))
                } while paused && token == roundToken
                guard token == roundToken else { return }
            }
            phase = .ripcord
            goFlash = true
            try? await Task.sleep(for: .seconds(0.6))
            goFlash = false
        }
    }

    private func launch(power: Double, angle: Double, perfect: Bool = false) {
        guard phase == .ripcord, let director, let match else { return }
        let rival = match.rivalLaunch(round: match.rounds.count)
        let rivalPerfect = !training && rival.perfect
        director.battle.launch(.player, power: power, angle: angle, perfect: perfect)
        director.battle.launch(.rival, power: training ? 0.6 : rival.power, angle: training ? 0 : rival.angle, perfect: rivalPerfect)
        if perfect {
            if !training { self.match?.perfects += 1 }
            director.callout("perfect", over: .player, color: 0xFFC04A)
            model.play(.perfect)
        }
        if rivalPerfect { director.callout("perfect", over: .rival, color: 0xB9C6D6) }
        director.running = true
        if !model.progress.hasLaunched { model.progress.hasLaunched = true }
        model.play(.launch)
        model.buzz(.launch)
        arenaStatus = "\(model.t("round")) \(match.rounds.count + 1): \(Copy.name(match.player.core, model.lang)) — \(Copy.name(match.rival.core, model.lang))"
        if training && tutorialStep == 0 { tutorialStep = 1 }
        phase = .fight
    }

    private func handle(_ events: [BattleEvent]) {
        guard phase == .fight else { return }
        for event in events {
            switch event {
            case .clash(_, let strength):
                model.play(strength >= ArenaDirector.smashStrength ? .smash : .clash)
                if strength >= ArenaDirector.smashStrength {
                    model.buzz(.smash)
                    lastClashBuzz = Date()
                } else if Date().timeIntervalSince(lastClashBuzz) > 0.09 {
                    model.buzz(.clash)
                    lastClashBuzz = Date()
                }
            case .wall(_, _, let strength):
                if strength > 0.4 { model.play(.clash) }
            case .unleash(let side, let beast):
                model.play(.beast(beast))
                model.buzz(.beast)
                if side == .player {
                    match?.bursts += 1
                    if training && tutorialStep == 4 { tutorialStep = 5 }
                }
                arenaStatus = Copy.fullName(beast, model.lang)
            case .pulse:
                model.play(.tap)
            case .dash(let side):
                model.play(.cord)
                if side == .player && training && tutorialStep == 2 { tutorialStep = 3 }
            case .guardUp(let side):
                model.play(.tap)
                if side == .player && training && tutorialStep == 3 { tutorialStep = 4 }
            case .counter(let side):
                if side == .player {
                    model.buzz(.smash)
                    model.play(.smash)
                    match?.counters += 1
                }
            case .blocked(let side):
                model.buzz(.select)
                if side == .player { blocks += 1 }
            case .roundOver(let result):
                finishRound(result)
            }
        }
    }

    private func finishRound(_ result: RoundResult) {
        guard var match else { return }
        if !training { match.record(result) }
        self.match = match
        if result.reason == .ringOut || result.reason == .breakOut {
            model.play(.ringOut)
            model.buzz(.ringOut)
        }
        arenaStatus = bannerText(result)
        phase = .banner(result)
        let token = roundToken
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.4))
            while paused { try? await Task.sleep(for: .seconds(0.2)) }
            guard case .banner = phase, token == roundToken else { return }
            if !training && match.isOver {
                completeMatch(match)
            } else {
                prepareRound()
            }
        }
    }

    private func completeMatch(_ match: Match) {
        let mode: PlayMode
        switch kind {
        case .campaign(let encounter): mode = .campaign(encounter.id)
        case .tournament(_, _, _, let isFinal, _): mode = .tournament(isFinal: isFinal)
        case .daily(let daily): mode = .daily(day: daily.day)
        default: mode = .quick
        }
        let report = MatchReport(match: match, battleID: "\(seed)-\(match.rounds.count)-\(mode)", mode: mode, blocks: blocks)
        let paid = model.progress.apply(report, match: match)
        reward = paid
        newBeasts = paid.newBeasts
        onFinish?(match)
        if match.winner == .player { model.play(.victory) }
        if paid.leveledUp || !paid.newAchievements.isEmpty { model.buzz(.beast) }
        phase = .result
    }

    /// A daily challenge whose day has ended while it was open.
    private var isStaleDaily: Bool {
        if case .daily(let daily) = kind { return daily.day != DailyChallenge.today().day }
        return false
    }

    /// A rematch, or another try at an encounter, with a fresh seed.
    private func again() {
        guard !isStaleDaily else { return }
        model.play(.tap)
        seed = UInt64.random(in: 1...UInt64.max)
        startMatch()
    }

    /// Training loops the round. Anywhere else a restart begins a fresh match, so a round going badly
    /// cannot be replayed with the rival's moves known, and nothing from the dropped round is counted.
    private func restartRound() {
        setPaused(false)
        if training {
            prepareRound()
        } else {
            seed = UInt64.random(in: 1...UInt64.max)
            startMatch()
        }
    }

    /// Leaves from the pause menu. A decided match is still recorded; an undecided tournament bout is lost.
    private func quit() {
        setPaused(false)
        roundToken += 1
        director?.running = false
        if let match, !training, reward == nil {
            if match.isOver {
                completeMatch(match)
            } else {
                onForfeit?()
            }
        }
        dismiss()
    }

    /// VoiceOver hears the countdown, the go and each round's result.
    private func announce(_ phase: Phase) {
        guard voiceOver else { return }
        let text: String
        switch phase {
        case .countdown(let n): text = "\(n)"
        case .ripcord: text = model.t("go")
        case .banner: text = arenaStatus
        default: return
        }
        AccessibilityNotification.Announcement(text).post()
    }

    private func bannerText(_ result: RoundResult) -> String {
        let who: String
        switch result.winner {
        case .player: who = model.t("roundYou")
        case .rival: who = model.t("roundRival")
        case nil: who = model.t("roundDraw")
        }
        return "\(who) · \(Copy.name(result.reason, model.lang))"
    }

    // MARK: Stadium

    private var stadiumScreen: some View {
        GeometryReader { proxy in
            // Landscape iPad: the stadium takes the height and the scoreboard and buttons sit in a column beside it.
            let wide = proxy.size.width > proxy.size.height * 1.15 && proxy.size.width > 700
            if wide {
                let column = min(360, proxy.size.width * 0.32)
                let side = min(proxy.size.width - column - 48, proxy.size.height - 90, 820)
                VStack(spacing: 12) {
                    topBar
                    HStack(alignment: .center, spacing: 24) {
                        if let director {
                            arena(director, side: side)
                        }
                        VStack(spacing: 16) {
                            Spacer(minLength: 0)
                            if let director {
                                HUD(director: director, match: match, lang: model.lang, training: training)
                            }
                            Spacer(minLength: 0)
                            footer
                                .padding(.bottom, 8)
                        }
                        .frame(width: column)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .contentShape(Rectangle())
                .gesture(phase == .ripcord ? stadiumGesture(side: side) : nil)
            } else {
                let side = min(proxy.size.width - 8, proxy.size.height * 0.58, 780)
                VStack(spacing: 12) {
                    topBar
                    // The stadium sits in the middle of the free space instead of leaving a hole above the buttons.
                    Spacer(minLength: 0)
                    if let director {
                        arena(director, side: side)
                        HUD(director: director, match: match, lang: model.lang, training: training)
                            .frame(maxWidth: min(side, proxy.size.width - 24))
                    }
                    Spacer(minLength: 0)
                    footer
                        .frame(maxWidth: min(side, proxy.size.width - 24))
                        .padding(.bottom, 8)
                }
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
                .gesture(phase == .ripcord ? stadiumGesture(side: side) : nil)
            }
        }
    }

    /// The stadium with everything drawn over it: the cord, the countdown, the VS card and the round banner.
    private func arena(_ director: ArenaDirector, side: CGFloat) -> some View {
        ZStack {
            ArenaCanvas(director: director, lang: model.lang, paused: paused, playerTrail: training ? .beast : model.progress.trail)
            if phase == .ripcord { cordLayer(side: side) }
            if case .countdown(let n) = phase {
                countdownBadge("\(n)").id(n).transition(.scale(scale: 1.6).combined(with: .opacity))
            }
            if goFlash { countdownBadge(model.t("go")).transition(.scale(scale: 0.6).combined(with: .opacity)) }
            if phase == .intro, let match {
                versusCard(match, side: side)
                    .transition(.opacity.combined(with: .scale(scale: 1.1)))
            }
            if case .banner(let result) = phase {
                banner(result)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : Motion.pop, value: goFlash)
        .frame(width: side, height: side)
        .contentShape(Rectangle())
        .gesture(stadiumGesture(side: side))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(model.t("stadium"))
        .accessibilityIdentifier("battle.stadium")
        .accessibilityValue(arenaStatus)
        .accessibilityAddTraits(.updatesFrequently)
        .accessibilityAction(named: Text(model.t("launchNow"))) {
            if phase == .ripcord && !paused { launch(power: 0.85, angle: 0) }
        }
    }

    /// Before the first round: both pawns slide in from their sides with their names, and VS between them.
    private func versusCard(_ match: Match, side: CGFloat) -> some View {
        let pawn = side * 0.27
        return ZStack {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .fill(.ultraThinMaterial)
                .environment(\.colorScheme, .dark)
            HStack(spacing: 0) {
                versusSide(match.player, title: model.t("you"), pawn: pawn, alignment: .leading)
                    .transition(.move(edge: .leading))
                Text("VS")
                    .font(.rounded(40, .black))
                    .foregroundStyle(LinearGradient(colors: [.amber, .ember], startPoint: .top, endPoint: .bottom))
                    .shadow(color: Color.ember.opacity(0.6), radius: 10)
                    .frame(width: side * 0.2)
                versusSide(match.rival, title: Copy.name(match.difficulty, model.lang), pawn: pawn, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 26)
        }
        .frame(width: side * 0.94, height: side * 0.62)
        .overlay(alignment: .bottom) {
            Text(Copy.name(match.arena, model.lang).uppercased())
                .font(.rounded(12, .heavy))
                .tracking(2)
                .foregroundStyle(Color(hex: match.arena.accentHex))
                .padding(.bottom, 12)
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
    }

    private func versusSide(_ build: PawnBuild, title: String, pawn: CGFloat, alignment: HorizontalAlignment) -> some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(RadialGradient(colors: [Color.beast(build.core).opacity(0.5), .clear], center: .center, startRadius: 4, endRadius: pawn * 0.7))
                SpinningPawn(build: build, speed: alignment == .leading ? 12 : -12)
                    .padding(pawn * 0.08)
            }
            .frame(width: pawn, height: pawn)
            Text(title.uppercased())
                .font(.rounded(11, .heavy))
                .tracking(1)
                .foregroundStyle(Color.white.opacity(0.7))
            Text(Copy.name(build.core, model.lang))
                .font(.rounded(17, .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private func countdownBadge(_ text: String) -> some View {
        Text(text)
            .font(.rounded(64, .black))
            .foregroundStyle(LinearGradient(colors: [.amber, .ember], startPoint: .top, endPoint: .bottom))
            .shadow(color: .black.opacity(0.35), radius: 12, y: 6)
            .allowsHitTesting(false)
    }

    private var topBar: some View {
        HStack {
            IconButton(systemName: "pause.fill", label: model.t("pause")) {
                guard isLive || phase == .ripcord else { return }
                model.play(.tap)
                setPaused(true)
            }
            .accessibilityIdentifier("battle.pause")
            Spacer()
            VStack(spacing: 1) {
                if let match {
                    Text(training ? model.t("training") : (isLive && match.isTiebreak ? model.t("tiebreak") : "\(model.t("round")) \(match.rounds.count + (isLive ? 1 : 0))"))
                        .font(.rounded(16, .bold))
                        .foregroundStyle(Color.wpText)
                        .contentTransition(.numericText())
                    Text(Copy.name(match.arena, model.lang))
                        .font(.rounded(12, .semibold))
                        .foregroundStyle(Color(hex: match.arena.accentHex))
                }
            }
            Spacer()
            Color.clear.frame(width: 44, height: 44)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    @ViewBuilder
    private var footer: some View {
        VStack(spacing: 10) {
            if training && tutorialStep <= 5 {
                tutorialCard
            }
            switch phase {
            case .ripcord, .countdown, .intro:
                if model.launchButton || voiceOver {
                    PrimaryButton(title: model.t("launchNow"), icon: "arrow.up.circle.fill", enabled: phase == .ripcord && !paused) {
                        launch(power: 0.85, angle: 0)
                    }
                    .accessibilityIdentifier("battle.launch")
                } else if !model.progress.hasLaunched || pulling {
                    Text(inPerfectBand ? model.t("perfect") : pulling ? (power >= Physics.minimumLaunch ? model.t("readyLaunch") : model.t("weakLaunch")) : model.t("launchHint"))
                        .font(.rounded(15, .semibold))
                        .foregroundStyle(inPerfectBand ? Color.amber : pulling && power >= Physics.minimumLaunch ? Color.ember : Color.wpMuted)
                        .frame(minHeight: 44)
                        .animation(nil, value: power)
                } else if model.progress.wins < 3 {
                    Label(model.t("perfectHint"), systemImage: "arrow.down")
                        .font(.rounded(14, .semibold))
                        .foregroundStyle(Color.wpMuted)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(minHeight: 44)
                } else {
                    Image(systemName: "arrow.down")
                        .font(.rounded(22, .bold))
                        .foregroundStyle(Color.ember)
                        .frame(minHeight: 44)
                        .accessibilityLabel(model.t("launchHint"))
                }
            case .fight, .banner:
                if let director {
                    ActionBar(director: director, lang: model.lang, enabled: phase == .fight && !paused, leftHanded: model.leftHanded,
                              dash: { playerDash() }, guardAction: { playerGuard() }, summon: { playerSummon() })
                }
            default:
                Color.clear.frame(height: 44)
            }
        }
    }

    private var tutorialCard: some View {
        let keys = ["tipLaunch", "tipSteer", "tipDash", "tipGuard", "tipSummon", "tipDone"]
        return HStack(spacing: 10) {
            Image(systemName: tutorialStep >= 5 ? "checkmark.seal.fill" : "lightbulb.fill")
                .foregroundStyle(Color.ember)
            Text(model.t(keys[min(tutorialStep, 5)]))
                .font(.rounded(14, .semibold))
                .foregroundStyle(Color.wpText)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.wpCard))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Color.ember.opacity(0.5)))
        .animation(Motion.snappy, value: tutorialStep)
        .accessibilityElement(children: .combine)
    }

    private func playerDash() {
        guard let director, phase == .fight, !paused else { return }
        let steer = director.battle.steer
        if director.battle.dash(.player, toward: steer == .zero ? nil : steer) {
            model.buzz(.launch)
        }
    }

    private func playerGuard() {
        guard let director, phase == .fight, !paused else { return }
        if director.battle.raiseGuard(.player) { model.buzz(.select) }
    }

    private func playerSummon() {
        guard let director, phase == .fight, !paused else { return }
        director.battle.summon(.player)
    }

    private var power: Double { min(1, max(0, Double(pull.height / maxPull))) }
    private var perfectBand: ClosedRange<Double> { match?.perfectBand ?? 2...2 }
    private var inPerfectBand: Bool { pulling && perfectBand.contains(power) }
    private var aim: Double { min(0.35, max(-0.35, Double(pull.width / maxPull) * 0.7)) }

    private func stadiumGesture(side: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard !paused else { return }
                switch phase {
                case .ripcord:
                    if !pulling {
                        pulling = true
                        model.play(.cord)
                    }
                    let before = power
                    let wasPerfect = inPerfectBand
                    pull = CGSize(width: value.translation.width, height: max(0, value.translation.height))
                    director?.windUp[0] = 0.15 + power * 0.85
                    if (before < Physics.minimumLaunch) != (power < Physics.minimumLaunch) { model.buzz(.select) }
                    if inPerfectBand && !wasPerfect { model.buzz(.select) }
                case .fight:
                    guard let director else { return }
                    let geo = Art.StadiumGeometry(center: CGPoint(x: side / 2, y: side / 2), radius: side / 2 * 0.97)
                    let target = geo.vec(value.location)
                    let me = director.battle[.player].pos
                    director.battle.steer = (target - me).normalized * (Physics.steerLimit * model.sensitivity)
                    if training && tutorialStep == 1 { tutorialStep = 2 }
                default:
                    break
                }
            }
            .onEnded { _ in
                switch phase {
                case .ripcord:
                    pulling = false
                    if power >= Physics.minimumLaunch && !paused {
                        let p = power, a = aim, perfect = inPerfectBand
                        withAnimation(.easeOut(duration: 0.18)) { pull = .zero }
                        launch(power: p, angle: a, perfect: perfect)
                    } else {
                        director?.windUp[0] = 0.15
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.55)) { pull = .zero }
                    }
                case .fight:
                    director?.battle.steer = .zero
                default:
                    break
                }
            }
    }

    /// The cord runs from the pawn to the finger, in the same frame, with no animation lag.
    private func cordLayer(side: CGFloat) -> some View {
        let geo = Art.StadiumGeometry(center: CGPoint(x: side / 2, y: side / 2), radius: side / 2 * 0.97)
        let anchor = geo.point(Battle.playerStart)
        let end = CGPoint(x: anchor.x + pull.width, y: anchor.y + pull.height + 18)
        let ready = power >= Physics.minimumLaunch
        let perfect = inPerfectBand
        let band = perfectBand
        let meter = side * 0.42
        return ZStack(alignment: .trailing) {
            Canvas { context, _ in
                var cord = Path()
                cord.move(to: CGPoint(x: anchor.x, y: anchor.y + geo.pawnRadius))
                cord.addQuadCurve(to: end, control: CGPoint(x: (anchor.x + end.x) / 2 + pull.width * 0.2, y: (anchor.y + end.y) / 2))
                let cordColor: Color = perfect ? .amber : ready ? .ember : .gold
                if perfect {
                    context.stroke(cord, with: .color(Color.amber.opacity(0.35)), style: StrokeStyle(lineWidth: 9, lineCap: .round))
                }
                context.stroke(cord, with: .color(cordColor), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: ready ? [] : [6, 5]))
                let knob = CGRect(x: end.x - 13, y: end.y - 8, width: 26, height: 16)
                context.fill(Path(roundedRect: knob, cornerRadius: 8), with: .color(cordColor))
                context.stroke(Path(roundedRect: knob, cornerRadius: 8), with: .color(.ink.opacity(0.4)), lineWidth: 1)
                if pulling && (training || model.aimGuide) {
                    let dir = (Vec.zero - Battle.playerStart).normalized.rotated(aim)
                    var guide = Path()
                    guide.move(to: anchor)
                    guide.addLine(to: geo.point(Battle.playerStart + dir * (0.25 + power * 0.5)))
                    context.stroke(guide, with: .color(Color.amber.opacity(0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 6]))
                }
            }
            .allowsHitTesting(false)

            VStack(spacing: 6) {
                ZStack(alignment: .bottom) {
                    Capsule().fill(Color.wpLine)
                    if band.upperBound <= 1 {
                        RoundedRectangle(cornerRadius: 3)
                            .fill(Color.amber.opacity(perfect ? 0.9 : 0.45))
                            .frame(width: 18, height: meter * CGFloat(band.upperBound - band.lowerBound))
                            .offset(y: -meter * CGFloat(band.lowerBound))
                            .shadow(color: Color.amber.opacity(perfect ? 0.8 : 0), radius: 6)
                    }
                    Capsule()
                        .fill(LinearGradient(colors: [.amber, .ember], startPoint: .top, endPoint: .bottom))
                        .frame(width: 10, height: max(8, meter * CGFloat(power)))
                    Rectangle()
                        .fill(Color.wpText.opacity(0.5))
                        .frame(height: 1.5)
                        .offset(y: -meter * CGFloat(Physics.minimumLaunch))
                }
                .frame(width: 18, height: meter)
                Text(perfect ? "★" : "\(Int((power * 100).rounded()))")
                    .font(.mono(12, .bold))
                    .foregroundStyle(perfect ? Color.amber : Color.wpMuted)
                    .frame(width: 34)
            }
            .padding(.trailing, 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(model.t("power"))
            .accessibilityValue("\(Int((power * 100).rounded()))%")
        }
    }

    private func banner(_ result: RoundResult) -> some View {
        let tint: Color = result.winner == .player ? .ember : (result.winner == nil ? .wpMuted : Color(hex: 0x6C7A92))
        return VStack(spacing: 4) {
            Text(result.winner == .player ? model.t("roundYou") : result.winner == .rival ? model.t("roundRival") : model.t("roundDraw"))
                .font(.rounded(24, .heavy))
                .foregroundStyle(result.winner == .player ? Color.ink : Color.white)
            Text(Copy.name(result.reason, model.lang).uppercased())
                .font(.rounded(13, .heavy))
                .tracking(2)
                .foregroundStyle(result.winner == .player ? Color.ink.opacity(0.7) : Color.white.opacity(0.8))
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 14)
        .background(
            Capsule().fill(result.winner == .player ? AnyShapeStyle(LinearGradient(colors: [.ember, .amber], startPoint: .leading, endPoint: .trailing)) : AnyShapeStyle(tint))
        )
        .shadow(color: .black.opacity(0.3), radius: 20, y: 8)
    }

    private var pauseOverlay: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) {
                Text(model.t("pause"))
                    .font(.rounded(30, .heavy))
                    .foregroundStyle(.white)
                    .padding(.bottom, 8)
                PrimaryButton(title: model.t("resume"), icon: "play.fill") {
                    model.play(.tap)
                    setPaused(false)
                }
                SecondaryButton(title: model.t("restart"), icon: "arrow.counterclockwise") {
                    model.play(.tap)
                    restartRound()
                }
                SecondaryButton(title: model.t("quit"), icon: "xmark") {
                    model.play(.tap)
                    quit()
                }
                .accessibilityIdentifier("battle.quit")
                if onForfeit != nil {
                    Text(model.t("quitForfeits"))
                        .font(.rounded(13, .medium))
                        .foregroundStyle(.white.opacity(0.75))
                        .multilineTextAlignment(.center)
                }
            }
            .padding(24)
            .frame(maxWidth: 380)
        }
        .accessibilityAddTraits(.isModal)
    }

    // MARK: Result

    private var resultScreen: some View {
        let won = match?.winner == .player
        let drawn = match?.isDrawn == true
        let winnerBuild = won ? (match?.player ?? model.selectedBuild) : (match?.rival ?? model.selectedBuild)
        return VStack(spacing: 18) {
            Spacer(minLength: 10)
            ZStack {
                Circle()
                    .fill(RadialGradient(colors: [Color.beast(winnerBuild.core).opacity(0.4), .clear], center: .center, startRadius: 10, endRadius: 180))
                SpinningPawn(build: winnerBuild, speed: 4)
                    .padding(50)
            }
            .frame(height: 280)

            Text(won ? model.t("youWin") : drawn ? model.t("matchDraw") : model.t("youLose"))
                .font(.rounded(30, .heavy))
                .foregroundStyle(won ? Color.ember : Color.wpText)
                .multilineTextAlignment(.center)

            if let match {
                Text("\(match.playerWins)–\(match.rivalWins)")
                    .font(.mono(44, .bold))
                    .foregroundStyle(Color.wpText)
                    .accessibilityLabel("\(match.playerWins) – \(match.rivalWins)")
                Text(Copy.name(match.arena, model.lang))
                    .font(.rounded(14, .semibold))
                    .foregroundStyle(Color(hex: match.arena.accentHex))
            }

            if let reward { RewardPanel(reward: reward, campaign: { if case .campaign = kind { return true }; return false }(), lang: model.lang) }

            ForEach(newBeasts) { beast in
                HStack(spacing: 14) {
                    BeastArt(beast: beast)
                        .frame(width: 64, height: 64)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(model.t("newBeast").uppercased())
                            .font(.rounded(12, .heavy))
                            .tracking(1)
                            .foregroundStyle(Color.ember)
                        Text(Copy.fullName(beast, model.lang))
                            .font(.rounded(17, .bold))
                            .foregroundStyle(Color.wpText)
                    }
                    Spacer()
                }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.wpCard))
                .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.beast(beast).opacity(0.7), lineWidth: 1.5))
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            Spacer(minLength: 10)

            VStack(spacing: 12) {
                switch kind {
                case .quick, .training, .daily:
                    // Past midnight the challenge on screen is yesterday's: only home, where today's waits.
                    if !isStaleDaily {
                        PrimaryButton(title: model.t("again"), icon: "arrow.clockwise") { again() }
                    }
                    SecondaryButton(title: model.t("home"), icon: "house.fill") {
                        model.play(.tap)
                        dismiss()
                    }
                case .campaign:
                    if won {
                        PrimaryButton(title: model.t("continue"), icon: "arrow.right") {
                            model.play(.tap)
                            dismiss()
                        }
                    } else {
                        PrimaryButton(title: model.t("retry"), icon: "arrow.clockwise") { again() }
                        SecondaryButton(title: model.t("back"), icon: "chevron.left") {
                            model.play(.tap)
                            dismiss()
                        }
                    }
                case .tournament:
                    if drawn {
                        Text(model.t("drawReplay"))
                            .font(.rounded(14, .medium))
                            .foregroundStyle(Color.wpMuted)
                    }
                    PrimaryButton(title: model.t("continue"), icon: "arrow.right") {
                        model.play(.tap)
                        dismiss()
                    }
                }
            }
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .frame(maxWidth: 560)
        .background(alignment: .top) {
            if won && !reduceMotion { Confetti(colors: [Color.beast(winnerBuild.core), .ember, .amber, .gold]).ignoresSafeArea() }
        }
    }
}

/// A short burst of paper that falls once over the victory screen, then is gone.
struct Confetti: View {
    let colors: [Color]
    @State private var start = Date()
    @State private var done = false
    private let pieces: [(x: Double, delay: Double, speed: Double, drift: Double, spin: Double, size: Double)] = (0..<90).map { _ in
        (Double.random(in: 0...1), Double.random(in: 0...0.8), Double.random(in: 0.22...0.45), Double.random(in: -0.08...0.08), Double.random(in: 3...9), Double.random(in: 6...11))
    }

    var body: some View {
        TimelineView(.animation(paused: done)) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                guard !done, t < 4.4 else { return }
                for (i, p) in pieces.enumerated() {
                    let local = t - p.delay
                    guard local > 0 else { continue }
                    let y = -20 + local * p.speed * size.height
                    guard y < size.height + 20 else { continue }
                    let x = p.x * size.width + sin(local * 3 + Double(i)) * 18 + p.drift * local * size.width
                    var g = context
                    g.opacity = max(0, min(1, 4.4 - t))
                    g.translateBy(x: x, y: y)
                    g.rotate(by: .radians(local * p.spin))
                    g.scaleBy(x: cos(local * p.spin * 0.7), y: 1)
                    g.fill(Path(CGRect(x: -p.size / 2, y: -p.size / 4, width: p.size, height: p.size / 2)), with: .color(colors[i % colors.count]))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            try? await Task.sleep(for: .seconds(4.5))
            done = true
        }
    }
}

/// Coins, XP, stars, level and achievements from a finished match.
struct RewardPanel: View {
    let reward: Reward
    var campaign = false
    let lang: Lang

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                pill("+\(reward.coins)", icon: "circle.hexagongrid.fill", label: Copy.text("coins", lang))
                pill("+\(reward.xp)", icon: "arrow.up.circle.fill", label: Copy.text("xp", lang))
                if campaign { StarRow(stars: reward.stars, size: 18).padding(.horizontal, 12).frame(height: 40) }
            }
            if reward.dailyBonus {
                Label("\(Copy.text("dailyBonus", lang)) +\(Economy.dailyCoins) · +\(Economy.dailyXP) \(Copy.text("xp", lang))", systemImage: "calendar")
                    .font(.rounded(14, .bold))
                    .foregroundStyle(Color.amber)
            }
            if reward.leveledUp {
                Label(String(format: Copy.text("levelUp", lang), reward.levelAfter), systemImage: "chevron.up.2")
                    .font(.rounded(15, .bold))
                    .foregroundStyle(Color.ember)
            }
            ForEach(reward.newAchievements) { achievement in
                HStack(spacing: 10) {
                    Image(systemName: achievement.symbol)
                        .foregroundStyle(Color.amber)
                    Text("\(Copy.text("newAchievement", lang)): \(Copy.name(achievement, lang))")
                        .font(.rounded(14, .semibold))
                        .foregroundStyle(Color.wpText)
                    Spacer(minLength: 0)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.wpCard))
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func pill(_ value: String, icon: String, label: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon).foregroundStyle(Color.amber)
            Text(value).font(.mono(16, .bold)).foregroundStyle(Color.wpText)
            Text(label).font(.rounded(13, .medium)).foregroundStyle(Color.wpMuted)
        }
        .lineLimit(1)
        .fixedSize()
        .padding(.horizontal, 12)
        .frame(height: 40)
        .background(Capsule().fill(Color.wpCard))
        .overlay(Capsule().strokeBorder(Color.wpLine))
    }
}

/// Up to three stars, filled for the ones earned.
struct StarRow: View {
    let stars: Int
    var size: CGFloat = 13

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<3, id: \.self) { i in
                Image(systemName: i < stars ? "star.fill" : "star")
                    .font(.system(size: size, weight: .bold))
                    .foregroundStyle(i < stars ? Color.amber : Color.wpMuted.opacity(0.6))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(stars)/3")
    }
}

struct BossTag: View {
    let text: String

    var body: some View {
        Text(text.uppercased())
            .font(.rounded(10, .heavy))
            .tracking(1)
            .foregroundStyle(Color.ink)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(Capsule().fill(LinearGradient(colors: [.ember, .amber], startPoint: .leading, endPoint: .trailing)))
    }
}

/// A small picture of an arena, with its floor tint and zones.
struct ArenaThumb: View {
    let arena: Arena
    var locked = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Canvas { context, size in
            let geo = Art.StadiumGeometry(center: CGPoint(x: size.width / 2, y: size.height / 2), radius: min(size.width, size.height) / 2 * 0.95)
            Art.drawStadium(context, geo, dark: scheme == .dark, arena: arena, time: 3)
        }
        .opacity(locked ? 0.35 : 1)
        .overlay {
            if locked { Image(systemName: "lock.fill").foregroundStyle(Color.wpMuted) }
        }
        .accessibilityHidden(true)
    }
}

/// Dash, Guard and Summon, with their cooldowns, read from the director every frame.
struct ActionBar: View {
    let director: ArenaDirector
    let lang: Lang
    let enabled: Bool
    /// Summon, the button pressed in a hurry, goes on the side of the thumb.
    var leftHanded = false
    let dash: () -> Void
    let guardAction: () -> Void
    let summon: () -> Void

    var body: some View {
        TimelineView(.animation(paused: !enabled)) { _ in
            let me = director.battle[.player]
            HStack(spacing: 14) {
                button(Copy.text(me.canCounter ? "counter" : "dash", lang), icon: "bolt.fill",
                       fill: me.canCounter ? me.counterTimer / Physics.counterWindow : 1 - me.dashCooldown / Physics.dashCooldown,
                       ready: me.canDash, highlight: me.canCounter, action: dash)
                button(Copy.text("guard", lang), icon: "shield.fill",
                       fill: me.guarding ? 1 : 1 - me.guardCooldown / Physics.guardCooldown, ready: me.canGuard, action: guardAction)
                button(Copy.text("summon", lang), icon: "sparkles",
                       fill: me.summonCooldown > 0 ? 1 - me.summonCooldown / Physics.summonCooldown : me.meter,
                       ready: me.canSummon, highlight: true, action: summon)
            }
            .environment(\.layoutDirection, leftHanded ? .rightToLeft : .leftToRight)
        }
    }

    private func button(_ title: String, icon: String, fill: Double, ready: Bool, highlight: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                ZStack {
                    Circle()
                        .fill(ready && highlight ? AnyShapeStyle(LinearGradient(colors: [.ember, .amber], startPoint: .top, endPoint: .bottom)) : AnyShapeStyle(Color.wpCard))
                    Circle()
                        .trim(from: 0, to: CGFloat(min(1, max(0, fill))))
                        .stroke(ready ? Color.amber : Color.wpMuted.opacity(0.6), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                        .padding(2)
                    Image(systemName: icon)
                        .font(.rounded(22, .bold))
                        .foregroundStyle(ready ? (highlight ? Color.ink : Color.wpText) : Color.wpMuted)
                }
                .frame(width: 62, height: 62)
                .overlay(Circle().strokeBorder(Color.wpLine, lineWidth: 1))
                .shadow(color: ready && highlight ? Color.ember.opacity(0.5) : .clear, radius: 12)
                .scaleEffect(ready && highlight ? 1.06 : 1)
                Text(title)
                    .font(.rounded(12, .bold))
                    .foregroundStyle(ready ? Color.wpText : Color.wpMuted)
            }
            .frame(maxWidth: .infinity, minHeight: 88)
        }
        .buttonStyle(PressableStyle())
        .disabled(!enabled)
        .accessibilityIdentifier("action.\(icon)")
        .accessibilityLabel(title)
        .accessibilityValue(ready ? Copy.text(highlight ? "summonReady" : "ready", lang) : Copy.text("cooldown", lang))
    }
}

/// Spin, integrity and beast bars, the score and the clock, read from the director every frame.
struct HUD: View {
    let director: ArenaDirector
    let match: Match?
    let lang: Lang
    var training = false

    var body: some View {
        TimelineView(.animation) { _ in
            let battle = director.battle
            HStack(alignment: .center, spacing: 14) {
                side(battle[.player], alignment: .leading)
                VStack(spacing: 2) {
                    Text(training ? "∞" : "\(match?.playerWins ?? 0)–\(match?.rivalWins ?? 0)")
                        .font(.mono(22, .bold))
                        .foregroundStyle(Color.wpText)
                    Text(clock(battle.time))
                        .font(.mono(13, .medium))
                        .foregroundStyle(Color.wpMuted)
                }
                .frame(width: 76)
                side(battle[.rival], alignment: .trailing)
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 20, style: .continuous).fill(Color.wpCard))
            .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous).strokeBorder(Color.wpLine))
        }
        .accessibilityHidden(true)
    }

    private func clock(_ time: Double) -> String {
        let left = max(0, Int((director.battle.timeLimit - time).rounded(.up)))
        return String(format: "0:%02d", left)
    }

    private func bar(_ value: Double, height: CGFloat, colors: [Color], alignment: HorizontalAlignment) -> some View {
        GeometryReader { geo in
            ZStack(alignment: alignment == .leading ? .leading : .trailing) {
                Capsule().fill(Color.wpLine)
                Capsule()
                    .fill(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing))
                    .frame(width: max(2, geo.size.width * CGFloat(min(1, max(0, value)))))
            }
        }
        .frame(height: height)
    }

    private func side(_ pawn: Spinner, alignment: HorizontalAlignment) -> some View {
        let color = Color.beast(pawn.build.core)
        let spin = director.running ? min(1, max(0, pawn.spin)) : 0
        return VStack(alignment: alignment, spacing: 5) {
            HStack(spacing: 4) {
                if alignment == .trailing { Spacer(minLength: 0) }
                Text(Copy.name(pawn.build.core, lang))
                    .font(.rounded(13, .bold))
                    .foregroundStyle(Color.wpText)
                    .lineLimit(1)
                if pawn.guarding { Image(systemName: "shield.fill").font(.rounded(10, .bold)).foregroundStyle(Color.amber) }
                if alignment == .leading { Spacer(minLength: 0) }
            }
            bar(spin, height: 9, colors: [color, .amber], alignment: alignment)
            HStack(spacing: 4) {
                if alignment == .leading { Image(systemName: "hexagon.fill").font(.system(size: 7)).foregroundStyle(Color.wpMuted) }
                bar(pawn.integrity, height: 4, colors: [Color(hex: 0xC9C2B6), Color(hex: 0xF6F2EA)], alignment: alignment)
                if alignment == .trailing { Image(systemName: "hexagon.fill").font(.system(size: 7)).foregroundStyle(Color.wpMuted) }
            }
            HStack(spacing: 4) {
                if alignment == .leading { Image(systemName: "sparkle").font(.system(size: 7)).foregroundStyle(Color.amber) }
                bar(pawn.eruption > 0 ? 1 : pawn.meter, height: 3, colors: pawn.meter >= 0.999 ? [.amber, .amber] : [color, color], alignment: alignment)
                if alignment == .trailing { Image(systemName: "sparkle").font(.system(size: 7)).foregroundStyle(Color.amber) }
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }
}
