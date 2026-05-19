import Foundation
import Testing
@testable import azw2cbz

@Suite("CRC32")
struct CRC32Tests {
    @Test("standard test vector '123456789' equals 0xCBF43926")
    func standardVector() {
        let result = CRC32.compute(Data("123456789".utf8))
        #expect(result == 0xCBF43926)
    }

    @Test("empty data hashes to zero")
    func empty() {
        #expect(CRC32.compute(Data()) == 0)
    }

    @Test("single zero byte hashes to 0xD202EF8D")
    func singleZero() {
        #expect(CRC32.compute(Data([0x00])) == 0xD202EF8D)
    }
}
