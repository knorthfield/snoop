import SwiftUI

enum SidebarItem: String, CaseIterable, Identifiable {
    case today, sleep, recovery, strain, trends

    var id: Self { self }

    var title: LocalizedStringKey {
        switch self {
        case .today: "Today"
        case .sleep: "Sleep"
        case .recovery: "Recovery"
        case .strain: "Strain"
        case .trends: "Trends"
        }
    }

    var systemImage: String {
        switch self {
        case .today: "sun.max"
        case .sleep: "bed.double"
        case .recovery: "heart.text.square"
        case .strain: "flame"
        case .trends: "chart.xyaxis.line"
        }
    }
}

struct MainWindow: View {
    @Environment(BandConnection.self) private var connection
    @Environment(Library.self) private var library
    @State private var selection: SidebarItem? = .today
    @State private var day = Calendar.current.startOfDay(for: .now)
    @State private var data: DayData?
    @State private var isPairing = false

    private var isToday: Bool { Calendar.current.isDateInToday(day) }

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selection) { item in
                Label(item.title, systemImage: item.systemImage)
            }
            .navigationSplitViewColumnWidth(min: 160, ideal: 180)
        } detail: {
            detail
                .navigationTitle(selection?.title ?? "Snoop")
                .navigationSubtitle(selection == .trends ? "" : day.formatted(date: .complete, time: .omitted))
                .toolbar {
                    ToolbarItem(placement: .status) { SyncStatus() }
                    if selection != .trends {
                        ToolbarItemGroup {
                            Button("Previous Day", systemImage: "chevron.left") { moveDay(by: -1) }
                            Button("Today") { day = Calendar.current.startOfDay(for: .now) }
                                .disabled(isToday)
                            Button("Next Day", systemImage: "chevron.right") { moveDay(by: 1) }
                                .disabled(isToday)
                        }
                    }
                }
        }
        .sheet(isPresented: $isPairing) { PairBandSheet() }
        .task(id: [day.timeIntervalSinceReferenceDate, Double(library.revision)]) {
            let store = library.store, day = day
            data = await Task.detached { DayData.load(day: day, store: store) }.value
        }
    }

    @ViewBuilder
    private var detail: some View {
        if selection == .trends {
            TrendsScreen()
        } else if let data, data.metrics != nil || !data.heartRates.isEmpty {
            switch selection {
            case .sleep: SleepScreen(data: data)
            case .recovery: RecoveryScreen(data: data)
            case .strain: StrainScreen(data: data)
            default: TodayScreen(data: data)
            }
        } else if connection.pairedBand == nil {
            ContentUnavailableView {
                Label("No Band Paired", systemImage: "applewatch.slash")
            } description: {
                Text("Pair your WHOOP band to see your data.")
            } actions: {
                Button("Pair Band…") { isPairing = true }
            }
        } else {
            ContentUnavailableView("No Data", systemImage: "calendar",
                                   description: Text("There is no data for this day. Data shows after the band syncs."))
        }
    }

    private func moveDay(by days: Int) {
        day = Calendar.current.date(byAdding: .day, value: days, to: day) ?? day
    }
}

/// The state of the band and of the history sync, for the toolbar.
struct SyncStatus: View {
    @Environment(BandConnection.self) private var connection
    @Environment(HistorySync.self) private var sync

    var body: some View {
        HStack(spacing: 6) {
            if sync.isSyncing { ProgressView().controlSize(.small) }
            text
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 8)
    }

    private var text: Text {
        switch connection.status {
        case .bluetoothUnavailable: Text("Bluetooth is not available")
        case .notPaired: Text("No band paired")
        case .searching: Text("Band not in range")
        case .connected:
            if sync.isSyncing {
                Text("Syncing…")
            } else if let lastSync = sync.lastSync {
                Text("Synced \(lastSync, format: .relative(presentation: .named))")
            } else {
                Text("Connected")
            }
        }
    }
}
