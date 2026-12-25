import SwiftUI

@main
struct CourtNApp: App {
    @State private var store = CourtStore(file: LaunchOptions.dataFile, defaults: LaunchOptions.defaults)
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootTabView()
                .environment(store)
                .tint(CNColor.accent)
                .preferredColorScheme(LaunchOptions.forcesDark ? .dark : nil)
                .onChange(of: scenePhase) { _, phase in
                    if phase != .active { store.saveNow() }
                }
        }
    }
}
