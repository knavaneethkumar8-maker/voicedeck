import SwiftUI

@main
struct VoiceDeckApp: App {
    @State private var store = Store()
    @State private var recorder = Recorder()
    @State private var player = Player()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(recorder)
                .environment(player)
                .frame(minWidth: 860, minHeight: 540)
        }
        .windowToolbarStyle(.unified)
    }
}
