# Desktop Cleaner

[По-русски](README.ru.md)

A pixel-art grandpa walks onto your Mac desktop, casts a fishing line, and reels your screenshots into the Trash. Call him in when the desktop gets crowded, or give him a regular time to make his rounds.

**Who would you put on your desktop?** Draw your cat or ask an AI agent to invent a character. In the demo, your creation walks on screen and makes a mock icon disappear with a wave.

![Grandpa catches a screenshot icon and drops it in his bucket](docs/cleanup-demo.gif)

## Install on macOS

macOS 13 or later · Intel and Apple silicon

```sh
curl -fsSL https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/main/install.sh | /bin/bash
```

Requires Xcode Command Line Tools (run `xcode-select --install` if needed). The script downloads the pinned 1.5.2 source, builds locally, installs to `~/Applications/Desktop Cleaner.app`, and opens it. No administrator access is required. To reinstall, quit the app and run the same command. If switching from another installation path, save your schedule again. [Inspect the script](install.sh).

## Put your own character on the desktop

Meet [Ginger Cat](Examples/Characters/ginger-cat), shown at rest and casting a spell. Two poses are enough to give a character a little personality. Add yours without rebuilding the app. In the demo, custom characters cast spells on three mock icons. Grandpa handles real screenshot cleanup.

![Ginger Cat at rest](Examples/Characters/ginger-cat/sprite.png) ![Ginger Cat casting](Examples/Characters/ginger-cat/cast.png)

**Copy this prompt into an agent that can access files on your Mac.** Swap the first line for your own character idea.

```text
My character is an astronomer owl in a blue cloak. When casting, she raises a wing holding a star chart.
Create and install this pixel-art character for the Desktop Cleaner demo on my Mac.

Open ~/Library/Application Support/Desktop Cleaner/Characters/ on my Mac. Expand ~ to the current user's home directory. Create the directory if needed. Make a new, unused subfolder for the character, such as astronomer-owl. This is the user's data folder; the app's source code is not required.

Put three files directly inside the new subfolder:
- character.json — JSON with version (the number 1), en and ru (display names of up to 48 characters each), and castingFrame (true).
- sprite.png — the resting pose, facing right, feet at the bottom.
- cast.png — the same character casting, drawn at the same scale.

Use a transparent background for both poses. Each image must be a single-frame PNG, at most 256 × 256 pixels and 512 KiB. Check the JSON, image format, dimensions and file sizes. Tell me the absolute path you installed the character to and the name to select in the app.
```

Click **Quit**, reopen Desktop Cleaner, select your character by name, and click **Demo**. **Characters folder…** opens the installation folder in Finder. To try it before making a character, select the built-in **Wizard demo** or **Grandpa demo**.

Drawing by hand? A single pose needs only `character.json` and `sprite.png`. Omit `castingFrame` for that version. At startup the app loads up to 32 valid folders in name order and skips symbolic links. To remove a character, delete its folder and reopen the app. To share one, submit its folder under `Examples/Characters/` in a pull request with the artist credit and artwork license.

## Clean your desktop

Choose **Clean Up Screenshots** to move matching files to the macOS Trash. The app looks only at visible, regular PNG files directly on the Desktop with a dated English or Russian screenshot name, such as `Screenshot 2026-11-24 at 12.34.56.png`. Selection uses the filename. A matching name can also belong to a manually created file. Hidden files, folders and symbolic links are skipped.

macOS requests Desktop access to read screenshots and Accessibility access to locate icons in Finder. The demo uses mock icons. You can review the count and names before manual cleanup. Grant Accessibility access while its dialog is open to continue. After your first successful cleanup, you can set a daily time.

Use the grandpa icon in the menu bar to mute the sound, stop picking up files, or quit immediately. After a run, grandpa walks away and the process exits. To recover a file, open Trash in Finder and choose **Put Back**.

Before uninstalling, disable daily cleanup in the schedule dialog, quit, and move the app to the Trash. You can revoke its permissions in System Settings.

## Schedule daily cleanup

Run a manual cleanup once and grant the requested permissions. In the startup window, select **Daily schedule…**, check **Clean up every day**, choose a local time, and click **Save**. You can then quit. While you are signed in, macOS launches cleanup and the app exits after its animation. If the Mac sleeps through the scheduled time, it may run after waking. To disable it, uncheck the box and save. Scheduling is off by default.

## Development and sharing

```sh
bash test.sh
bash build.sh
```

Building from source requires Xcode 15 or later or the corresponding Command Line Tools. The tests use temporary files and a simulated scheduler. The build script creates an app for the current Mac.

[MIT license](LICENSE)
