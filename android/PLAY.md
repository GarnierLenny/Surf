# Google Play: listing and closed test

Paste into Play Console. Limits in brackets, checked. Images in `android/play/`.

## The rule

A personal developer account created after 13 November 2023 gets production access only after a closed test:
**12 testers or more, opted in for 14 days in a row**. Then Dashboard → Apply for production, which asks how the test
went (how testers were found, how they used it, what feedback changed). Google reviews that in up to 7 days.
Keep improving the app during the 14 days: same package, a higher `versionCode` for every upload.

## Steps, in order

1. **Create the app:** Play Console → Home → Create app. App name `Surf: Ride Out Cravings`, package name
   `com.garnierlenny.surf` (exactly: it must match the bundle's `applicationId`, and it can never change), default
   language English (United States), App, Free, tick the two declarations → Create app.
2. **If the package name is taken** (no green "available" under the field), stop before Create app and tell me the
   one you want: I change `applicationId` in `app/build.gradle.kts` and rebuild the bundle.
3. **Build the signed bundle** in Android Studio:
   - Android Studio → File (menu bar) → Open… → pick `~/Self/Surf-android/android` → Open. Wait until the bar at the
     bottom of the window stops saying "Gradle sync" (a minute the first time).
   - Build (menu bar) → Generate Signed App Bundle or APK… → choose **Android App Bundle** → Next.
   - Key store path: Create new… → path `~/.android/surf-upload.jks`, a password, alias `upload`, a key password,
     validity 25 years, First and Last Name only → OK → Next.
   - Choose **release** → Create. A notice at the bottom right says when it's done; the bundle is
     `android/app/release/app-release.aab`.
   - Keep the `.jks` and both passwords in your password manager: every update must be signed with it (Google can reset
     a lost one, but it takes days). Don't reuse Hey Sleepyhead's key: one key per app.
4. **The testers' group** (so anyone can join from one link, Hacker News included, without you adding emails):
   groups.google.com, signed in with any Google account of yours → Create group (top left) → Group name
   `Surf Android testers`, group email `surf-android-testers` (or the closest free name; it ends in
   `@googlegroups.com`) → Next → Privacy settings: Who can search for group **Anyone on the web**, Who can join group
   **Anyone can join**, Who can view conversations **Group members**, Who can post **Group managers**, Who can view
   members **Group managers** (testers don't see each other's addresses) → Create group. Its page,
   `https://groups.google.com/g/surf-android-testers`, is the link you share.
5. **Closed testing:** Test and release (left menu) → Testing → Closed testing → Create track (or Manage track on the
   default "Closed testing - Alpha") → Countries / regions: tick **all** (testers from a public post live
   anywhere) → Testers tab: choose **Google Groups**, type `surf-android-testers@googlegroups.com` → Save → Create
   new release: upload `app-release.aab`, release
   name `1.0 (2)` (the bundle's `versionCode` is 2), the notes below → Next → Save and publish (Review release → Start rollout). Google reviews the
   first release (a few hours to a few days on a new app).
6. **Send testers both links.** The opt-in link shows in the Testers tab (Copy link) only once Google has published
   the release; it is always `https://play.google.com/apps/testing/com.garnierlenny.surf`, so you can write it into a
   post before. Each tester, on their Android phone, with the Google account their Play Store uses: joins the group,
   opens the opt-in link, taps Become a tester, then installs Surf from the Play Store link on that page.
7. **Day 14 with 12 opted in:** Dashboard → Apply for production.

Every new bundle needs a higher `versionCode` in `app/build.gradle.kts` (2 now, then 3…) and a new release on the same
closed track.

## Store listing

- **App name** [30]: Surf: Ride Out Cravings
- **Short description** [80]: An urge is a wave. Ride it for 90 seconds and watch it pass.
- **App icon**: `play/icon-512.png` · **Feature graphic**: `play/feature.png` (1024 × 500) · **Phone screenshots**:
  `play/01.png` to `play/07.png`, in this order (1080 × 2160, from the emulator in demo mode, with a seeded journal).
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

- 12 must stay opted in for all 14 days: invite 15 to 20.
- Hey Sleepyhead's closed testers are the fastest start: one message with the group link and the opt-in link. Joining
  Surf's test changes nothing for Hey Sleepyhead. Someone who won't join a group: add an email list next to the group
  (Testers tab, Create email list) with their address.
- Line for a public post (Hacker News): "On Android? Surf is in a closed test: join
  https://groups.google.com/g/surf-android-testers, then https://play.google.com/apps/testing/com.garnierlenny.surf."
  Start the 12 before the post: what counts is 12 testers who each stayed opted in for 14 days in a row, so
  people joining later never slow it down.
- Then friends and family with Android phones, then tester swap communities (r/AndroidClosedTesting,
  r/TestersCommunity: you test their apps, they test yours).
- Google's production questions ask how testers used it: ask them to ride a wave or two over the two weeks, open the
  journal and the reef, and send one line of feedback. Note what you change because of it.

## Not in this build yet (iPhone has them)

In this order, during the 14 days: a fuller first run (name, timing, feelings, the mirror), check-ins (local
notifications), Surf Deep with Play Billing. The Guard needs your decision first: `GUARD.md` (options, Play policy
risk, sources). Also missing: in You, longer dives (Deep), the seas and the face picker; the earned and night seas,
export, the rating prompt.
