import Foundation

enum Lang: String, CaseIterable, Codable, Identifiable {
    case pt, en

    var id: String { rawValue }
    var label: String { self == .pt ? "PT-PT" : "EN" }

    /// PT-PT when the device prefers Portuguese, English otherwise.
    static func initial(preferred: [String]) -> Lang {
        (preferred.first ?? "en").lowercased().hasPrefix("pt") ? .pt : .en
    }
}

/// Every user-facing string, in both languages. PT-PT first, EN second.
enum Copy {
    static let table: [String: (pt: String, en: String)] = [
        "battle": ("Batalha", "Battle"),
        "collection": ("Coleção", "Collection"),
        "forge": ("Forja", "Forge"),
        "settings": ("Definições", "Settings"),
        "language": ("Idioma", "Language"),
        "appearance": ("Aparência", "Appearance"),
        "dark": ("Escuro", "Dark"),
        "light": ("Claro", "Light"),
        "system": ("Sistema", "System"),
        "sound": ("Som", "Sound"),
        "haptics": ("Vibração", "Haptics"),
        "skip": ("Saltar", "Skip"),
        "ripcord": ("Ao cordão", "To the ripcord"),
        "launchHint": ("Puxa o cordão para baixo e larga.", "Pull the ripcord down and release."),
        "rookie": ("Iniciante", "Rookie"),
        "rival": ("Rival", "Rival"),
        "champion": ("Campeão", "Champion"),
        "again": ("Outra vez", "Again"),
        "home": ("Casa", "Home"),
        "save": ("Guardar", "Save"),
        "saved": ("Guardado", "Saved"),
        "ringOut": ("Anel", "Ring-out"),
        "spinOut": ("Dormiu", "Slept"),
        "timeUp": ("Tempo", "Time"),
        "round": ("Ronda", "Round"),
        "youWin": ("Levaste a partida", "You took the match"),
        "youLose": ("Ficou para o rival", "The rival took it"),
        "winsToGo": ("Faltam %d vitórias", "%d wins to go"),
        "winToGo": ("Falta 1 vitória", "1 win to go"),
        "emptyRecords": ("Ainda não há marcas no estádio.", "The stadium has no marks yet."),
        "reset": ("Repor progresso", "Reset progress"),
        "resetConfirm": ("Isto apaga vitórias, feras, o peão da forja, nível, moedas, rastos, conquistas, campanha e torneio.", "This clears wins, beasts, the forged pawn, level, coins, trails, achievements, the campaign and the tournament."),
        "cancel": ("Cancelar", "Cancel"),
        "confirm": ("Repor", "Reset"),
        "privacy": ("Tudo fica neste aparelho.", "Everything stays on this device."),
        "privacyPolicy": ("Política de privacidade", "Privacy policy"),
        "attack": ("Ataque", "Attack"),
        "defense": ("Defesa", "Defense"),
        "stamina": ("Resistência", "Stamina"),
        "weight": ("Peso", "Weight"),
        "ring": ("Aro", "Ring"),
        "core": ("Núcleo", "Core"),
        "disc": ("Disco", "Disc"),
        "tip": ("Ponta", "Tip"),
        "custom": ("Da forja", "Forged"),
        "wins": ("Vitórias", "Wins"),
        "losses": ("Derrotas", "Losses"),
        "bursts": ("Feras soltas", "Beasts unleashed"),
        "streak": ("Série atual", "Current streak"),
        "bestStreak": ("Melhor série", "Best streak"),
        "tagline": ("Lança o peão. Solta a fera.", "Launch the pawn. Unleash the beast."),
        "ringOuts": ("Anéis", "Ring-outs"),
        "roundYou": ("A ronda é tua", "Your round"),
        "roundRival": ("Ronda do rival", "Rival's round"),
        "roundDraw": ("Ronda nula", "Drawn round"),
        "newBeast": ("Nova fera desperta", "A new beast wakes"),
        "choosePawn": ("Escolhe o peão", "Choose your pawn"),
        "you": ("Tu", "You"),
        "close": ("Fechar", "Close"),
        "locked": ("Fechado", "Locked"),
        "about": ("Sobre", "About"),
        "stadium": ("Estádio", "Stadium"),
        "power": ("Força", "Power"),
        "wakesAt": ("Desperta com %d vitórias", "Wakes at %d wins"),
        "rivalLevel": ("Nível do rival", "Rival level"),
        "readyLaunch": ("Lançamento pronto", "Launch ready"),
        "weakLaunch": ("Puxa mais o cordão", "Pull the cord further"),
        "resetDone": ("Progresso reposto", "Progress reset"),
        "dash": ("Investida", "Dash"),
        "guard": ("Defender", "Guard"),
        "summon": ("Invocar", "Summon"),
        "breakOut": ("Desmontou", "Break-Out"),
        "pause": ("Pausa", "Pause"),
        "resume": ("Continuar", "Resume"),
        "quit": ("Sair da partida", "Leave match"),
        "quitForfeits": ("No torneio, sair conta como derrota.", "In the tournament, leaving counts as a loss."),
        "training": ("Treino", "Training"),
        "trainingDetail": ("Sem recompensas, rival parado", "No rewards, idle rival"),
        "arena": ("Arena", "Arena"),
        "go": ("Lança!", "Launch!"),
        "summonReady": ("Fera pronta", "Beast ready"),
        "restart": ("Recomeçar", "Restart"),
        "cooldown": ("A recarregar", "Recharging"),
        "ready": ("Pronto", "Ready"),
        "tipLaunch": ("1. Puxa o cordão para baixo e larga.", "1. Pull the ripcord down and release."),
        "tipSteer": ("2. Arrasta no estádio para guiar o peão.", "2. Drag on the stadium to steer your pawn."),
        "tipDash": ("3. Toca em Investida para um arranque curto. Gasta rotação.", "3. Tap Dash for a short burst. It costs spin."),
        "tipGuard": ("4. Toca em Defender mesmo antes do choque. Logo a seguir, a Investida vira Contra-golpe.", "4. Tap Guard just before a hit lands. Right after, Dash turns into Counter."),
        "tipSummon": ("5. Choca até a barra encher e toca em Invocar.", "5. Clash until the bar fills, then tap Summon."),
        "tipDone": ("Pronto para o estádio a sério.", "Ready for the real stadium."),
        "arenaTraining": ("Estádio de treino", "Training Bowl"),
        "arenaEmberColiseum": ("Coliseu de Brasa", "Ember Coliseum"),
        "arenaGlacialRing": ("Anel Glaciar", "Glacial Ring"),
        "arenaTempestCircuit": ("Circuito da Tempestade", "Tempest Circuit"),
        "arenaAncientGrove": ("Bosque Antigo", "Ancient Grove"),
        "arenaNeonFoundry": ("Fundição de Néon", "Neon Foundry"),
        "arenaCelestialRift": ("Fenda Celeste", "Celestial Rift"),
        "briefTraining": ("Sem perigos. O sítio para aprender.", "No hazards. The place to learn."),
        "briefEmberColiseum": ("Os setores em brasa gastam rotação mais depressa.", "The glowing sectors burn spin faster."),
        "briefGlacialRing": ("Gelo: quase nada trava o peão.", "Ice: almost nothing slows the pawn."),
        "briefTempestCircuit": ("Dois ventos fazem girar o estádio.", "Two winds turn the stadium round."),
        "briefAncientGrove": ("As raízes travam quem passa por cima.", "The roots brake whoever crosses them."),
        "briefNeonFoundry": ("Rampas atiram para fora e o bordo ressalta mais.", "Ramps throw outward and the rim bounces harder."),
        "briefCelestialRift": ("O portal do centro abre a cada 4 s e acelera quem passa.", "The centre gate opens every 4 s and speeds up whoever crosses."),
        "arenaWakesAt": ("Abre com %d vitórias", "Opens at %d wins"),
        "arenaWakesAtOne": ("Abre com 1 vitória", "Opens at 1 win"),
        "campaign": ("Campanha", "Campaign"),
        "tournament": ("Torneio", "Tournament"),
        "profile": ("Perfil", "Profile"),
        "campaignTitle": ("Provas do Espírito", "Spirit Trials"),
        "campaignIntro": ("Doze combates em quatro capítulos. Cada capítulo termina com um chefe.", "Twelve encounters in four chapters. Each chapter ends with a boss."),
        "chapterLabel": ("Capítulo %d", "Chapter %d"),
        "chapter0": ("Brasa desperta", "Waking Ember"),
        "chapter1": ("Gelo e vento", "Ice and Wind"),
        "chapter2": ("Raízes e faíscas", "Roots and Sparks"),
        "chapter3": ("Para lá das estrelas", "Beyond the Stars"),
        "boss": ("Chefe", "Boss"),
        "starsHint": ("Estrelas: vencer · não sofrer ring-out · ganhar 2–0", "Stars: win · take no ring-out · win 2–0"),
        "lockedEncounter": ("Vence o combate anterior para abrir", "Win the encounter before to open"),
        "campaignDone": ("Provas completas. Podes repetir para ganhar mais estrelas.", "Trials complete. Replay any encounter for more stars."),
        "enc_c1e1": ("Primeiro passo", "First Step"),
        "enc_c1e2": ("Asas na arena", "Wings in the Arena"),
        "enc_c1b": ("Ignis, o Guardião", "Ignis the Warden"),
        "enc_c2e1": ("Pedra no gelo", "Stone on Ice"),
        "enc_c2e2": ("Vento cruzado", "Crosswind"),
        "enc_c2b": ("Thalor do Glaciar", "Thalor of the Glacier"),
        "enc_c3e1": ("Entre raízes", "Among Roots"),
        "enc_c3e2": ("Faísca na tempestade", "Spark in the Storm"),
        "enc_c3b": ("Vespera do Crepúsculo", "Vespera of Dusk"),
        "enc_c4e1": ("A Fundição", "The Foundry"),
        "enc_c4e2": ("Sob as estrelas", "Under the Stars"),
        "enc_c4b": ("Pyraxis, a Última Chama", "Pyraxis, the Last Flame"),
        "rule_c1e1": ("Nereus abre o caminho, sem pressa. Foge dos setores em brasa.", "Nereus opens the way, in no hurry. Keep off the glowing sectors."),
        "rule_c1e2": ("Voltara é leve e rápido. Defende quando ele investir.", "Voltara is light and quick. Guard when it dashes."),
        "rule_c1b": ("Disco pesado e ponta de borracha: agarra-se ao chão e empurra forte. Nível Rival.", "Heavy disc and rubber tip: it grips the floor and pushes hard. Rival level."),
        "rule_c2e1": ("Basalto é pesado e o gelo quase não trava. Sai da linha dele.", "Basalt is heavy and the ice barely slows anything. Stay out of its line."),
        "rule_c2e2": ("Vespera com dois ventos a fazer girar o estádio. Usa-os em vez de lutar contra eles.", "Vespera, with two winds turning the stadium. Ride them instead of fighting them."),
        "rule_c2b": ("Disco âncora e ponta de borracha: quase não sai do sítio. Gasta-o com tempo.", "Anchor disc and rubber tip: it barely moves. Wear it down over time."),
        "rule_c3e1": ("Auriel no Bosque Antigo: as raízes travam quem passa por cima.", "Auriel in the Ancient Grove: the roots brake whoever crosses them."),
        "rule_c3e2": ("Pyraxis, nível Campeão. Os impulsos dele afastam-te; defende quando a barra dele enche.", "Pyraxis, Champion level. Its pulses push you away; guard when its bar fills."),
        "rule_c3b": ("Disco pesado e ponta semiplana: bate e aguenta. Nível Campeão.", "Heavy disc and semi-flat tip: it hits and lasts. Champion level."),
        "rule_c4e1": ("Voltara na Fundição: as rampas atiram para fora e o bordo ressalta mais.", "Voltara in the Foundry: the ramps throw outward and the rim bounces harder."),
        "rule_c4e2": ("Thalor na Fenda Celeste: o portal do centro abre a cada 4 s e acelera quem passa.", "Thalor in the Celestial Rift: the centre gate opens every 4 s and speeds up whoever crosses."),
        "rule_c4b": ("Anel da tempestade, disco pesado e ponta plana: rápido e agressivo. Nível Campeão.", "Storm ring, heavy disc and flat tip: fast and aggressive. Champion level."),
        "tournamentIntro": ("Oito peões, eliminação direta, uma arena por fase. Os outros combates são lutados pelo motor, não sorteados.", "Eight pawns, knockout, one arena per stage. The other bouts are fought by the engine, not drawn at random."),
        "quarterFinal": ("Quartos de final", "Quarter-finals"),
        "semiFinal": ("Meias-finais", "Semi-finals"),
        "final": ("Final", "Final"),
        "nextBout": ("Próximo combate", "Next bout"),
        "startTournament": ("Começar torneio", "Start tournament"),
        "newTournament": ("Novo torneio", "New tournament"),
        "abandon": ("Abandonar torneio", "Leave tournament"),
        "abandonConfirm": ("O torneio termina aqui, sem prémio.", "The tournament ends here, with no prize."),
        "youWonTournament": ("Ganhaste o torneio!", "You won the tournament!"),
        "knockedOut": ("Ficaste pelo caminho", "Knocked out"),
        "tournamentWinner": ("Vencedor: %@", "Winner: %@"),
        "tournamentPrize": ("Prémio da final: %d moedas", "Final prize: %d coins"),
        "continue": ("Continuar", "Continue"),
        "coins": ("Moedas", "Coins"),
        "xp": ("XP", "XP"),
        "levelN": ("Nível %d", "Level %d"),
        "levelUp": ("Subiste ao nível %d", "Level %d reached"),
        "newAchievement": ("Conquista", "Achievement"),
        "retry": ("Tentar de novo", "Try again"),
        "back": ("Voltar", "Back"),
        "xpToNext": ("Faltam %d XP para o nível %d", "%d XP to level %d"),
        "maxLevel": ("Nível máximo", "Max level"),
        "spiritCoins": ("Moedas do Espírito", "Spirit Coins"),
        "achievements": ("Conquistas", "Achievements"),
        "trails": ("Rastos", "Trails"),
        "trailsHint": ("Só mudam a cor do rasto do teu peão, nunca o combate.", "They only change your pawn's trail colour, never the fight."),
        "equip": ("Usar", "Use"),
        "equipped": ("Em uso", "In use"),
        "buy": ("Comprar", "Buy"),
        "campaignStars": ("Estrelas", "Stars"),
        "tournamentsWon": ("Torneios ganhos", "Tournaments won"),
        "earnHint": ("Ganha moedas e XP em batalhas, na campanha e no torneio. O treino não dá prémios.", "Earn coins and XP in battles, the campaign and the tournament. Training gives no rewards."),
        "ach_firstWin": ("Primeira vitória", "First Win"),
        "achd_firstWin": ("Ganha uma partida.", "Win a match."),
        "ach_firstSummon": ("Primeira invocação", "First Summon"),
        "achd_firstSummon": ("Solta a tua fera numa batalha.", "Unleash your beast in battle."),
        "ach_fourBeasts": ("Bestiário", "Bestiary"),
        "achd_fourBeasts": ("Desperta quatro feras.", "Wake four beasts."),
        "ach_timedGuard": ("Defesa no tempo certo", "Well-Timed Guard"),
        "achd_timedGuard": ("Leva um choque com a defesa levantada.", "Take a hit with your guard up."),
        "ach_allArenas": ("Volta ao mundo", "World Tour"),
        "achd_allArenas": ("Ganha uma partida em cada uma das seis arenas.", "Win a match in each of the six arenas."),
        "ach_campaign": ("Provas superadas", "Trials Cleared"),
        "achd_campaign": ("Vence os doze combates da campanha.", "Win all twelve campaign encounters."),
        "ach_tournament": ("Campeão", "Champion"),
        "achd_tournament": ("Ganha um torneio.", "Win a tournament."),
        "ach_dailyStreak": ("Ritual", "Ritual"),
        "achd_dailyStreak": ("Vence o desafio diário três dias seguidos.", "Win the daily challenge three days in a row."),
        "daily": ("Desafio diário", "Daily Challenge"),
        "perfect": ("Perfeito!", "Perfect!"),
        "counter": ("Contra-golpe!", "Counter!"),
        "play": ("Jogar", "Play"),
        "music": ("Música", "Music"),
        "musicVolume": ("Volume da música", "Music volume"),
        "arsenal": ("Arsenal", "Arsenal"),
        "new": ("Novo", "New"),
        "ach_counterStrike": ("Resposta pronta", "Quick Reply"),
        "achd_counterStrike": ("Defende um choque e responde logo com um contra-golpe.", "Guard a hit and strike straight back with a counter."),
        "counters": ("Contra-golpes", "Counters"),
        "perfectLaunches": ("Lançamentos perfeitos", "Perfect launches"),
        "smash": ("Esmagador!", "Smash!"),
        "blocked": ("Bloqueado!", "Blocked!"),
        "perfectHint": ("Larga na zona dourada para um lançamento perfeito: mais rotação e a fera já meio carregada.", "Release in the gold band for a perfect launch: more spin and a head start on your beast."),
        "dailyIntro": ("Um rival novo todos os dias, igual para toda a gente. A primeira vitória do dia paga +%d moedas e +%d XP.", "A new rival every day, the same for everyone. The day's first win pays +%d coins and +%d XP."),
        "dailyDone": ("Feito hoje · volta amanhã", "Done today · back tomorrow"),
        "dailyStreakN": ("Sequência: %d", "Streak: %d"),
        "dailyBonus": ("Bónus diário", "Daily bonus"),
        "dailyWins": ("Desafios diários", "Daily challenges"),
        "trail_beast": ("Da fera", "Beast's own"),
        "trail_ember": ("Brasa", "Ember"),
        "trail_frost": ("Geada", "Frost"),
        "trail_aurora": ("Aurora", "Aurora"),
        "tiebreak": ("Desempate", "Tiebreak"),
        "matchDraw": ("Empate", "It's a draw"),
        "draws": ("Empates", "Draws"),
        "drawReplay": ("Empate: este combate repete-se.", "A draw: this bout is replayed."),
        "launchButton": ("Botão de lançamento", "Launch button"),
        "launchNow": ("Lançar", "Launch"),
        "leftHanded": ("Botões para canhotos", "Left-handed buttons"),
        "newHere": ("Primeira vez? O Treino ensina tudo em poucos minutos.", "First time? Training teaches everything in a few minutes."),
        "trail_gold": ("Ouro", "Gold"),
        "trail_shadow": ("Sombra", "Shadow"),
        "gameplay": ("Jogo", "Gameplay"),
        "sensitivity": ("Sensibilidade do controlo", "Control sensitivity"),
        "aimGuide": ("Linha de mira no lançamento", "Aim line when launching"),
        "wakesAtOne": ("Desperta com 1 vitória", "Wakes at 1 win"),
        "tipFlat": ("Rápida", "Fast"),
        "tipSemiFlat": ("Versátil", "Versatile"),
        "tipNeedle": ("Resiste", "Lasts"),
        "tipRubber": ("Agarra", "Grips"),
    ]

