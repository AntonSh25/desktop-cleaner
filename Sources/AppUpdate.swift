import AppKit
import Darwin

enum AppUpdate {
    private static let releases = "https://github.com/AntonSh25/desktop-cleaner/releases/"
    static var installedVersion: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    private static func fetch(_ path: String, limit: Int) async throws -> Data {
        guard let url = URL(string: releases + path) else { throw UpdateError.download }
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = 90
        config.httpShouldSetCookies = false
        config.urlCredentialStorage = nil
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let (bytes, response) = try await session.bytes(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, response.url?.scheme == "https",
              response.expectedContentLength <= limit else { throw UpdateError.download }
        var data = Data()
        for try await byte in bytes {
            guard data.count < limit else { throw UpdateError.download }
            data.append(byte)
        }
        return data
    }

    static func latest() async throws -> UpdateManifest {
        let data = try await fetch("latest/download/" + UpdateManifest.manifestName, limit: UpdateManifest.maxManifest)
        return try UpdateManifest.verify(data)
    }

    static func sources(for release: UpdateManifest) async throws -> Data {
        try await fetch("download/v\(release.version)/" + UpdateManifest.sourceName, limit: UpdateManifest.maxSources)
    }

    static func version(at app: URL) throws -> String {
        let attributes = try FileManager.default.attributesOfItem(atPath: app.path)
        guard attributes[.type] as? FileAttributeType == .typeDirectory else { throw UpdateError.unsupported }
        return try UpdateManifest.appVersion(Data(contentsOf: app.appendingPathComponent("Contents/Info.plist")))
    }

    private static func run(_ binary: String, _ args: [String], in root: URL) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binary)
        process.arguments = args
        process.currentDirectoryURL = root
        process.environment = ["PATH": "/usr/bin:/bin:/usr/sbin:/sbin", "HOME": NSHomeDirectory(),
                               "TMPDIR": NSTemporaryDirectory(), "LC_ALL": "C"]
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.standardError
        let done = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in done.signal() }
        try process.run()
        let timeout: TimeInterval = binary == "/bin/bash" ? 600 : 30
        if done.wait(timeout: .now() + timeout) == .timedOut {
            if process.isRunning { process.terminate() }
            throw UpdateError.build
        }
        guard process.terminationStatus == 0 else { throw UpdateError.build }
    }

    // The private staging directory and the existing installation share a volume.
    static func prepare(_ release: UpdateManifest, data: Data, app: URL, current: String) throws -> URL {
        guard try release.isNewer(than: current), try version(at: app) == current,
              !app.path.contains("/AppTranslocation/"), !app.path.hasPrefix("/Volumes/") else {
            throw UpdateError.unsupported
        }
        let inputs = try release.files(data)
        let root = app.deletingLastPathComponent().appendingPathComponent(".desktop-cleaner-\(UUID().uuidString)")
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        do {
            for (name, contents) in inputs {
                let file = root.appendingPathComponent(name)
                try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
                try contents.write(to: file, options: .withoutOverwriting)
            }
            try run("/usr/bin/xcode-select", ["-p"], in: root)
            try run("/bin/bash", ["build.sh"], in: root)
            let candidate = root.appendingPathComponent("Desktop Cleaner.app")
            guard try version(at: candidate) == release.version else { throw UpdateError.untrusted }
            try run("/usr/bin/codesign", ["--verify", "--strict", candidate.path], in: root)
            try run(candidate.appendingPathComponent("Contents/MacOS/DesktopCleaner").path,
                    ["--write-icon", root.appendingPathComponent("probe.png").path], in: root)
            guard fm.fileExists(atPath: root.appendingPathComponent("probe.png").path) else { throw UpdateError.build }
            return candidate
        } catch {
            try? fm.removeItem(at: root)
            throw error
        }
    }

    private static func swap(_ app: URL, _ candidate: URL) throws {
        guard renameatx_np(AT_FDCWD, app.path, AT_FDCWD, candidate.path, UInt32(RENAME_SWAP)) == 0 else {
            throw UpdateError.build
        }
    }

    // Leave the old process running until the replacement has finished launching.
    // Retain the backup even if the filesystem fails during rollback.
    @MainActor static func replace(app: URL, current: String, candidate: URL, expected: String,
                                   lock: URL, launch: (URL) async throws -> Void) async throws {
        let root = candidate.deletingLastPathComponent()
        guard root.lastPathComponent.hasPrefix(".desktop-cleaner-"),
              root.deletingLastPathComponent().standardizedFileURL.path == app.deletingLastPathComponent().standardizedFileURL.path,
              candidate.lastPathComponent == "Desktop Cleaner.app" else { throw UpdateError.unsupported }
        var discard = true
        defer { if discard { try? FileManager.default.removeItem(at: root) } }
        try FileManager.default.createDirectory(at: lock.deletingLastPathComponent(), withIntermediateDirectories: true)
        let fd = open(lock.path, O_CREAT | O_RDWR | O_CLOEXEC | O_NOFOLLOW, 0o600)
        guard fd >= 0 else { throw UpdateError.busy }
        defer { close(fd) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else { throw UpdateError.busy }
        guard try version(at: app) == current, try version(at: candidate) == expected,
              let from = UpdateVersion(current), let to = UpdateVersion(expected), to > from
        else { throw UpdateError.unsupported }
        try swap(app, candidate)
        discard = false
        do {
            try await launch(app)
            discard = true
        } catch {
            do { try swap(app, candidate) } catch { throw UpdateError.recovery(candidate) }
            discard = true
            throw UpdateError.restart
        }
    }

    @MainActor static func launch(_ app: URL) async throws {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.createsNewApplicationInstance = true
        configuration.arguments = ["--updated"]
        configuration.promptsUserIfNeeded = false
        let running = try await NSWorkspace.shared.openApplication(at: app, configuration: configuration)
        guard running.processIdentifier != getpid(), running.bundleURL?.standardizedFileURL.path == app.standardizedFileURL.path
            else { throw UpdateError.restart }
        for _ in 0..<150 {
            if running.isTerminated { throw UpdateError.restart }
            if running.isFinishedLaunching {
                try await Task.sleep(nanoseconds: 1_500_000_000)
                if !running.isTerminated { return }
                throw UpdateError.restart
            }
            try await Task.sleep(nanoseconds: 100_000_000)
        }
        running.terminate()
        throw UpdateError.restart
    }
}
