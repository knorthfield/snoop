import Charts
import Scoring
import SwiftUI

struct TodayScreen: View {
    var data: DayData
    @Environment(BandConnection.self) private var connection

    var body: some View {
        Form {
            Section {
                HStack {
                    ScoreGauge(title: "Sleep", value: data.metrics?.sleepPerformance, range: 0...100,
                               text: data.metrics?.sleepPerformance.text({ $0.wholeNumber + "%" }) ?? "–", tint: .cyan)
                    ScoreGauge(title: "Recovery", value: data.metrics?.recovery, range: 0...100,
                               text: data.metrics?.recovery.text({ $0.wholeNumber + "%" }) ?? "–",
                               tint: recoveryColor(data.metrics?.recovery))
                    ScoreGauge(title: "Strain", value: data.metrics?.strain, range: 0...Strain.maximum,
                               text: data.metrics?.strain.text(\.oneDecimal) ?? "–", tint: .blue)
                }
                .padding(.vertical, 8)
            }
            Section("Heart Rate") {
                HeartRateChart(data: data)
                if Calendar.current.isDateInToday(data.day), let heartRate = connection.heartRate {
                    LabeledContent("Now", value: "\(heartRate) bpm")
                }
                LabeledContent("Average", value: (data.metrics?.averageHeartRate).text(\.wholeNumber, unit: "bpm"))
                LabeledContent("Maximum", value: (data.metrics?.maximumHeartRate.map(Double.init)).text(\.wholeNumber, unit: "bpm"))
            }
            Section("Activity") {
                LabeledContent("Steps", value: data.metrics?.steps?.formatted() ?? "–")
                LabeledContent("Energy", value: (data.metrics?.kilocalories).text(\.wholeNumber, unit: "kcal"))
                LabeledContent("Stress", value: stressText)
            }
            if !data.workouts.isEmpty {
                Section("Workouts") {
                    ForEach(data.workouts, id: \.start) { WorkoutRow(workout: $0) }
                }
            }
        }
        .formStyle(.grouped)
    }

    private var stressText: String {
        guard let stress = data.metrics?.stress else { return "–" }
        let level = stress < 1 ? String(localized: "Low") : stress < 2 ? String(localized: "Medium") : String(localized: "High")
        return "\(level) (\(stress.oneDecimal))"
    }
}

/// The heart rate of the day, with the sleep and the workouts shown behind the line.
struct HeartRateChart: View {
    var data: DayData

    private var heartRateDomain: ClosedRange<Double> {
        let values = data.heartRates.map(\.heartRate)
        return ((values.min() ?? 40) - 5).rounded(.down)...((values.max() ?? 180) + 5).rounded(.up)
    }

    var body: some View {
        if data.heartRates.isEmpty {
            Text("No heart rate data for this day.").foregroundStyle(.secondary)
        } else {
            Chart {
                ForEach(data.sleeps, id: \.start) { sleep in
                    RectangleMark(xStart: .value("Start", sleep.start.asDate), xEnd: .value("End", sleep.end.asDate))
                        .foregroundStyle(by: .value("Period", String(localized: "Sleep")))
                        .opacity(0.2)
                }
                ForEach(data.workouts, id: \.start) { workout in
                    RectangleMark(xStart: .value("Start", workout.start.asDate), xEnd: .value("End", workout.end.asDate))
                        .foregroundStyle(by: .value("Period", String(localized: "Workout")))
                        .opacity(0.2)
                }
                ForEach(data.heartRates, id: \.time) { point in
                    LineMark(x: .value("Time", point.time), y: .value("Heart Rate", point.heartRate))
                        .foregroundStyle(.red)
                }
            }
            .chartForegroundStyleScale([String(localized: "Sleep"): Color.indigo, String(localized: "Workout"): Color.orange])
            .chartYScale(domain: heartRateDomain)
            .chartYAxisLabel("bpm")
            .frame(height: 180)
            .accessibilityLabel("Heart rate chart")
        }
    }
}

struct WorkoutRow: View {
    var workout: Workout

    var body: some View {
        DisclosureGroup {
            LabeledContent("Average Heart Rate", value: "\(workout.averageHeartRate.wholeNumber) bpm")
            LabeledContent("Maximum Heart Rate", value: "\(workout.maximumHeartRate) bpm")
            LabeledContent("Energy", value: "\(workout.kilocalories.wholeNumber) kcal")
            ZoneChart(zoneSeconds: workout.zoneSeconds)
        } label: {
            LabeledContent {
                Text("Strain \(workout.strain.oneDecimal)")
            } label: {
                Label {
                    Text("\(workout.start.asDate, format: .dateTime.hour().minute()) · \((workout.end - workout.start).hoursAndMinutes)")
                } icon: {
                    Image(systemName: workout.isManual ? "figure.run" : "figure.run.circle")
                }
            }
        }
    }
}

struct ZoneChart: View {
    var zoneSeconds: [Int]

    var body: some View {
        Chart(Array(zoneSeconds.enumerated()), id: \.offset) { zone in
            BarMark(x: .value("Zone", String(localized: "Zone \(zone.offset + 1)")),
                    y: .value("Minutes", Double(zone.element) / 60))
                .foregroundStyle(Self.colors[zone.offset])
                .annotation(position: .top) {
                    Text(zone.element.hoursAndMinutes).font(.caption).foregroundStyle(.secondary)
                }
        }
        .chartYAxisLabel("Minutes")
        .frame(height: 150)
        .accessibilityLabel("Time in each heart rate zone")
    }

    private static let colors: [Color] = [.gray, .blue, .green, .orange, .red]
}
