# Headroom

A small macOS menu bar app that keeps an eye on how much memory DaVinci Resolve is using.

## What it does

- Shows Resolve's memory, the Mac's used (or free) memory and swap in the menu bar.
- Charts the last 30 minutes.
- Notifies you when Resolve passes a limit you set (10 GB by default).
- **Restart Resolve**: saves the project, quits Resolve and opens it again, which frees all of its memory. Do not use it during a stabilization.
- **Reset project**: saves, closes and reopens the current project.
- Lists the apps using the most memory and the running processes, with Quit and Force Kill.

## Requirements

- macOS 26 or later
- Swift 6.2 (Xcode 26)
- DaVinci Resolve, with external scripting enabled (Preferences > System > General) for the reset and restart buttons

## Build

```bash
./build.sh --open
```

This builds the app, installs it to `~/Applications/Headroom.app` and opens it.

## License

[MIT](LICENSE)

Not affiliated with Blackmagic Design.
