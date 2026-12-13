import Scoring
import SwiftUI

@main
struct SnoopApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let connection = BandConnection.shared
    private let library = Library.shared
    private let sync = HistorySync.shared
    @State private var recorder = WorkoutRecorder(library: .shared)

    var body: some Scene {
        Window("Snoop", id: "main") {
            MainWindow()
                .environment(connection).environment(library).environment(recorder).environment(sync)
                .frame(minWidth: 720, minHeight: 480)
        }
        #if DEBUG
        .commands {
            CommandMenu("Debug") {
                Button("Load Sample Data") { Task { await loadSampleData() } }
            }
        }
        #endif
        MenuBarExtra {
            MenuBarContent().environment(connection).environment(library).environment(sync)
        } label: {
            MenuBarLabel().environment(connection)
        }
        Settings {
            SettingsWindow().environment(connection).environment(library).environment(sync)
        }
    }

    #if DEBUG
    /// Fills the database with 14 simulated days, to look at the screens without a band.
    private func loadSampleData() async {
        let store = library.store
        let today = Int(Calendar.current.startOfDay(for: .now).timeIntervalSince1970)
        await Task.detached {
            for daysBack in (0..<14).reversed() {
                let fitness = 0.8 + 0.4 * Double((daysBack * 7) % 5) / 4
                // Each simulated day has its own evening before it. Keep one hour of that, for the sleep onset.
                let dayStart = today - daysBack * 86400
                try? store.insert(Simulation.day(startingAt: dayStart, seed: UInt64(daysBack + 1), fitness: fitness)
                    .filter { (dayStart - 3600..<min(dayStart + 23 * 3600, Int(Date.now.timeIntervalSince1970))).contains($0.time) })
            }
        }.value
        await library.rescore(from: today - 14 * 86400)
    }
    #endif
}

/// The app continues to run when the window closes, so that sync, double-tap and Shortcuts work.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        HistorySync.shared.start()
        BandConnection.shared.onDoubleTap = { DoubleTapAction.run() }
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}
