# Surf, native (M1: same Surf, in Swift)

Swift and SwiftUI, iOS 17+, iPhone, portrait, dark. Full parity with the Expo 1.0(.1) app in `../src`,
which stays as it is. Plan: `../PLAN-2.0.md`.

## Build

Open `Surf.xcodeproj` (or regenerate it with `xcodegen` from `project.yml`). Xcode 26 needs Apple's Metal
Toolchain once, for the wordmark shader: `xcodebuild -downloadComponent MetalToolchain`.

Tests: `xcodebuild test -scheme Surf -destination 'platform=iOS Simulator,name=iPhone 17 Pro'`. They feed the
store two AsyncStorage folders written like 1.0 writes them (`SurfTests/Fixtures/make.js`).

## Where things are

| File | What |
|---|---|
| `Store.swift` | the one `@Observable` store (`surf.json` in Application Support) and the 1.0 migration |
| `DiveScene.swift` | the sea: every layer of `DiveScene.tsx`, same numbers and order, in one `Canvas` |
| `Wordmark.metal` | the SURF refraction (was SkSL) |
| `Sound.swift`, `Kit.swift` | ambience mixing, haptics, timed values, shared pieces |
| `SurfApp.swift` | the layers over the one sea, the `surf://ride` link, the Guard intro |
| `*View.swift` | onboarding, ride, journal, settings and Deep, about and Guard, themes |

1.0 data moves on first launch from `Application Support/com.garnierlenny.surf/RCTAsyncLocalStorage_V1`
(`surf-store-v1`). The old folder is never written or deleted.

Left out on purpose: RevenueCat (StoreKit 2 in M2, so Deep shows "not available"), 1.0's dead code, the
Expo template files.

## Compare on your phone, next to 1.0 (the gate before M2)

1. **Your data:** with 1.0 installed and a few waves ridden, run this build on the phone from Xcode (it
   installs over 1.0). No onboarding; the reef, the journal (with any note), your breath pace and sound
   setting are all there.
2. **Home:** the SURF wordmark: size, the slow bob, how the letters bend under the waterline. Sun, swells,
   foam line.
3. **Icons:** SF Symbols replace 1.0's Lucide icons (brush, book, shield, gear, arrows, close). Keep or redraw?
4. **Onboarding:** the plunge between steps (speed streaks, text sliding 34 pt), and the 10 steps' copy.
5. **Headlines:** big titles sit a touch looser than 1.0 (SwiftUI can't tighten line height on iOS 17).
6. **The ride:** breath pace and haptics, the filaments, the descent landing on the sand at 90 s, and the
   sound: surface waves, bubbles down deep, the piano only on the home, silent with the mute switch.
7. **The reveal:** the three taps, the traced wave, the reef item sprouting.
8. **Journal, Settings, Themes, About, Guard:** layout and feel, the heatmap, a note that sticks.
9. **Reduce Motion on** (Settings > Accessibility > Motion): gentle slides, 0.15 parallax.
10. **Larger Text on:** text now scales (1.0 didn't); check nothing breaks at the biggest size you use.
