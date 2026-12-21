import CryptoKit
import Foundation

enum UpdateError: Error {
    case untrusted, download, unsupported, build, busy, restart, recovery(URL)
}

struct UpdateVersion: Comparable {
    private let parts: [Int]
    init?(_ value: String) {
        let numbers = value.split(separator: ".", omittingEmptySubsequences: false).compactMap { Int($0) }
        guard numbers.count == 3, numbers.allSatisfy({ (0...999999).contains($0) }),
              numbers.map(String.init).joined(separator: ".") == value else { return nil }
        parts = numbers
    }
    static func < (lhs: Self, rhs: Self) -> Bool { lhs.parts.lexicographicallyPrecedes(rhs.parts) }
}

struct UpdateManifest: Codable {
    let version: String
    let en: String
    let ru: String
    let digest: Data

    struct Envelope: Codable {
        let payload: Data
        let signature: Data
    }

    static let publicKey = Data(base64Encoded: "V2xcd/SamnQ+Qt5yuoQotUESLq/Rx7YuzjkYEcbgKD8=")!
    static let manifestName = "DesktopCleaner.update.json"
    static let sourceName = "DesktopCleaner.sources.json"
    static let maxManifest = 32 * 1024
    static let maxSources = 4 * 1024 * 1024

    static func verify(_ data: Data) throws -> Self {
        guard data.count <= maxManifest,
              let envelope = try? JSONDecoder().decode(Envelope.self, from: data),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey),
              key.isValidSignature(envelope.signature, for: envelope.payload),
              let manifest = try? JSONDecoder().decode(Self.self, from: envelope.payload),
              UpdateVersion(manifest.version) != nil, manifest.digest.count == 32,
              !manifest.en.isEmpty, !manifest.ru.isEmpty else { throw UpdateError.untrusted }
        return manifest
    }

    func isNewer(than current: String) throws -> Bool {
        guard let old = UpdateVersion(current), let new = UpdateVersion(version) else { throw UpdateError.unsupported }
        return new > old
    }

    // The source bundle contains only regular files. No tar links or archive paths
    // are interpreted, and no build input is written before checking the signed digest.
    func files(_ data: Data) throws -> [String: Data] {
        guard data.count <= Self.maxSources, Data(SHA256.hash(data: data)) == digest,
              let entries = try? JSONDecoder().decode([[String]].self, from: data),
              (1...256).contains(entries.count) else { throw UpdateError.untrusted }
        var files = [String: Data]()
        for entry in entries {
            guard entry.count == 2, Self.accepts(entry[0]), files[entry[0]] == nil,
                  let content = Data(base64Encoded: entry[1]) else { throw UpdateError.untrusted }
            files[entry[0]] = content
        }
        guard files["Sources/DesktopCleaner.swift"] != nil, files["build.sh"] != nil,
              files["make-icon.sh"] != nil, let info = files["Info.plist"],
              try Self.appVersion(info) == version else { throw UpdateError.untrusted }
        return files
    }

    static func appVersion(_ data: Data) throws -> String {
        guard let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
              plist["CFBundleIdentifier"] as? String == "local.antonsatasov.pixel-ded",
              plist["CFBundleExecutable"] as? String == "DesktopCleaner",
              let version = plist["CFBundleShortVersionString"] as? String,
              UpdateVersion(version) != nil else { throw UpdateError.untrusted }
        return version
    }

    static func accepts(_ path: String) -> Bool {
        if ["Info.plist", "build.sh", "make-icon.sh"].contains(path) { return true }
        return path.range(of: #"\A(Sources/[A-Za-z0-9_]+\.swift|Resources/[a-z]{2}\.lproj/InfoPlist\.strings)\z"#,
                          options: .regularExpression) != nil
    }
}
