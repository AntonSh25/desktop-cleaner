import AppKit

@main
struct UpdateTests {
    static func reject(_ operation: () throws -> Void) {
        do { try operation(); fatalError("Unexpectedly accepted invalid update") } catch {}
    }

    @MainActor static func main() async throws {
        let fm = FileManager.default
        let cwd = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
        let output = cwd.appendingPathComponent(".build/update")
        let signed = try Data(contentsOf: output.appendingPathComponent(UpdateManifest.manifestName))
        var data = try Data(contentsOf: output.appendingPathComponent(UpdateManifest.sourceName))
        var release = try UpdateManifest.verify(signed)
        if CommandLine.arguments.contains("--live") {
            let remote = try await AppUpdate.latest()
            precondition(remote.version == release.version && remote.digest == release.digest)
            release = remote
            data = try await AppUpdate.sources(for: remote)
            print("Downloaded signed GitHub release", remote.version)
        }
        let old = "1.7.1"
        let newer = try release.isNewer(than: old)
        let same = try release.isNewer(than: release.version)
        let older = try release.isNewer(than: "99.0.0")
        precondition(newer && !same && !older && UpdateVersion("1.10.0")! > UpdateVersion("1.9.9")!)
        for invalid in ["", "1.2", "1.2.3-beta", "01.2.3", "1..2.3", "1.2.-1"] {
            precondition(UpdateVersion(invalid) == nil)
        }
        for invalid in ["../build.sh", "/build.sh", "Resources/../../build.sh", "Sources/evil.sh", "Sources/a.swift\n"] {
            precondition(!UpdateManifest.accepts(invalid))
        }
        let env = try JSONDecoder().decode(UpdateManifest.Envelope.self, from: signed)
        let changed = UpdateManifest.Envelope(payload: env.payload + Data([32]), signature: env.signature)
        let tampered = try JSONEncoder().encode(changed)
        reject { _ = try UpdateManifest.verify(tampered) }
        reject { _ = try UpdateManifest.verify(Data(count: UpdateManifest.maxManifest + 1)) }
        reject { _ = try release.files(data + Data([32])) }
        let files = try release.files(data)
        precondition(files["Sources/AppUpdate.swift"] != nil)
        print("Verified version ordering, signature, digest and source restrictions")

        let root = cwd.appendingPathComponent(".build/Update Test \(UUID())", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        let app = root.appendingPathComponent("Desktop Cleaner.app", isDirectory: true)
        let lock = root.appendingPathComponent("cleanup.lock")
        let info = app.appendingPathComponent("Contents/Info.plist")
        try fm.copyItem(at: cwd.appendingPathComponent(app.lastPathComponent), to: app)
        let previous = try String(contentsOf: info, encoding: .utf8).replacingOccurrences(of: release.version, with: old)
        try Data(previous.utf8).write(to: info)
        let time = CleanupScheduler.Time(hour: 18, minute: 15)
        var loaded = false
        let scheduler = CleanupScheduler(application: app, agentsDirectory: root) { args in
            switch args.first {
            case "print": return .init(status: loaded ? 0 : 113, diagnostic: "")
            case "bootstrap": loaded = true
            default: fatalError("Unexpected launchctl command")
            }
            return .init(status: 0, diagnostic: "")
        }
        try scheduler.save(time, byName: true)
        let marker = root.appendingPathComponent(CleanupScheduler.label + ".plist")
        let saved = try Data(contentsOf: marker)
        let characters = root.appendingPathComponent("Characters")
        try fm.copyItem(at: cwd.appendingPathComponent("Examples/Characters"), to: characters)
        let packs = CharacterPack.load(from: characters).map { $0.en }
        precondition(!packs.isEmpty)
        reject { _ = try AppUpdate.prepare(release, data: data, app: app, current: release.version) }
        reject { _ = try AppUpdate.prepare(release, data: Data(), app: app, current: old) }
        let built = try await Task.detached { [release, data] in
            try AppUpdate.prepare(release, data: data, app: app, current: old)
        }.value
        func duplicate() throws -> URL {
            let folder = root.appendingPathComponent(".desktop-cleaner-\(UUID())", isDirectory: true)
            try fm.createDirectory(at: folder, withIntermediateDirectories: false)
            let copy = folder.appendingPathComponent(app.lastPathComponent)
            try fm.copyItem(at: built, to: copy)
            return copy
        }
        let fd = open(lock.path, O_CREAT | O_RDWR, 0o600)
        precondition(fd >= 0 && flock(fd, LOCK_EX | LOCK_NB) == 0)
        do {
            try await AppUpdate.replace(app: app, current: old, candidate: duplicate(), expected: release.version, lock: lock) { _ in
                fatalError("Updated during cleanup")
            }
            fatalError("Expected lock failure")
        } catch UpdateError.busy {}
        close(fd)
        do {
            try await AppUpdate.replace(app: app, current: old, candidate: duplicate(), expected: release.version, lock: lock) { url in
                let installed = try AppUpdate.version(at: url)
                precondition(installed == release.version)
                throw UpdateError.restart
            }
            fatalError("Expected failed launch")
        } catch UpdateError.restart {}
        let restored = try String(contentsOf: info, encoding: .utf8)
        precondition(restored == previous)
        print("Verified cleanup exclusion and rollback after failed launch")
        try await AppUpdate.replace(app: app, current: old, candidate: built, expected: release.version, lock: lock) { url in
            if CommandLine.arguments.contains("--launch") {
                try await AppUpdate.launch(url)
                let apps = NSRunningApplication.runningApplications(withBundleIdentifier: "local.antonsatasov.pixel-ded")
                guard let testApp = apps.first(where: { $0.bundleURL?.standardizedFileURL.path == url.standardizedFileURL.path })
                    else { throw UpdateError.restart }
                precondition(testApp.terminate())
                for _ in 0..<50 where !testApp.isTerminated { try await Task.sleep(nanoseconds: 100_000_000) }
                precondition(testApp.isTerminated)
                print("Launched and closed the updated test app through macOS")
            } else {
                let process = Process()
                process.executableURL = url.appendingPathComponent("Contents/MacOS/DesktopCleaner")
                let icon = root.appendingPathComponent("icon.png")
                process.arguments = ["--write-icon", icon.path]
                try process.run()
                process.waitUntilExit()
                precondition(process.terminationStatus == 0 && fm.fileExists(atPath: icon.path))
            }
        }
        let version = try AppUpdate.version(at: app)
        let schedule = try Data(contentsOf: marker)
        let status = try scheduler.configuration()
        let byName = try scheduler.byName()
        precondition(status == .scheduled(time) && byName && schedule == saved)
        precondition(CharacterPack.load(from: characters).map { $0.en } == packs)
        print("Verified saved schedule, cleanup mode and custom characters")
        let debris = try fm.contentsOfDirectory(atPath: root.path).filter { $0.hasPrefix(".desktop-cleaner-") }
        precondition(version == release.version && debris.isEmpty)
        print("Update passed", old, "->", version)
    }
}
