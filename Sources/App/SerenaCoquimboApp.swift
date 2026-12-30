import SwiftUI

@main
struct SerenaCoquimboApp: App {
    @StateObject private var gameStore = GameWorldStore()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(gameStore)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
                .preferredColorScheme(.dark)
        }
    }
}
