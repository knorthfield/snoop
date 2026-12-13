import Charts
import Scoring
import SwiftUI

struct TrendsScreen: View {
    @Environment(Library.self) private var library
    @State private var period = Period.month
    @State private var days: [(day: Date, metrics: DayMetrics)] = []

    enum Period: Int, CaseIterable, Identifiable {
        case week = 7, month = 30, year = 365

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .week: "Week"
            case .month: "Month"
            case .year: "Year"
            }
        }
    }

    var body: some View {
        Form {
            Picker("Period", selection: $period) {
                ForEach(Period.allCases) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if days.isEmpty {
                ContentUnavailableView("No Data", systemImage: "chart.xyaxis.line",
                                       description: Text("There are no results in this period."))
            } else {
                trend("Recovery", unit: "%", color: .green) { $0.recovery }
                trend("Sleep", unit: "h", color: .cyan) { $0.secondsAsleep.map { Double($0) / 3600 } }
                trend("Strain", unit: "", color: .blue) { $0.strain }
                trend("Heart Rate Variability", unit: "ms", color: .purple) { $0.heartRateVariability }
                trend("Resting Heart Rate", unit: "bpm", color: .red) { $0.restingHeartRate }
                trend("Respiratory Rate", unit: "rpm", color: .teal) { $0.respiratoryRate }
                trend("Skin Temperature", unit: "°C", color: .orange) { $0.skinTemperature }
                trend("Steps", unit: "", color: .mint) { $0.steps.map(Double.init) }
            }
        }
        .formStyle(.grouped)
        .task(id: [period.rawValue, library.revision]) {
            let calendar = Calendar.current
            let today = calendar.startOfDay(for: .now)
            let first = calendar.date(byAdding: .day, value: 1 - period.rawValue, to: today)!
            let stored = (try? library.store.days(from: DayKey.string(for: first), through: DayKey.string(for: today))) ?? []
            days = stored.compactMap { entry in DayKey.date(for: entry.day).map { ($0, entry.metrics) } }
        }
    }

    @ViewBuilder
    private func trend(_ title: LocalizedStringKey, unit: String, color: Color, value: (DayMetrics) -> Double?) -> some View {
        let points = days.compactMap { entry in value(entry.metrics).map { (day: entry.day, value: $0) } }
        if !points.isEmpty {
            Section {
                Chart(points, id: \.day) { point in
                    if period == .year {
                        LineMark(x: .value("Day", point.day, unit: .day), y: .value("Value", point.value))
                            .foregroundStyle(color)
                    } else {
                        BarMark(x: .value("Day", point.day, unit: .day), y: .value("Value", point.value))
                            .foregroundStyle(color)
                    }
                }
                .chartYScale(domain: .automatic(includesZero: false))
                .frame(height: 120)
            } header: {
                let mean = points.map(\.value).reduce(0, +) / Double(points.count)
                LabeledContent {
                    Text("Average \(mean.oneDecimal) \(unit)")
                } label: {
                    Text(title)
                }
            }
        }
    }
}
