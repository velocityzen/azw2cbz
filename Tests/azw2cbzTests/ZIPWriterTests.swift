import FP
import Foundation
import Testing
@testable import azw2cbz

@Suite("ZIPWriter bracket")
struct ZIPWriterTests {
    @Test("writes a single entry and finalizes a parseable CBZ")
    func singleEntry() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }
        let url = dir.appendingPathComponent("one.cbz")

        let writerBracket = ZIPWriter.for(url)
        let payload = Data([0xFF, 0xD8, 0xFF, 0xE0, 0x00])
        let result = await writerBracket { writer in
            await writer
                .append(entry: CBZEntry(ext: "jpg", data: payload, crc: CRC32.compute(payload)))
                .flatMapAsync { _ in await writer.finalize() }
        }
        if case .failure(let e) = result { Issue.record("bracket body failed: \(e)") }

        let entries = try TestHelpers.parseZIP(Data(contentsOf: url))
        try #require(entries.count == 1)
        #expect(entries[0].name == "00001.jpg")
        #expect(entries[0].data == payload)
    }

    @Test("writes entries in order with zero-padded numeric names")
    func ordering() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }
        let url = dir.appendingPathComponent("many.cbz")

        let writerBracket = ZIPWriter.for(url)
        let payloads = (1...3).map { Data(repeating: UInt8($0), count: 4) }
        let result = await writerBracket { writer in
            var acc: Result<Void, ConversionError> = .success(())
            for payload in payloads {
                acc = await acc.flatMapAsync { _ in
                    await writer.append(entry: CBZEntry(ext: "png", data: payload, crc: CRC32.compute(payload)))
                }
            }
            return await acc.flatMapAsync { _ in await writer.finalize() }
        }
        if case .failure(let e) = result { Issue.record("bracket body failed: \(e)") }

        let entries = try TestHelpers.parseZIP(Data(contentsOf: url))
        #expect(entries.map(\.name) == ["00001.png", "00002.png", "00003.png"])
        #expect(entries.map(\.data) == payloads)
    }

    @Test("removeOutput deletes the output file inside the bracket scope")
    func removeOutputDeletesFile() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }
        let url = dir.appendingPathComponent("scratch.cbz")

        let writerBracket = ZIPWriter.for(url)
        let result = await writerBracket { writer in
            await writer
                .append(entry: CBZEntry(ext: "jpg", data: Data([0x01]), crc: 0))
                .flatMapAsync { _ in await writer.removeOutput() }
        }
        if case .failure(let e) = result { Issue.record("bracket body failed: \(e)") }

        #expect(!FileManager.default.fileExists(atPath: url.path))
    }
}
