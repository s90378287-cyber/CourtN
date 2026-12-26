import SwiftUI
import UIKit

@main
struct CourtNApp: App {
    @State private var store = CourtStore(file: LaunchOptions.dataFile, defaults: LaunchOptions.defaults)
    @State private var showsSplash = !LaunchOptions.skipsSplash
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(store)
                .accessibilityHidden(showsSplash)
                .overlay {
                    if showsSplash {
                        SplashView(onFinish: hideSplash).transition(.opacity)
                    }
                }
                .tint(CNColor.accent)
                .preferredColorScheme(LaunchOptions.forcesDark ? .dark : nil)
                .onChange(of: scenePhase) { _, phase in
                    if phase != .active { store.saveNow() }
                }
        }
    }

    private func hideSplash() {
        withAnimation(UIAccessibility.isReduceMotionEnabled ? nil : .easeIn(duration: SplashTiming.fade)) {
            showsSplash = false
        }
    }
}
