import Foundation
import Testing
@testable import azw2cbz

@Suite("Data+Binary")
struct BinaryTests {
    @Test("uint16BE reads big-endian UInt16 at offset")
    func uint16BE() {
        let data = Data([0x12, 0x34, 0x56, 0x78])
        #expect(data.uint16BE(at: 0) == 0x1234)
        #expect(data.uint16BE(at: 2) == 0x5678)
    }

    @Test("uint32BE reads big-endian UInt32 at offset")
    func uint32BE() {
        let data = Data([0xDE, 0xAD, 0xBE, 0xEF])
        #expect(data.uint32BE(at: 0) == 0xDEADBEEF)
    }

    @Test("appendLE16 writes little-endian bytes")
    func appendLE16() {
        var data = Data()
        data.appendLE16(0x1234)
        #expect(Array(data) == [0x34, 0x12])
    }

    @Test("appendLE32 writes little-endian bytes")
    func appendLE32() {
        var data = Data()
        data.appendLE32(0xDEADBEEF)
        #expect(Array(data) == [0xEF, 0xBE, 0xAD, 0xDE])
    }
}
