import Darwin
import Foundation

struct DesktopPNG {
    private static let screenshotNames = ["Снимок экрана", "Screen Shot", "Screenshot"]

    let url: URL
    private let identity: FileIdentity

    static func list(in desktop: URL) throws -> [Self] {
        try FileManager.default.contentsOfDirectory(
            at: desktop,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        )
        .filter { url in
            guard url.pathExtension.lowercased() == "png" else { return false }
            let name = url.deletingPathExtension().lastPathComponent
            return screenshotNames.contains { name.range(of: $0, options: .caseInsensitive) != nil }
        }
        .compactMap { url in
            FileIdentity(at: url).map { Self(url: url, identity: $0) }
        }
        .sorted { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
    }

    var isUnchanged: Bool {
        FileIdentity(at: url) == identity
    }

    @discardableResult
    func moveToTrash() throws -> URL? {
        guard isUnchanged else { return nil }
        var trashed: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &trashed)
        return trashed as URL?
    }
}

private struct FileIdentity: Equatable {
    let volume: dev_t
    let inode: ino_t
    let birthSeconds: Int
    let birthNanoseconds: Int

    init?(at url: URL) {
        var info = stat()
        let result = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return lstat(path, &info)
        }
        guard result == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        volume = info.st_dev
        inode = info.st_ino
        birthSeconds = info.st_birthtimespec.tv_sec
        birthNanoseconds = info.st_birthtimespec.tv_nsec
    }
}
