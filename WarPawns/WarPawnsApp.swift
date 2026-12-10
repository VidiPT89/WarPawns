import SwiftUI

@main
struct WarPawnsApp: App {
    @State private var model = AppModel(defaults: LaunchOptions.defaults)

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
    }
}

/// The home is ready underneath; the opening presentation sits on top and then leaves.
struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    @State private var showSplash = !LaunchOptions.uiTesting

    var body: some View {
        ZStack {
            HomeView()
            if showSplash {
                SplashView {
                    withAnimation(.easeOut(duration: 0.45)) { showSplash = false }
                }
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .tint(.ember)
        .onAppear { model.applyAppearance() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { model.sounds.resume() }
        }
    }
}
