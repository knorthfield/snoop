/// A request to the band: a command number and its payload.
///
/// This type has only commands that are safe to send. The commands that erase data, write firmware
/// or restart the band (25, 32, 36 to 38, 45, 99, 142 to 144) must never be added.
public struct Command: Equatable, Sendable {
    public var number: UInt8
    public var payload: [UInt8]

    public func frame(sequence: UInt8) -> Frame {
        Frame(packetType: PacketType.command, sequence: sequence, content: [number] + payload)
    }
}

extension Command {
    public static let getBatteryLevel = Command(number: 26, payload: [0x00])

    /// The commands that make the band vibrate now. Send them in order, each as an acknowledged write.
    /// - Parameter pulses: the number of pulses, 1 to 8.
    public static func vibrate(pulses: Int, family: BandFamily) -> [Command] {
        let pulses = UInt8(min(max(pulses, 1), 8))
        switch family {
        case .whoop4:
            // Preset 2 with a loop count, then RUN_ALARM. A preset write alone is sometimes ignored.
            return [Command(number: 79, payload: [2, pulses, 0, 0, 0]),
                    Command(number: 68, payload: [0x01])]
        case .whoop5:
            // Revision 1, eight effect bytes, effect loop control (u16), then the repeats after the
            // first pulse.
            return [Command(number: 19, payload: [0x01, 47, 152, 0, 0, 0, 0, 0, 0, 0, 0, pulses - 1])]
        }
    }

    public static func stopVibration(family: BandFamily) -> Command {
        switch family {
        case .whoop4: Command(number: 122, payload: [0x00])
        case .whoop5: Command(number: 122, payload: [0x01])
        }
    }
}
