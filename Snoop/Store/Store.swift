import Foundation
import GRDB
import Scoring
import WhoopProtocol

/// The database: the band's samples and the results calculated from them.
nonisolated final class Store: Sendable {
    private let database: DatabaseQueue

    /// - Parameter url: the database file. Nil makes a database in memory, for tests.
    init(url: URL?) throws {
        if let url {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            database = try DatabaseQueue(path: url.path)
        } else {
            database = try DatabaseQueue()
        }
        var migrator = DatabaseMigrator()
        migrator.registerMigration("1") { db in
            try db.execute(sql: """
                CREATE TABLE sample (
                    time INTEGER PRIMARY KEY, heartRate INTEGER NOT NULL, rrIntervals BLOB,
                    gravity BLOB, skinTemperature INTEGER, stepCounter INTEGER
                ) WITHOUT ROWID;
                CREATE TABLE day (day TEXT PRIMARY KEY, metrics TEXT NOT NULL, isImported INTEGER NOT NULL DEFAULT 0);
                CREATE TABLE sleep (start INTEGER PRIMARY KEY, day TEXT NOT NULL, session TEXT NOT NULL);
                CREATE TABLE workout (start INTEGER PRIMARY KEY, day TEXT NOT NULL, workout TEXT NOT NULL);
                CREATE TABLE manualWorkout (start INTEGER PRIMARY KEY, end INTEGER NOT NULL);
                CREATE INDEX sleepDay ON sleep(day);
                CREATE INDEX workoutDay ON workout(day);
                """)
        }
        try migrator.migrate(database)
    }

    static var defaultURL: URL {
        URL.applicationSupportDirectory.appending(path: "Snoop/Snoop.sqlite")
    }

    // MARK: Samples

    /// Saves samples. A sample for a second that is already stored is ignored.
    func insert(_ samples: [Sample]) throws {
        try database.write { db in
            let statement = try db.makeStatement(sql: "INSERT OR IGNORE INTO sample VALUES (?, ?, ?, ?, ?, ?)")
            for sample in samples {
                let intervals = sample.rrIntervals.flatMap { [UInt8($0 & 0xFF), UInt8(($0 >> 8) & 0xFF)] }
                try statement.execute(arguments: [
                    sample.time, sample.heartRate, intervals.isEmpty ? nil : Data(intervals),
                    sample.gravity.map(Self.pack), sample.skinTemperature.map { Int(($0 * 100).rounded()) },
                    sample.stepCounter,
                ])
            }
        }
    }

    func samples(in range: Range<Int>) throws -> [Sample] {
        try database.read { db in
            try Row.fetchAll(db, sql: "SELECT * FROM sample WHERE time >= ? AND time < ? ORDER BY time",
                             arguments: [range.lowerBound, range.upperBound]).map { row in
                let intervals = [UInt8](row["rrIntervals"] as Data? ?? Data())
                return Sample(
                    time: row["time"], heartRate: row["heartRate"],
                    rrIntervals: stride(from: 0, to: intervals.count - 1, by: 2).map {
                        Int(intervals[$0]) | Int(intervals[$0 + 1]) << 8
                    },
                    gravity: (row["gravity"] as Data?).flatMap(Self.unpack),
                    skinTemperature: (row["skinTemperature"] as Int?).map { Double($0) / 100 },
                    stepCounter: row["stepCounter"])
            }
        }
    }

    /// The mean heart rate of each period of `bucketSeconds`, for charts.
    func heartRates(in range: Range<Int>, bucketSeconds: Int) throws -> [(time: Int, heartRate: Double)] {
        try database.read { db in
            try Row.fetchAll(db, sql: """
                SELECT time / ? * ? AS bucket, AVG(heartRate) AS mean FROM sample
                WHERE time >= ? AND time < ? AND heartRate > 0 GROUP BY bucket ORDER BY bucket
                """, arguments: [bucketSeconds, bucketSeconds, range.lowerBound, range.upperBound])
                .map { (time: $0["bucket"], heartRate: $0["mean"]) }
        }
    }

    /// The time of the newest stored sample.
    func newestSampleTime() throws -> Int? {
        try database.read { db in try Int.fetchOne(db, sql: "SELECT MAX(time) FROM sample") }
    }

    func hasSamples(in range: Range<Int>) throws -> Bool {
        try database.read { db in
            try Bool.fetchOne(db, sql: "SELECT EXISTS (SELECT 1 FROM sample WHERE time >= ? AND time < ?)",
                              arguments: [range.lowerBound, range.upperBound]) ?? false
        }
    }

    /// Gravity is stored as three 16-bit numbers in units of 1/8192 g, to keep the database small.
    private static func pack(_ gravity: SIMD3<Float>) -> Data {
        var data = Data()
        for axis in 0..<3 {
            let value = Int16(max(-32768, min(32767, (gravity[axis] * 8192).rounded())))
            data.append(UInt8(truncatingIfNeeded: value))
            data.append(UInt8(truncatingIfNeeded: value >> 8))
        }
        return data
    }

    private static func unpack(_ data: Data) -> SIMD3<Float>? {
        let bytes = [UInt8](data)
        guard bytes.count == 6 else { return nil }
        func axis(_ index: Int) -> Float {
            Float(Int16(bitPattern: UInt16(bytes[2 * index]) | UInt16(bytes[2 * index + 1]) << 8)) / 8192
        }
        return SIMD3(axis(0), axis(1), axis(2))
    }

    // MARK: Results

    /// Replaces the results of one day.
    func save(day: String, metrics: DayMetrics, sleeps: [SleepSession], workouts: [Workout], isImported: Bool = false) throws {
        let encoder = JSONEncoder()
        try database.write { db in
            try db.execute(sql: "INSERT OR REPLACE INTO day VALUES (?, ?, ?)",
                           arguments: [day, String(decoding: try encoder.encode(metrics), as: UTF8.self), isImported])
            try db.execute(sql: "DELETE FROM sleep WHERE day = ?", arguments: [day])
            try db.execute(sql: "DELETE FROM workout WHERE day = ?", arguments: [day])
            for sleep in sleeps {
                try db.execute(sql: "INSERT OR REPLACE INTO sleep VALUES (?, ?, ?)",
                               arguments: [sleep.start, day, String(decoding: try encoder.encode(sleep), as: UTF8.self)])
            }
            for workout in workouts {
                try db.execute(sql: "INSERT OR REPLACE INTO workout VALUES (?, ?, ?)",
                               arguments: [workout.start, day, String(decoding: try encoder.encode(workout), as: UTF8.self)])
            }
        }
    }

    /// The results of the days from `first` to `last`, oldest first. Days with no results are not included.
    func days(from first: String, through last: String) throws -> [(day: String, metrics: DayMetrics)] {
        try database.read { db in
            try Row.fetchAll(db, sql: "SELECT day, metrics FROM day WHERE day >= ? AND day <= ? ORDER BY day",
                             arguments: [first, last]).compactMap { row in
                guard let metrics = Self.decode(DayMetrics.self, row["metrics"]) else { return nil }
                return (row["day"], metrics)
            }
        }
    }

    /// True if the day has results that came from an import, and not from the band's samples.
    func isImported(day: String) throws -> Bool? {
        try database.read { db in try Bool.fetchOne(db, sql: "SELECT isImported FROM day WHERE day = ?", arguments: [day]) }
    }

    func metrics(for day: String) throws -> DayMetrics? {
        try days(from: day, through: day).first?.metrics
    }

    func sleeps(for day: String) throws -> [SleepSession] {
        try database.read { db in
            try String.fetchAll(db, sql: "SELECT session FROM sleep WHERE day = ? ORDER BY start", arguments: [day])
                .compactMap { Self.decode(SleepSession.self, $0) }
        }
    }

    func workouts(for day: String) throws -> [Workout] {
        try database.read { db in
            try String.fetchAll(db, sql: "SELECT workout FROM workout WHERE day = ? ORDER BY start", arguments: [day])
                .compactMap { Self.decode(Workout.self, $0) }
        }
    }

    // MARK: Manual workouts

    func addManualWorkout(_ range: Range<Int>) throws {
        try database.write { db in
            try db.execute(sql: "INSERT OR REPLACE INTO manualWorkout VALUES (?, ?)",
                           arguments: [range.lowerBound, range.upperBound])
        }
    }

    func manualWorkouts(in range: Range<Int>) throws -> [Range<Int>] {
        try database.read { db in
            try Row.fetchAll(db, sql: "SELECT start, end FROM manualWorkout WHERE start >= ? AND start < ? AND end > start",
                             arguments: [range.lowerBound, range.upperBound])
                .map { ($0["start"] as Int)..<($0["end"] as Int) }
        }
    }

    private static func decode<Value: Decodable>(_ type: Value.Type, _ json: String) -> Value? {
        try? JSONDecoder().decode(type, from: Data(json.utf8))
    }
}

extension Sample {
    nonisolated init(_ record: HistoryRecord) {
        self.init(time: Int(record.timestamp), heartRate: Int(record.heartRate),
                  rrIntervals: record.rrIntervals.map(Int.init), gravity: record.gravity,
                  skinTemperature: record.skinTemperature, stepCounter: record.stepCounter.map(Int.init))
    }
}
