import SwiftUI
import WhoopProtocol

/// Sets the band's wake alarm. The band vibrates at the time without the Mac.
struct WakeAlarmSection: View {
    @Environment(BandConnection.self) private var connection
    @AppStorage("alarmTime") private var alarmTime = Date.now.timeIntervalSinceReferenceDate
    @AppStorage("alarmSetFor") private var alarmSetFor = 0.0
    @State private var errorText: String?

    private var armedDate: Date? {
        let date = Date(timeIntervalSinceReferenceDate: alarmSetFor)
        return date > .now ? date : nil
    }

    var body: some View {
        Section {
            DatePicker("Time", selection: Binding(
                get: { Date(timeIntervalSinceReferenceDate: alarmTime) },
                set: { alarmTime = $0.timeIntervalSinceReferenceDate }), displayedComponents: .hourAndMinute)
            if let armedDate {
                LabeledContent {
                    Button("Turn Off") { run { try await connection.perform(.disableAlarm(family: $0)); alarmSetFor = 0 } }
                } label: {
                    Text("Set for \(armedDate, format: .dateTime.weekday(.wide).hour().minute())")
                }
            } else {
                Button("Set Alarm") {
                    let date = nextOccurrence
                    run { try await connection.perform(.setAlarm(at: date, family: $0)); alarmSetFor = date.timeIntervalSinceReferenceDate }
                }
            }
            if let errorText {
                Text(errorText).foregroundStyle(.red)
            }
        } header: {
            Text("Wake Alarm")
        } footer: {
            Text("The band vibrates one time at the set time. Set the alarm again for each day. On WHOOP 5.0 and MG the alarm is not fully confirmed, so do not use it as your only alarm.")
        }
        .disabled(connection.status != .connected)
    }

    /// The next time that the clock shows the selected hour and minute.
    private var nextOccurrence: Date {
        let calendar = Calendar.current
        let time = calendar.dateComponents([.hour, .minute], from: Date(timeIntervalSinceReferenceDate: alarmTime))
        return calendar.nextDate(after: .now, matching: time, matchingPolicy: .nextTime) ?? .now
    }

    private func run(_ action: @escaping (_ family: WhoopProtocol.BandFamily) async throws -> Void) {
        guard let family = connection.pairedBand?.family else { return }
        Task {
            do {
                try await action(family)
                errorText = nil
            } catch {
                errorText = error.localizedDescription
            }
        }
    }
}
