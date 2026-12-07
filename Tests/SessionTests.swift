import Foundation

@main
struct SessionTests {
    static func main() throws {
        let suite = UUID().uuidString
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        precondition(AppLanguage.preferred(defaults: defaults, languages: ["ru-RU"]) == .ru)
        precondition(AppLanguage.preferred(defaults: defaults, languages: ["fr"]) == .en)
        AppLanguage.en.save(to: defaults)
        precondition(AppLanguage.preferred(defaults: defaults, languages: ["ru"]) == .en)

        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(suite)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: false)
        defer { try? FileManager.default.removeItem(at: directory) }
        let plist = directory.appendingPathComponent(LegacySchedule.label + ".plist")
        var loaded = false
        var denyRemoval = false
        let schedule = LegacySchedule(agentsDirectory: directory) { args in
            precondition(args.count == 2 && args[1] == "gui/\(getuid())/\(LegacySchedule.label)")
            switch args[0] {
            case "print": return .init(status: loaded ? 0 : 113, diagnostic: "")
            case "bootout":
                precondition(loaded)
                if denyRemoval { return .init(status: 1, diagnostic: "denied") }
                loaded = false
                return .init(status: 0, diagnostic: "")
            default: preconditionFailure("Unexpected launchctl operation")
            }
        }
        try schedule.remove()
        for hasFile in [false, true] {
            for isLoaded in [false, true] {
                loaded = isLoaded
                if hasFile { try Data().write(to: plist) }
                try schedule.remove()
                precondition(!loaded && !FileManager.default.fileExists(atPath: plist.path))
            }
        }
        try Data().write(to: plist)
        loaded = true
        denyRemoval = true
        do {
            try schedule.remove()
            preconditionFailure("Expected bootout failure")
        } catch {
            precondition(FileManager.default.fileExists(atPath: plist.path))
        }
        print("Language and legacy schedule checks passed")
    }
}
