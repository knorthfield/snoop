import Testing
@testable import WhoopProtocol

func bytes(_ hex: String) -> [UInt8] {
    hex.split(separator: " ").map { UInt8($0, radix: 16)! }
}

@Suite struct FrameTests {
    /// A WHOOP 4 event frame from a device capture, as given in the protocol documents.
    let capturedWhoop4Event = bytes("aa 14 00 03 30 fc 44 00 3c ee 63 6a 80 7e 04 00 01 01 ff 00 58 2e c2 81")

    @Test func decodesACapturedWhoop4Frame() throws {
        let frame = try #require(Frame(bytes: capturedWhoop4Event, family: .whoop4))
        #expect(frame.packetType == 0x30)
        #expect(frame.sequence == 0xFC)
        #expect(frame.content.first == 0x44)
        #expect(frame.content.count == 14)
    }

    @Test func encodesACapturedWhoop4FrameAgain() throws {
        let frame = try #require(Frame(bytes: capturedWhoop4Event, family: .whoop4))
        #expect(frame.encoded(for: .whoop4) == capturedWhoop4Event)
    }

    @Test func aWhoop4CommandWithNoPayloadIs11Bytes() {
        let encoded = Frame(packetType: 35, sequence: 1, content: [26]).encoded(for: .whoop4)
        #expect(encoded.count == 11)
        #expect(Array(encoded[1...2]) == [7, 0])
    }

    @Test func aWhoop5FrameIsPaddedToFourBytes() throws {
        let encoded = Frame(packetType: 35, sequence: 7, content: [26]).encoded(for: .whoop5)
        // Body of 3 bytes padded to 4; declared length 8; complete size 16.
        #expect(encoded.count == 16)
        #expect(Array(encoded[0..<6]) == [0xAA, 0x01, 8, 0, 0x00, 0x01])
        let decoded = try #require(Frame(bytes: encoded, family: .whoop5))
        #expect(decoded == Frame(packetType: 35, sequence: 7, content: [26, 0]))
    }

    @Test(arguments: [BandFamily.whoop4, .whoop5])
    func rejectsAChangedByte(family: BandFamily) {
        let good = Frame(packetType: 35, sequence: 1, content: [19, 1, 2, 3, 4, 5]).encoded(for: family)
        #expect(Frame(bytes: good, family: family) != nil)
        for index in good.indices {
            var bad = good
            bad[index] ^= 0x10
            #expect(Frame(bytes: bad, family: family) == nil, "byte \(index)")
        }
    }

    @Test(arguments: [BandFamily.whoop4, .whoop5])
    func rejectsACutFrame(family: BandFamily) {
        let good = Frame(packetType: 35, sequence: 1, content: [19, 1, 2, 3]).encoded(for: family)
        #expect(Frame(bytes: Array(good.dropLast()), family: family) == nil)
        #expect(Frame(bytes: [], family: family) == nil)
    }
}