    static func text(_ key: String, _ lang: Lang) -> String {
        guard let entry = table[key] else { return key }
        return lang == .pt ? entry.pt : entry.en
    }

    static func winsToGo(_ n: Int, _ lang: Lang) -> String {
        n == 1 ? text("winToGo", lang) : String(format: text("winsToGo", lang), n)
    }

    // MARK: Beasts

    static func name(_ beast: Beast) -> String {
        switch beast {
        case .emberLion: return "Ignis"
        case .tideSerpent: return "Nereus"
        case .stormHawk: return "Voltara"
        case .stoneRam: return "Basalto"
        case .duskWolf: return "Vespera"
        case .dawnStag: return "Auriel"
        case .cinderFox: return "Pyraxis"
        case .glacierBear: return "Thalor"
        }
    }

    static func name(_ beast: Beast, _ lang: Lang) -> String {
        beast == .stoneRam && lang == .en ? "Basalt" : name(beast)
    }

    static func kind(_ beast: Beast, _ lang: Lang) -> String {
        let pair: (String, String)
        switch beast {
        case .emberLion: pair = ("Leão de Brasa", "Ember Lion")
        case .tideSerpent: pair = ("Serpente da Maré", "Tide Serpent")
        case .stormHawk: pair = ("Falcão da Tempestade", "Storm Hawk")
        case .stoneRam: pair = ("Carneiro de Pedra", "Stone Ram")
        case .duskWolf: pair = ("Loba do Crepúsculo", "Dusk Wolf")
        case .dawnStag: pair = ("Cervo da Alvorada", "Dawn Stag")
        case .cinderFox: pair = ("Raposa de Cinza", "Cinder Fox")
        case .glacierBear: pair = ("Urso do Glaciar", "Glacier Bear")
        }
        return lang == .pt ? pair.0 : pair.1
    }

