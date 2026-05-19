# azw2cbz

Convert AZW3 comic files into CBZ archives. The input is streamed from disk one record at a time — memory usage is bounded regardless of book size — and images are written to the output ZIP as soon as they are detected, in source-record order.

Doubles as a worked example of declarative FP pipelines in Swift: the whole conversion is one `FPPipe.Pipe` driven by `Result` combinators from `fp-swift`, with the output file lifecycle managed by a `BracketAsync` from `fp-swift-bracket`.

## Requirements

- Swift 6.2+
- macOS 15+

## Build

```
swift build -c release
```

The binary lands at `.build/release/azw2cbz`.

## Usage

```
azw2cbz <input.azw3> [output.cbz] [--verbose] [--force]
```

If `output.cbz` is omitted, the output filename is the input with the extension swapped to `.cbz`.

```
azw2cbz comic.azw3
azw2cbz comic.azw3 manga.cbz --force
azw2cbz comic.azw3 --verbose
```

## How it works

1. Opens the AZW3 file via a `FileHandle`, reads the 78-byte PDB header and the record-offset table.
2. Validates the PDB type/creator is `BOOK`/`MOBI` (i.e. MOBI or KF8/AZW3, not Topaz or PalmDOC).
3. For each record, seeks + reads its bytes and runs `FileType.detect(in: …, matching: .image)`. Non-image records are dropped.
4. Computes CRC32 over each image and streams it as a STORE-method ZIP entry. Filenames are zero-padded numeric (`00001.jpg`, `00002.png`, …) so any CBZ reader sorts them in reading order.
5. Writes the central directory and EOCD trailer.

The whole conversion is one declarative streaming pipeline:

```swift
let withWriter = ZIPWriter.for(outputURL)

try await withWriter { writer in
    await FPPipe.Pipe<Void, ConversionError> {
        FromResult(AZW3RecordStream(url: inputURL))
        CompactMap { (record: RawRecord) in
            FileType.detect(in: record.data, matching: .image).map { ft in
                CBZEntry(ext: ft.ext, data: record.data, crc: record.data |> CRC32.compute)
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
```

The output writer's lifecycle is owned by a `BracketAsync` — the file handle is opened in `acquire`, closed in `dispose`, and the partial output file is removed via `tapErrorAsync` on any failure inside the body.

## Caveats

- DRM-protected AZW3 files don't decrypt. Encrypted records won't match image magic and the tool exits with `noImagesFound`.
- Text-only AZW3 books aren't usable as CBZ. This tool targets Kindle Comic Creator output where every non-header record is an image.
- Image reading order is the PDB record order, which matches the comic's reading order for Kindle Comic Creator output. The KF8 HTML/CSS is not parsed.

## Tests

```
swift test
```

Covers CRC32 vectors, binary endian helpers, AZW3 record streaming (success and the various validation failure paths), the ZIP writer through its bracket, and an end-to-end conversion of a synthesized AZW3 containing a real minimal PNG.

## Dependencies

- [swift-argument-parser](https://github.com/apple/swift-argument-parser) — CLI parsing
- [fp-swift](https://github.com/velocityzen/fp-swift) — `Result` combinators and the `|>` forward-pipe operator
- [fp-swift-pipe](https://github.com/velocityzen/fp-swift-pipe) — declarative async streaming pipelines
- [fp-swift-bracket](https://github.com/velocityzen/fp-swift-bracket) — monadic acquire/use/release for the output `FileHandle`
- [FileType](https://github.com/velocityzen/FileType) — magic-byte file type detection
