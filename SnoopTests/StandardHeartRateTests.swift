import Testing
@testable import Snoop

@Suite struct StandardHeartRateTests {
    @Test func readsAnEightBitHeartRateWithIntervals() throws {
        // Flags: R-R present. 60 bpm. One interval of 1024 ticks, which is 1000 ms.
        let measurement = try #require(StandardHeartRate([0x10, 60, 0x00, 0x04]))
        #expect(measurement.heartRate == 60)
        #expect(measurement.rrIntervals == [1000])
    }

    @Test func readsASixteenBitHeartRate() throws {
        let measurement = try #require(StandardHeartRate([0x01, 0x2C, 0x01]))
        #expect(measurement.heartRate == 300)
        #expect(measurement.rrIntervals.isEmpty)
    }

    @Test func rejectsEmptyData() {
        #expect(StandardHeartRate([]) == nil)
    }
}