    static func fullName(_ beast: Beast, _ lang: Lang) -> String {
        "\(name(beast, lang)), \(kind(beast, lang))"
    }

    static func lore(_ beast: Beast, _ lang: Lang) -> String {
        let pair: (String, String)
        switch beast {
        case .emberLion: pair = ("A juba acende quando o peão encontra outro.", "The mane catches when the pawn meets another.")
        case .tideSerpent: pair = ("A maré puxa o rival para o centro e devolve-o à parede.", "The tide pulls the rival inward, then gives them back to the wall.")
        case .stormHawk: pair = ("Um golpe de vento e o peão parte outra vez.", "One gust, and the pawn is away again.")
        case .stoneRam: pair = ("Os cornos acertam uma vez, e acertam a sério.", "The horns land once, and they land hard.")
        case .duskWolf: pair = ("Morde a rotação do outro e fica com ela.", "She takes a bite of the other spin and keeps it.")
        case .dawnStag: pair = ("A galhada abre-se e o choque seguinte perde força.", "The antlers open, and the next hit loses its force.")
        case .cinderFox: pair = ("Três faíscas, uma atrás da outra.", "Three sparks, one after another.")
        case .glacierBear: pair = ("Assenta no estádio e o inverno cai sobre o rival.", "He plants himself, and winter falls on the rival.")
        }
        return lang == .pt ? pair.0 : pair.1
    }

