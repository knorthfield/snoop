import SwiftUI

struct SettingsWindow: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { Form {}.formStyle(.grouped) }
            Tab("Band", systemImage: "applewatch") { BandSettings() }
            Tab("Profile", systemImage: "person") { Form {}.formStyle(.grouped) }
            Tab("Data", systemImage: "externaldrive") { Form {}.formStyle(.grouped) }
        }
        .frame(width: 480, height: 340)
    }
}

struct BandSettings: View {
    @Environment(BandConnection.self) private var connection
    @State private var isPairing = false
    @State private var isConfirmingForget = false

    var body: some View {
        Form {
            if let band = connection.pairedBand {
                Section {
                    LabeledContent("Name", value: band.name)
                    LabeledContent("Model", value: band.isWhoop5 ? "WHOOP 5.0 / MG" : "WHOOP 4.0")
                    if let serial = band.serialNumber { LabeledContent("Serial Number", value: serial) }
                    if let firmware = band.firmwareVersion { LabeledContent("Firmware", value: firmware) }
                    LabeledContent("Status", value: connection.status == .connected ? "Connected" : "Not in range")
                    if let battery = connection.batteryPercent {
                        LabeledContent("Battery", value: (battery / 100).formatted(.percent.precision(.fractionLength(0))))
                    }
                }
                Section {
                    Button("Test Vibration") {
                        Task { try? await connection.vibrate(pulses: 1) }
                    }
                    .disabled(connection.status != .connected)
                    Button("Forget This Band…", role: .destructive) { isConfirmingForget = true }
                }
            } else {
                Section {
                    LabeledContent("No band is paired.") {
                        Button("Pair Band…") { isPairing = true }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $isPairing) { PairBandSheet() }
        .confirmationDialog("Forget this band?", isPresented: $isConfirmingForget) {
            Button("Forget Band", role: .destructive) { connection.forget() }
        } message: {
            Text("Your data stays on this Mac.")
        }
    }
}
