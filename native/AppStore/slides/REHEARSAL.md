# Surf 2.0 App Store slides: rehearsal

Built with the stageshow skill. Source runs from `~/.claude/skills/stageshow/examples/surf-slides/` (kit import
`../../kit`, captures in `img/`); this folder keeps a copy of the code and `seed.py`. Output: `../screenshots/`,
seven 1320 × 2868 RGB PNGs, uploaded to 2.0's 6.9" set on 10 Dec.

- **Closest gold:** `dynamic-island` / `phones` (a kit phone pinned under copy on a calm ground). Kept: the kit
  `Phone` in true points, `LockScreen` + `Notification` at true iOS size, one ground and one shadow for the set.
  Changed: a portrait App Store stage (660 × 1434, filmed at 2x), a two-line headline over one quiet line.
- **Screens:** five are Simulator captures of 2.0 (iPhone 17 Pro, `seed.py`: 82 days, 106 waves, Sunlit) laid as the
  phone's screen surface. Two are built from the kit because the Simulator can't show them: the lock screen check-in
  (CheckIns.swift's copy, the real app icon) and the Guard's shield (ShieldLook.swift's words and colours).
- **Film lines left, on purpose:** `ends 70px short of the right edge` (the side gutter is the App Store layout's,
  10.6%, same on every slide) · `empty pane` (the capture is the screen's background, not a child) · `notification
  opens within a gutter` (nothing opens; it's a static lock screen). The phone runs only ~50px off the bottom, under
  the 10% the skill asks for, so "The urge passed" stays whole.
- **Not checked:** the shield is drawn from Apple's shield layout, not a device capture; compare it with a real one
  from the phone. No compact design or motion: App Store screenshots are fixed-size stills. Status bars read 09:41
  (the Simulator's 24-hour locale).
