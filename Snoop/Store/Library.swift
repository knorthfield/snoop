import Foundation
import Observation
import Scoring

/// The app's data: the store, the profile, and the calculation of the daily results.
@Observable
final class Library {
    static let shared = Library(store: try! Store(url: Store.defaultURL))

    let store: Store
    /// Increases each time the stored results change. Views read it to load again.
    private(set) var revision = 0
    private(set) var isScoring = false

    var profile: Profile {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(profile), forKey: "profile") }
    }

    init(store: Store) {
        self.store = store
        profile = UserDefaults.standard.data(forKey: "profile")
            .flatMap { try? JSONDecoder().decode(Profile.self, from: $0) } ?? Profile()
    }

    /// Tells the views that the stored results changed.
    func noteChange() {
        revision += 1
    }

    /// Calculates again each day from the day of `time` to today.
    func rescore(from time: Int) async {
        isScoring = true
        let store = store, profile = profile
        await Task.detached {
            try? Self.rescore(store: store, profile: profile, from: Date(timeIntervalSince1970: TimeInterval(time)))
        }.value
        isScoring = false
        revision += 1
    }

    nonisolated static func rescore(store: Store, profile: Profile, from date: Date, calendar: Calendar = .current) throws {
        var day = calendar.startOfDay(for: date)
        let lastDay = calendar.startOfDay(for: .now)
        while day <= lastDay {
            let next = calendar.date(byAdding: .day, value: 1, to: day)!
            let dayRange = Int(day.timeIntervalSince1970)..<Int(next.timeIntervalSince1970)
            if try store.hasSamples(in: dayRange) {
                let key = DayKey.string(for: day, calendar: calendar)
                let historyStart = DayKey.string(for: calendar.date(byAdding: .day, value: -30, to: day)!, calendar: calendar)
                let history = try store.days(from: historyStart, through: key).filter { $0.day < key }.map(\.metrics)
                var result = DayScorer.score(
                    dayStart: dayRange.lowerBound, dayEnd: dayRange.upperBound,
                    samples: try store.samples(in: (dayRange.lowerBound - 12 * 3600)..<dayRange.upperBound),
                    history: history, profile: profile,
                    manualWorkouts: try store.manualWorkouts(in: dayRange))
                // The band does not give blood oxygen. Keep a value that came from an import.
                result.metrics.bloodOxygen = try store.metrics(for: key)?.bloodOxygen
                try store.save(day: key, metrics: result.metrics, sleeps: result.sleeps, workouts: result.workouts)
            }
            day = next
        }
    }
}

/// The text key of a calendar day, for example "2026-12-13".
nonisolated enum DayKey {
    static func string(for date: Date, calendar: Calendar = .current) -> String {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year!, parts.month!, parts.day!)
    }

    static func date(for key: String, calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}