    static func power(_ beast: Beast, _ lang: Lang) -> String {
        let pair: (String, String)
        switch beast {
        case .emberLion: pair = ("Empurrão forte para fora", "A hard shove outward")
        case .tideSerpent: pair = ("Puxa o rival e depois solta-o", "Pulls the rival in, then lets go")
        case .stormHawk: pair = ("O peão ganha velocidade", "The pawn gains speed")
        case .stoneRam: pair = ("Um choque pesado em frente", "One heavy hit straight ahead")
        case .duskWolf: pair = ("Rouba rotação ao rival", "Steals spin from the rival")
        case .dawnStag: pair = ("O próximo choque conta metade", "The next hit counts half")
        case .cinderFox: pair = ("Três impulsos curtos", "Three short bursts")
        case .glacierBear: pair = ("Ganha rotação e trava o rival", "Gains spin and brakes the rival")
        }
        return lang == .pt ? pair.0 : pair.1
    }

    // MARK: Parts

    static func name(_ ring: EnergyRing, _ lang: Lang) -> String {
        let pair: (String, String)
        switch ring {
        case .ember: pair = ("Brasa", "Ember")
        case .tide: pair = ("Maré", "Tide")
        case .storm: pair = ("Tempestade", "Storm")
        case .stone: pair = ("Pedra", "Stone")
        case .dusk: pair = ("Crepúsculo", "Dusk")
        case .dawn: pair = ("Alvorada", "Dawn")
        case .cinder: pair = ("Cinza", "Cinder")
        case .glacier: pair = ("Glaciar", "Glacier")
        }
        return lang == .pt ? pair.0 : pair.1
    }

