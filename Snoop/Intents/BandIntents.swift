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

enum BandMetric: String, AppEnum {
    case recovery, sleep, strain, heartRate, heartRateVariability, restingHeartRate, battery, isWorn

    static let typeDisplayRepresentation: TypeDisplayRepresentation = "Band Metric"
    static let caseDisplayRepresentations: [BandMetric: DisplayRepresentation] = [
        .recovery: "Recovery (%)",
        .sleep: "Sleep Performance (%)",
        .strain: "Strain (0 to 21)",
        .heartRate: "Heart Rate Now (bpm)",
        .heartRateVariability: "Heart Rate Variability (ms)",
        .restingHeartRate: "Resting Heart Rate (bpm)",
        .battery: "Battery (%)",
        .isWorn: "Is Worn (1 or 0)",
    ]
}

struct MetricNotAvailable: Error, CustomLocalizedStringResourceConvertible {
    var localizedStringResource: LocalizedStringResource { "Snoop has no value for this metric at this time." }
}

struct GetBandMetricIntent: AppIntent {
    static let title: LocalizedStringResource = "Get Band Metric"
    static let description = IntentDescription("Gets a value from your WHOOP band, for use in an If action.")

    @Parameter(title: "Metric")
    var metric: BandMetric

    static var parameterSummary: some ParameterSummary {
        Summary("Get \(\.$metric)")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<Double> {
        let connection = BandConnection.shared
        let today = try? Library.shared.store.metrics(for: DayKey.string(for: .now))
        let value: Double?
        switch metric {
        case .recovery: value = today?.recovery
        case .sleep: value = today?.sleepPerformance
        case .strain: value = today?.strain
        case .heartRateVariability: value = today?.heartRateVariability
        case .restingHeartRate: value = today?.restingHeartRate
        case .heartRate:
            try await connection.waitUntilConnected()
            value = connection.heartRate.map(Double.init)
        case .battery:
            try await connection.waitUntilConnected()
            value = connection.batteryPercent
        case .isWorn:
            try await connection.waitUntilConnected()
            // The band sends heart rate only when it is on the wrist.
            value = (connection.isWorn ?? (connection.heartRate != nil)) ? 1 : 0
        }
        guard let value else { throw MetricNotAvailable() }
        return .result(value: (value * 10).rounded() / 10)
    }
}
