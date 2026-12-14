# Surf for Android, Play Store images: rehearsal

Built with the stageshow skill (14 Dec 2026). Source runs from `~/.claude/skills/stageshow/examples/surf-play/` (kit
import `../../kit`, captures in `img/`, `sea.js` copied from `website/assets/`); this folder keeps a copy of the code
and the seed (`surf.json`). Output: `../01.png` to `../06.png` (1080 × 1920) and `../feature.png` (1024 × 500), RGB,
no alpha.

- **Closest gold:** the iOS 2.0 slides (`examples/surf-slides`, built from `dynamic-island` / `phones`). Kept: the
  deep-sea ground, the two-line headline over one quiet line, one shadow for the set, copy on the phone's own gutter.
  Changed: a 9:16 stage (540 × 960, filmed at 2x), the kit's `android` (Pixel) frame with its punch-hole, Android-only
  features (no Guard, check-ins, seas or Deep).
- **Screens:** emulator captures of the debug build (AVD `sleepy`, 1080 × 2400, demo-mode status bar 9:41 with full
  wifi and battery, the Safety Center notification snoozed), seeded with `surf.json` pushed to `files/surf.json` via
  `run-as`. Dive and peak note are frames 19 s and 53 s into a 90 s dive. Each sits in the phone as an `<img>`.
- **The cut:** the phone runs ~82px (10%) off the foot, at 90.3% of the screen: just above the tab bar on every
  screen, which is also where "The urge passed" sits on the dive, so the line falls in open water everywhere.
- **Feature graphic:** no device (Play's guidance). The app's sea drawn by `sea.js` at the home depth (fixed time
  41000 ms so the still repeats), the site's foam line on the front swell, "An urge is a wave." in the sky, "Ride out
  cravings in 90 seconds." in the water, all centred away from the edges.
- **Gate lines left, on purpose:** `empty pane` (the checker doesn't count a full-screen `<img>` as content) and `ends
  84px short of the right edge` (the side gutter is the store layout's, same on every slide). The iOS set shipped with
  the same two.
- **Play rules checked** (support.google.com/googleplay/android-developer/answer/9866151): 9:16 at 1080 px, taglines
  well under 20% of the image, no banned words ("free", "#1", "new", calls to action), full status-bar icons, UI first.
- **Not checked:** how Play crops the feature graphic in every surface (its figure of cutoff zones didn't load); no
  localized sets.

To redo: boot the emulator, `adb install` the debug APK, push `surf.json`, enter demo mode, capture with
`adb exec-out screencap -p`, drop the PNGs in the example's `img/`, then
`node scripts/film.mjs "http://localhost:5199/?capture=surf-play&still=1" --select "#slide-<id> .ss-stage" --still --pad 0`
for each of `home dive note journal reef private feature`.
