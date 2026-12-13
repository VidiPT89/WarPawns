import SwiftUI

/// An eight-pawn knockout. The player fights their bouts; the engine fights the rest.
struct TournamentView: View {
    struct Bout: Identifiable {
        let id = UUID()
        let kind: BattleKind
    }

    @Environment(AppModel.self) private var model
    /// The bout on screen. Fixed when it starts, so the battle keeps its setup while the bracket moves on behind it.
    /// Presented by item, not by a flag: with a flag the cover could read the setup before it was set and open black.
    @State private var bout: Bout?
    @State private var simulating = false
    @State private var confirmLeave = false
    @State private var appeared = false

    var body: some View {
        ZStack {
            ArenaBackdrop(intensity: 0.35)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenHeader(title: model.t("tournament"))
                    if let tournament = model.progress.tournament {
                        statusCard(tournament)
                            .stagger(0, $appeared)
                        ForEach(0..<Tournament.stageCount, id: \.self) { stage in
                            stageSection(stage, tournament)
                                .stagger(stage + 1, $appeared)
                        }
                        if !tournament.isOver {
                            Button(model.t("abandon")) { confirmLeave = true }
                                .font(.rounded(15, .semibold))
                                .foregroundStyle(Color.wpMuted)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        }
                    } else {
                        introCard
                            .stagger(0, $appeared)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 720)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { appeared = true }
        .confirmationDialog(model.t("abandon"), isPresented: $confirmLeave, titleVisibility: .visible) {
            Button(model.t("abandon"), role: .destructive) {
                withAnimation(Motion.snappy) { model.progress.tournament = nil }
            }
            Button(model.t("cancel"), role: .cancel) {}
        } message: {
            Text(model.t("abandonConfirm"))
        }
        .fullScreenCover(item: $bout) { bout in
            BattleView(kind: bout.kind, onFinish: { match in
                // A drawn bout is replayed: the bracket only moves on a decision.
                guard let winner = match.winner else { return }
                advance(playerWon: winner == .player)
            }, onForfeit: {
                advance(playerWon: false)
            })
                .environment(model)
        }
    }

    /// Moves the bracket on. The other bouts are simulated off the main thread while the result shows.
    private func advance(playerWon: Bool) {
        guard let current = model.progress.tournament else { return }
        simulating = true
        Task.detached(priority: .userInitiated) {
            var advanced = current
            advanced.advance(playerWon: playerWon)
            let result = advanced
            await MainActor.run {
                model.progress.tournament = result
                simulating = false
            }
        }
    }

    private func start() {
        model.play(.tap)
        withAnimation(Motion.snappy) {
            model.progress.tournament = Tournament(player: model.selectedBuild, wins: model.progress.wins, seed: UInt64.random(in: 1...UInt64.max))
        }
    }

    private var introCard: some View {
        Card {
            VStack(alignment: .leading, spacing: 14) {
                Image(systemName: "crown.fill")
                    .font(.rounded(30, .bold))
                    .foregroundStyle(LinearGradient(colors: [.amber, .ember], startPoint: .top, endPoint: .bottom))
                Text(model.t("tournamentIntro"))
                    .font(.rounded(16, .medium))
                    .foregroundStyle(Color.wpText)
                    .fixedSize(horizontal: false, vertical: true)
                Text(String(format: model.t("tournamentPrize"), Economy.tournamentCoins))
                    .font(.rounded(14, .semibold))
                    .foregroundStyle(Color.amber)
                PrimaryButton(title: model.t("startTournament"), icon: "flag.fill") { start() }
                    .accessibilityIdentifier("startTournament")
            }
        }
    }

    private func name(_ index: Int, _ tournament: Tournament) -> String {
        index == 0 ? model.t("you") : Copy.name(tournament.entrants[index].build.core, model.lang)
    }

    private func statusCard(_ tournament: Tournament) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                if tournament.isOver {
                    HStack(spacing: 12) {
                        Image(systemName: tournament.playerWon ? "crown.fill" : "flag.slash.fill")
                            .font(.rounded(26, .bold))
                            .foregroundStyle(tournament.playerWon ? Color.amber : Color.wpMuted)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(tournament.playerWon ? model.t("youWonTournament") : model.t("knockedOut"))
                                .font(.rounded(20, .bold))
                                .foregroundStyle(Color.wpText)
                            if let champion = tournament.champion, champion != 0 {
                                Text(String(format: model.t("tournamentWinner"), Copy.fullName(tournament.entrants[champion].build.core, model.lang)))
                                    .font(.rounded(14, .medium))
                                    .foregroundStyle(Color.wpMuted)
                            }
                        }
                    }
                    PrimaryButton(title: model.t("newTournament"), icon: "arrow.clockwise") { start() }
                } else if let rival = tournament.playerRival {
                    let entrant = tournament.entrants[rival]
                    Text("\(Copy.stage(tournament.stage, of: tournament, model.lang)) · \(Copy.name(tournament.arena, model.lang))".uppercased())
                        .font(.rounded(12, .heavy))
                        .tracking(1)
                        .foregroundStyle(Color.ember)
                    HStack(spacing: 12) {
                        SpinningPawn(build: entrant.build, speed: -8)
                            .frame(width: 56, height: 56)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(Copy.fullName(entrant.build.core, model.lang))
                                .font(.rounded(17, .bold))
                                .foregroundStyle(Color.wpText)
                            Text("\(Copy.name(entrant.level, model.lang)) · \(Copy.brief(tournament.arena, model.lang))")
                                .font(.rounded(13, .medium))
                                .foregroundStyle(Color.wpMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    if tournament.isFinal {
                        Text(String(format: model.t("tournamentPrize"), Economy.tournamentCoins))
                            .font(.rounded(13, .semibold))
                            .foregroundStyle(Color.amber)
                    }
                    PrimaryButton(title: model.t("nextBout"), icon: "bolt.fill", enabled: !simulating) {
                        model.play(.tap)
                        bout = Bout(kind: .tournament(rival: entrant.build, level: entrant.level, arena: tournament.arena,
                                                      isFinal: tournament.isFinal, stage: Copy.stage(tournament.stage, of: tournament, model.lang)))
                    }
                    .overlay { if simulating { ProgressView().tint(Color.ink) } }
                    .accessibilityIdentifier("nextBout")
                }
            }
        }
    }

    private func stageSection(_ stage: Int, _ tournament: Tournament) -> some View {
        let reached = stage < tournament.stages.count
        let alive = reached ? tournament.stages[stage] : []
        let winners = stage + 1 < tournament.stages.count ? Set(tournament.stages[stage + 1]) : []
        let pairs = stride(from: 0, to: max(0, alive.count - 1), by: 2).map { (alive[$0], alive[$0 + 1]) }
        let title = [model.t("quarterFinal"), model.t("semiFinal"), model.t("final")][stage]
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title.uppercased())
                    .font(.rounded(12, .heavy))
                    .tracking(1.2)
                    .foregroundStyle(reached ? Color.ember : Color.wpMuted)
                Spacer()
                Text(Copy.name(tournament.arenas[stage], model.lang))
                    .font(.rounded(12, .semibold))
                    .foregroundStyle(Color(hex: tournament.arenas[stage].accentHex))
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            if pairs.isEmpty {
                Text("—")
                    .font(.rounded(14, .medium))
                    .foregroundStyle(Color.wpMuted)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.wpCard.opacity(0.5)))
            }
            ForEach(Array(pairs.enumerated()), id: \.offset) { _, pair in
                HStack(spacing: 8) {
                    entrantChip(pair.0, tournament, won: winners.contains(pair.0), decided: !winners.isEmpty, alignment: .leading)
                    Text("vs")
                        .font(.rounded(12, .heavy))
                        .foregroundStyle(Color.wpMuted)
                    entrantChip(pair.1, tournament, won: winners.contains(pair.1), decided: !winners.isEmpty, alignment: .trailing)
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.wpCard))
                .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(pair.0 == 0 || pair.1 == 0 ? Color.ember.opacity(0.6) : Color.wpLine))
                .accessibilityElement(children: .combine)
            }
        }
    }

    private func entrantChip(_ index: Int, _ tournament: Tournament, won: Bool, decided: Bool, alignment: HorizontalAlignment) -> some View {
        let build = index == 0 ? model.selectedBuild : tournament.entrants[index].build
        let dot = ZStack {
            Circle().fill(Color.beast(build.core))
            Circle().fill(Color.ink.opacity(0.35)).padding(7)
        }
        .frame(width: 22, height: 22)
        let label = Text(name(index, tournament))
            .font(.rounded(14, won ? .bold : .medium))
            .foregroundStyle(decided && !won ? Color.wpMuted : (index == 0 ? Color.ember : Color.wpText))
            .strikethrough(decided && !won, color: Color.wpMuted)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        return HStack(spacing: 6) {
            if alignment == .leading { dot; label; Spacer(minLength: 0) } else { Spacer(minLength: 0); label; dot }
        }
        .frame(maxWidth: .infinity)
        .opacity(decided && !won ? 0.7 : 1)
    }
}
