# RadioBar

A tiny macOS menu bar app for listening to local radio. It's set to WPRB 103.3 FM (Princeton, NJ) by default and comes with a list of other New Jersey, Philadelphia and New York stations.

It's a single Swift file with no dependencies. You don't need Xcode, just the Command Line Tools.

## Features

- Sits in the menu bar. No Dock icon, no window.
- **Play / Stop** (⌘P while the menu is open). Stopping drops the buffer, so resuming is always live.
- **Mute / Unmute** (⌘M) and a volume slider.
- **Station list:** pick a station from the menu, or press ⌘1 to ⌘9 while the menu is open.
- **Now playing:** shows the song title when the station sends stream metadata.
- **Media keys and Control Center:** play/pause works. Next and previous switch stations.
- **Manage stations:** add any stream URL, remove a station, or restore the defaults.
- Remembers your last station and volume.
- Optional **Launch at Login**.
- The icon shows the state: stopped (radio), playing (radio waves) or muted (crossed-out speaker).

## Default stations

| Station | Location / format |
|---|---|
| WPRB 103.3 FM | Princeton (default) |
| WWFM 89.1 | Classical, Trenton |
| WRSU 88.7 | Rutgers |
| WXPN 88.5 | Philadelphia |
| WHYY 90.9 | NPR Philadelphia |
| WRTI 90.1 | Jazz / Classical (two streams) |
| WNYC 93.9 | NPR New York |
| WQXR 105.9 | Classical New York |
| WKCR 89.9 | Columbia University |
| WBGO 88.3 | Jazz, Newark |
| WFMU 91.1 | Freeform, Jersey City |

## Requirements

- macOS 13 Ventura or later
- Apple Silicon or Intel (the build is universal)
- Xcode Command Line Tools to build from source: `xcode-select --install`

## Build and install

```bash
git clone <this repo>
cd RadioBar
./build.sh
open ~/Applications/RadioBar.app
```

`build.sh` does the following:

1. Compiles arm64 and x86_64 binaries and merges them with `lipo`.
2. Assembles `RadioBar.app` and ad-hoc signs it.
3. Installs it to `~/Applications/RadioBar.app`, quitting any running copy first.
4. Writes a shareable `build/RadioBar.zip`.

### Putting the icon next to Siri / Control Center

macOS adds new menu bar items to the left of the existing ones. To move it, **hold ⌘ and drag the icon** to where you want it. macOS remembers the position.

## Installing a downloaded zip

The app is ad-hoc signed, not notarized, so Gatekeeper blocks it the first time you open it:

1. Unzip it and move `RadioBar.app` to `/Applications`.
2. Open it. When macOS blocks it, go to **System Settings > Privacy & Security** and click **Open Anyway**.
3. If that doesn't work, run:
   ```bash
   xattr -dr com.apple.quarantine /Applications/RadioBar.app
   ```

## Adding a station

Go to **Manage Stations > Add Station…** and enter a name and a direct stream URL (`.mp3`, `.aac`, `.m3u8`, Icecast or Shoutcast). Good places to find stream URLs:

- [radio-browser.info](https://www.radio-browser.info/)
- The station's own "listen live" or pop-up player page

To change the built-in list, edit `defaultStations` at the top of `Sources/main.swift` and run `./build.sh` again. If you've already customized your list, use **Restore Default List** to pick up the new defaults.

## Project layout

```
Sources/main.swift   # the whole app (AppKit + AVFoundation)
build.sh             # universal build, bundle, sign, install, zip
```

## Uninstall

```bash
pkill -x RadioBar
rm -rf ~/Applications/RadioBar.app
defaults delete com.ecleinjr.radiobar
```

If you turned on Launch at Login, turn it off from the menu before uninstalling.

## License

[MIT](LICENSE)
