import Foundation

struct RawRecord: Sendable {
    let index: Int
    let data: Data
}

struct AZW3RecordStream: AsyncSequence, Sendable {
    typealias Element = Result<RawRecord, ConversionError>
    typealias Failure = Never

    let url: URL

    func makeAsyncIterator() -> Iterator {
        Iterator(url: url)
    }

    final class Iterator: AsyncIteratorProtocol {
        private let url: URL
        private var handle: FileHandle?
        private var offsets: [Int] = []
        private var fileSize: Int = 0
        private var index: Int = 0
        private var initialized = false
        private var done = false

        init(url: URL) {
            self.url = url
        }

        deinit {
            try? handle?.close()
        }

        func next() async -> Result<RawRecord, ConversionError>? {
            if done { return nil }

            if !initialized {
                switch openAndReadHeader() {
                case .success(let prepared):
                    handle = prepared.handle
                    offsets = prepared.offsets
                    fileSize = prepared.fileSize
                    initialized = true
                case .failure(let error):
                    done = true
                    return .failure(error)
                }
            }

            guard let handle else {
                done = true
                return nil
            }

            while index < offsets.count {
                let i = index
                index += 1
                let start = UInt64(offsets[i])
                let end = UInt64(i + 1 < offsets.count ? offsets[i + 1] : fileSize)
                guard end > start else { continue }
                let length = Int(end - start)

                do {
                    try handle.seek(toOffset: start)
                    guard
                        let data = try handle.read(upToCount: length),
                        data.count == length
                    else {
                        continue
                    }
                    return .success(RawRecord(index: i, data: data))
                } catch {
                    done = true
                    return .failure(.ioFailed(path: url.path, reason: error.localizedDescription))
                }
            }

            done = true
            try? handle.close()
            self.handle = nil
            return nil
        }

        private struct Prepared {
            let handle: FileHandle
            let offsets: [Int]
            let fileSize: Int
        }

        private func openAndReadHeader() -> Result<Prepared, ConversionError> {
            let handle: FileHandle
            do {
                handle = try FileHandle(forReadingFrom: url)
            } catch {
                return .failure(.ioFailed(path: url.path, reason: error.localizedDescription))
            }

            do {
                let fileSize = Int(try handle.seekToEnd())
                try handle.seek(toOffset: 0)

                guard fileSize >= 78 else {
                    try? handle.close()
                    return .failure(.invalidFile("File too small to contain a PDB header."))
                }
                guard
                    let head = try handle.read(upToCount: 78),
                    head.count == 78
                else {
                    try? handle.close()
                    return .failure(.invalidFile("Cannot read PDB header."))
                }
                let type = head.subdata(in: 60..<64)
                let creator = head.subdata(in: 64..<68)
                guard type == Data("BOOK".utf8), creator == Data("MOBI".utf8) else {
                    try? handle.close()
                    return .failure(.invalidFile("Not a MOBI/AZW3 file."))
                }
                let recordCount = Int(head.uint16BE(at: 76))
                guard recordCount > 0 else {
                    try? handle.close()
                    return .failure(.invalidFile("PDB record count is zero."))
                }

                let listSize = recordCount * 8
                guard 78 + listSize <= fileSize else {
                    try? handle.close()
                    return .failure(.invalidFile("PDB record list extends past end of file."))
                }
                guard
                    let list = try handle.read(upToCount: listSize),
                    list.count == listSize
                else {
                    try? handle.close()
                    return .failure(.invalidFile("Cannot read record list."))
                }

                let offsets = (0..<recordCount).map { Int(list.uint32BE(at: $0 * 8)) }
                return .success(Prepared(handle: handle, offsets: offsets, fileSize: fileSize))
            } catch {
                try? handle.close()
                return .failure(.ioFailed(path: url.path, reason: error.localizedDescription))
            }
        }
    }
}
