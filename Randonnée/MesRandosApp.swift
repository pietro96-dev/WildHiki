import SwiftUI

@main
struct MesRandosApp: App {
    @Environment(\.openWindow) private var openWindow
    @StateObject private var store = HikeStore()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .environment(\.locale, appLocale)
                .frame(minWidth: 900, minHeight: 600)
        }
        .commands {
            CommandGroup(replacing: .help) {
                Button("Aide pour l'app Randonnée") { openWindow(id: "aide") }
                    .keyboardShortcut("?", modifiers: .command)
            }
        }
        Window("Aide pour l'app Randonnée", id: "aide") {
            HelpView()
        }
        .defaultSize(width: 860, height: 620)
    }
}
