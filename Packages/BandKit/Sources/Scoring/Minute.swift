import Foundation

/// The samples of one minute, reduced to what the scores use.
struct Minute {
    /// Seconds since 1970, a multiple of 60.
    var start: Int
    /// Mean of the readings above zero. Nil if the band had no heart rate in this minute.
    var heartRate: Double?
    var maximumHeartRate: Int = 0
    /// The part of the minute in which the wrist moved, 0 to 1.
    var movement: Double = 0
    var rrIntervals: [Int] = []
    var skinTemperature: Double?
    var steps: Int = 0

    /// A change of the gravity direction below this, in g, is "still".
    static let stillThreshold: Float = 0.01

    /// Groups samples (in time order) into minutes. Minutes with no samples are not in the result.
    static func minutes(from samples: [Sample]) -> [Minute] {
        var result: [Minute] = []
        var index = 0
        var previous: Sample?
        while index < samples.count {
            let start = samples[index].time / 60 * 60
            var minute = Minute(start: start)
            var heartRates: [Int] = []
            var moving = 0, compared = 0
            var temperatures: [Double] = []
            while index < samples.count, samples[index].time < start + 60 {
                let sample = samples[index]
                if sample.heartRate > 0 { heartRates.append(sample.heartRate) }
                minute.rrIntervals += sample.rrIntervals
                if let temperature = sample.skinTemperature { temperatures.append(temperature) }
                if let previous, sample.time - previous.time <= 5 {
                    if let now = sample.gravity, let before = previous.gravity {
                        compared += 1
                        let change = now - before
                        if (change * change).sum().squareRoot() >= stillThreshold { moving += 1 }
                    }
                    if let now = sample.stepCounter, let before = previous.stepCounter {
                        // The counter is 16 bits and can start again from zero.
                        let steps = (now - before + 65536) % 65536
                        if steps < 20 { minute.steps += steps }
                    }
                }
                previous = sample
                index += 1
            }
            if !heartRates.isEmpty {
                minute.heartRate = Double(heartRates.reduce(0, +)) / Double(heartRates.count)
                minute.maximumHeartRate = heartRates.max() ?? 0
            }
            minute.movement = compared > 0 ? Double(moving) / Double(compared) : 0
            if !temperatures.isEmpty {
                minute.skinTemperature = temperatures.reduce(0, +) / Double(temperatures.count)
            }
            result.append(minute)
        }
        return result
    }
}

extension Array where Element == Double {
    var mean: Double? { isEmpty ? nil : reduce(0, +) / Double(count) }

    /// The value at the given part of the sorted values, 0 to 1.
    func percentile(_ part: Double) -> Double? {
        guard !isEmpty else { return nil }
        let sorted = sorted()
        return sorted[Swift.min(count - 1, Int(part * Double(count)))]
    }
}
