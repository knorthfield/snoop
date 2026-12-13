import Charts
import Scoring
import SwiftUI

struct SleepScreen: View {
    var data: DayData

    var body: some View {
        Form {
            if let sleep = data.mainSleep {
                Section {
                    HStack {
                        ScoreGauge(title: "Sleep", value: data.metrics?.sleepPerformance, range: 0...100,
                                   text: data.metrics?.sleepPerformance.text({ $0.wholeNumber + "%" }) ?? "–", tint: .cyan)
                        VStack(alignment: .leading) {
                            LabeledContent("Asleep", value: (data.metrics?.secondsAsleep ?? sleep.secondsAsleep).hoursAndMinutes)
                            LabeledContent("Sleep Need", value: (data.metrics?.sleepNeedSeconds).map(\.hoursAndMinutes) ?? "–")
                            LabeledContent("In Bed") {
                                Text("\(sleep.start.asDate, format: .dateTime.hour().minute()) – \(sleep.end.asDate, format: .dateTime.hour().minute())")
                            }
                            if !sleep.stages.isEmpty {
                                LabeledContent("Efficiency", value: sleep.efficiency.formatted(.percent.precision(.fractionLength(0))))
                            }
                        }
                    }
                }
                ForEach(data.sleeps, id: \.start) { session in
                    if !session.stages.isEmpty {
                        Section(session.start == sleep.start ? "Stages" : "Nap") {
                            Hypnogram(sleep: session)
                            ForEach(SleepStage.allCases, id: \.self) { stage in
                                LabeledContent {
                                    Text(session.seconds(in: stage).hoursAndMinutes)
                                } label: {
                                    Label { Text(stage.title) } icon: {
                                        Image(systemName: "circle.fill").foregroundStyle(stage.color)
                                    }
                                }
                            }
                        }
                    }
                }
                Section {
                    LabeledContent("Resting Heart Rate", value: sleep.restingHeartRate.text(\.wholeNumber, unit: "bpm"))
                    LabeledContent("Heart Rate Variability", value: sleep.heartRateVariability.text(\.wholeNumber, unit: "ms"))
                    LabeledContent("Respiratory Rate", value: sleep.respiratoryRate.text(\.oneDecimal, unit: "rpm"))
                } header: {
                    Text("During Sleep")
                } footer: {
                    Text("Sleep stages are an estimate from movement and heart rate. They are not a medical measurement.")
                }
            } else {
                ContentUnavailableView("No Sleep", systemImage: "bed.double",
                                       description: Text("There is no sleep that ended on this day."))
            }
            WakeAlarmSection()
        }
        .formStyle(.grouped)
    }
}

/// The sleep stages through the night.
struct Hypnogram: View {
    var sleep: SleepSession

    var body: some View {
        Chart(sleep.stages, id: \.start) { segment in
            RectangleMark(xStart: .value("Start", segment.start.asDate), xEnd: .value("End", segment.end.asDate),
                          y: .value("Stage", String(localized: segment.stage.title)))
                .foregroundStyle(segment.stage.color)
        }
        .chartYScale(domain: [SleepStage.awake, .rem, .light, .deep].map { String(localized: $0.title) })
        .frame(height: 140)
        .accessibilityLabel("Sleep stages chart")
    }
}
