import Foundation
import CryptoKit

/// The signing operation runs only on the maintainer's Mac. CI rebuilds the
/// source bundle from its checkout and verifies the committed signature.
@main
struct Release {
    static func main() throws {
        let fm = FileManager.default
        let root = URL(fileURLWithPath: fm.currentDirectoryPath, isDirectory: true)
        let output = root.appendingPathComponent(".build/update", isDirectory: true)
        try fm.createDirectory(at: output, withIntermediateDirectories: true)
        let manifest = root.appendingPathComponent("Updates/\(UpdateManifest.manifestName)")
        var paths = ["Info.plist", "build.sh", "make-icon.sh"]
        for dir in ["Sources", "Resources"] {
            for path in try fm.subpathsOfDirectory(atPath: dir) where !path.hasPrefix(".") {
                let name = dir + "/" + path
                let attrs = try fm.attributesOfItem(atPath: name)
                if attrs[.type] as? FileAttributeType == .typeDirectory { continue }
                guard attrs[.type] as? FileAttributeType == .typeRegular, UpdateManifest.accepts(name)
                    else { throw UpdateError.unsupported }
                paths.append(name)
            }
        }
        let entries = try paths.sorted().map { name in
            [name, try Data(contentsOf: root.appendingPathComponent(name)).base64EncodedString()]
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.withoutEscapingSlashes, .sortedKeys]
        let sources = try encoder.encode(entries)
        let version = try UpdateManifest.appVersion(Data(contentsOf: root.appendingPathComponent("Info.plist")))
        let notes = try JSONDecoder().decode([String:String].self, from: Data(contentsOf: root.appendingPathComponent("Updates/notes.json")))
        if Array(CommandLine.arguments.dropFirst()) == ["sign"] {
            let keyURL = fm.homeDirectoryForCurrentUser.appendingPathComponent(".local/share/desktop-cleaner-release/ed25519.key")
            let key = try Curve25519.Signing.PrivateKey(rawRepresentation: Data(contentsOf: keyURL))
            guard key.publicKey.rawRepresentation == UpdateManifest.publicKey else { throw UpdateError.untrusted }
            let release = UpdateManifest(version: version, en: notes["en"] ?? "", ru: notes["ru"] ?? "",
                                         digest: Data(SHA256.hash(data: sources)))
            let payload = try encoder.encode(release)
            let envelope = UpdateManifest.Envelope(payload: payload, signature: try key.signature(for: payload))
            try encoder.encode(envelope).write(to: manifest, options: .atomic)
        }
        let data = try Data(contentsOf: manifest)
        let release = try UpdateManifest.verify(data)
        let files = try release.files(sources)
        guard release.version == version, release.en == notes["en"], release.ru == notes["ru"] else { throw UpdateError.untrusted }
        try sources.write(to: output.appendingPathComponent(UpdateManifest.sourceName), options: .atomic)
        try data.write(to: output.appendingPathComponent(UpdateManifest.manifestName), options: .atomic)
        print("Verified signed release \(version), \(files.count) build inputs.")
    }
}
