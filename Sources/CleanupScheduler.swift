import Darwin
import Foundation

struct CleanupScheduler {
    struct Time: Codable, Equatable {
        let hour: Int
        let minute: Int

        var isValid: Bool { (0...23).contains(hour) && (0...59).contains(minute) }
        var formatted: String { String(format: "%02d:%02d", hour, minute) }

        private enum CodingKeys: String, CodingKey {
            case hour = "Hour"
            case minute = "Minute"
        }
    }

    struct LaunchctlResult {
        let status: Int32
        let diagnostic: String
    }

    enum Configuration: Equatable {
        case disabled
        case scheduled(Time)
        case inactive(Time)
        case damaged
    }

    private struct Agent: Codable {
        let label: String
        let programArguments: [String]
        let associatedBundleIdentifiers: [String]?
        let sessionType: String
        let time: Time

        private enum CodingKeys: String, CodingKey {
            case label = "Label"
            case programArguments = "ProgramArguments"
            case associatedBundleIdentifiers = "AssociatedBundleIdentifiers"
            case sessionType = "LimitLoadToSessionType"
            case time = "StartCalendarInterval"
        }
    }

    private enum Failure: LocalizedError {
        case invalidTime
        case missingConfiguration
        case launchctl(String)
        case rollback(String, String)

        var errorDescription: String? {
            switch self {
            case .invalidTime: "Enter a time between 00:00 and 23:59."
            case .missingConfiguration: "macOS still has the previous schedule. Uncheck daily cleanup and click Save, then enable it again."
            case .launchctl(let detail): "macOS could not update the schedule. \(detail)"
            case .rollback(let change, let restore): "Could not save the change. \(change)\nCould not restore the previous schedule. \(restore)"
            }
        }
    }

    static let label = "local.antonsatasov.pixel-ded.schedule"
    private let application: URL
    private let agentsDirectory: URL
    private let run: ([String]) throws -> LaunchctlResult
    private let domain = "gui/\(getuid())"
    private var service: String { "\(domain)/\(Self.label)" }
    private var plist: URL { agentsDirectory.appendingPathComponent("\(Self.label).plist") }

    init(application: URL = Bundle.main.bundleURL,
         agentsDirectory: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents", isDirectory: true),
         run: (([String]) throws -> LaunchctlResult)? = nil) {
        self.application = application
        self.agentsDirectory = agentsDirectory
        self.run = run ?? Self.runLaunchctl
    }

    func configuration() throws -> Configuration {
        guard let data = try savedPlist() else { return .disabled }
        guard let agent = try? PropertyListDecoder().decode(Agent.self, from: data),
              agent.label == Self.label, agent.time.isValid else { return .damaged }
        return try serviceIsLoaded() ? .scheduled(agent.time) : .inactive(agent.time)
    }

    func save(_ time: Time?) throws {
        let replacement: Data?
        if let time {
            guard time.isValid else { throw Failure.invalidTime }
            let bundleID = Bundle(url: application)?.bundleIdentifier
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .xml
            replacement = try encoder.encode(Agent(label: Self.label,
                                                     programArguments: ["/usr/bin/open", "-g", application.path],
                                                     associatedBundleIdentifiers: bundleID.map { [$0] },
                                                     sessionType: "Aqua",
                                                     time: time))
        } else {
            replacement = nil
        }

        try FileManager.default.createDirectory(at: agentsDirectory, withIntermediateDirectories: true)
        let directory = open(agentsDirectory.path, O_RDONLY | O_DIRECTORY | O_CLOEXEC)
        guard directory >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(directory) }
        guard flock(directory, LOCK_EX) == 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }

        let previous = try savedPlist()
        let wasLoaded = try serviceIsLoaded()
        if wasLoaded, previous == nil, replacement != nil { throw Failure.missingConfiguration }
        if previous == replacement, wasLoaded == (replacement != nil) { return }
        if wasLoaded { try requireSuccess(["bootout", service]) }

        var persisted = false
        do {
            try writePlist(replacement)
            persisted = true
            if replacement != nil { try requireSuccess(["bootstrap", domain, plist.path]) }
        } catch let failure {
            do {
                if persisted { try writePlist(previous) }
                if wasLoaded, previous != nil { try requireSuccess(["bootstrap", domain, plist.path]) }
            } catch {
                throw Failure.rollback(failure.localizedDescription, error.localizedDescription)
            }
            throw failure
        }
    }

    private func serviceIsLoaded() throws -> Bool {
        let probe = try run(["print", service])
        switch probe.status {
        case 0: return true
        case ESRCH, 113: return false
        default: throw launchctlFailure(probe)
        }
    }

    private func savedPlist() throws -> Data? {
        do {
            return try Data(contentsOf: plist)
        } catch CocoaError.fileReadNoSuchFile {
            return nil
        }
    }

    private func writePlist(_ data: Data?) throws {
        if let data {
            try data.write(to: plist, options: .atomic)
        } else {
            do {
                try FileManager.default.removeItem(at: plist)
            } catch CocoaError.fileNoSuchFile {
                return
            }
        }
    }

    private func requireSuccess(_ arguments: [String]) throws {
        let result = try run(arguments)
        guard result.status == 0 else { throw launchctlFailure(result) }
    }

    private func launchctlFailure(_ result: LaunchctlResult) -> Failure {
        .launchctl(result.diagnostic.isEmpty ? "Error code \(result.status)." : result.diagnostic)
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
