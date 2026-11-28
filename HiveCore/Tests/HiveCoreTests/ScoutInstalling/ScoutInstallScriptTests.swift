import CryptoKit
import Foundation
@testable import HiveCore
import HiveKit
import Testing

/// Runs the install script with `sh` on this Mac, among stand-ins for a server's tools, since a Mac's
/// `sha256sum`, where there is one, reads standard input only when told to, and older Macs have only `shasum`.
struct ScoutInstallScriptTests {
    private static let binary = Data("#!/bin/sh\nread request; echo \"ran $1 $request\"\n".utf8)

    private static var checkers: [String] {
        ["/usr/bin/shasum", "/sbin/sha256sum", "/usr/bin/sha256sum"].filter { FileManager.default.isExecutableFile(atPath: $0) }
    }

    private func install(checker: String, sha256: String) throws -> (status: Int32, output: String) {
        let folder = try TemporaryDirectory()
        let bin = folder.url.appending(path: "bin")
        try FileManager.default.createDirectory(at: bin, withIntermediateDirectories: true)
        for tool in ["/bin/sh", "/usr/bin/mktemp", "/bin/rm", "/bin/cat", "/bin/chmod", checker] {
            try FileManager.default.createSymbolicLink(
                atPath: bin.appending(path: URL(filePath: tool).lastPathComponent).path(percentEncoded: false),
                withDestinationPath: tool
            )
        }
        let command = try #require(ScoutManagementCommand.installCarried(sha256: sha256, through: .root))
        let process = Process()
        process.executableURL = URL(filePath: "/bin/sh")
        process.arguments = ["-c", command]
        process.environment = ["PATH": bin.path(percentEncoded: false), "TMPDIR": folder.path("")]
        let (input, output) = (Pipe(), Pipe())
        process.standardInput = input
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        input.fileHandleForWriting.write(Data(#"{"request":"install"}"#.utf8) + Data("\n".utf8) + Self.binary)
        try input.fileHandleForWriting.close()
        let said = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return (process.terminationStatus, String(bytes: said, encoding: .utf8) ?? "")
    }

    @Test("The binary runs with the request only when its hash matches", arguments: checkers)
    func hashChecked(checker: String) throws {
        // Arrange
        let sha256 = ScoutManagementTests.hex(SHA256.hash(data: Self.binary))
        let other = ScoutManagementTests.hex(SHA256.hash(data: Self.binary + Data("x".utf8)))

        // Act
        let matching = try install(checker: checker, sha256: sha256)
        let mismatched = try install(checker: checker, sha256: other)

        // Assert
        #expect(matching.status == 0)
        #expect(matching.output == #"ran manage {"request":"install"}"# + "\n")
        #expect(mismatched.status != 0)
        #expect(!mismatched.output.contains("ran"))
    }
}
