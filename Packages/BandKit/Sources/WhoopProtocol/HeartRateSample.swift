/// One live heart rate packet (type 40).
public struct HeartRateSample: Equatable, Sendable {
    /// Seconds since 1970, from the band's clock.
    public var timestamp: UInt32
    /// Beats per minute. Zero if the band has no reading.
    public var heartRate: UInt8
    /// The times between heartbeats, in milliseconds.
    public var rrIntervals: [UInt16]

    public init?(_ frame: Frame, family: BandFamily) {
        guard frame.packetType == PacketType.realtimeData,
              let timestamp = frame.content.u32(at: 0),
              let heartRate = frame.content.u8(at: 6),
              let count = frame.content.u8(at: 7) else { return nil }
        self.timestamp = timestamp
        self.heartRate = heartRate
        rrIntervals = readRRIntervals(frame.content, at: 8, count: Int(count), family: family)
    }
}

/// Reads R-R intervals and converts them to milliseconds. Zero is a placeholder and is omitted.
/// WHOOP 4 sends milliseconds. WHOOP 5 and MG send ticks of 1/1024 second.
func readRRIntervals(_ bytes: [UInt8], at offset: Int, count: Int, family: BandFamily) -> [UInt16] {
    (0..<count).compactMap { index in
        guard let raw = bytes.u16(at: offset + 2 * index), raw > 0 else { return nil }
        switch family {
        case .whoop4: return raw
        case .whoop5: return UInt16((UInt32(raw) * 1000 + 512) / 1024)
        }
    }
}
