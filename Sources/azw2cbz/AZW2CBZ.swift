import ArgumentParser
import FP
import FPPipe
import FileType
import Foundation

@main
struct AZW2CBZ: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "azw2cbz",
        abstract: "Convert an AZW3 comic file into a CBZ archive."
    )

    @Argument(help: "Input AZW3 file path.")
    var input: String

    @Argument(help: "Output CBZ file path. Defaults to the input filename with a .cbz extension.")
    var output: String?

    @Flag(name: .shortAndLong, help: "Print progress information.")
    var verbose = false

    @Flag(name: .shortAndLong, help: "Overwrite the output file if it already exists.")
    var force = false

    private func resolveOutputURL() -> URL {
        let inputURL = URL(filePath: input)
        return output.map { URL(filePath: $0) }
            ?? inputURL.deletingPathExtension().appendingPathExtension("cbz")
    }

    func validate() throws {
        let inputURL = URL(filePath: input)
        guard FileManager.default.fileExists(atPath: inputURL.path) else {
            throw ValidationError("Input file does not exist: \(input)")
        }

        let outputURL = resolveOutputURL()
        if FileManager.default.fileExists(atPath: outputURL.path) && !force {
            throw ValidationError(
                "Output file already exists: \(outputURL.path) (use --force to overwrite)"
            )
        }
    }

    func run() async throws {
        let inputURL = URL(filePath: input)
        let outputURL = resolveOutputURL()

        if verbose { print("Streaming \(inputURL.path) → \(outputURL.path)") }

        let withWriter = ZIPWriter.for(outputURL)

        try await withWriter { writer in
            await FPPipe.Pipe<Void, ConversionError> {
                FromResult(AZW3RecordStream(url: inputURL))
                CompactMap { (record: RawRecord) in
                    FileType.detect(in: record.data, matching: .image).map {
                        CBZEntry(
                            ext: $0.ext,
                            data: record.data,
                            crc: record.data |> CRC32.compute
                        )
                    }
                }
                AsyncFlatMap { (entry: CBZEntry) in
                    await writer.append(entry: entry)
                }
            }
            .toResult()
            .flatMap { writes -> Result<Void, ConversionError> in
                writes.isEmpty ? .failure(.noImagesFound) : .success(())
            }
            .flatMapAsync { _ in await writer.finalize() }
            .tapErrorAsync { _ in _ = await writer.removeOutput() }
        }
        .tap { count in print("Wrote \(count) images to \(outputURL.path)") }
        .asUnit()
        .get()
    }
}
