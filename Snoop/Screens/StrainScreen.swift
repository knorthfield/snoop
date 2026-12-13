import Scoring
import SwiftUI

struct StrainScreen: View {
    var data: DayData
    @Environment(WorkoutRecorder.self) private var recorder

    var body: some View {
        Form {
            Section {
                ScoreGauge(title: "Strain", value: data.metrics?.strain, range: 0...Strain.maximum,
                           text: data.metrics?.strain.text(\.oneDecimal) ?? "–", tint: .blue)
                    .padding(.vertical, 8)
                LabeledContent("Energy", value: (data.metrics?.kilocalories).text(\.wholeNumber, unit: "kcal"))
                LabeledContent("Steps", value: data.metrics?.steps?.formatted() ?? "–")
            }
            if let zoneSeconds = data.metrics?.zoneSeconds {
                Section("Heart Rate Zones") {
                    ZoneChart(zoneSeconds: zoneSeconds)
                }
            }
            Section {
                if data.workouts.isEmpty {
                    Text("No workouts on this day.").foregroundStyle(.secondary)
                }
                ForEach(data.workouts, id: \.start) { WorkoutRow(workout: $0) }
            } header: {
                Text("Workouts")
            } footer: {
                Text("Snoop finds workouts of 10 minutes or more automatically. A workout that you record shows after the next sync.")
            }
            if Calendar.current.isDateInToday(data.day) {
                Section {
                    if let start = recorder.start {
                        LabeledContent {
                            Button("Stop Workout") { recorder.stop() }
                        } label: {
                            Text("Recording since \(start, format: .dateTime.hour().minute())")
                        }
                    } else {
                        Button("Start Workout") { recorder.begin() }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }
}

/// Records the start and the end of a workout that the user starts.
@Observable
final class WorkoutRecorder {
    private(set) var start: Date? = UserDefaults.standard.object(forKey: "workoutStart") as? Date {
        didSet { UserDefaults.standard.set(start, forKey: "workoutStart") }
    }
    @ObservationIgnored private let library: Library

    init(library: Library) {
        self.library = library
    }

    func begin() {
        start = .now
    }

    func stop() {
        guard let start else { return }
        self.start = nil
        let range = Int(start.timeIntervalSince1970)..<Int(Date.now.timeIntervalSince1970)
        guard range.count >= 60 else { return }
        try? library.store.addManualWorkout(range)
        Task { await library.rescore(from: range.lowerBound) }
    }
}
