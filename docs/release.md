**macOS 13+ · Apple silicon & Intel** · [По-русски](https://github.com/AntonSh25/desktop-cleaner/blob/v1.8.1/README.ru.md)

**Characters stay on your desktop.** Grandpa, the Wizard and custom characters now appear behind app windows even in the demo. Move a window aside to see them. In 1.8.0, choose **Updates… → Update and restart**.

**Все герои остаются на рабочем столе.** Теперь даже в демо персонажи, леска и подписи видны только за окнами приложений. В версии 1.8.0 нажмите **Обновления… → Обновить и перезапустить**. Проверьте доступы после обновления.

## First install or upgrade from 1.7.1 and earlier

Quit any running copy. Review the [installer](https://github.com/AntonSh25/desktop-cleaner/blob/v1.8.1/install.sh), then paste this line into Terminal and press Return.

```sh
(dc=$(curl -fsSL https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/v1.8.1/install.sh) && /bin/bash -c "$dc")
```

If macOS asks for Command Line Tools, choose **Install** and review Apple's license. Leave Terminal open. The script resumes when the tools are ready, builds the app locally in `~/Applications` and opens it. Try **Play demo** with pretend icons first.

![One-command installation](https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/v1.8.1/docs/install-en.gif)

The JSON assets below are for the app. You do not need to download them.
