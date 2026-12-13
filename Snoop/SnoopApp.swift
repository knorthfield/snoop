import SwiftUI

@main
struct SnoopApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    private let connection = BandConnection.shared

    var body: some Scene {
        Window("Snoop", id: "main") {
            MainWindow().environment(connection)
        }
        MenuBarExtra {
            MenuBarContent().environment(connection)
        } label: {
            MenuBarLabel().environment(connection)
        }
        Settings {
            SettingsWindow().environment(connection)
        }
    }
}

/// The app continues to run when the window closes, so that sync, double-tap and Shortcuts work.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
