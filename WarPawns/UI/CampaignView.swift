import SwiftUI

/// The Spirit Trials: four chapters, each a short path of encounters ending in a boss.
struct CampaignView: View {
    @Environment(AppModel.self) private var model
    @State private var playing: Encounter?
    @State private var appeared = false

    var body: some View {
        let stars = model.progress.campaignStars
        ZStack {
            ArenaBackdrop(intensity: 0.35)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    ScreenHeader(title: model.t("campaign"))

                    Card {
                        HStack(spacing: 14) {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(model.t("campaignTitle"))
                                    .font(.rounded(20, .bold))
                                    .foregroundStyle(Color.wpText)
                                Text(Campaign.isComplete(stars) ? model.t("campaignDone") : model.t("campaignIntro"))
                                    .font(.rounded(14, .medium))
                                    .foregroundStyle(Color.wpMuted)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 0)
                            VStack(spacing: 2) {
                                Image(systemName: "star.fill").foregroundStyle(Color.amber)
                                Text("\(Campaign.totalStars(stars))/\(Campaign.encounters.count * 3)")
                                    .font(.mono(15, .bold))
                                    .foregroundStyle(Color.wpText)
                            }
                            .accessibilityElement(children: .ignore)
                            .accessibilityLabel(model.t("campaignStars"))
                            .accessibilityValue("\(Campaign.totalStars(stars))/\(Campaign.encounters.count * 3)")
                        }
                    }
                    .stagger(0, $appeared)

                    ForEach(0..<Campaign.chapters, id: \.self) { chapter in
                        chapterSection(chapter, stars: stars)
                            .stagger(chapter + 1, $appeared)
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
        .fullScreenCover(item: $playing) { encounter in
            BattleView(kind: .campaign(encounter))
                .environment(model)
        }
    }

    private func chapterSection(_ chapter: Int, stars: [String: Int]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(String(format: model.t("chapterLabel"), chapter + 1).uppercased())
                    .font(.rounded(12, .heavy))
                    .tracking(1.2)
                    .foregroundStyle(Color.ember)
                Text(Copy.chapter(chapter, model.lang))
                    .font(.rounded(17, .bold))
                    .foregroundStyle(Color.wpText)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            ForEach(Campaign.inChapter(chapter)) { encounter in
                encounterRow(encounter, stars: stars)
            }
        }
    }

    private func encounterRow(_ encounter: Encounter, stars: [String: Int]) -> some View {
        let open = Campaign.isUnlocked(encounter, stars: stars)
        let best = stars[encounter.id] ?? 0
        let isNext = Campaign.next(stars) == encounter
        return Button {
            guard open else { return }
            model.play(.tap)
            playing = encounter
        } label: {
            HStack(spacing: 12) {
                ZStack {
                    if open {
                        SpinningPawn(build: encounter.rival, speed: isNext ? -8 : -3)
                    } else {
                        Image(systemName: "lock.fill")
                            .font(.rounded(18, .bold))
                            .foregroundStyle(Color.wpMuted)
                    }
                }
                .frame(width: 52, height: 52)

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(Copy.name(encounter, model.lang))
                            .font(.rounded(16, .bold))
                            .foregroundStyle(open ? Color.wpText : Color.wpMuted)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if encounter.isBoss { BossTag(text: model.t("boss")) }
                    }
                    Text(open ? "\(Copy.name(encounter.arena, model.lang)) · \(Copy.name(encounter.difficulty, model.lang))" : model.t("lockedEncounter"))
                        .font(.rounded(13, .medium))
                        .foregroundStyle(Color.wpMuted)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                if open {
                    StarRow(stars: best)
                    Image(systemName: "chevron.right")
                        .font(.rounded(14, .bold))
                        .foregroundStyle(Color.wpMuted)
                }
            }
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wpCard))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(isNext ? Color.ember : (encounter.isBoss && open ? Color.ember.opacity(0.4) : Color.wpLine), lineWidth: isNext ? 2 : 1)
            )
            .opacity(open ? 1 : 0.6)
        }
        .buttonStyle(PressableStyle())
        .disabled(!open)
        .accessibilityIdentifier("encounter.\(encounter.id)")
        .accessibilityLabel(Copy.name(encounter, model.lang))
        .accessibilityValue(open ? "\(Copy.name(encounter.arena, model.lang)), \(best)/3" : model.t("lockedEncounter"))
    }
}
