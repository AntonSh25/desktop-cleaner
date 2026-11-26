import Foundation

@main
struct DesktopPNGTests {
    static func main() throws {
        let fm = FileManager.default
        let sandbox = fm.temporaryDirectory.appendingPathComponent("PixelDedTest-Screenshot-\(UUID())")
        try fm.createDirectory(at: sandbox, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: sandbox) }

        func makeFile(_ name: String) throws -> URL {
            let url = sandbox.appendingPathComponent(name)
            try Data(name.utf8).write(to: url)
            return url
        }

        let first = try makeFile("Для отчёта — Снимок экрана 2026-11-24.png")
        let second = try makeFile("sCrEeN sHoT 2026-11-24.PNG")
        let third = try makeFile("Screenshot 2026-11-24.png")
        let other = try makeFile("Семейное фото.png")
        _ = try makeFile("Screenshot.jpg")
        _ = try makeFile("Снимок экрана.png.txt")
        _ = try makeFile(".hidden Screenshot.png")
        let directory = sandbox.appendingPathComponent("folder Screenshot.png", isDirectory: true)
        try fm.createDirectory(at: directory, withIntermediateDirectories: false)
        try Data().write(to: directory.appendingPathComponent("nested Screenshot.png"))
        try fm.createSymbolicLink(
            at: sandbox.appendingPathComponent("shortcut Screenshot.png"),
            withDestinationURL: other
        )

        let files = try DesktopPNG.list(in: sandbox)
        let expected = Set([first, second, third].map(\.lastPathComponent))
        let actual = Set(files.map(\.url.lastPathComponent))
        precondition(actual == expected, "Unexpected cleanup candidates: \(actual.symmetricDifference(expected))")

        let prepared = files.first { $0.url.standardizedFileURL == first.standardizedFileURL }!
        let original = first.appendingPathExtension("old")
        try fm.moveItem(at: first, to: original)
        _ = try makeFile(first.lastPathComponent)
        precondition(!prepared.isUnchanged)
        let staleTrashURL = try prepared.moveToTrash()
        precondition(staleTrashURL == nil && fm.fileExists(atPath: first.path))

        let survivor = files.first { $0.url.standardizedFileURL == second.standardizedFileURL }!
        precondition(survivor.isUnchanged)
        if CommandLine.arguments.contains("--trash") {
            let trashedURL = try survivor.moveToTrash()!
            defer { try? fm.moveItem(at: trashedURL, to: second) }
            precondition(!fm.fileExists(atPath: second.path))
            let contents = try Data(contentsOf: trashedURL)
            precondition(contents == Data(second.lastPathComponent.utf8))
            precondition(fm.fileExists(atPath: other.path))
            try fm.moveItem(at: trashedURL, to: second)
        }
        print("DesktopPNG checks passed")
    }
}
