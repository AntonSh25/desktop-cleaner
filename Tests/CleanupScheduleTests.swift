import Foundation

@main
struct CleanupScheduleTests {
    static func main() throws {
        let files = FileManager.default
        let directory = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? files.removeItem(at: directory) }
        let application = directory.appendingPathComponent("Пиксельный дед.app", isDirectory: true)
        let applicationID = "local.pixel-grandpa.schedule-check"
        let contents = application.appendingPathComponent("Contents", isDirectory: true)
        try files.createDirectory(at: contents, withIntermediateDirectories: true)
        let info = try PropertyListSerialization.data(fromPropertyList: ["CFBundleIdentifier": applicationID],
                                                      format: .xml, options: 0)
        try info.write(to: contents.appendingPathComponent("Info.plist"))
        let agent = directory.appendingPathComponent("\(CleanupScheduler.label).plist")
        var loaded = false
        var failNextBootstrap = false
        let scheduler = CleanupScheduler(application: application, agentsDirectory: directory) { arguments in
            switch arguments[0] {
            case "print":
                return .init(status: loaded ? 0 : 113, diagnostic: "")
            case "bootout":
                precondition(loaded)
                loaded = false
            case "bootstrap":
                precondition(!loaded && arguments.last == agent.path && files.fileExists(atPath: agent.path))
                if failNextBootstrap {
                    failNextBootstrap = false
                    return .init(status: 5, diagnostic: "Bootstrap failed")
                }
                loaded = true
            default:
                preconditionFailure("Unexpected launchctl arguments: \(arguments)")
            }
            return .init(status: 0, diagnostic: "")
        }

        let first = CleanupScheduler.Time(hour: 20, minute: 30)
        var utc = Calendar(identifier: .gregorian)
        utc.timeZone = .gmt
        let now = utc.date(from: DateComponents(year: 2026, month: 12, day: 7, hour: 20, minute: 29))!
        let tonight = now.addingTimeInterval(60)
        precondition(first.nextRun(after: now, calendar: utc) == tonight)
        precondition(first.nextRun(after: tonight, calendar: utc) == tonight.addingTimeInterval(86400))
        precondition(!first.isDue(at: now, saved: now, lastRun: nil, calendar: utc))
        precondition(first.isDue(at: tonight, saved: now, lastRun: nil, calendar: utc))
        precondition(!first.isDue(at: tonight.addingTimeInterval(600), saved: tonight, lastRun: nil, calendar: utc))
        precondition(!first.isDue(at: tonight.addingTimeInterval(600), saved: now, lastRun: tonight, calendar: utc))
        precondition(first.isDue(at: tonight.addingTimeInterval(87000), saved: now, lastRun: tonight, calendar: utc))
        let changed = CleanupScheduler.Time(hour: 7, minute: 15)
        try expect(.disabled, in: scheduler)
        try scheduler.save(first)
        try expect(.scheduled(first), in: scheduler)
        precondition(loaded)
        let previous = try Data(contentsOf: agent)
        var plist = try PropertyListSerialization.propertyList(from: previous, format: nil) as! [String: Any]
        precondition(plist["ProgramArguments"] as? [String] == [application.path + "/Contents/MacOS/DesktopCleaner", "--scheduled"])
        precondition(plist["StartCalendarInterval"] as? [String: Int] == ["Hour": 20, "Minute": 30])
        precondition(plist["AssociatedBundleIdentifiers"] as? [String] == [applicationID])
        precondition(plist["RunAtLoad"] as? Bool == true)
        let moved = CleanupScheduler(application: directory.appendingPathComponent("New.app"), agentsDirectory: directory) { _ in
            .init(status: 0, diagnostic: "")
        }
        try expect(.inactive(first), in: moved)
        plist["ProgramArguments"] = ["/usr/bin/open", "-g", "-a", application.path, "--args", "--scheduled"]
        plist.removeValue(forKey: "RunAtLoad")

        plist.removeValue(forKey: "AssociatedBundleIdentifiers")
        let legacyPlist = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
        try legacyPlist.write(to: agent)
        try expect(.inactive(first), in: scheduler)

        try scheduler.migrateLegacyIfLoaded()
        try expect(.scheduled(first), in: scheduler)
        let migrated = try Data(contentsOf: agent)
        precondition(migrated == previous)
        loaded = false
        try expect(.inactive(first), in: scheduler)
        try scheduler.save(first)
        try expect(.scheduled(first), in: scheduler)

        failNextBootstrap = true
        do {
            try scheduler.save(changed)
            preconditionFailure("A failed bootstrap must be reported")
        } catch {
            let restored = try Data(contentsOf: agent)
            precondition(loaded && restored == previous, "A failed edit must restore the earlier job")
        }

        try scheduler.save(changed, byName: true)
        let named = try scheduler.byName()
        precondition(named)
        try expect(.scheduled(changed), in: scheduler)
        try Data("damaged".utf8).write(to: agent)
        try expect(.damaged, in: scheduler)
        try scheduler.save(nil)
        try expect(.disabled, in: scheduler)
        precondition(!loaded && !files.fileExists(atPath: agent.path))
        print("Cleanup schedule checks passed")
    }

    private static func expect(_ expected: CleanupScheduler.Configuration, in scheduler: CleanupScheduler) throws {
        let configuration = try scheduler.configuration()
        precondition(configuration == expected)
    }
}
