# Pixel Grandpa

Pixel Grandpa is a native macOS menu bar app that tidies desktop screenshots. A pixel-art grandpa walks in with a bucket, fishes screenshots off the desktop, then picks up his bucket and walks away.

## Build and try it

The app runs on macOS 13 or later. To build it, use Xcode 15 or later or the corresponding command-line tools.

```sh
bash build.sh
```

The build creates `Pixel Grandpa.app` in the project directory. Start the demo to see the animation without moving any files.

```sh
open -n "./Pixel Grandpa.app" --args --demo
```

## Clean up the desktop

Opening the app normally starts a cleanup. You can also start one from the grandpa icon in the menu bar by choosing **Clean Up PNG Screenshots**.

The app recognizes English and Russian screenshot names and moves matching visible desktop PNG files to the Trash. macOS may ask for Desktop access to read the folder and Accessibility access to locate icons in Finder. If prompted, grant access and start another cleanup from the menu.

For daily cleanup, copy the app to Applications and open **Schedule…** from its menu. Check **Clean Up Every Day**, select a local time, and click **Save**. macOS starts the cleanup while you're signed in, even after you've quit the app. If you move the app, save the schedule again from its new location.

## Run the checks

```sh
bash test.sh
```

The checks cover screenshot selection, animation, screen coordinates, and schedule updates using temporary files and a simulated scheduler.
