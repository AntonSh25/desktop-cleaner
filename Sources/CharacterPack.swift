import Darwin
import Foundation
import ImageIO

struct CharacterPack {
    private struct Manifest: Decodable {
        let version: Int
        let en: String
        let ru: String
        let castingFrame: Bool?
    }

    let en: String
    let ru: String
    let sprite: CGImage
    let casting: CGImage?

    static let directory = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Desktop Cleaner/Characters", isDirectory: true)

    static func load(from directory: URL) -> [Self] {
        let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
        let root = open(directory.path, flags)
        guard root >= 0 else { return [] }
        defer { close(root) }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
        var packs: [Self] = []
        for name in names.sorted() where !name.hasPrefix(".") {
            if packs.count == 32 { break }
            let folder = openat(root, name, flags)
            guard folder >= 0 else { continue }
            defer { close(folder) }
            guard let data = read("character.json", in: folder, limit: 4096),
                  let spec = try? JSONDecoder().decode(Manifest.self, from: data),
                  spec.version == 1, [spec.en, spec.ru].allSatisfy(validName),
                  let sprite = image("sprite.png", in: folder) else { continue }
            let casting = spec.castingFrame == true ? image("cast.png", in: folder) : nil
            if spec.castingFrame == true && casting == nil { continue }
            packs.append(Self(en: spec.en, ru: spec.ru, sprite: sprite, casting: casting))
        }
        return packs
    }

    private static func validName(_ name: String) -> Bool {
        (1...48).contains(name.count) && !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && name.rangeOfCharacter(from: .controlCharacters) == nil
    }

    private static func read(_ name: String, in directory: Int32, limit: Int) -> Data? {
        let fd = openat(directory, name, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { return nil }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG,
              (1...Int64(limit)).contains(info.st_size),
              let data = try? handle.read(upToCount: limit + 1), data.count == info.st_size else { return nil }
        return data
    }

    private static func image(_ name: String, in directory: Int32) -> CGImage? {
        guard let data = read(name, in: directory, limit: 512 * 1024),
              let source = CGImageSourceCreateWithData(data as CFData, nil),
              CGImageSourceGetType(source) as String? == "public.png",
              CGImageSourceGetCount(source) == 1,
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [String: Any],
              let w = props[kCGImagePropertyPixelWidth as String] as? Int,
              let h = props[kCGImagePropertyPixelHeight as String] as? Int,
              (1...256).contains(w), (1...256).contains(h) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary)
    }
}
