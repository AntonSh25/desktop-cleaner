import Foundation

@main
struct CharacterPackTests {
    static func main() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let example = URL(fileURLWithPath: "Examples/Characters/ginger-cat")
        let folder = root.appendingPathComponent("cat")
        precondition(CharacterPack.load(from: root).isEmpty)
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        try fm.copyItem(at: example, to: folder)
        try fm.createSymbolicLink(at: root.appendingPathComponent("link"), withDestinationURL: folder)
        let packs = CharacterPack.load(from: root)
        precondition(packs.count == 1 && packs[0].ru == "Рыжий кот" && packs[0].casting != nil)
        let cast = folder.appendingPathComponent("cast.png")
        try fm.removeItem(at: cast)
        precondition(CharacterPack.load(from: root).isEmpty)
        try Data(#"{"version":1,"en":"Cat","ru":"Кот"}"#.utf8).write(to: folder.appendingPathComponent("character.json"))
        precondition(CharacterPack.load(from: root).count == 1)
        let sprite = folder.appendingPathComponent("sprite.png")
        try fm.removeItem(at: sprite)
        try fm.createSymbolicLink(at: sprite, withDestinationURL: example.appendingPathComponent("sprite.png"))
        precondition(CharacterPack.load(from: root).isEmpty)
        print("Character folder discovery and PNG checks passed")
    }
}
