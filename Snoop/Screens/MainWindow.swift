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
    @State private var selection: SidebarItem? = .today
    @State private var isPairing = false

    var body: some View {
        NavigationSplitView {
            List(SidebarItem.allCases, selection: $selection) { item in
                Label(item.title, systemImage: item.systemImage)
            }
        } detail: {
            ContentUnavailableView {
                Label("No Band Paired", systemImage: "applewatch.slash")
            } description: {
                Text("Pair your WHOOP band to see your data.")
            } actions: {
                Button("Pair Band…") { isPairing = true }
            }
            .sheet(isPresented: $isPairing) { PairBandSheet() }
            .navigationTitle(selection?.title ?? "Snoop")
        }
    }
}
