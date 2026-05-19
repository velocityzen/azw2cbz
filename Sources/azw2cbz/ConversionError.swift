import Foundation

enum ConversionError: LocalizedError, Sendable {
    case invalidFile(String)
    case noImagesFound
    case ioFailed(path: String, reason: String)

    var errorDescription: String? {
        switch self {
        case .invalidFile(let reason):
            "Invalid AZW3 file: \(reason)"
        case .noImagesFound:
            "No images found in the AZW3 file."
        case .ioFailed(let path, let reason):
            "I/O failure at \(path): \(reason)"
        }
    }
}
