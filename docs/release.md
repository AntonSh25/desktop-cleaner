**macOS 13+ · Apple silicon & Intel** · [По-русски](https://github.com/AntonSh25/desktop-cleaner/blob/v1.8.0/README.ru.md)

**Updates are now built in.** Open **Updates…** to see what changed, then choose **Update and restart** or **Later**. Checks run at most once a day when opening the app, and can be disabled. Scheduled cleanups stay offline. The app verifies signed sources before building and rolls back if the new copy fails to start.

**Обновления теперь в приложении.** С версии 1.8.0 откройте **Обновления…** и выберите **Обновить и перезапустить** или **Позже**. Для перехода с 1.7.1 и более ранних версий один раз выполните команду ниже. После обновления проверьте **Доступы…**.

## First install or upgrade from 1.7.1 and earlier

Quit any running copy. Review the [installer](https://github.com/AntonSh25/desktop-cleaner/blob/v1.8.0/install.sh), then paste this line into Terminal and press Return.

```sh
(dc=$(curl -fsSL https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/v1.8.0/install.sh) && /bin/bash -c "$dc")
```

If macOS asks for Command Line Tools, choose **Install** and review Apple's license. Leave Terminal open. The script resumes when the tools are ready, builds the app locally in `~/Applications` and opens it. Try **Play demo** with pretend icons first.

![One-command installation](https://raw.githubusercontent.com/AntonSh25/desktop-cleaner/v1.8.0/docs/install-en.gif)

The JSON assets below are for the app. You do not need to download them.
