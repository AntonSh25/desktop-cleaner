# Pixel Grandpa

Pixel Grandpa is a native macOS menu bar app that tidies desktop screenshots. A pixel-art grandpa walks in with a bucket, fishes screenshots off the desktop, then picks up his bucket and walks away.

## Build and try it

The app runs on macOS 13 or later. To build it, use Xcode 15 or later or the corresponding command-line tools.

```sh
bash build.sh
```

The build creates `Пиксельный дед.app` in the project directory. The app menu is in Russian. Start the demo to see the animation without moving any files.

```sh
open -n "./Пиксельный дед.app" --args --demo
```

## Clean up the desktop

Opening the app normally starts a cleanup. You can also start one from the grandpa icon in the menu bar by choosing **Убрать PNG-скриншоты**.

The app moves visible desktop PNG files with screenshot names such as `Screenshot`, `Screen Shot`, or `Снимок экрана` to the Trash. macOS may ask for Desktop access to read the folder and Accessibility access to locate icons in Finder. If prompted, grant access and start another cleanup from the menu.

For daily cleanup, copy the app to Applications and open **Расписание…** from its menu. Check **Убирать каждый день**, select a local time, and click **Сохранить**. macOS starts the cleanup while you're signed in, even after you've quit the app. If you move the app, save the schedule again from its new location.

## Run the checks

```sh
bash test.sh
```

The checks cover screenshot selection, animation, screen coordinates, and schedule updates using temporary files and a simulated scheduler.
