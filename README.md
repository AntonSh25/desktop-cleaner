# Desktop Cleaner

[По-русски](README.ru.md)

A native macOS app for tidying desktop screenshots. Let a pixel-art grandpa fish them into the Trash, or try a wizard with a red spell in the demo.

## Try it

On a Mac running macOS 13 or later, download and extract the source ZIP from GitHub or clone the repository. Install Xcode 15 or later or the corresponding Command Line Tools. In Terminal, open the project directory and run:

```sh
bash build.sh
open "./Desktop Cleaner.app"
```

Choose **Wizard demo** and click **Demo** to watch a robed wizard vanish three imaginary icons with red flashes. Select **Grandpa demo** to try fishing instead. Choose **Русский** to switch languages. The app remembers your choice. You can move the built app to Applications and double-click it next time.

## Clean your desktop

Choose **Clean Up Screenshots** to move matching files to the macOS Trash. The app looks only at visible, regular PNG files directly on the Desktop with a dated English or Russian screenshot name, such as `Screenshot 2026-11-24 at 12.34.56.png`. Selection uses the filename. A matching name can also belong to a manually created file. Hidden files, folders and symbolic links are skipped.

macOS may request Desktop access to list and move files, and Accessibility access to locate icons in Finder. Only real cleanup uses these permissions. If prompted, grant access in System Settings → Privacy & Security, then reopen the app and choose cleanup. An icon must be visible on a connected screen. Files whose identity or position has changed before pickup are skipped.

Use the grandpa icon in the menu bar to mute the sound, stop picking up files, or quit immediately. After a run, grandpa walks away and the process exits. To recover a file, open Trash in Finder and choose **Put Back**.

There is no network client, telemetry, login item or daily scheduler. On launch, the app checks for its previous daily cleanup job and removes it if present. If macOS reports a migration error, resolve it before uninstalling. To uninstall, quit and move the app to the Trash. You can revoke its permissions in System Settings.

## Development and sharing

```sh
bash test.sh
bash build.sh
```

The tests use temporary files and a simulated legacy scheduler. The build uses Apple system frameworks and produces a locally signed app for the build Mac’s architecture. Share the source with friends so they can build on their Macs. The local build has no Developer ID signature or Apple notarization.

[MIT license](LICENSE)
