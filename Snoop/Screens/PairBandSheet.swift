import SwiftUI

struct PairBandSheet: View {
    @Environment(BandConnection.self) private var connection
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Pair Band").font(.headline)
            if connection.status == .bluetoothUnavailable {
                Text("Bluetooth is not available. Turn on Bluetooth and allow Snoop to use it in System Settings.")
                    .foregroundStyle(.secondary)
            } else {
                Text("Put the band near your Mac. Close the WHOOP app on your phone, because the band connects to one device at a time.")
                    .foregroundStyle(.secondary)
                List(connection.discoveredBands) { band in
                    HStack {
                        Label(band.name, systemImage: "applewatch")
                        Spacer()
                        Button("Pair") {
                            connection.pair(band)
                            dismiss()
                        }
                    }
                }
                .overlay {
                    if connection.discoveredBands.isEmpty {
                        ProgressView("Searching…")
                    }
                }
                .frame(height: 160)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }
            }
        }
        .padding()
        .frame(width: 420)
        .onAppear { connection.startScan() }
        .onDisappear { connection.stopScan() }
    }
}
