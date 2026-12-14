# Google Play: listing and open test

Paste into Play Console. Limits in brackets, checked. Images in `android/play/`.

## Where things stand (14 Dec)

Surf sits under an **organization** developer account (Play Console home: "Compte d'organisation"), so the 12 testers ×
14 days rule for new personal accounts doesn't apply. Plan (his call, 14 Dec): an **open test** first (anyone can
install from Surf's Play page, labelled early access; feedback stays private and doesn't touch the rating), then
production by promoting the same build when it's ready.

Done in Play Console on 14 Dec: the app (`com.garnierlenny.surf`), privacy policy, ads (none), app access (nothing
restricted), target audience (18+), data safety (no data), advertising ID (no), government app (no), financial
features (none), health (stress management and relaxation only), category Health & Fitness, store listing text (draft),
open testing track with all 178 countries and unlimited testers, content rating (IARC, sent 14 Dec: ESRB Teen,
PEGI 12, USK 12, 12+ elsewhere, Brazil 14+; declared: text references to recreational drugs, alcohol and tobacco, rarely
shown, and one suggestive text reference, the "Porn" urge; no purchases yet, so redo it when Surf Deep ships on Android).

## Left, in order

1. **Build the signed bundle** in Android Studio:
   - Android Studio → File (menu bar) → Open… → pick `~/Self/Surf-android/android` → Open. Wait until the bar at the
     bottom of the window stops saying "Gradle sync" (a minute the first time).
   - Build (menu bar) → Generate Signed App Bundle or APK… → choose **Android App Bundle** → Next.
   - Key store path: Create new… → path `~/.android/surf-upload.jks`, a password, alias `upload`, a key password,
     validity 25 years, First and Last Name only → OK → Next.
   - Choose **release** → Create. A notice at the bottom right says when it's done; the bundle is
     `android/app/release/app-release.aab`.
   - Keep the `.jks` and both passwords in your password manager: every update must be signed with it (Google can reset
     a lost one, but it takes days). Don't reuse Hey Sleepyhead's key: one key per app.
2. ~~Images~~: done 14 Dec. Grow users (left menu) → Store presence → Store listings → Default store listing → Graphics: drag in
   `play/icon-512.png`, `play/feature.png`, `play/01.png` to `play/06.png` → Save.
3. ~~Contact email~~: done 14 Dec, the Play account's Gmail (Store settings → Store listing contact details, public).
4. ~~Content rating~~: done 14 Dec (see above). Redo it (App content → Content rating → Answer the new questionnaire)
   when Android gets in-app purchases.
