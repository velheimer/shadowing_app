import SwiftUI

@main
struct ShadowingApp: App {
    @StateObject private var store = PracticeStore()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            PracticeView(store: store)
                .tint(Palette.accent)
                .onChange(of: scenePhase) { _, phase in
                    store.setInBackground(phase == .background)
                }
        }
    }
}

