import SwiftUI

@main
struct WildHikiApp: App {
    @Environment(\.openWindow) private var openWindow
    @StateObject private var store = HikeStore()
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(store)
                .tint(HoverTheme.color)
                .environment(\.locale, appLocale)
                .frame(minWidth: 720)
        }
        .commands {
            CommandGroup(replacing: .newItem) { }
            CommandGroup(replacing: .help) {
                Button("Aide pour WildHiki") { openWindow(id: "aide") }
                    .keyboardShortcut("?", modifiers: .command)
            }
        }
        Window("Aide pour WildHiki", id: "aide") {
            HelpView()
        }
        .defaultSize(width: 860, height: 620)
    }
}
