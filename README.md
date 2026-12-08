# KeyClick

Typing sounds for your Mac. KeyClick lives in the menu bar and plays a key sound on every key press, in any app. A web playground lets you try the same sound packs in the browser.

Themed after a Sky Blue MacBook: pale aluminium surfaces, one blue indicator light, controls that look like they would click. See [DESIGN.md](DESIGN.md).

> The app and the web page are in Romanian for now. The code and docs are in English.

## What it does

- Plays a sound on every key press in any app, with no noticeable delay (16-voice playback, so fast typing doesn't cut sounds off).
- Six sound profiles, each shown with the real waveform of its sound. Pick one and hear a preview.
- Volume with snap points, optional sound on mouse click, launch at login.
- Light and dark appearance.
- Private by design: the key listener is listen-only, nothing is recorded, stored or sent anywhere, and the Mac app makes no network calls. The whole listener is in `handleEvent` in [macos/AppDelegate.swift](macos/AppDelegate.swift).

## Sounds

**This repo ships no sound files.** Add your own to `sounds/`; the expected layout is in [sounds/README.md](sounds/README.md). Without them the app builds and runs, but stays silent. Only use sounds you have the right to use and share.

## Mac app

Requirements: macOS 13 or newer on Apple Silicon, and the Xcode Command Line Tools (`xcode-select --install`). Full Xcode is not needed.

```bash
macos/build.sh
cp -R KeyClick10FF.app /Applications/
open /Applications/KeyClick10FF.app
```

The build is ad-hoc signed and made on your own machine, so there is no download to quarantine and nothing to notarize.

### Accessibility permission

macOS only lets an app see key presses after you allow it:

1. Open **System Settings → Privacy & Security → Accessibility** (and **Input Monitoring** if macOS asks for it).
2. Switch on **KeyClick 10FF**. If it is not in the list, press **+** and pick `/Applications/KeyClick10FF.app`.

Grant it to the copy in `/Applications`, not to a build in another folder. The build pins its code signature requirement to the bundle id, so the permission survives rebuilds. If you upgrade from an older build that did not do this and the app stays silent, remove KeyClick from the list with **–** and add it again.

If the panel says the permission is missing, the app retries on its own every couple of seconds, so you do not need to restart it.

### Checking a build

```bash
# Opens the real panel, cycles through every profile and both appearances, then quits.
KeyClick10FF.app/Contents/MacOS/KeyClick10FF --ui-test-cycle

# Renders the panel to PNG files without opening a window.
# Needs all six sound packs in sounds/, because the cards draw each pack's real waveform.
KeyClick10FF.app/Contents/MacOS/KeyClick10FF --snapshot /tmp/keyclick-shots
```

Test runs use a separate settings store and never install the key listener.

## Web playground

```bash
python3 -m http.server 8765
```

Then open <http://localhost:8765/web/index.html>. Serve from the repo root, because the page loads sounds from `/sounds/`. It is plain HTML, CSS and JavaScript with no build step.

## Layout

```
macos/        menu-bar app (Swift + AppKit + SwiftUI), build.sh, icon generator
web/          playground (index.html, styles.css, app.js)
sounds/       your sound files go here (not included)
DESIGN.md     design direction shared by both surfaces
```

The Mac app is built with plain `swiftc`, no Xcode project and no dependencies.

## License

[MIT](LICENSE) for the code and design documents. Sound files you add are under their own authors' terms.
