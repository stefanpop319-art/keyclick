# sounds/

This repo does not ship sound files. Add your own here; the Mac app and the web
playground both read this folder. Anything that is missing is simply silent, so
you can fill in as little or as much as you like.

Only use sounds you have the right to use and share.

## Layout

```
sounds/
├── keys/                 default pack ("10FastFingers")
│   ├── a.mp3 … z.mp3     one file per letter
│   ├── space.mp3
│   └── backspace.mp3
├── correct-alt.mp3       web playground only: correct word
├── error.mp3             web playground only: typo
└── packs/
    ├── nk-creams/        6 files:  1.wav … 6.wav
    ├── akko-lavenders/   10 files: 1.wav … 10.wav
    ├── tealios-v2/       10 files: 1.wav … 10.wav
    ├── cherrymx-blue-pbt/ 10 files: 1.wav … 10.wav
    └── typewriter/       6 files:  1.wav … 6.wav
```

Each pack plays a random file from its folder on every key press, never the same
one twice in a row. The Mac app also accepts `.mp3` files in a pack folder. The
web page expects `.wav` named `1.wav`, `2.wav`, and so on, and the file counts
listed above (see `PACKS` in `web/app.js`).

To add a new pack, add an entry to `availablePacks` in `macos/SoundEngine.swift`
and to `PACKS` in `web/app.js`, then drop its files in `packs/<id>/`.
