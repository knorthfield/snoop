import Foundation
import Scoring

/// Reads the CSV files of the official WHOOP data export.
///
/// `physiological_cycles.csv` gives the daily results and `workouts.csv` gives the workouts.
nonisolated enum WhoopExport {
    struct Day: Equatable {
        var day: String
        var metrics: DayMetrics
        var sleep: SleepSession?
    }

    /// The daily results in a `physiological_cycles.csv` file. Empty for a file of a different type.
    static func days(fromCSV text: String) -> [Day] {
        table(text).compactMap { row in
            // The day of a cycle is the day on which the person woke up.
            guard let dayText = row["Wake onset"] ?? row["Cycle start time"], dayText.count >= 10 else { return nil }
            var metrics = DayMetrics()
            metrics.recovery = number(row["Recovery score %"])
            metrics.restingHeartRate = number(row["Resting heart rate (bpm)"])
            metrics.heartRateVariability = number(row["Heart rate variability (ms)"])
            metrics.skinTemperature = number(row["Skin temp (celsius)"])
            metrics.bloodOxygen = number(row["Blood oxygen %"])
            metrics.strain = number(row["Day Strain"])
            metrics.kilocalories = number(row["Energy burned (cal)"])
            metrics.maximumHeartRate = number(row["Max HR (bpm)"]).map { Int($0) }
            metrics.averageHeartRate = number(row["Average HR (bpm)"])
            metrics.sleepPerformance = number(row["Sleep performance %"])
            metrics.respiratoryRate = number(row["Respiratory rate (rpm)"])
            metrics.secondsAsleep = number(row["Asleep duration (min)"]).map { Int($0 * 60) }
            metrics.sleepNeedSeconds = number(row["Sleep need (min)"]).map { Int($0 * 60) }

            var sleep: SleepSession?
            let timeZone = row["Cycle timezone"]
            if let start = time(row["Sleep onset"], timeZone: timeZone), let end = time(row["Wake onset"], timeZone: timeZone), end > start {
                sleep = SleepSession(start: start, end: end, restingHeartRate: metrics.restingHeartRate,
                                     heartRateVariability: metrics.heartRateVariability,
                                     respiratoryRate: metrics.respiratoryRate, skinTemperature: metrics.skinTemperature)
            }
            return Day(day: String(dayText.prefix(10)), metrics: metrics, sleep: sleep)
        }
    }

    /// The workouts in a `workouts.csv` file, with the day of each. Empty for a file of a different type.
    static func workouts(fromCSV text: String) -> [(day: String, workout: Workout)] {
        table(text).compactMap { row in
            let timeZone = row["Cycle timezone"]
            guard let startText = row["Workout start time"], startText.count >= 10,
                  let start = time(startText, timeZone: timeZone),
                  let end = time(row["Workout end time"], timeZone: timeZone), end > start else { return nil }
            let duration = Double(end - start)
            let zoneSeconds = (1...5).map { zone in
                Int((number(row["HR Zone \(zone) %"]) ?? 0) / 100 * duration)
            }
            return (String(startText.prefix(10)), Workout(
                start: start, end: end, averageHeartRate: number(row["Average HR (bpm)"]) ?? 0,
                maximumHeartRate: Int(number(row["Max HR (bpm)"]) ?? 0), strain: number(row["Activity Strain"]) ?? 0,
                kilocalories: number(row["Energy burned (cal)"]) ?? 0, zoneSeconds: zoneSeconds))
        }
    }

    /// Saves the imported days. A day that already has results from the band is not changed.
    /// - Returns: the number of days that were saved.
    static func save(days: [Day], workouts: [(day: String, workout: Workout)], to store: Store) throws -> Int {
        let workoutsByDay = Dictionary(grouping: workouts, by: \.day).mapValues { $0.map(\.workout) }
        var saved = 0
        for day in days where try store.isImported(day: day.day) != false {
            try store.save(day: day.day, metrics: day.metrics, sleeps: day.sleep.map { [$0] } ?? [],
                           workouts: workoutsByDay[day.day] ?? [], isImported: true)
            saved += 1
        }
        return saved
    }

    // MARK: CSV

    /// The rows of a CSV text, each as a dictionary from column name to value.
    static func table(_ text: String) -> [[String: String]] {
        let rows = rows(text)
        guard let header = rows.first else { return [] }
        return rows.dropFirst().map { row in
            Dictionary(zip(header, row).filter { !$0.1.isEmpty }, uniquingKeysWith: { first, _ in first })
        }
    }

    private static func rows(_ text: String) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field = ""
        var isQuoted = false
        for character in text {
            switch (character, isQuoted) {
            case ("\"", _): isQuoted.toggle()
            case (",", false):
                row.append(field)
                field = ""
            case ("\n", false), ("\r\n", false):
                row.append(field)
                field = ""
                if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
                row = []
            default: field.append(character)
            }
        }
        row.append(field)
        if row.contains(where: { !$0.isEmpty }) { rows.append(row) }
        return rows
    }

    private static func number(_ text: String?) -> Double? {
        text.flatMap { Double($0) }
    }

    /// The time of a text such as "2026-01-15 23:10:44", in a time zone such as "UTC-05:00".
    private static func time(_ text: String?, timeZone: String?) -> Int? {
        guard let text else { return nil }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        formatter.timeZone = offset(timeZone).flatMap(TimeZone.init(secondsFromGMT:)) ?? .current
        return formatter.date(from: text).map { Int($0.timeIntervalSince1970) }
    }

    private static func offset(_ timeZone: String?) -> Int? {
        guard let timeZone, timeZone.hasPrefix("UTC"), timeZone.count == 9 else { return nil }
        let parts = timeZone.dropFirst(4).split(separator: ":").compactMap { Int($0) }
        guard parts.count == 2 else { return nil }
        let sign = timeZone.dropFirst(3).first == "-" ? -1 : 1
        return sign * (parts[0] * 3600 + parts[1] * 60)
    }
}
