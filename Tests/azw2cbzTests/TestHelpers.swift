import Foundation
@testable import azw2cbz

enum TestHelpers {
    static func tempDir() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("azw2cbz-tests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static func writeFile(_ data: Data, named name: String, in dir: URL) throws -> URL {
        let url = dir.appendingPathComponent(name)
        try data.write(to: url)
        return url
    }

    static func cleanup(_ dir: URL) {
        try? FileManager.default.removeItem(at: dir)
    }

    static func buildAZW3(
        records: [Data],
        type: String = "BOOK",
        creator: String = "MOBI"
    ) -> Data {
        var output = Data()

        var nameBuffer = [UInt8](repeating: 0, count: 32)
        for (i, byte) in "Test".utf8.enumerated() where i < 32 {
            nameBuffer[i] = byte
        }
        output.append(contentsOf: nameBuffer)
        appendBE16(&output, 0)
        appendBE16(&output, 0)
        appendBE32(&output, 0)
        appendBE32(&output, 0)
        appendBE32(&output, 0)
        appendBE32(&output, 0)
        appendBE32(&output, 0)
        appendBE32(&output, 0)
        output.append(Data(type.utf8.prefix(4)))
        output.append(Data(creator.utf8.prefix(4)))
        appendBE32(&output, 0)
        appendBE32(&output, 0)
        appendBE16(&output, UInt16(records.count))
        precondition(output.count == 78, "PDB header must be 78 bytes")

        let recordsStart = 78 + records.count * 8 + 2
        var offset = UInt32(recordsStart)
        for record in records {
            appendBE32(&output, offset)
            output.append(contentsOf: [0, 0, 0, 0])
            offset += UInt32(record.count)
        }
        output.append(contentsOf: [0, 0])

        for record in records {
            output.append(record)
        }
        return output
    }

    static func minimalPNG() -> Data {
        var data = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])
        addPNGChunk(into: &data, type: "IHDR", body: [0, 0, 0, 1, 0, 0, 0, 1, 8, 6, 0, 0, 0])
        addPNGChunk(into: &data, type: "IDAT", body: [
            0x78, 0x01, 0x01, 0x05, 0x00, 0xFA, 0xFF,
            0x00, 0x00, 0x00, 0x00, 0x00,
            0x00, 0x05, 0x00, 0x01,
        ])
        addPNGChunk(into: &data, type: "IEND", body: [])
        return data
    }

    static func parseZIP(_ data: Data) throws -> [(name: String, data: Data)] {
        let bytes = Array(data)
        guard bytes.count >= 22 else { return [] }

        var eocd = -1
        for i in stride(from: bytes.count - 22, through: 0, by: -1) {
            if bytes[i] == 0x50, bytes[i + 1] == 0x4B, bytes[i + 2] == 0x05, bytes[i + 3] == 0x06 {
                eocd = i
                break
            }
        }
        guard eocd >= 0 else { return [] }

        let entryCount = Int(readLE16(bytes, at: eocd + 10))
        let cdOffset = Int(readLE32(bytes, at: eocd + 16))

        var entries = [(String, Data)]()
        var pos = cdOffset
        for _ in 0..<entryCount {
            let compSize = Int(readLE32(bytes, at: pos + 20))
            let nameLen = Int(readLE16(bytes, at: pos + 28))
            let extraLen = Int(readLE16(bytes, at: pos + 30))
            let commentLen = Int(readLE16(bytes, at: pos + 32))
            let localOff = Int(readLE32(bytes, at: pos + 42))
            let nameStart = pos + 46
            let name = String(decoding: bytes[nameStart..<nameStart + nameLen], as: UTF8.self)

            let localNameLen = Int(readLE16(bytes, at: localOff + 26))
            let localExtraLen = Int(readLE16(bytes, at: localOff + 28))
            let dataStart = localOff + 30 + localNameLen + localExtraLen
            let payload = Data(bytes[dataStart..<dataStart + compSize])

            entries.append((name, payload))
            pos += 46 + nameLen + extraLen + commentLen
        }
        return entries
    }

    private static func appendBE16(_ data: inout Data, _ value: UInt16) {
        data.append(UInt8((value >> 8) & 0xFF))
        data.append(UInt8(value & 0xFF))
    }

    private static func appendBE32(_ data: inout Data, _ value: UInt32) {
        data.append(UInt8((value >> 24) & 0xFF))
        data.append(UInt8((value >> 16) & 0xFF))
        data.append(UInt8((value >> 8) & 0xFF))
        data.append(UInt8(value & 0xFF))
    }

    private static func addPNGChunk(into data: inout Data, type: String, body: [UInt8]) {
        let typeBytes = Array(type.utf8)
        appendBE32(&data, UInt32(body.count))
        data.append(contentsOf: typeBytes)
        data.append(contentsOf: body)
        let crc = CRC32.compute(Data(typeBytes + body))
        appendBE32(&data, crc)
    }

    private static func readLE16(_ bytes: [UInt8], at offset: Int) -> UInt16 {
        UInt16(bytes[offset]) | (UInt16(bytes[offset + 1]) << 8)
    }

    private static func readLE32(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        UInt32(bytes[offset])
            | (UInt32(bytes[offset + 1]) << 8)
            | (UInt32(bytes[offset + 2]) << 16)
            | (UInt32(bytes[offset + 3]) << 24)
    }
}
