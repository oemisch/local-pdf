import Darwin
import Foundation
import LocalPDFCore

private struct CLIOptions {
    var preset: CompressionPreset?
    var json = false
    var source = "terminal"
    var paths: [String] = []
}

private struct JSONSuccess: Codable {
    let inputPath: String
    let outputPath: String
    let inputBytes: Int64
    let outputBytes: Int64
    let pageCount: Int
    let preset: String
}

private struct JSONFailure: Codable {
    let inputPath: String
    let code: String
    let message: String
}

private struct JSONResponse: Codable {
    let schemaVersion: Int
    let ok: Bool
    let results: [JSONSuccess]
    let failures: [JSONFailure]

    init(ok: Bool, results: [JSONSuccess], failures: [JSONFailure]) {
        schemaVersion = 1
        self.ok = ok
        self.results = results
        self.failures = failures
    }
}

@main
struct LocalPDFCommand {
    static func main() {
        Darwin.exit(run())
    }

    private static func run() -> Int32 {
        var arguments = Array(CommandLine.arguments.dropFirst())
        guard let command = arguments.first else {
            printHelp(toStandardError: true)
            return 64
        }
        arguments.removeFirst()

        switch command {
        case "help", "--help", "-h":
            printHelp(toStandardError: false)
            return 0
        case "version", "--version":
            print("local-pdf 1.0.0")
            return 0
        case "presets":
            return printPresets(arguments: arguments)
        case "compress":
            do {
                let options = try parse(arguments)
                return compress(options)
            } catch {
                FileHandle.standardError.write(Data("local-pdf: \(error.localizedDescription)\n".utf8))
                return 64
            }
        default:
            FileHandle.standardError.write(Data("local-pdf: unknown command '\(command)'\n".utf8))
            printHelp(toStandardError: true)
            return 64
        }
    }

    private static func parse(_ arguments: [String]) throws -> CLIOptions {
        var options = CLIOptions()
        var index = 0
        var parsingOptions = true

        while index < arguments.count {
            let argument = arguments[index]
            if parsingOptions && argument == "--" {
                parsingOptions = false
            } else if parsingOptions && argument == "--json" {
                options.json = true
            } else if parsingOptions && argument == "--preset" {
                index += 1
                guard index < arguments.count else { throw CLIParseError.missingPreset }
                guard let preset = CompressionPreset(rawValue: arguments[index]) else {
                    throw CLIParseError.invalidPreset(arguments[index])
                }
                options.preset = preset
            } else if parsingOptions && argument.hasPrefix("--preset=") {
                let value = String(argument.dropFirst("--preset=".count))
                guard let preset = CompressionPreset(rawValue: value) else {
                    throw CLIParseError.invalidPreset(value)
                }
                options.preset = preset
            } else if parsingOptions && argument == "--source" {
                index += 1
                guard index < arguments.count else { throw CLIParseError.missingSource }
                options.source = arguments[index]
            } else if parsingOptions && argument.hasPrefix("-") {
                throw CLIParseError.unknownOption(argument)
            } else {
                options.paths.append(argument)
            }
            index += 1
        }

        guard !options.paths.isEmpty else { throw CLIParseError.missingInput }
        return options
    }

    private static func compress(_ options: CLIOptions) -> Int32 {
        let preset = options.preset ?? LocalPDFConfiguration.loadDefaultPreset()
        var results: [JSONSuccess] = []
        var failures: [JSONFailure] = []

        for path in options.paths {
            let inputURL = URL(fileURLWithPath: path).standardizedFileURL
            do {
                let result = try PDFCompressor.compress(inputURL: inputURL, preset: preset)
                results.append(JSONSuccess(
                    inputPath: result.inputURL.path,
                    outputPath: result.outputURL.path,
                    inputBytes: result.inputBytes,
                    outputBytes: result.outputBytes,
                    pageCount: result.pageCount,
                    preset: result.preset.rawValue
                ))

                if !options.json {
                    let before = ByteCountFormatter.string(fromByteCount: result.inputBytes, countStyle: .file)
                    let after = ByteCountFormatter.string(fromByteCount: result.outputBytes, countStyle: .file)
                    let percent = Int((1 - result.compressionRatio) * 100)
                    print("✓ \(result.outputURL.path) — \(before) → \(after) (\(percent)% smaller)")
                }
            } catch {
                let typedError = error as? PDFCompressionError
                let failure = JSONFailure(
                    inputPath: inputURL.path,
                    code: typedError?.code ?? "compression_failed",
                    message: error.localizedDescription
                )
                failures.append(failure)
                if !options.json {
                    FileHandle.standardError.write(Data("✗ \(inputURL.path): \(failure.message)\n".utf8))
                }
            }
        }

        if options.json {
            let response = JSONResponse(
                ok: failures.isEmpty,
                results: results,
                failures: failures
            )
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys]
            if let data = try? encoder.encode(response) {
                FileHandle.standardOutput.write(data)
                FileHandle.standardOutput.write(Data("\n".utf8))
            }
        }

        if options.source == "finder" {
            postFinderNotification(completed: results.count, failed: failures.count)
        }
        return failures.isEmpty ? 0 : 1
    }

    private static func printPresets(arguments: [String]) -> Int32 {
        if arguments == ["--json"] {
            let values = CompressionPreset.allCases.map { preset in
                [
                    "name": preset.rawValue,
                    "displayName": preset.displayName,
                    "detail": preset.detail,
                    "dpi": String(Int(preset.dotsPerInch)),
                    "jpegQuality": String(format: "%.2f", Double(preset.jpegQuality))
                ]
            }
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
            if let data = try? encoder.encode(values) {
                FileHandle.standardOutput.write(data)
                FileHandle.standardOutput.write(Data("\n".utf8))
            }
        } else {
            for preset in CompressionPreset.allCases {
                let defaultLabel = preset == .default ? " (default)" : ""
                print("\(preset.rawValue)\(defaultLabel): \(Int(preset.dotsPerInch)) DPI, \(preset.detail)")
            }
        }
        return 0
    }

    private static func postFinderNotification(completed: Int, failed: Int) {
        let message: String
        if failed == 0 {
            message = completed == 1 ? "Compressed copy created" : "\(completed) compressed copies created"
        } else {
            message = "Created \(completed); \(failed) could not be compressed"
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = [
            "-e",
            "display notification \"\(message)\" with title \"Local PDF\""
        ]
        try? process.run()
        process.waitUntilExit()
    }

    private static func printHelp(toStandardError: Bool) {
        let help = """
        Local PDF — private, offline compression for camera-scan PDFs

        USAGE
          local-pdf compress [--preset PRESET] [--json] [--] PDF...
          local-pdf presets [--json]
          local-pdf version

        PRESETS
          balanced      Recommended default for forms and everyday scans
          high-quality  Keeps small text clearer
          smallest      Targets strict upload limits

        The original is never changed. Output is written next to it as
        “Name [Compressed].pdf”. Rasterization can flatten OCR, links, forms,
        annotations, and digital signatures.
        """
        let data = Data((help + "\n").utf8)
        (toStandardError ? FileHandle.standardError : FileHandle.standardOutput).write(data)
    }
}

private enum CLIParseError: LocalizedError {
    case missingInput
    case missingPreset
    case invalidPreset(String)
    case missingSource
    case unknownOption(String)

    var errorDescription: String? {
        switch self {
        case .missingInput: "provide at least one PDF path"
        case .missingPreset: "--preset requires a value"
        case let .invalidPreset(value): "unknown preset '\(value)'"
        case .missingSource: "--source requires a value"
        case let .unknownOption(value): "unknown option '\(value)'"
        }
    }
}
