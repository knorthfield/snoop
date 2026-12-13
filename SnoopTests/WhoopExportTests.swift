import Foundation
import Scoring
import Testing
@testable import Snoop

@Suite struct WhoopExportTests {
    let cycles = """
        Cycle start time,Cycle end time,Cycle timezone,Recovery score %,Resting heart rate (bpm),Heart rate variability (ms),Skin temp (celsius),Blood oxygen %,Day Strain,Energy burned (cal),Max HR (bpm),Average HR (bpm),Sleep onset,Wake onset,Sleep performance %,Respiratory rate (rpm),Asleep duration (min),In bed duration (min),Sleep need (min)
        2026-01-14 23:10:00,2026-01-15 22:50:00,UTC+01:00,71,52,64,33.9,96.5,12.4,2310,171,68,2026-01-14 23:10:00,2026-01-15 06:40:00,88,14.8,420,450,480
        2026-01-15 22:50:00,,UTC+01:00,,,,,,,,,,,,,,,,
        """

    @Test func readsADayOfTheCyclesFile() throws {
        let days = WhoopExport.days(fromCSV: cycles)
        #expect(days.count == 2)
        let day = try #require(days.first)
        #expect(day.day == "2026-01-15")
        #expect(day.metrics.recovery == 71)
        #expect(day.metrics.heartRateVariability == 64)
        #expect(day.metrics.bloodOxygen == 96.5)
        #expect(day.metrics.strain == 12.4)
        #expect(day.metrics.secondsAsleep == 420 * 60)
        #expect(day.metrics.sleepNeedSeconds == 480 * 60)
        // 23:10 in UTC+01:00 is 22:10 UTC.
        #expect(day.sleep?.start == 1_768_428_600)
        #expect(day.sleep.map { $0.end - $0.start } == 450 * 60)
    }

    @Test func aCycleWithNoSleepUsesItsStartDay() {
        let days = WhoopExport.days(fromCSV: cycles)
        #expect(days.last?.day == "2026-01-15")
        #expect(days.last?.metrics == DayMetrics())
    }

    @Test func readsAWorkout() throws {
        let csv = """
            Cycle start time,Cycle end time,Cycle timezone,Workout start time,Workout end time,Duration (min),Activity name,Activity Strain,Energy burned (cal),Max HR (bpm),Average HR (bpm),HR Zone 1 %,HR Zone 2 %,HR Zone 3 %,HR Zone 4 %,HR Zone 5 %
            2026-01-14 23:10:00,2026-01-15 22:50:00,UTC+00:00,2026-01-15 18:00:00,2026-01-15 18:40:00,40,"Running, outdoor",10.2,410,172,148,10,20,40,25,5
            """
        let workout = try #require(WhoopExport.workouts(fromCSV: csv).first)
        #expect(workout.day == "2026-01-15")
        #expect(workout.workout.end - workout.workout.start == 2400)
        #expect(workout.workout.strain == 10.2)
        #expect(workout.workout.zoneSeconds == [240, 480, 960, 600, 120])
    }

    @Test func aFileOfADifferentTypeGivesNothing() {
        #expect(WhoopExport.days(fromCSV: "a,b\n1,2\n").isEmpty)
        #expect(WhoopExport.workouts(fromCSV: cycles).isEmpty)
    }

    @Test func importDoesNotChangeADayFromTheBand() throws {
        let store = try Store(url: nil)
        var fromBand = DayMetrics()
        fromBand.strain = 5
        try store.save(day: "2026-01-15", metrics: fromBand, sleeps: [], workouts: [])
        let saved = try WhoopExport.save(days: WhoopExport.days(fromCSV: cycles), workouts: [], to: store)
        #expect(saved == 0)
        #expect(try store.metrics(for: "2026-01-15")?.strain == 5)
    }

    @Test func importSavesANewDay() throws {
        let store = try Store(url: nil)
        let saved = try WhoopExport.save(days: Array(WhoopExport.days(fromCSV: cycles).prefix(1)), workouts: [], to: store)
        #expect(saved == 1)
        #expect(try store.metrics(for: "2026-01-15")?.recovery == 71)
        #expect(try store.sleeps(for: "2026-01-15").count == 1)
    }
}
