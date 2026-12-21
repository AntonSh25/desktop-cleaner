# Desktop Cleaner

[По-русски](README.ru.md)

A pixel-art grandpa walks onto your Mac desktop, casts a fishing line, and reels your screenshots into the Trash. Call him in when the desktop gets crowded, or give him a regular time to make his rounds.

**Who would you put on your desktop?** Draw your cat or ask an AI agent to invent a character. In the demo, your creation walks on screen and makes a mock icon disappear with a wave.

![Grandpa catches a screenshot icon and drops it in his bucket](docs/cleanup-demo.gif)

## Install on macOS

**[Download Desktop Cleaner 1.6.1 for Mac](https://github.com/AntonSh25/desktop-cleaner/releases/download/v1.6.1/Desktop-Cleaner.dmg)** · [SHA-256 checksum](https://github.com/AntonSh25/desktop-cleaner/releases/download/v1.6.1/SHA256SUMS.txt)

macOS 13 or later · Apple silicon and Intel

1. Open the DMG and drag the app to Applications. For updates, quit first and replace your existing copy in its original folder, including `~/Applications` for Terminal installs.
2. Launch the installed copy. This independent build is ad-hoc signed without Developer ID or Apple notarization. If macOS cannot verify the developer, check the source and follow [Apple’s instructions](https://support.apple.com/102445) only for a trusted copy. Stop if macOS reports damage or malware.
3. Choose **Play** to try the animation with mock icons. After updating, review **Permissions…** and the schedule.

To build locally, use Xcode 15+ or matching Command Line Tools. The [installer](install.sh) builds tag v1.6.1 into `~/Applications` without administrator access. Review the script before running it.

```sh
curl -fsSL https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/main/install.sh -o install-desktop-cleaner.sh
less install-desktop-cleaner.sh
bash install-desktop-cleaner.sh
```

## Clean your desktop

![Desktop Cleaner window](docs/window-en.png)

**Review screenshots…** lists matching files before you confirm a move to Trash. Selection uses a dated Russian or English screenshot name, like `Screenshot 2026-11-24 at 12.34.56.png`. A renamed file can also match. Only regular PNG files directly on the Desktop qualify. Hidden files, folders, symbolic links and files changed since review are skipped.

- **Visible icons** is the default. Grandpa checks Finder icon positions and needs both Desktop and Accessibility permissions. **Permissions…** checks these without moving files.
- **Match by name** includes every match, even in stacks. It requires Desktop access only. Enable it separately for manual and daily cleanup.

Manual and scheduled cleanup animate behind your windows, on the exposed desktop. Only the demo plays in front of other apps.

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

Return to Desktop Cleaner, select your character by name and click **Play**. **Characters folder…** opens the installation folder in Finder. To try it before making a character, select the built-in **Wizard** or **Grandpa**.

Drawing by hand? A single pose needs only `character.json` and `sprite.png`. Omit `castingFrame` for that version. At startup the app loads up to 32 valid folders in name order and skips symbolic links. To remove a character, delete its folder and reopen the app. To share one, submit its folder under `Examples/Characters/` in a pull request with the artist credit and artwork license.

## Development

[Review checklist in Russian](docs/review.ru.md) · [MIT license](LICENSE)

```sh
bash test.sh
bash build.sh
bash Tests/install.sh
bash package.sh
```
