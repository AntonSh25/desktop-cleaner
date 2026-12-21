import AppKit

/// Separate bundle + job, with no path to the user's desktop.
@main
struct LaunchProbe {
    @MainActor static func main() throws {
        let root = Bundle.main.bundleURL.deletingLastPathComponent()
        let desktop = root.appendingPathComponent("Fixture", isDirectory: true)
        let scheduler = CleanupScheduler(agentsDirectory: root, label: Bundle.main.bundleIdentifier!)
        let defaults = UserDefaults.standard
        let file = desktop.appendingPathComponent("Screenshot 2025-12-31 at 12.34.56.png")
        switch CommandLine.arguments.dropFirst().first {
        case "--install":
            try FileManager.default.createDirectory(at: desktop, withIntermediateDirectories: false)
            try Data("sample".utf8).write(to: file)
            try Data("keep".utf8).write(to: desktop.appendingPathComponent("Family.png"))
            let time = Calendar.current.dateComponents([.hour, .minute], from: Date().addingTimeInterval(70))
            let when = CleanupScheduler.Time(hour: time.hour!, minute: time.minute!)
            try scheduler.save(when, byName: true)
            print("Installed separate LaunchAgent for \(when.formatted)")
        case "--hold":
            let app = NSApplication.shared
            app.setActivationPolicy(.regular)
            let delegate = CleanerApp(scheduler: scheduler, desktop: desktop)
            delegate.chooseSession()
            let deadline = Date().addingTimeInterval(120)
            while Date() < deadline && !FileManager.default.fileExists(atPath: root.appendingPathComponent("finished").path) {
                RunLoop.main.run(until: Date().addingTimeInterval(0.25))
            }
            guard app.windows.contains(where: { $0 is HomeWindow && $0.isVisible }) else { exit(1) }
            print("Interactive window stayed open during the independent scheduled run")
        case "--scheduled":
            let app = NSApplication.shared
            app.setActivationPolicy(.accessory)
            let delegate = CleanerApp(scheduler: scheduler, desktop: desktop)
            app.delegate = delegate
            withExtendedLifetime(delegate) { app.run() }
        case "--verify":
            let result = defaults.string(forKey: "dailyResult") ?? "missing"
            print(result)
            let survivor = try Data(contentsOf: desktop.appendingPathComponent("Family.png"))
            guard survivor == Data("keep".utf8), !FileManager.default.fileExists(atPath: file.path),
                  let last = defaults.object(forKey: "dailyStart") as? Date,
                  try !scheduler.due(now: Date(), lastRun: last) else { exit(1) }
        case "--remove":
            try scheduler.save(nil)
            defaults.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
        default: exit(2)
        }
    }
}
