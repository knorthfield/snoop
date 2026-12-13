/// The two WHOOP protocol generations. Frame layout, commands and records differ between them.
public enum BandFamily: Sendable, Equatable {
    /// WHOOP 4.0.
    case whoop4
    /// WHOOP 5.0 and WHOOP MG.
    case whoop5
}

/// The packet type is the first byte of a frame body.
public enum PacketType {
    public static let command: UInt8 = 35
    public static let commandResponse: UInt8 = 36
    public static let realtimeData: UInt8 = 40
    public static let historicalData: UInt8 = 47
    public static let event: UInt8 = 48
    public static let metadata: UInt8 = 49
}
