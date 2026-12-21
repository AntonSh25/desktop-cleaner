# Desktop Cleaner

[Русский](README.ru.md) · **macOS 13+** · Apple silicon & Intel · [Release notes](https://github.com/AntonSh25/desktop-cleaner/releases/latest)

Grandpa fishes screenshots off your Mac desktop and drops them in the Trash. Review the list yourself or give him a daily fishing time. He stays behind your windows while you work.

![Grandpa reels a screenshot into the Trash](docs/cleanup-demo.gif)

## Install with one command

Press **⌘ Space**, type **Terminal** and press **Return**. Review the [installer](install.sh) before running it. It downloads the [1.8.1 source](https://github.com/AntonSh25/desktop-cleaner/tree/v1.8.1) and builds the app on your Mac.

Copy the whole line, paste it into Terminal with **⌘ V** and press **Return**.

```sh
(dc=$(curl -fsSL https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/v1.8.1/install.sh) && /bin/bash -c "$dc")
```

**If Apple asks to install Command Line Tools**, choose **Install** and review the license. Keep Terminal open. The installer waits up to an hour and continues automatically when the tools are ready. Full Xcode is optional.

![Installation guide. Paste the command, approve Apple’s tools if prompted, then choose Play demo in Desktop Cleaner.](docs/install-en.gif)

**When Grandpa appears**, click **Play demo**. The demo uses pretend icons and leaves your files alone. The app lives in `~/Applications`. Daily cleanup starts off.

## Updating Desktop Cleaner

From 1.8.0 on, click **Updates…** at the bottom of the window. Read the changes and choose **Update and restart** or **Later**. Future updates work without Terminal.

The app checks GitHub on interactive launch at most once a day. You can turn this off in **Updates…**. Scheduled cleanups never check for updates. Grandpa verifies the [signed update](docs/updates.md), builds locally and keeps your schedule and characters. If launch fails, he tries to restore your previous version. Check **Permissions…** afterwards, as macOS may request access again.

<details>
<summary>Updating, cancelling or having trouble?</summary>

- **Upgrading from 1.7.1 or earlier?** Quit Desktop Cleaner and use the command above once. If you previously installed in `/Applications`, disable the old schedule before switching. Open the new copy in `~/Applications`, check permissions and save the schedule there.
- **Cancelled Apple's dialog?** Press **Control-C** in Terminal to stop waiting. If installation times out, finish installing [Apple’s tools](https://developer.apple.com/documentation/xcode/installing-the-command-line-tools), then repeat the command.
- **No dialog or compiler error?** Check Software Update for Command Line Tools. If you use full Xcode, open it and finish setup. If macOS reports malware or damage, stop and [review Apple’s advice](https://support.apple.com/102445).
- **Trust** — this independent build is signed locally, without Developer ID or notarization. The installer does not disable macOS security or grant itself access to your desktop.

</details>

## Clean your desktop

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/window-en-dark.png">
  <img src="docs/window-en.png" alt="Screenshot review, demo and daily schedule" width="540">
</picture>

**Review screenshots…** lists matching files before you confirm a move to Trash. Selection uses a dated Russian or English screenshot name, like `Screenshot 2026-11-24 at 12.34.56.png`. A renamed file can also match. Only regular PNG files directly on the Desktop qualify. Hidden files, folders, symbolic links and files changed since review are skipped.

- **Visible icons** is the default. Grandpa checks Finder icon positions and needs both Desktop and Accessibility permissions. **Permissions…** checks these without moving files.
- **All listed files, including stacks** includes every match, even in stacks. It requires Desktop access only. Enable it separately for manual and daily cleanup.

All characters, fishing lines and labels stay behind your windows during demos and cleanup. Move a window aside to see the desktop.

Use **Stop** to interrupt a run. Restore moved files via Finder → Trash → Put Back. Mute sound in the menu bar during a run. The window stays open after manual runs.

## Schedule daily cleanup

Check permissions, open **Schedule…**, enable **Clean up every day**, choose a local time and save. Scheduling is off by default. You can quit the app. A separate scheduled process runs and exits. The window shows the next time and last result.

After sleep or login the app can catch up once on the same day. If the desktop stays unavailable for over ten minutes, check the result and run manually. Save again after relocating the app. Check background items in System Settings if the schedule is inactive. Before uninstalling, disable the schedule, quit and move the app to Trash.

## Put your own character on the desktop

Meet [Ginger Cat](Examples/Characters/ginger-cat), shown at rest and casting a spell. Two poses are enough to give a character a little personality. Add yours without rebuilding the app. In the demo, custom characters cast spells on three mock icons. Grandpa handles real screenshot cleanup.

![Ginger Cat at rest and casting a spell](docs/ginger-cat-preview.png)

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

Return to Desktop Cleaner, select your character by name and click **Play demo**. **Characters…** opens the installation folder in Finder. To try it before making a character, select the built-in **Wizard** or **Grandpa**.

Drawing by hand? A single pose needs only `character.json` and `sprite.png`. Omit `castingFrame` for that version. At startup the app loads up to 32 valid folders in name order and skips symbolic links. To remove a character, delete its folder and reopen the app. To share one, submit its folder under `Examples/Characters/` in a pull request with the artist credit and artwork license.

## Development

[Review checklist in Russian](docs/review.ru.md) · [MIT license](LICENSE)

```sh
bash test.sh
bash build.sh
bash Tests/install.sh
```
