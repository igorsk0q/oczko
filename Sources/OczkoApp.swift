import SwiftUI

@main
struct OczkoApp: App {
    @State private var game = GameModel()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(game)
                .preferredColorScheme(.dark)
        }
    }
}