    static func name(_ disc: ForgeDisc, _ lang: Lang) -> String {
        let pair: (String, String)
        switch disc {
        case .light: pair = ("Leve", "Light")
        case .balanced: pair = ("Equilibrado", "Balanced")
        case .heavy: pair = ("Pesado", "Heavy")
        case .anchor: pair = ("Âncora", "Anchor")
        }
        return lang == .pt ? pair.0 : pair.1
    }

    static func name(_ tip: Tip, _ lang: Lang) -> String {
        let pair: (String, String)
        switch tip {
        case .flat: pair = ("Plana", "Flat")
        case .semiFlat: pair = ("Semi-plana", "Semi-flat")
        case .needle: pair = ("Agulha", "Needle")
        case .rubber: pair = ("Borracha", "Rubber")
        }
        return lang == .pt ? pair.0 : pair.1
    }

    static func name(_ difficulty: Difficulty, _ lang: Lang) -> String {
        text(difficulty.rawValue, lang)
    }

    static func name(_ arena: Arena, _ lang: Lang) -> String {
        text("arena" + arena.rawValue.prefix(1).uppercased() + arena.rawValue.dropFirst(), lang)
    }

    static func brief(_ arena: Arena, _ lang: Lang) -> String {
        text("brief" + arena.rawValue.prefix(1).uppercased() + arena.rawValue.dropFirst(), lang)
    }

