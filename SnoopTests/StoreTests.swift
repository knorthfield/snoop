import Foundation
import Scoring
import Testing
@testable import Snoop

@Suite struct StoreTests {
    @Test func samplesComeBackAsTheyWentIn() throws {
        let store = try Store(url: nil)
        let samples = [
            Sample(time: 100, heartRate: 60, rrIntervals: [1000, 990], gravity: SIMD3(0, 0.5, 1),
                   skinTemperature: 33.5, stepCounter: 12),
            Sample(time: 101, heartRate: 0),
        ]
        try store.insert(samples)
        try store.insert(samples)  // A second insert of the same seconds changes nothing.
        #expect(try store.samples(in: 0..<1000) == samples)
        #expect(try store.samples(in: 101..<102) == [samples[1]])
        #expect(try store.newestSampleTime() == 101)
    }

    @Test func heartRateBucketsIgnoreZero() throws {
        let store = try Store(url: nil)
        try store.insert([Sample(time: 0, heartRate: 60), Sample(time: 1, heartRate: 80),
                          Sample(time: 2, heartRate: 0), Sample(time: 60, heartRate: 100)])
        let buckets = try store.heartRates(in: 0..<120, bucketSeconds: 60)
        #expect(buckets.map(\.time) == [0, 60])
        #expect(buckets.map(\.heartRate) == [70, 100])
    }

    @Test func rescoreSavesTheDayAndItsSleepAndWorkout() throws {
        let store = try Store(url: nil)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let dayStart = Int(Date.now.timeIntervalSince1970) / 86400 * 86400 - 86400
        try store.insert(Simulation.day(startingAt: dayStart))
        try Library.rescore(store: store, profile: Profile(),
                            from: Date(timeIntervalSince1970: TimeInterval(dayStart)), calendar: calendar)

        let key = DayKey.string(for: Date(timeIntervalSince1970: TimeInterval(dayStart)), calendar: calendar)
        let metrics = try #require(try store.metrics(for: key))
        #expect(metrics.strain != nil)
        #expect(metrics.secondsAsleep != nil)
        #expect(try store.sleeps(for: key).count == 1)
        #expect(try store.workouts(for: key).count == 1)
    }

    @Test func dayKeysGoBothWays() throws {
        let date = try #require(DayKey.date(for: "2026-12-13"))
        #expect(DayKey.string(for: date) == "2026-12-13")
    }
}
