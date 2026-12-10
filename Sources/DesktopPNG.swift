import Darwin
import Foundation

struct DesktopPNG {
    // Match the dated prefix used by macOS, including older English names.
    private static let screenshotName = try! NSRegularExpression(
        pattern: #"^(?:Снимок экрана|Screen Shot|Screenshot)\h+(?:—\h+)?[0-9]{4}-[0-9]{2}-[0-9]{2}(?:\s+(?:(?:at|в)\s+)?[0-9]{1,2}[.:][0-9]{2}[.:][0-9]{2}(?:\s*[AP]M)?)?(?: \([0-9]+\))?\z"#,
        options: .caseInsensitive)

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
            return screenshotName.firstMatch(in: name, range: NSRange(name.startIndex..., in: name)) != nil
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
    let modifiedSeconds: Int
    let modifiedNanoseconds: Int
    let size: off_t
    let birthNanoseconds: Int

    init?(at url: URL) {
        var info = stat()
        let result = url.withUnsafeFileSystemRepresentation { path in
            guard let path else { return Int32(-1) }
            return lstat(path, &info)
        }
        guard result == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        modifiedSeconds = info.st_mtimespec.tv_sec
        modifiedNanoseconds = info.st_mtimespec.tv_nsec
        size = info.st_size
        volume = info.st_dev
        inode = info.st_ino
        birthSeconds = info.st_birthtimespec.tv_sec
        birthNanoseconds = info.st_birthtimespec.tv_nsec
    }
}
