# Desktop Cleaner

[По-русски](README.ru.md)

A native macOS app for tidying desktop screenshots. Let a pixel-art grandpa fish them into the Trash, or try a wizard with a red spell in the demo.

## Install on macOS

macOS 13 or later · Intel and Apple silicon

### Homebrew (build on your Mac)

```sh
brew tap antonsh25/desktop-cleaner https://github.com/AntonSh25/desktop-cleaner.git
brew install --formula --build-from-source antonsh25/desktop-cleaner/desktop-cleaner
desktop-cleaner
```

Requires Xcode Command Line Tools. Run `desktop-cleaner` to open the app. If you previously installed the DMG with `brew install --cask`, run `brew update` first, then use the commands above. If you use scheduled cleanup, save the schedule again from the new copy.

### From Terminal

```sh
curl -fsSL https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/main/install.sh | /bin/bash
```

Requires Xcode Command Line Tools (run `xcode-select --install` if needed). The script downloads the pinned 1.5.2 source, builds locally, installs to `~/Applications/Desktop Cleaner.app`, and opens it. No administrator access is required. To reinstall, quit the app and run the same command. If switching from another installation path, save your schedule again. [Inspect the script](install.sh).

### From Finder

**[Download Desktop Cleaner 1.5.2 for macOS (.dmg)](https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/main/downloads/Desktop-Cleaner-1.5.2.dmg)**

Open the disk image, drag Desktop Cleaner onto Applications, and launch the app from Applications. Click **Demo** to try it. Installation requires no build tools or Terminal commands.

This release has no Apple notarization. If macOS cannot verify the developer on first launch and you trust your download, go to **System Settings → Privacy & Security**, choose **Open Anyway** for Desktop Cleaner, and confirm. [Apple’s instructions](https://support.apple.com/en-us/102445).

![Grandpa catches a screenshot icon and drops it in his bucket](docs/cleanup-demo.gif)

## Schedule daily cleanup

Run a manual cleanup once and grant the requested permissions. In the startup window, select **Daily schedule…**, check **Clean up every day**, choose a local time, and click **Save**. You can then quit. While you are signed in, macOS launches cleanup and the app exits after its animation. If the Mac sleeps through the scheduled time, it may run after waking. To disable it, uncheck the box and save. Scheduling is off by default.

Choose **Wizard demo** and click **Demo** to watch a robed wizard vanish three imaginary icons with red flashes. Select **Grandpa demo** to try fishing instead. Choose **Русский** to switch languages. The app remembers your choice.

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

macOS requests Desktop access to read screenshots and Accessibility access to locate icons in Finder. The demo uses mock icons. You can review the count and names before manual cleanup. Grant Accessibility access while its dialog is open to continue. After your first successful cleanup, you can set a daily time.

Use the grandpa icon in the menu bar to mute the sound, stop picking up files, or quit immediately. After a run, grandpa walks away and the process exits. To recover a file, open Trash in Finder and choose **Put Back**.

Before uninstalling, disable daily cleanup in the schedule dialog, quit, and move the app to the Trash. You can revoke its permissions in System Settings.

## Development and sharing

```sh
bash test.sh
bash build.sh
bash package.sh
```

Building from source requires Xcode 15 or later or the corresponding Command Line Tools. The tests use temporary files and a simulated scheduler. The build script creates an app for the current Mac. The packaging script produces a universal installer at `.build/Desktop-Cleaner.dmg`.

[MIT license](LICENSE)

## Release packaging

Version changes on main and version tags publish an ad-hoc signed universal DMG. For an optional notarized build, set `SIGNING_IDENTITY` and `NOTARY_PROFILE`, then run `bash package.sh --release-dmg`.
