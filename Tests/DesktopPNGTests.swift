import Foundation

@main
struct DesktopPNGTests {
    static func main() throws {
        let fm = FileManager.default
        let sandbox = fm.temporaryDirectory.appendingPathComponent("DesktopCleanerTest-Screenshot-\(UUID())")
        try fm.createDirectory(at: sandbox, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: sandbox) }

        func makeFile(_ name: String) throws -> URL {
            let url = sandbox.appendingPathComponent(name)
            try Data(name.utf8).write(to: url)
            return url
        }

        let first = try makeFile("Снимок экрана 2026-11-24 в 12.34.56.png")
        _ = try makeFile("Для отчёта — Снимок экрана 2026-11-24.png")
        _ = try makeFile("Screenshot design.png")
        _ = try makeFile("Screenshot 2026-11-24 product design.png")
        let withTime = try makeFile("Screenshot 2026-11-24 at 1.34.56 PM (2).png")
        let localized = try makeFile("Снимок экрана — 2026-12-08 в 17.24.01.png")
        _ = try makeFile("Снимок экрана — 2026-12-08 заметки.png")
        let second = try makeFile("sCrEeN sHoT 2026-11-24.PNG")
        let third = try makeFile("Screenshot 2026-11-24.png")
        let other = try makeFile("Семейное фото.png")
        _ = try makeFile("Screenshot.jpg")
        _ = try makeFile("Снимок экрана.png.txt")
        _ = try makeFile(".Screenshot 2026-11-27.png")
        let directory = sandbox.appendingPathComponent("Screenshot 2026-11-25.png", isDirectory: true)
        try fm.createDirectory(at: directory, withIntermediateDirectories: false)
        try Data().write(to: directory.appendingPathComponent("nested Screenshot.png"))
        try fm.createSymbolicLink(
            at: sandbox.appendingPathComponent("Screenshot 2026-11-26.png"),
            withDestinationURL: other
        )

        let files = try DesktopPNG.list(in: sandbox)
        let expected = Set([first, second, third, withTime, localized].map(\.lastPathComponent))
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
        try Data("edited screenshot".utf8).write(to: second)
        precondition(!survivor.isUnchanged)
        print("DesktopPNG checks passed")
    }
}
