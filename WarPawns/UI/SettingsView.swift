import SwiftUI
import UIKit

struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var confirmReset = false
    @State private var resetDone = false

    private var hasHaptics: Bool {
        UIDevice.current.userInterfaceIdiom == .phone
    }

    var body: some View {
        @Bindable var model = model
        ZStack {
            ArenaBackdrop(intensity: 0.35)
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack {
                        Text(model.t("settings"))
                            .font(.rounded(30, .bold))
                            .foregroundStyle(Color.wpText)
                        Spacer()
                        IconButton(systemName: "xmark", label: model.t("close")) { dismiss() }
                    }
                    .padding(.top, 12)

                    section(model.t("language"), icon: "globe") {
                        Picker(model.t("language"), selection: $model.lang) {
                            ForEach(Lang.allCases) { lang in
                                Text(lang.label).tag(lang)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityValue(model.lang.label)
                    }

                    section(model.t("appearance"), icon: "circle.lefthalf.filled") {
                        Picker(model.t("appearance"), selection: $model.appearance) {
                            ForEach(Appearance.allCases) { option in
                                Text(model.t(option.rawValue)).tag(option)
                            }
                        }
                        .pickerStyle(.segmented)
                        .accessibilityValue(model.t(model.appearance.rawValue))
                    }

                    section(model.t("gameplay"), icon: "gamecontroller.fill") {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(model.t("sensitivity"))
                                    .font(.rounded(15, .medium))
                                    .foregroundStyle(Color.wpText)
                                Spacer()
                                Text("\(Int((model.sensitivity * 100).rounded()))%")
                                    .font(.mono(13))
                                    .foregroundStyle(Color.wpMuted)
                            }
                            Slider(value: $model.sensitivity, in: 0.4...1, step: 0.05)
                                .tint(.ember)
                                .accessibilityLabel(model.t("sensitivity"))
                                .accessibilityValue("\(Int((model.sensitivity * 100).rounded()))%")
                        }
                        Divider().overlay(Color.wpLine)
                        toggleRow(model.t("aimGuide"), icon: "scope", isOn: $model.aimGuide)
                        Divider().overlay(Color.wpLine)
                        toggleRow(model.t("launchButton"), icon: "arrow.up.circle", isOn: $model.launchButton)
                        Divider().overlay(Color.wpLine)
                        toggleRow(model.t("leftHanded"), icon: "hand.raised", isOn: $model.leftHanded)
                    }

                    Card {
                        VStack(spacing: 0) {
                            toggleRow(model.t("music"), icon: "music.note", isOn: $model.musicOn)
                            if model.musicOn {
                                HStack(spacing: 10) {
                                    Image(systemName: "speaker.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color.wpMuted)
                                    Slider(value: $model.musicLevel, in: 0...1, step: 0.05)
                                        .tint(.ember)
                                        .accessibilityLabel(model.t("musicVolume"))
                                        .accessibilityValue("\(Int((model.musicLevel * 100).rounded()))%")
                                        .accessibilityIdentifier("settings.musicVolume")
                                    Image(systemName: "speaker.wave.3.fill")
                                        .font(.system(size: 12))
                                        .foregroundStyle(Color.wpMuted)
                                }
                                .padding(.leading, 34)
                                .padding(.bottom, 4)
                                .transition(.opacity)
                            }
                            Divider().overlay(Color.wpLine).padding(.vertical, 6)
                            toggleRow(model.t("sound"), icon: "speaker.wave.2.fill", isOn: $model.soundOn)
                            Divider().overlay(Color.wpLine).padding(.vertical, 6)
                            toggleRow(model.t("haptics"), icon: "iphone.radiowaves.left.and.right", isOn: $model.hapticsOn)
                                .disabled(!hasHaptics)
                                .opacity(hasHaptics ? 1 : 0.5)
                        }
                        .animation(Motion.snappy, value: model.musicOn)
                    }

                    Link(destination: URL(string: "https://github.com/VidiPT89/WarPawns/blob/main/PRIVACY.md")!) {
                        HStack(spacing: 10) {
                            Image(systemName: "lock.shield.fill")
                                .foregroundStyle(Color.ember)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(model.t("privacyPolicy"))
                                    .font(.rounded(15, .semibold))
                                    .foregroundStyle(Color.wpText)
                                Text(model.t("privacy"))
                                    .font(.rounded(13, .medium))
                                    .foregroundStyle(Color.wpMuted)
                            }
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Color.wpMuted)
                        }
                        .padding(.horizontal, 4)
                        .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("settings.privacyPolicy")

                    Button {
                        confirmReset = true
                    } label: {
                        HStack {
                            Image(systemName: resetDone ? "checkmark.circle.fill" : "arrow.counterclockwise")
                            Text(resetDone ? model.t("resetDone") : model.t("reset"))
                            Spacer()
                        }
                        .font(.rounded(16, .semibold))
                        .foregroundStyle(Color(hex: 0xD9534F))
                        .padding(.horizontal, 16)
                        .frame(minHeight: 54)
                        .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.wpCard))
                        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(Color.wpLine))
                    }
                    .buttonStyle(PressableStyle())
                    .alert(model.t("reset"), isPresented: $confirmReset) {
                        Button(model.t("cancel"), role: .cancel) {}
                        Button(model.t("confirm"), role: .destructive) {
                            model.resetProgress()
                            withAnimation(Motion.snappy) { resetDone = true }
                        }
                    } message: {
                        Text(model.t("resetConfirm"))
                    }

                    VStack(spacing: 8) {
                        AppLogo(size: 84)
                            .padding(.bottom, 4)
                        Wordmark(size: 22)
                        Text(Copy.author)
                            .font(.rounded(14, .semibold))
                            .foregroundStyle(Color.wpText)
                        Link(Copy.site, destination: URL(string: Copy.site)!)
                            .font(.rounded(14, .medium))
                            .frame(minHeight: 32)
                        Link(Copy.github, destination: URL(string: Copy.github)!)
                            .font(.rounded(14, .medium))
                            .frame(minHeight: 32)
                        Text(versionText)
                            .font(.mono(11, .regular))
                            .foregroundStyle(Color.wpMuted)
                    }
                    .foregroundStyle(Color.ember)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 32)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
        }
        .animation(Motion.snappy, value: model.lang)
        .onAppear { model.applyAppearance() }
        .onChange(of: model.appearance) { _, _ in model.applyAppearance() }
    }

    private var versionText: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "\(model.t("about")) · v\(version) (\(build))"
    }

    private func section<Content: View>(_ title: String, icon: String, @ViewBuilder content: () -> Content) -> some View {
        Card {
            VStack(alignment: .leading, spacing: 12) {
                Label(title, systemImage: icon)
                    .font(.rounded(15, .semibold))
                    .foregroundStyle(Color.wpText)
                content()
            }
        }
    }

    private func toggleRow(_ title: String, icon: String, isOn: Binding<Bool>) -> some View {
        Toggle(isOn: isOn) {
            Label(title, systemImage: icon)
                .font(.rounded(16, .medium))
                .foregroundStyle(Color.wpText)
        }
        .tint(.ember)
        .frame(minHeight: 44)
    }
}
