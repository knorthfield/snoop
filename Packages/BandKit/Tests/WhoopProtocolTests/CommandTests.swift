import Testing
@testable import WhoopProtocol

@Suite struct CommandTests {
    @Test func whoop4VibrationIsAPresetThenRunAlarm() {
        #expect(Command.vibrate(pulses: 3, family: .whoop4) == [
            Command(number: 79, payload: [2, 3, 0, 0, 0]),
            Command(number: 68, payload: [1]),
        ])
    }

    @Test func whoop5VibrationSendsTheRepeatsAfterTheFirstPulse() {
        let commands = Command.vibrate(pulses: 4, family: .whoop5)
        #expect(commands.count == 1)
        #expect(commands[0].number == 19)
        #expect(commands[0].payload.count == 12)
        #expect(commands[0].payload.last == 3)
    }

    @Test(arguments: [(0, 1), (1, 1), (8, 8), (99, 8)])
    func pulsesAreLimitedTo1Through8(requested: Int, sent: Int) {
        #expect(Command.vibrate(pulses: requested, family: .whoop4)[0].payload[1] == UInt8(sent))
        #expect(Command.vibrate(pulses: requested, family: .whoop5)[0].payload.last == UInt8(sent - 1))
    }

    @Test func aCommandFrameHasTheCommandNumberAfterTheSequence() {
        let frame = Command.getBatteryLevel.frame(sequence: 9)
        #expect(frame == Frame(packetType: 35, sequence: 9, content: [26, 0]))
    }

    @Test(arguments: [BandFamily.whoop4, .whoop5])
    func decodesAResponse(family: BandFamily) throws {
        // Response frame sequence 200, to command 26 with request sequence 9: success, body 0x55.
        let sent = Frame(packetType: 36, sequence: 200, content: [26, 9, 1, 0x55]).encoded(for: family)
        let frame = try #require(Frame(bytes: sent, family: family))
        let response = try #require(CommandResponse(frame))
        #expect(response.commandNumber == 26)
        #expect(response.requestSequence == 9)
        #expect(response.result == .success)
        #expect(response.body.first == 0x55)
    }

    @Test func anEventFrameIsNotAResponse() {
        #expect(CommandResponse(Frame(packetType: 48, sequence: 1, content: [14, 0, 0, 0, 0, 0])) == nil)
    }
}
