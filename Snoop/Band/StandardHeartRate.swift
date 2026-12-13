/// The Bluetooth standard Heart Rate Measurement (characteristic 2A37).
struct StandardHeartRate: Equatable {
    var heartRate: Int
    /// Milliseconds.
    var rrIntervals: [UInt16] = []

    nonisolated init?(_ bytes: [UInt8]) {
        guard let flags = bytes.first else { return nil }
        var offset = 1
        func nextU16() -> Int? {
            guard offset + 2 <= bytes.count else { return nil }
            defer { offset += 2 }
            return Int(bytes[offset]) | Int(bytes[offset + 1]) << 8
        }
        if flags & 0x01 != 0 {
            guard let value = nextU16() else { return nil }
            heartRate = value
        } else {
            guard bytes.count >= 2 else { return nil }
            heartRate = Int(bytes[1])
            offset = 2
        }
        if flags & 0x08 != 0 { offset += 2 }  // Energy Expended, not used.
        if flags & 0x10 != 0 {
            // R-R intervals in units of 1/1024 second.
            while let ticks = nextU16() {
                rrIntervals.append(UInt16((ticks * 1000 + 512) / 1024))
            }
        }
    }
}
