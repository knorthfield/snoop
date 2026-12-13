import SwiftUI

struct MenuBarContent: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Text("No band paired")
        Divider()
        Button("Open Snoop") {
            openWindow(id: "main")
            NSApplication.shared.activate()
        }
        Button("Quit Snoop") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }
}
