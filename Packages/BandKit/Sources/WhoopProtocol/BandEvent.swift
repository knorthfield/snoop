/// Something that occurred on the band, sent without a request.
public struct BandEvent: Equatable, Sendable {
    public enum Kind: UInt8, Sendable {
        case batteryLevel = 3
        case chargingOn = 7
        case chargingOff = 8
        case wristOn = 9
        case wristOff = 10
        case doubleTap = 14
        case alarmExecuted = 57
        case hapticsFired = 60
        case hapticsTerminated = 100
    }

    public var number: UInt8
    /// Seconds since 1970, from the band's clock.
    public var timestamp: UInt32

    /// Nil for an event number that the app does not use.
    public var kind: Kind? { Kind(rawValue: number) }

    public init?(_ frame: Frame) {
        // Event number, one unused byte, then the timestamp.
        guard frame.packetType == PacketType.event, frame.content.count >= 6 else { return nil }
        number = frame.content[0]
        timestamp = frame.content[2...5].reversed().reduce(0) { $0 << 8 | UInt32($1) }
    }
}
