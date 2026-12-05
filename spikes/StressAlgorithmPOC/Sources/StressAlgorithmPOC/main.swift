import Foundation

do {
    let arguments = CommandLine.arguments
    guard arguments.count == 2 else {
        throw FixtureError("Usage: StressAlgorithmPOC FIXTURES_JSON or - for stdin")
    }

    let input = arguments[1] == "-"
        ? FileHandle.standardInput.readDataToEndOfFile()
        : try Data(contentsOf: URL(fileURLWithPath: arguments[1]))
    let fixtures = try JSONDecoder().decode(FixtureSuite.self, from: input)
    let results = try evaluate(fixtures)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.sortedKeys]
    FileHandle.standardOutput.write(try encoder.encode(results))
    FileHandle.standardOutput.write(Data([0x0A]))
} catch {
    FileHandle.standardError.write(Data("Phase 2 POC: \(error)\n".utf8))
    exit(1)
}
