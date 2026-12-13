import Foundation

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

// MARK: Connection

extension Command {
    public static let getBatteryLevel = Command(number: 26, payload: [0x00])

    /// Asks the band for its identity.
    public static func hello(family: BandFamily) -> Command {
        switch family {
        case .whoop4: Command(number: 35, payload: [0x00])
        case .whoop5: Command(number: 145, payload: [0x01])
        }
    }

    public static func setClock(to date: Date, family: BandFamily) -> Command {
        let seconds = UInt32(clamping: Int(date.timeIntervalSince1970))
        switch family {
        case .whoop4:
            return Command(number: 10, payload: seconds.littleEndianBytes + [0, 0, 0, 0])
        case .whoop5:
            let fraction = date.timeIntervalSince1970 - date.timeIntervalSince1970.rounded(.down)
            let ticks = UInt16(min(fraction * 32768, 32767))
            return Command(number: 146, payload: [0x01] + seconds.littleEndianBytes + ticks.littleEndianBytes)
        }
    }

    /// Starts or stops the live heart rate packets (type 40).
    public static func setLiveHeartRate(_ isOn: Bool) -> Command {
        Command(number: 3, payload: [isOn ? 1 : 0])
    }
}

// MARK: History

extension Command {
    /// WHOOP 5 and MG need this request before a history request.
    public static let getDataRange = Command(number: 34, payload: [0x00])
    public static let sendHistory = Command(number: 22, payload: [0x00])
    public static let abortHistory = Command(number: 20, payload: [0x00])

    /// Tells the band that a history chunk is saved. The band can then erase the chunk.
    /// Send it only after the chunk is in the database.
    /// - Parameter acknowledgementBlock: the 8 bytes from the chunk's end marker, not changed.
    public static func historyResult(acknowledgementBlock: [UInt8]) -> Command {
        Command(number: 23, payload: [0x01] + acknowledgementBlock)
    }
}

// MARK: Vibration

extension Command {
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
            return [Command(number: 19, payload: [0x01] + standardEffects + [0, 0, pulses - 1])]
        }
    }

    public static func stopVibration(family: BandFamily) -> Command {
        switch family {
        case .whoop4: Command(number: 122, payload: [0x00])
        case .whoop5: Command(number: 122, payload: [0x01])
        }
    }

    /// The effect sequence of the band's usual buzz.
    private static let standardEffects: [UInt8] = [47, 152, 0, 0, 0, 0, 0, 0]
}

// MARK: Wake alarm

extension Command {
    /// Sets the band's one wake alarm. The band vibrates at that time without the Mac.
    /// The alarm occurs one time only.
    public static func setAlarm(at date: Date, family: BandFamily) -> Command {
        let seconds = UInt32(clamping: Int(date.timeIntervalSince1970)).littleEndianBytes
        switch family {
        case .whoop4:
            return Command(number: 66, payload: [0x01] + seconds + [0, 0, 0, 0])
        case .whoop5:
            // Revision 4, alarm 1, time, effects, effect loop control, 7 repeats, 30 seconds, no crescendo.
            return Command(number: 66, payload: [0x04, 1] + seconds + [0, 0] + standardEffects + [0, 0, 7, 30, 0])
        }
    }

    public static func disableAlarm(family: BandFamily) -> Command {
        switch family {
        case .whoop4: Command(number: 69, payload: [0x01])
        case .whoop5: Command(number: 69, payload: [0x02, 0xFF])
        }
    }
}

// MARK: WHOOP 4 only

extension Command {
    /// Stops the stream of raw sensor packets that a WHOOP 4 can send about two times each second.
    public static let stopRawStream = Command(number: 63, payload: [0x00])
}
