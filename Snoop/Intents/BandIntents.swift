import AppIntents

struct VibrateBandIntent: AppIntent {
    static let title: LocalizedStringResource = "Vibrate Band"
    static let description = IntentDescription("Makes your WHOOP band vibrate.")

    @Parameter(title: "Pulses", default: 1, inclusiveRange: (1, 8))
    var pulses: Int

    static var parameterSummary: some ParameterSummary {
        Summary("Vibrate band with \(\.$pulses) pulses")
    }

    @MainActor
    func perform() async throws -> some IntentResult {
        try await BandConnection.shared.waitUntilConnected()
        try await BandConnection.shared.vibrate(pulses: pulses)
        return .result()
    }
}

struct StopVibrationIntent: AppIntent {
    static let title: LocalizedStringResource = "Stop Band Vibration"
    static let description = IntentDescription("Stops a vibration of your WHOOP band.")

    @MainActor
    func perform() async throws -> some IntentResult {
        try await BandConnection.shared.waitUntilConnected()
        try await BandConnection.shared.stopVibration()
        return .result()
    }
}

struct SnoopShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: VibrateBandIntent(),
                    phrases: ["Vibrate my band with \(.applicationName)"],
                    shortTitle: "Vibrate Band", systemImageName: "waveform")
    }
}