    static func name(_ trail: TrailStyle, _ lang: Lang) -> String { text("trail_" + trail.rawValue, lang) }
    static func name(_ achievement: Achievement, _ lang: Lang) -> String { text("ach_" + achievement.rawValue, lang) }
    static func detail(_ achievement: Achievement, _ lang: Lang) -> String { text("achd_" + achievement.rawValue, lang) }
    static func name(_ encounter: Encounter, _ lang: Lang) -> String { text("enc_" + encounter.id, lang) }
    static func rule(_ encounter: Encounter, _ lang: Lang) -> String { text("rule_" + encounter.id, lang) }
    static func chapter(_ index: Int, _ lang: Lang) -> String { text("chapter\(index)", lang) }
    static func stage(_ stage: Int, of tournament: Tournament, _ lang: Lang) -> String {
        let left = tournament.stages[min(stage, tournament.stages.count - 1)].count
        return text(left >= 8 ? "quarterFinal" : left >= 4 ? "semiFinal" : "final", lang)
    }

    static func name(_ reason: RoundReason, _ lang: Lang) -> String {
        text(reason.rawValue, lang)
    }

    /// Keys the interface reads. The language test walks this list.
    static let usedKeys: [String] = [
        "battle", "collection", "forge", "settings", "language", "appearance", "dark", "light",
        "system", "sound", "haptics", "skip", "ripcord", "launchHint", "rookie", "rival", "champion", "again",
        "home", "save", "saved", "ringOut", "spinOut", "timeUp", "round", "youWin", "youLose", "winsToGo",
        "winToGo", "emptyRecords", "reset", "resetConfirm", "cancel", "confirm", "privacy", "attack", "defense",
        "stamina", "weight", "ring", "core", "disc", "tip", "custom", "wins", "losses", "bursts", "streak",
        "bestStreak", "tagline", "ringOuts", "roundYou", "roundRival", "roundDraw", "newBeast", 
        "choosePawn", "you", "close", "locked", "about", "stadium", "power", "wakesAt",
        "rivalLevel", "readyLaunch", "weakLaunch", "resetDone", "tipFlat", "tipSemiFlat", "tipNeedle", "tipRubber", "wakesAtOne", "gameplay", "sensitivity", "aimGuide",
        "dash", "guard", "summon", "breakOut", "pause", "resume", "quit", "training", "trainingDetail", "arena", "go", "summonReady", "restart", "cooldown", "ready", "tipLaunch", "tipSteer", "tipDash", "tipGuard", "tipSummon", "tipDone", "arenaTraining", "arenaEmberColiseum", "arenaGlacialRing", "arenaTempestCircuit", "arenaAncientGrove", "arenaNeonFoundry", "arenaCelestialRift", "briefTraining", "briefEmberColiseum", "briefGlacialRing", "briefTempestCircuit", "briefAncientGrove", "briefNeonFoundry", "briefCelestialRift", "arenaWakesAt", "arenaWakesAtOne",
        "tiebreak", "matchDraw", "draws", "drawReplay", "launchButton", "launchNow", "leftHanded", "newHere",
        "campaign", "tournament", "profile", "campaignTitle", "campaignIntro", "chapterLabel", "chapter0", "chapter1", "chapter2", "chapter3", "boss", "starsHint", "lockedEncounter", "campaignDone", "enc_c1e1", "enc_c1e2", "enc_c1b", "enc_c2e1", "enc_c2e2", "enc_c2b", "enc_c3e1", "enc_c3e2", "enc_c3b", "enc_c4e1", "enc_c4e2", "enc_c4b", "rule_c1e1", "rule_c1e2", "rule_c1b", "rule_c2e1", "rule_c2e2", "rule_c2b", "rule_c3e1", "rule_c3e2", "rule_c3b", "rule_c4e1", "rule_c4e2", "rule_c4b", "tournamentIntro", "quarterFinal", "semiFinal", "final", "nextBout", "startTournament", "newTournament", "abandon", "abandonConfirm", "youWonTournament", "knockedOut", "tournamentWinner", "tournamentPrize", "continue", "coins", "xp", "levelN", "levelUp", "newAchievement", "retry", "back", "xpToNext", "maxLevel", "spiritCoins", "achievements", "trails", "trailsHint", "equip", "equipped", "buy", "campaignStars", "tournamentsWon", "earnHint", "ach_firstWin", "achd_firstWin", "ach_firstSummon", "achd_firstSummon", "ach_fourBeasts", "achd_fourBeasts", "ach_timedGuard", "achd_timedGuard", "ach_allArenas", "achd_allArenas", "ach_campaign", "achd_campaign", "ach_tournament", "achd_tournament", "trail_beast", "trail_ember", "trail_frost", "trail_aurora", "trail_gold", "trail_shadow",
        "ach_dailyStreak", "achd_dailyStreak", "daily", "dailyIntro", "dailyDone", "dailyStreakN", "dailyBonus", "dailyWins",
        "perfect", "smash", "blocked", "perfectHint", "perfectLaunches", "counter", "ach_counterStrike", "achd_counterStrike", "counters", "play", "arsenal", "new", "music", "musicVolume", "privacyPolicy", "quitForfeits",
    ]

    static let author = "Developed by David Arsénio Martins"
    static let site = "https://ividi.dev/"
    static let github = "https://github.com/VidiPT89/"
}
