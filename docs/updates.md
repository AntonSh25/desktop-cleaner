# In-app updates

Starting with 1.8.0, **Updates…** checks the latest GitHub Release. An interactive launch checks at most once every 24 hours by default. The checkbox in the update dialog controls this setting. A scheduled launch never makes an update request. The check downloads release metadata only. No screenshots, file lists or preferences are sent.

On confirmation the app downloads version-specific sources, checks their SHA-256 digest against the Ed25519-signed manifest, and builds in a private sibling directory with Apple’s Swift toolchain. It checks the bundle identifier, version and local code signature and runs an icon export before switching. It takes the cleanup lock for the swap and restart. The path stays the same for launchd. A failed launch triggers a swap back. If that fails, the error gives the path to the saved copy. macOS can ask for permissions again after a local build.

The initial installation still relies on the GitHub repository and the reviewed installer. The update key is pinned inside that installation. The update signature is independent of Apple Developer ID and notarization.

## Publishing a version

1. Review the changes. Increment both versions in Info.plist and update the installer, both READMEs, release guide and Updates/notes.json. Keep the version in the form major.minor.patch.
2. On the release Mac, run `bash Tools/update.sh sign`. Back up the signing key at `~/.local/share/desktop-cleaner-release/ed25519.key` securely offline. Keep it out of Git, build artifacts and CI. Losing the key requires users to bootstrap a new trust key manually.
3. Run `bash Tools/update.sh verify && bash build.sh && bash test.sh && bash Tests/install.sh && bash Tests/update.sh`. On an interactive Mac also run `bash Tests/window.sh` and `bash Tests/update.sh --launch`. The update test uses a temporary app with an older version number. It simulates launchd registration and a failed launch.
4. Commit the matching Updates/DesktopCleaner.update.json with the reviewed inputs before pushing main and the matching vX.Y.Z tag. Sign again whenever build inputs or release notes change. GitHub Actions recreates the source bundle, checks its signature and runs the update tests before publishing both JSON assets.
5. After publication run `bash Tests/update.sh --live --launch` on that checkout. It checks the public downloads against the verified local release and opens and closes only the upgraded test copy.

Keep the asset names, source format, supported paths and signing key compatible with previously shipped clients. Plan a bridge release before changing the protocol.
