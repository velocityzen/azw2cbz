import FP
import FPBracket
import Foundation

struct CBZEntry: Sendable {
    let ext: String
    let data: Data
    let crc: UInt32
}

actor ZIPWriter {
    private static let pageDigits = 5

    private let outputURL: URL
    private let handle: FileHandle
    private var count: Int = 0
    private var offset: UInt32 = 0
    private var entries = [CDEntry]()

    private struct CDEntry {
        let filename: Data
        let crc: UInt32
        let size: UInt32
        let localOffset: UInt32
    }

    private init(outputURL: URL) throws {
        self.outputURL = outputURL
        FileManager.default.createFile(atPath: outputURL.path, contents: nil)
        self.handle = try FileHandle(forWritingTo: outputURL)
    }

    static func `for`(_ outputURL: URL) -> BracketAsync<ConversionError, ZIPWriter> {
        BracketAsync(
            acquire: {
                Result { try ZIPWriter(outputURL: outputURL) }
                    .mapError { .ioFailed(path: outputURL.path, reason: $0.localizedDescription) }
            },
            dispose: { writer in
                await writer.closeHandle().alt { .success(()) }
            }
        )
    }

    func append(entry: CBZEntry) -> Result<Void, ConversionError> {
        count += 1
        let name = String(format: "%0\(Self.pageDigits)d.%@", count, entry.ext)
        let filename = Data(name.utf8)
        let size = UInt32(entry.data.count)
        let localOffset = offset

        var header = Data()
        header.reserveCapacity(30 + filename.count)
        header.append(contentsOf: [0x50, 0x4B, 0x03, 0x04])
        header.appendLE16(20)
        header.appendLE16(0)
        header.appendLE16(0)
        header.appendLE16(0)
        header.appendLE16(0x21)
        header.appendLE32(entry.crc)
        header.appendLE32(size)
        header.appendLE32(size)
        header.appendLE16(UInt16(filename.count))
        header.appendLE16(0)
        header.append(filename)

        do {
            try handle.write(contentsOf: header)
            try handle.write(contentsOf: entry.data)
        } catch {
            return .failure(.ioFailed(path: outputURL.path, reason: error.localizedDescription))
        }

        offset += UInt32(header.count) + size
        entries.append(CDEntry(filename: filename, crc: entry.crc, size: size, localOffset: localOffset))
        return .success(())
    }

    func finalize() -> Result<Int, ConversionError> {
        let cdStart = offset
        var trailer = Data()
        for entry in entries {
            trailer.append(contentsOf: [0x50, 0x4B, 0x01, 0x02])
            trailer.appendLE16(20)
            trailer.appendLE16(20)
            trailer.appendLE16(0)
            trailer.appendLE16(0)
            trailer.appendLE16(0)
            trailer.appendLE16(0x21)
            trailer.appendLE32(entry.crc)
            trailer.appendLE32(entry.size)
            trailer.appendLE32(entry.size)
            trailer.appendLE16(UInt16(entry.filename.count))
            trailer.appendLE16(0)
            trailer.appendLE16(0)
            trailer.appendLE16(0)
            trailer.appendLE16(0)
            trailer.appendLE32(0)
            trailer.appendLE32(entry.localOffset)
            trailer.append(entry.filename)
        }
        let cdSize = UInt32(trailer.count)

        trailer.append(contentsOf: [0x50, 0x4B, 0x05, 0x06])
        trailer.appendLE16(0)
        trailer.appendLE16(0)
        trailer.appendLE16(UInt16(entries.count))
        trailer.appendLE16(UInt16(entries.count))
        trailer.appendLE32(cdSize)
        trailer.appendLE32(cdStart)
        trailer.appendLE16(0)

        do {
            try handle.write(contentsOf: trailer)
            return .success(count)
        } catch {
            return .failure(.ioFailed(path: outputURL.path, reason: error.localizedDescription))
        }
    }

    private func closeHandle() -> Result<Void, ConversionError> {
        Result { try handle.close() }
            .mapError { .ioFailed(path: outputURL.path, reason: $0.localizedDescription) }
    }

    func removeOutput() -> Result<Void, ConversionError> {
        Result { try FileManager.default.removeItem(at: outputURL) }
            .mapError { .ioFailed(path: outputURL.path, reason: $0.localizedDescription) }
    }
}
