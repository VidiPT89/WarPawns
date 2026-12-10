<p align="center"><img src="docs/icon.png" width="160" alt="WarPawns app icon"></p>

# 🌀 WarPawns

> A spinning pawn, a stadium, and a spirit beast waiting in the centre. A native arena for iPhone and iPad: pull the ripcord, clash, and let the beast out.

[![Report Bug](https://img.shields.io/badge/Report-Bug-red)](https://github.com/VidiPT89/WarPawns/issues) [![Request Feature](https://img.shields.io/badge/Request-Feature-blue)](https://github.com/VidiPT89/WarPawns/issues) [![iOS](https://github.com/VidiPT89/WarPawns/actions/workflows/ios.yml/badge.svg)](https://github.com/VidiPT89/WarPawns/actions/workflows/ios.yml)

## ✨ Features

- ✅ Eight original spirit beasts, each with its own power that erupts from the centre of the pawn when you summon it
- ✅ A ripcord launch after a 3-2-1 countdown: pull, aim, and release, with the pawn winding up under your finger
- ✅ Perfect launch: a gold band on the power meter that moves every round; release inside it for extra spin and a head start on your beast (rivals land it too, more often at higher levels)
- ✅ Counter: right after a guarded hit, Dash turns into Counter for a second, stronger and free of spin; rivals counter too
- ✅ The decisive moment in slow motion: on a ring-out or break-out the camera leans in and the losing pawn drops off the rim
- ✅ Music: a synthesised theme for the menus and one for each arena, with its own switch and volume slider in Settings, apart from the sound effects. It drops while the game is paused and comes back after a call, a trip to the background or a change of headphones
- ✅ iPad in landscape: the battle stadium takes the full height, with the scoreboard and buttons beside it, and the home screen spreads across the width
- ✅ A quick battle never pits you against your own beast
- ✅ A VS card before every match, and a night stadium behind the arena with spotlights in the arena's colour
- ✅ Hits with weight: heavy clashes freeze for a beat, flash and shout "Smash!", guarded hits show "Blocked!", and your pawn wears a ring on the floor that pulses red when its spin runs low
- ✅ Real-time combat: drag on the stadium to steer, plus **Dash**, **Guard** and **Summon**, each with a visible cost and cooldown
- ✅ Four finishes: Ring-out, Spin-out, Break-out (the pawn's integrity runs out and it comes apart) and Time
- ✅ Fair draws: a drawn round counts for nobody, two in a row bring a shorter tiebreak, and a drawn tiebreak draws the match
- ✅ A rival that plays by the same rules: it sees the same stadium and uses the same steering, dash, guard and summon, with three levels (Rookie, Rival, Champion)
- ✅ Seven arenas with their own floor rules: Ember Coliseum (hot sectors), Glacial Ring (ice), Tempest Circuit (winds), Ancient Grove (roots), Neon Foundry (ramps and a springy rim), Celestial Rift (a timed star gate) and a neutral Training Bowl
- ✅ Campaign, the Spirit Trials: four chapters of three encounters, each chapter ending in a boss with a readable rule card, and up to three stars per encounter
- ✅ Eight-pawn knockout tournament with an arena per stage; the bouts you are not in are fought by the engine, not drawn at random, and the bracket is kept between launches
- ✅ Daily Challenge: one mixed rival build, level and arena per calendar day, the same on every device; the day's first win pays a bonus, and three days in a row earn an achievement
- ✅ Profile with level and XP, Spirit Coins, nine achievements and a trail shop; trails are cosmetic only and never change the fight
- ✅ Every reward is paid once per match (win, loss or draw), and training never pays out
- ✅ Training mode with a step-by-step tutorial and an idle rival, no rewards
- ✅ Pause at any time; the battle also pauses when the app leaves the foreground
- ✅ Forge: energy ring, spirit core, forge disc and performance tip, with the pawn spinning as you build it
- ✅ A collection that opens as you win, with a bestiary for every beast
- ✅ Records on the device: wins, losses, ring-outs, beast summons, best streak, campaign stars, tournaments won, daily challenges won, perfect launches and counters
- ✅ A short opening presentation, then straight into the arena
- ✅ Runtime language switch: Português (PT-PT) and English, independent of the system language
- ✅ Dark mode, Light mode and System mode
- ✅ Control sensitivity, an optional aim line, a launch button for anyone who cannot pull the cord, and left-handed action buttons in Settings
- ✅ Colour identity taken from [ividi.dev](https://ividi.dev/): burnt orange, amber and near-black
- ✅ Synthesised sound (no audio files) and haptic feedback, both optional
- ✅ VoiceOver labels, Reduce Motion support, and layouts for iPhone and iPad
- ✅ Offline play, no accounts, no ads and no analytics

## 🛠️ Tech Stack

| Category     | Technology                                      |
| ------------ | ----------------------------------------------- |
| Language     | Swift                                           |
| UI           | SwiftUI and Canvas                              |
| Architecture | Observation, with a UI-free battle engine       |
| Audio        | AVAudioEngine, synthesised, no audio files      |
| Haptics      | UIKit feedback generators                       |
| Storage      | UserDefaults, on device                         |
| Project      | XcodeGen                                        |
| Min. iOS     | 17.0, iPhone and iPad                           |

## 🚀 Quick Start

### Prerequisites

- macOS with Xcode 16+
- iOS 17+ simulator or device
- [XcodeGen](https://github.com/yonaskolb/XcodeGen) only if you change `project.yml` (`brew install xcodegen`)

### Installation

```bash
git clone https://github.com/VidiPT89/WarPawns.git
cd WarPawns
open WarPawns.xcodeproj
```

Select the `WarPawns` scheme and run with `⌘R`. For a physical device, set your own team in `DEVELOPMENT_TEAM` in `project.yml` (then `xcodegen generate`) or under Signing & Capabilities.

## 📖 Usage

From the home arena, open **Battle**, choose a pawn, an arena and a rival level, then pull the ripcord after the countdown; let go inside the gold band for a perfect launch. While the pawns spin, drag on the stadium to steer. **Dash** gives a short burst and costs spin, **Guard** softens the next hit for a moment and turns your next Dash into a Counter, and **Summon** calls your beast out once the bar is full. The round is yours when the other pawn rings out, spins down or breaks apart. First to two rounds takes the match.

**Campaign** leads you through twelve encounters, one after another. **Tournament** sets up an eight-pawn bracket and keeps it until you finish or leave. **Daily Challenge** brings a new rival every day, with a bonus for the day's first win. **Training** walks you through every control against an idle rival. **Collection** shows every beast you have woken. **Forge** builds a custom pawn and keeps it on the device. **Profile** shows your level, coins, records and achievements, and is where you buy and choose trails. **Settings** is where you choose Português (PT-PT) or English, Dark, Light or System appearance, control sensitivity, the aim line, the launch button, left-handed buttons, music and its volume, sound and haptics, and open the [privacy policy](PRIVACY.md): the game collects no data.

## 🧪 Testing

Run the engine checks on macOS:

```bash
./scripts/test.sh
```

The checks cover stat assembly, launches, spin loss, collisions, ring-outs and break-outs, each beast power, dash, guard and summon with their cooldowns, every arena's floor rules, the rival at each level (it acts and never freezes), best of three, unlocks, the economy (coins, XP, levels, rewards paid once), campaign stars and unlocks, the tournament bracket and its simulated bouts, the daily challenge (local midnight, one bonus a day, streaks), the perfect launch band and its bonus, the counter window, the trail shop, saves and that every user-facing string exists in both languages.

Run the Xcode unit and UI tests on a simulator:

```bash
xcodebuild test -project WarPawns.xcodeproj -scheme WarPawns \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro'
```

The UI tests start the app with `-uiTesting`, which uses a clean, separate store in English and skips the opening presentation.

Build the app:

```bash
xcodebuild -project WarPawns.xcodeproj -scheme WarPawns \
  -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO build
```

Music, sound and haptics should be checked on a physical iPhone.

## 📄 License

Distributed under the MIT License. See [LICENSE](LICENSE) for details.

## 👨‍💻 Author

**David Arsénio Martins**

🌐 Website: [ividi.dev](https://ividi.dev/)
🐙 GitHub: [@VidiPT89](https://github.com/VidiPT89/)

## 🤝 Contributing

Issues and feature requests are welcome on the [issues page](https://github.com/VidiPT89/WarPawns/issues).

---

<p align="center">Developed by <a href="https://ividi.dev/">David Arsénio Martins</a></p>
<p align="center">If you like this project, consider giving it a ⭐</p>
