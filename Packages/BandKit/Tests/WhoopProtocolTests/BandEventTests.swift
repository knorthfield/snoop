import Testing
@testable import WhoopProtocol

@Suite struct BandEventTests {
    @Test func decodesACapturedWhoop4Event() throws {
        let captured = bytes("aa 14 00 03 30 fc 44 00 3c ee 63 6a 80 7e 04 00 01 01 ff 00 58 2e c2 81")
        let frame = try #require(Frame(bytes: captured, family: .whoop4))
        let event = try #require(BandEvent(frame))
        #expect(event.number == 68)
        #expect(event.timestamp == 0x6A63_EE3C)
        #expect(event.kind == nil)
    }

    @Test(arguments: [BandFamily.whoop4, .whoop5])
    func decodesADoubleTap(family: BandFamily) throws {
        let sent = Frame(packetType: 48, sequence: 1, content: [14, 0, 0x10, 0x20, 0x30, 0x40])
            .encoded(for: family)
        let frame = try #require(Frame(bytes: sent, family: family))
        let event = try #require(BandEvent(frame))
        #expect(event.kind == .doubleTap)
        #expect(event.timestamp == 0x4030_2010)
    }
}
