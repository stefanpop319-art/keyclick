# KeyClick — design direction

One product, two surfaces: the macOS menu-bar app (main product) and the web playground. Both follow this file.

## Direction: "Sky Blue aluminium"

KeyClick is themed after a MacBook (M5, Sky Blue finish). It should look like it came in the box with that machine: bead-blasted pale-blue aluminium, a precise machined edge, one cool sky-blue indicator light, engraved labels, tactile keycap-like controls. Calm, dense, confident. Every control looks like it would *click*.

- Depth from layered surfaces and hairline borders with a soft top highlight (like light catching an anodised chamfer), not from big blurry shadows.
- One accent colour, used semantically: it means "live / on / selected". Nothing decorative gets the accent.
- Numbers are always monospaced with tabular figures, like a readout.
- Motion is short and physical (press-down, spring back), never floaty.
- No gradients-on-text, no glow blobs, no emoji, no purple, no warm/orange tones.

## Palette

Both themes are first-class. Light is the "Sky Blue aluminium" look itself; dark is the same machine at night (deep blue-graphite, sky-blue light).

| Token | Dark | Light | Meaning |
|---|---|---|---|
| `bg` | `#0B0F14` | `#E6ECF2` | window / page |
| `surface-1` | `#121921` | `#F1F5F9` | panels |
| `surface-2` | `#19222C` | `#FBFCFE` | raised controls, cards |
| `surface-3` | `#232E3A` | `#D8E1EA` | pressed / track |
| `hairline` | `rgba(200,225,255,0.08)` | `rgba(28,52,80,0.11)` | borders |
| `highlight` | `rgba(220,236,255,0.06)` | `rgba(255,255,255,0.95)` | 1px top inner edge on raised surfaces |
| `text` | `#EAF1F8` | `#16212C` | primary text |
| `text-muted` | `#8696A8` | `#5A6B7D` | labels |
| `text-faint` | `#4B5868` | `#A0AFBE` | disabled, untyped words |
| `signal` | `#8CC8F5` | `#2F7FC6` | accent: live / on / selected (sky blue) |
| `signal-soft` | `rgba(140,200,245,0.14)` | `rgba(47,127,198,0.12)` | selected backgrounds |
| `on-signal` | `#0B1A28` | `#FFFFFF` | text/thumb on a `signal` fill |
| `ok` | `#7BD88F` | `#2F9E4F` | correct |
| `err` | `#FF6B6B` | `#D93A3A` | wrong |

App icon: a pale Sky Blue aluminium tile (soft vertical sheen from `#DCE6EF` to `#B9CADA`), a lighter keycap with an ink-blue serif "K", and one small `#2F7FC6` LED.

## Type

System fonts only (the app is offline; no web fonts, no network).

- **UI**: SF Pro (`-apple-system`, `system-ui`). Weights 400 / 500 / 600.
- **Readouts & typing text**: SF Mono (`ui-monospace, "SF Mono", Menlo`), tabular figures.
- **Display accent**: New York (`ui-serif`) for the product wordmark and big result numbers' labels only. Sparingly.
- Small engraved labels: 10–11px, weight 600, letter-spacing +0.06em, uppercase, `text-muted`. Use these as section labels (like panel engravings), at most one per section.

## Shape & spacing

- Radii: 6 (small controls), 10 (cards / segmented), 14 (panels). Not one radius everywhere.
- Spacing scale: 4, 8, 12, 16, 24, 32, 48. Tighter inside groups, looser between groups.
- Raised surface recipe: `surface-2` fill + `hairline` border + 1px `highlight` inner top edge + a tight shadow (`0 1px 2px rgba(0,0,0,0.4)` dark, `0 1px 2px rgba(28,52,80,0.10)` light).

## Motion

- Press: scale 0.97, 90ms ease-out; release: spring back ~180ms.
- State changes: 150–220ms, `cubic-bezier(0.16, 1, 0.3, 1)`.
- Respect reduced motion (web: `prefers-reduced-motion`; macOS: `accessibilityDisplayShouldReduceMotion`).

## Voice

Romanian UI copy, short and plain. Product name: **KeyClick**. Sound profile names stay as they are.

## Hard constraint: sounds

The sound files and the default 10FastFingers playback behaviour are frozen. No file under `sounds/` changes, and the audio engine logic (buffer loading, key mapping, pack selection, combo pitch formula, default volumes) stays exactly as it is.
