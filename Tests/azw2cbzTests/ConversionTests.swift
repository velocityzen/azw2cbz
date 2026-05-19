import FileType
import Foundation
import Testing
@testable import azw2cbz

@Suite("End-to-end conversion")
struct ConversionTests {
    @Test("minimal synthesized PNG is detected by FileType")
    func minimalPNGIsRecognized() throws {
        let png = TestHelpers.minimalPNG()
        let ft = try #require(FileType.detect(in: png, matching: .image))
        #expect(ft.ext == "png")
    }

    @Test("converts a synthetic AZW3 to a CBZ containing the embedded images")
    func endToEnd() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }

        let png = TestHelpers.minimalPNG()
        let azw3 = TestHelpers.buildAZW3(records: [
            Data("metadata-not-image".utf8),
            png,
            Data("text-record".utf8),
            png,
            Data("trailer".utf8),
        ])
        let inputURL = try TestHelpers.writeFile(azw3, named: "comic.azw3", in: dir)
        let outputURL = dir.appendingPathComponent("comic.cbz")

        let cmd = try AZW2CBZ.parse([inputURL.path, outputURL.path, "--force"])
        try await cmd.run()

        let entries = try TestHelpers.parseZIP(Data(contentsOf: outputURL))
        #expect(entries.count == 2)
        #expect(entries.map(\.name) == ["00001.png", "00002.png"])
        #expect(entries.allSatisfy { $0.data == png })
    }

    @Test("fails with noImagesFound when no records are detected as images")
    func noImages() async throws {
        let dir = try TestHelpers.tempDir()
        defer { TestHelpers.cleanup(dir) }

        let azw3 = TestHelpers.buildAZW3(records: [
            Data("not-an-image".utf8),
            Data("also-not".utf8),
        ])
        let inputURL = try TestHelpers.writeFile(azw3, named: "empty.azw3", in: dir)
        let outputURL = dir.appendingPathComponent("empty.cbz")

        let cmd = try AZW2CBZ.parse([inputURL.path, outputURL.path, "--force"])

        await #expect(throws: ConversionError.self) {
            try await cmd.run()
        }
        #expect(!FileManager.default.fileExists(atPath: outputURL.path))
    }
}
