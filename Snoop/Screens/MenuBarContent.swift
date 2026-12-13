import SwiftUI

struct MenuBarContent: View {
    @Environment(BandConnection.self) private var connection
    @Environment(HistorySync.self) private var sync
    @Environment(Library.self) private var library
    @Environment(\.openWindow) private var openWindow
    @State private var recovery: Double?
    @State private var steps: Int?

    var body: some View {
        Text(statusText)
            .task(id: library.revision) {
                let today = try? library.store.metrics(for: DayKey.string(for: .now))
                recovery = today?.recovery
                steps = today?.steps
            }
        if let recovery {
            Text("Recovery: \(recovery.wholeNumber) %")
        }
        if let steps {
            Text("Steps: \(steps)")
        }
        if connection.status == .connected {
            if let heartRate = connection.heartRate {
                Text("Heart rate: \(heartRate) bpm")
            }
            if let battery = connection.batteryPercent {
                Text("Battery: \(battery.formatted(.number.precision(.fractionLength(0)))) %")
            }
        }
        if let lastSync = sync.lastSync {
            Text("Last sync: \(lastSync, format: .relative(presentation: .named))")
        }
        Button(sync.isSyncing ? "Syncing…" : "Sync Now") { sync.sync() }
            .disabled(sync.isSyncing || connection.status != .connected)
        Divider()
        Button("Open Snoop") {
            openWindow(id: "main")
            NSApplication.shared.activate()
        }
        SettingsLink()
            .keyboardShortcut(",")
        Divider()
        Button("Quit Snoop") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    private var statusText: LocalizedStringKey {
        switch connection.status {
        case .bluetoothUnavailable: "Bluetooth is not available"
        case .notPaired: "No band paired"
        case .searching: "Searching for \(connection.pairedBand?.name ?? "")…"
        case .connected: "\(connection.pairedBand?.name ?? "") connected"
        }
    }
}

/// The menu bar item: a heart, with the live heart rate when there is one.
struct MenuBarLabel: View {
    @Environment(BandConnection.self) private var connection

    var body: some View {
        if let heartRate = connection.heartRate {
            Label("\(heartRate)", systemImage: "heart.fill").labelStyle(.titleAndIcon)
        } else {
            Image(systemName: "heart")
        }
    }
}
