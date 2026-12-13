import Foundation
import Scoring
import SwiftUI

/// All that the screens show for one day.
struct DayData {
    var day: Date
    var metrics: DayMetrics?
    var sleeps: [SleepSession] = []
    var workouts: [Workout] = []
    /// Mean heart rate of each 5 minutes.
    var heartRates: [(time: Date, heartRate: Double)] = []
    /// The results of the 30 days before this day, oldest first.
    var history: [DayMetrics] = []

    var mainSleep: SleepSession? { sleeps.max { $0.secondsAsleep < $1.secondsAsleep } }

    nonisolated static func load(day: Date, store: Store, calendar: Calendar = .current) -> DayData {
        let key = DayKey.string(for: day, calendar: calendar)
        let next = calendar.date(byAdding: .day, value: 1, to: day)!
        let historyStart = DayKey.string(for: calendar.date(byAdding: .day, value: -30, to: day)!, calendar: calendar)
        var data = DayData(day: day)
        data.metrics = try? store.metrics(for: key)
        data.sleeps = (try? store.sleeps(for: key)) ?? []
        data.workouts = (try? store.workouts(for: key)) ?? []
        // The chart starts at the sleep onset, if that is before midnight.
        let chartStart = min(Int(day.timeIntervalSince1970), data.sleeps.map(\.start).min() ?? .max)
        data.heartRates = ((try? store.heartRates(in: chartStart..<Int(next.timeIntervalSince1970), bucketSeconds: 300)) ?? [])
            .map { (Date(timeIntervalSince1970: TimeInterval($0.time)), $0.heartRate) }
        data.history = ((try? store.days(from: historyStart, through: key)) ?? []).filter { $0.day < key }.map(\.metrics)
        return data
    }
}

extension Int {
    /// A number of seconds as hours and minutes, for example "7h 32m".
    var hoursAndMinutes: String {
        Duration.seconds(self).formatted(.units(allowed: [.hours, .minutes], width: .narrow))
    }

    var asDate: Date { Date(timeIntervalSince1970: TimeInterval(self)) }
}

extension Double {
    var wholeNumber: String { formatted(.number.precision(.fractionLength(0))) }
    var oneDecimal: String { formatted(.number.precision(.fractionLength(1))) }
}

extension Optional where Wrapped == Double {
    /// The formatted value, or a dash if there is no value.
    func text(_ format: (Double) -> String, unit: String = "") -> String {
        map { format($0) + (unit.isEmpty ? "" : " " + unit) } ?? "–"
    }
}

/// Recovery is green from 67, yellow from 34, and red below that.
func recoveryColor(_ recovery: Double?) -> Color {
    guard let recovery else { return .secondary }
    return recovery >= 67 ? .green : recovery >= 34 ? .yellow : .red
}

extension SleepStage {
    var title: LocalizedStringResource {
        switch self {
        case .awake: "Awake"
        case .light: "Light"
        case .deep: "Deep"
        case .rem: "REM"
        }
    }

    var color: Color {
        switch self {
        case .awake: .orange
        case .light: .cyan
        case .deep: .indigo
        case .rem: .purple
        }
    }
}

/// One of the three large dials.
struct ScoreGauge: View {
    var title: LocalizedStringKey
    var value: Double?
    var range: ClosedRange<Double>
    var text: String
    var tint: Color

    var body: some View {
        VStack(spacing: 6) {
            Gauge(value: min(max(value ?? range.lowerBound, range.lowerBound), range.upperBound), in: range) {
                Text(title)
            } currentValueLabel: {
                Text(text)
            }
            .gaugeStyle(.accessoryCircularCapacity)
            .tint(tint)
            .scaleEffect(1.6)
            .frame(width: 100, height: 100)
            Text(title).font(.headline)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(text)
    }
}
