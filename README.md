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

## Add a character without rebuilding

1. Click **Characters folder…** in the startup window. Finder opens `~/Library/Application Support/Desktop Cleaner/Characters/`.
2. Try copying the whole [ginger-cat](Examples/Characters/ginger-cat) folder there. Its manifest should be at `Characters/ginger-cat/character.json`.
3. Click **Quit**, reopen the app, select **Ginger Cat**, and click **Demo**. To remove a character, delete its folder and reopen the app.

**Prompt for your AI assistant** (attach the example folder):

> Create a Desktop Cleaner character: an astronomer owl in a blue cloak. Follow ginger-cat and give me an owl folder with character.json, a transparent sprite.png, and a cast.png showing the owl raising a wing. Include Russian and English names. Return the folder ready to install.

Each character has its own directory. In `character.json`, set `"version": 1` and give it `"en"` and `"ru"` names of up to 48 characters each. Use `sprite.png` for the main pose. For a separate casting pose, include `cast.png` and set `"castingFrame": true`. Use single-frame PNGs up to 256 × 256 pixels and 512 KiB each. Draw your character facing right with its feet at the bottom. Folder characters use the red flash in demos. Grandpa handles real screenshot cleanup.

At startup the app loads up to 32 valid packs in folder-name order. Invalid packs and symbolic links are skipped. To share a character, add the folder under `Examples/Characters/` in your fork and open a pull request. Include a demo screenshot and the artwork credit and license.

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