5. ~~Professional status~~: done 14 Dec (professional, inherited from the account, confirmed at app level). App content → its card. Confirming shows your trader details publicly on Surf's page.
6. ~~The release~~: `2 (1.0)` sent for review on the open testing track, 14 Dec (13 changes; one warning: no native debug
   symbols, fixable with `ndk { debugSymbolLevel = "SYMBOL_TABLE" }` in the next build). Test and release → Testing → Open testing → Create new release → upload `app-release.aab`, release
   name `1.0 (2)` (the bundle's `versionCode` is 2), the notes below → Next → Save → Publishing overview → Send for
   review. Google reviews a new app in a few hours to a few days.
7. **Once it's live**, Surf's page `https://play.google.com/store/apps/details?id=com.garnierlenny.surf` installs for
   anyone. That's the link for surfurge.com's Google Play badge and the HN post. Optional: Open testing → Testers →
   a feedback email or URL for testers.

Every new bundle needs a higher `versionCode` in `app/build.gradle.kts` (2 now, then 3…) and a new release on the open
testing track. Production later: Open testing → Releases → Promote release → Production.

## Store listing

- **App name** [30]: Surf: Ride Out Cravings
- **Short description** [80]: An urge is a wave. Ride it for 90 seconds and watch it pass.
- **App icon**: `play/icon-512.png` · **Feature graphic**: `play/feature.png` (1024 × 500, the app's sea, no device:
  Play asks for none) · **Phone screenshots**: `play/01.png` to `play/06.png`, in this order (1080 × 1920, 9:16, the
  size Play's recommendations ask for): home, dive, peak note, journal, reef, You. Built with stageshow from emulator
  captures; source and how to redo them in `play/slides/`.
- **Category**: Health & Fitness · **Contact email**: yours (it's public) · **Privacy policy**:
  https://lennygarnier.com/apps/surf/privacy (it says nothing leaves the phone, which holds on Android too).

**Full description** [4000]:

```text
An urge is a wave. It rises, peaks and passes, usually within minutes, if you ride it instead of giving in.

Surf turns that into something you can do in the moment. When a craving hits, open Surf and ride one wave for 90 seconds. The sea carries you down and gently back up, and you breathe with it. Most of the pull is gone by the time you surface.

No streak to break. No lectures. No account.

EVERY WAVE COUNTS
Every wave you ride leaves something on your reef, even the ones you lose. Nothing resets after a slip, so a bad day never wipes out the good ones. 42 pieces to find, and none of them can be bought.

YOUR WAVES, IN YOUR JOURNAL
Rate the pull before and after, name what pulled at you, and see your week drawn as swells on the water. Leave a line on any wave. Write a note to your future self, and it comes back at the peak of a wave.

WHAT YOU CAN SURF
Scrolling, vaping, smoking, drinking, weed, snacking, shopping, betting, or a wave without a name.

WHY 90 SECONDS
Surf is built on urge surfing, a technique from Mindfulness-Based Relapse Prevention (Bowen, Marlatt). Cravings are not commands. They come and go on their own, and watching one pass makes the next one easier to sit with. A short pause before acting on an impulse leads people to drop many of those impulses, and putting a feeling into words lowers its intensity: rating your urge is a small version of that.

Surf is honest about its limits. This research is about attention and craving in general, not proof that Surf will change your habits. Surf makes no medical claims. It's a tool for the moment, not a cure.

PRIVATE BY DESIGN
Everything stays on your phone. No account, no server, no analytics, no ads. Surf works offline: it doesn't even ask for internet access.

Ride the urge. Watch it pass.
```

The description lists only what the Android build has. Add the Surf Deep paragraph (from `native/AppStore.md`, with
"Google Play" for "Apple Account") when Play Billing ships, and the check-ins one when they do.

**Release notes, 1.0 (2)** [500]: First test build: the 90-second dive, your two ratings, the journal, your reef, and
You, where you set your breathing pace and the ocean sound. Tell me anything that feels off.

## App content

- **Privacy policy**: the URL above.
- **Ads**: No.
- **App access**: All functionality is available without special access (no account, no login).
- **Content rating** (IARC): category Utility, Productivity, Communication or Other. Violence, sexuality, language,
  gambling, controlled substances shown or used: No. References to drugs, alcohol or tobacco: **Yes**, text only (the
  urges you can name: vape, smoke, drink, weed), never shown, never encouraged; the "Bet" and "Porn" chips are names
  of urges to ride out, not gambling or sexual content. Users interact or share content: No. Shares location: No.
  Digital purchases: No (change it when Surf Deep ships). Unrestricted internet: No. Expect about Teen / PEGI 12,
  close to the iPhone's rating.
- **Target audience**: 18 and over (vaping, drinking and betting are adult topics, and it keeps Surf out of the
  Families policy). Appeals to children: No.
- **Health apps** declaration: Surf is a self-help breathing tool for cravings with no medical claims and no health
  data. Tick the closest wellness category the form offers (stress management and relaxation, or mental and
  behavioural health if it's listed for self-help tools), nothing clinical.
- **News app**: No · **Government app**: No · **Financial features**: none.
- **Advertising ID**: No (checked: the release manifest has no `AD_ID` permission).

### Data safety

**No data collected, no data shared.** Checked in the release build: its only permission is `VIBRATE` (the first
run's wave under your thumb); it has no `INTERNET` permission and no SDK, so nothing can leave the phone. The
waves, notes and reef live in one file in the app's private storage. Android's own backup may copy that file into the
user's Google account, end-to-end encrypted; Surf never receives it, which Play doesn't count as collection by the
app. So: "Does your app collect or share any of the required user data types?" → **No**. The form then skips the
encryption and deletion questions.

## Testers

- No minimum and no group: the Play link installs for anyone. Share it with Hey Sleepyhead's testers, friends with
  Android phones, and the HN post.
- Line for a public post: "On Android? Surf is in early access on Google Play:
  https://play.google.com/store/apps/details?id=com.garnierlenny.surf"
- Feedback from the open test arrives privately in Play Console (Ratings and reviews → Testing feedback), and through
  the feedback email or URL if you set one.

## Not in this build yet (iPhone has them)

In this order, during the open test: a fuller first run (name, timing, feelings, the mirror), check-ins (local
notifications), Surf Deep with Play Billing. The Guard needs your decision first: `GUARD.md` (options, Play policy
risk, sources). Also missing: in You, longer dives (Deep), the seas and the face picker; the earned and night seas,
export, the rating prompt.
