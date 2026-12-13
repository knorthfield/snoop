import SwiftUI

@main
struct SnoopApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Window("Snoop", id: "main") {
            MainWindow()
        }
        MenuBarExtra("Snoop", systemImage: "heart") {
            MenuBarContent()
        }
        Settings {
            SettingsWindow()
        }
    }
}

/// The app continues to run when the window closes, so that sync, double-tap and Shortcuts work.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
