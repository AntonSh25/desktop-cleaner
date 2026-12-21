**macOS 13+ · Apple silicon & Intel** · [По-русски](https://github.com/AntonSh25/desktop-cleaner/blob/v1.7.0/README.ru.md)

Grandpa has a new lakeside home. Review your screenshots first, preview a character without touching files, or choose a daily cleanup time. The window follows your Mac’s light or dark appearance.

## Install or update

Quit any running copy. Review the [installer](https://github.com/AntonSh25/desktop-cleaner/blob/v1.7.0/install.sh), then paste this line into Terminal and press Return.

```sh
(dc=$(curl -fsSL https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/v1.7.0/install.sh) && /bin/bash -c "$dc")
```

If macOS asks for Command Line Tools, choose **Install** and review Apple's license. Leave Terminal open. The script resumes when the tools are ready, builds the app locally in `~/Applications` and opens it. Try **Play demo** with pretend icons first.

![One-command installation](https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/v1.7.0/docs/install-en.gif)

This release adds automatic waiting for Apple’s tools and illustrated installation guides in English and Russian. [See the guide](https://github.com/AntonSh25/desktop-cleaner/blob/v1.7.0/README.md#install-with-one-command) for timeouts and moving an existing schedule to the new copy.
