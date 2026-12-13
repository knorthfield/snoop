import Scoring
import SwiftUI

struct RecoveryScreen: View {
    var data: DayData

    var body: some View {
        let baselines = Recovery.Baselines(history: data.history)
        Form {
            Section {
                ScoreGauge(title: "Recovery", value: data.metrics?.recovery, range: 0...100,
                           text: data.metrics?.recovery.text({ $0.wholeNumber + "%" }) ?? "–",
                           tint: recoveryColor(data.metrics?.recovery))
                    .padding(.vertical, 8)
            } footer: {
                if data.metrics?.recovery == nil {
                    Text("Recovery needs \(Baseline.minimumNights) nights of sleep data to learn your normal values.")
                }
            }
            Section {
                VitalRow(title: "Heart Rate Variability", value: data.metrics?.heartRateVariability, unit: "ms",
                         format: \.wholeNumber, baseline: baselines.heartRateVariability)
                VitalRow(title: "Resting Heart Rate", value: data.metrics?.restingHeartRate, unit: "bpm",
                         format: \.wholeNumber, baseline: baselines.restingHeartRate)
                VitalRow(title: "Respiratory Rate", value: data.metrics?.respiratoryRate, unit: "rpm",
                         format: \.oneDecimal, baseline: baselines.respiratoryRate)
                VitalRow(title: "Skin Temperature", value: data.metrics?.skinTemperature, unit: "°C",
                         format: \.oneDecimal, baseline: baselines.skinTemperature)
                VitalRow(title: "Blood Oxygen", value: data.metrics?.bloodOxygen, unit: "%",
                         format: \.wholeNumber, baseline: nil)
            } header: {
                Text("Health")
            } footer: {
                Text("Values are from your main sleep. The normal range is from your last 30 days. Skin temperature is for WHOOP 5.0 and MG. Blood oxygen comes only from an imported WHOOP export.")
            }
        }
        .formStyle(.grouped)
    }
}

/// One health value with its normal range.
struct VitalRow: View {
    var title: LocalizedStringKey
    var value: Double?
    var unit: String
    var format: (Double) -> String
    var baseline: Baseline?

    var body: some View {
        LabeledContent {
            VStack(alignment: .trailing) {
                HStack(spacing: 4) {
                    if let value, let baseline, !baseline.normalRange.contains(value) {
                        Image(systemName: "exclamationmark.circle.fill")
                            .foregroundStyle(.orange)
                            .accessibilityLabel("Outside your normal range")
                    }
                    Text(value.text(format, unit: unit))
                }
                if let baseline {
                    Text("Normal: \(format(baseline.normalRange.lowerBound))–\(format(baseline.normalRange.upperBound))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } label: {
            Text(title)
        }
    }
}
