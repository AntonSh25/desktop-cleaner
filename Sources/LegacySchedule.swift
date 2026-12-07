import Darwin
import Foundation

/// Remove the per-user job installed by versions through 1.3, including orphaned loaded jobs.
struct LegacySchedule {
    struct LaunchctlResult {
        let status: Int32
        let diagnostic: String
    }

    static let label = "local.antonsatasov.pixel-ded.schedule"
    var agentsDirectory = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/LaunchAgents", isDirectory: true)
    var run: ([String]) throws -> LaunchctlResult = runLaunchctl

    func remove() throws {
        let service = "gui/\(getuid())/\(Self.label)"
        let probe = try run(["print", service])
        switch probe.status {
        case 0:
            let result = try run(["bootout", service])
            guard [0, ESRCH, 113].contains(result.status) else { throw error(result) }
        case ESRCH, 113: break
        default: throw error(probe)
        }
        let plist = agentsDirectory.appendingPathComponent("\(Self.label).plist")
        // unlink cannot recursively remove a directory placed at the legacy path.
        if unlink(plist.path) != 0, errno != ENOENT {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }

    private func error(_ result: LaunchctlResult) -> NSError {
        NSError(domain: "launchctl", code: Int(result.status),
                userInfo: [NSLocalizedDescriptionKey: result.diagnostic])
    }

    private static func runLaunchctl(_ arguments: [String]) throws -> LaunchctlResult {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = pipe
        try process.run()
        let diagnostic = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return LaunchctlResult(status: process.terminationStatus,
                               diagnostic: String(decoding: diagnostic, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines))
    }
}
