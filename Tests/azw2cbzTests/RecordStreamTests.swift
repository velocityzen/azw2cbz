import Foundation
import Testing
@testable import azw2cbz

@Suite("AZW3RecordStream")
struct RecordStreamTests {
    @Test("streams records in order")
    func streamsInOrder() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }

        let payloads: [Data] = [
            Data("first".utf8),
            Data("second".utf8),
            Data("third".utf8),
        ]
        let azw3 = TestHelpers.buildAZW3(records: payloads)
        let url = try TestHelpers.writeFile(azw3, named: "book.azw3", in: dir)

        var results = [Result<RawRecord, ConversionError>]()
        for await element in AZW3RecordStream(url: url) {
            results.append(element)
        }

        #expect(results.count == 3)
        for (i, expected) in payloads.enumerated() {
            let r = try #require(results[safe: i])
            switch r {
            case .success(let record):
                #expect(record.index == i)
                #expect(record.data == expected)
            case .failure(let error):
                Issue.record("expected success, got \(error)")
            }
        }
    }

    @Test("fails on file too small for PDB header")
    func tooSmall() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }
        let url = try TestHelpers.writeFile(Data(repeating: 0, count: 10), named: "tiny.azw3", in: dir)

        let iter = AZW3RecordStream(url: url).makeAsyncIterator()
        let first = await iter.next()

        switch first {
        case .failure(.invalidFile(let reason)):
            #expect(reason.contains("too small"))
        default:
            Issue.record("expected .invalidFile, got \(String(describing: first))")
        }
    }

    @Test("fails on wrong PDB type/creator")
    func wrongCreator() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }
        let azw3 = TestHelpers.buildAZW3(records: [Data([0xAA])], type: "TPZ3", creator: "PALM")
        let url = try TestHelpers.writeFile(azw3, named: "wrong.azw3", in: dir)

        let iter = AZW3RecordStream(url: url).makeAsyncIterator()
        let first = await iter.next()

        switch first {
        case .failure(.invalidFile(let reason)):
            #expect(reason.contains("MOBI"))
        default:
            Issue.record("expected .invalidFile, got \(String(describing: first))")
        }
    }

    @Test("fails on missing file")
    func missingFile() async throws {
        let url = URL(filePath: "/tmp/does-not-exist-\(UUID().uuidString).azw3")
        let iter = AZW3RecordStream(url: url).makeAsyncIterator()
        let first = await iter.next()

        switch first {
        case .failure(.ioFailed):
            break
        default:
            Issue.record("expected .ioFailed, got \(String(describing: first))")
        }
    }

    @Test("subsequent next() returns nil after end")
    func endIsSticky() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }
        let azw3 = TestHelpers.buildAZW3(records: [Data("only".utf8)])
        let url = try TestHelpers.writeFile(azw3, named: "single.azw3", in: dir)

        let iter = AZW3RecordStream(url: url).makeAsyncIterator()
        _ = await iter.next()
        let end = await iter.next()
        let again = await iter.next()
        #expect(end == nil)
        #expect(again == nil)
    }
}

extension Array {
    fileprivate subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
