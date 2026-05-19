import Foundation

extension Data {
    func uint16BE(at offset: Int) -> UInt16 {
        withUnsafeBytes { raw in
            let b = raw.bindMemory(to: UInt8.self)
            return (UInt16(b[offset]) << 8) | UInt16(b[offset + 1])
        }
    }

    func uint32BE(at offset: Int) -> UInt32 {
        withUnsafeBytes { raw in
            let b = raw.bindMemory(to: UInt8.self)
            return (UInt32(b[offset]) << 24)
                | (UInt32(b[offset + 1]) << 16)
                | (UInt32(b[offset + 2]) << 8)
                |  UInt32(b[offset + 3])
        }
    }

    mutating func appendLE16(_ value: UInt16) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
    }

    mutating func appendLE32(_ value: UInt32) {
        append(UInt8(value & 0xFF))
        append(UInt8((value >> 8) & 0xFF))
        append(UInt8((value >> 16) & 0xFF))
        append(UInt8((value >> 24) & 0xFF))
    }
}
