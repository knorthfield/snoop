import Scoring
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct SettingsWindow: View {
    var body: some View {
        TabView {
            Tab("General", systemImage: "gearshape") { GeneralSettings() }
            Tab("Band", systemImage: "applewatch") { BandSettings() }
            Tab("Profile", systemImage: "person") { ProfileSettings() }
            Tab("Data", systemImage: "externaldrive") { DataSettings() }
        }
        .frame(width: 500, height: 380)
    }
}

struct GeneralSettings: View {
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        Form {
            Section {
                Toggle("Open Snoop at login", isOn: $opensAtLogin)
                    .onChange(of: opensAtLogin) { _, isOn in
                        do {
                            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                        } catch {
                            opensAtLogin = SMAppService.mainApp.status == .enabled
                        }
                    }
            } footer: {
                Text("Snoop must be open to sync the band and to run your Shortcuts. It stays in the menu bar when you close the window.")
            }
        }
        .formStyle(.grouped)
    }
}

struct BandSettings: View {
    @Environment(BandConnection.self) private var connection
    @Environment(HistorySync.self) private var sync
    @AppStorage(DoubleTapAction.defaultsKey) private var doubleTapShortcut = ""
    @State private var shortcutNames: [String] = []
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
                    LabeledContent("Status", value: connection.status == .connected ? String(localized: "Connected") : String(localized: "Not in range"))
                    if let battery = connection.batteryPercent {
                        LabeledContent("Battery", value: (battery / 100).formatted(.percent.precision(.fractionLength(0))))
                    }
                } footer: {
                    if sync.hasUnknownRecords {
                        Text("This band sends history in a format that Snoop cannot read. Snoop left the history on the band.")
                            .foregroundStyle(.red)
                    }
                }
                Section {
                    Picker("On double-tap, run", selection: $doubleTapShortcut) {
                        Text("Nothing").tag("")
                        ForEach(shortcutNames, id: \.self) { Text($0).tag($0) }
                    }
                } footer: {
                    Text("Select one of your Shortcuts. To make the band vibrate from a Shortcut, use the Vibrate Band action.")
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
        .task {
            shortcutNames = await DoubleTapAction.shortcutNames()
            if !doubleTapShortcut.isEmpty, !shortcutNames.contains(doubleTapShortcut) {
                shortcutNames.append(doubleTapShortcut)
            }
        }
        .sheet(isPresented: $isPairing) { PairBandSheet() }
        .confirmationDialog("Forget this band?", isPresented: $isConfirmingForget) {
            Button("Forget Band", role: .destructive) { connection.forget() }
        } message: {
            Text("Your data stays on this Mac.")
        }
    }
}

struct ProfileSettings: View {
    @Environment(Library.self) private var library

    var body: some View {
        @Bindable var library = library
        Form {
            Section {
                TextField("Age", value: $library.profile.age, format: .number)
                Picker("Sex", selection: $library.profile.isMale) {
                    Text("Male").tag(true)
                    Text("Female").tag(false)
                }
                TextField("Height (cm)", value: $library.profile.heightCentimetres, format: .number)
                TextField("Weight (kg)", value: $library.profile.weightKilograms, format: .number)
                TextField("Maximum Heart Rate (bpm)", value: $library.profile.maximumHeartRate, format: .number,
                          prompt: Text("\(library.profile.effectiveMaximumHeartRate.wholeNumber) (from age)"))
            } footer: {
                Text("Snoop uses these values for heart rate zones, strain and energy. A change applies to the last 14 days.")
            }
        }
        .formStyle(.grouped)
        .task(id: library.profile) {
            // Wait until the user stops typing.
            guard (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            await library.rescore(from: Int(Date.now.timeIntervalSince1970) - 14 * 86400)
        }
    }
}

struct DataSettings: View {
    @Environment(Library.self) private var library
    @Environment(HistorySync.self) private var sync
    @State private var isImporting = false
    @State private var importResult: String?

    var body: some View {
        Form {
            Section {
                LabeledContent("Last Sync") {
                    if let lastSync = sync.lastSync {
                        Text(lastSync, format: .dateTime)
                    } else {
                        Text("Never")
                    }
                }
                Button("Show Database in Finder") {
                    NSWorkspace.shared.activateFileViewerSelecting([Store.defaultURL])
                }
            } footer: {
                Text("All data stays on this Mac.")
            }
            Section {
                Button("Import WHOOP Export…") { isImporting = true }
                if let importResult { Text(importResult).foregroundStyle(.secondary) }
            } footer: {
                Text("Request your data export in the WHOOP app, then unzip it. Select physiological_cycles.csv and workouts.csv. Days that Snoop already has from the band do not change.")
            }
        }
        .formStyle(.grouped)
        .fileImporter(isPresented: $isImporting, allowedContentTypes: [.commaSeparatedText], allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            let texts = urls.compactMap { try? String(contentsOf: $0, encoding: .utf8) }
            do {
                let saved = try WhoopExport.save(days: texts.flatMap(WhoopExport.days(fromCSV:)),
                                                 workouts: texts.flatMap(WhoopExport.workouts(fromCSV:)), to: library.store)
                importResult = String(localized: "Imported \(saved) days.")
                library.noteChange()
            } catch {
                importResult = error.localizedDescription
            }
        }
    }
}
