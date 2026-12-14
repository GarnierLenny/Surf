# Product

<!-- impeccable:product-schema 1 -->

## Platform

web

(This record serves surfurge.com, the landing page in `website/`. The product itself is the Surf app: native iOS in
`native/` (SwiftUI, 2.0) and native Android in `android/` (Kotlin + Compose, open test from Dec 2026).)

## Users

People caught by an urge in the moment: scrolling, vaping, smoking, drinking, weed, snacking, shopping, betting, or a
wave without a name. Adults (the app targets 18+). The page speaks to them first (his call, 14 Dec 2026). The launch
audience on 5 Jan 2027 is Hacker News (laptops, many Android users); they get a plain "how it works, privacy, pricing"
part further down, not the lead.

## Product Purpose

Surf turns urge surfing into something you can do in the moment: when a craving hits, open Surf and ride one wave for
90 seconds; the sea carries you down and back up and you breathe with it. Most of the pull is gone by the time you
surface. Success for the page: a visitor understands that in seconds, recognizes their own urge, and installs.

## Positioning

An urge is a wave, ridden in a 90-second dive through an illustrated sea, with no streak, no account, and nothing that
leaves the phone. Every wave leaves a piece on your reef, even the ones you lose; nothing resets after a slip.

## Operating Context

The app is opened in the worst moment of a craving, often at night, one-handed. The page is read on a laptop from a
Hacker News link, or on a phone from a shared link or the App Store / Play listing.

## Capabilities and Constraints

Source of truth for features and wording: `native/AppStore.md` (iOS 2.0) and `android/PLAY.md` (Android).
- iOS 2.0: the free 90-second dive; rating the pull before and after; naming the urge; the journal (week as swells,
  a line on any wave); a note to your future self that comes back at the peak of a wave; the reef (42 pieces, none can be
  bought); seas earned by riding; opt-in check-ins that never name the urge; Guard (Screen Time: when a guarded app opens
  a wave rises first; two apps free; Surf gets only opaque tokens); the You tab.
- Surf Deep (iOS only, optional): guard every app, 3 and 5 minute dives, patterns, four night seas. $19.99 a year with a
  7-day free trial, $3.99 a month, or $49.99 once. The paywall opens only when the user taps a Deep feature.
- Android (open test, early access): the dive, ratings, journal, reef, You (breathing pace, sound). No Guard, check-ins
  or Deep yet. The Android build has no internet permission at all.
- The site is one static `index.html` plus `assets/`, no build step, deployed by uploading `website/`.

## Brand Commitments

- Name: "Surf: Ride Out Cravings" (2.0). The SURF wordmark standing in the water, the sea's palette, the reef pieces and
  the app's own audio are Surf's.
- Voice: plain, warm, honest about limits. Never write "fight", "beat" or "resist". No streaks, nothing resets after a
  slip. No guilt after giving in. The 90-second dive is free forever.
- Science: urge surfing from Mindfulness-Based Relapse Prevention (Bowen, Marlatt); "usually within minutes"; "not proof
  that Surf will change your habits. Surf makes no medical claims."
- Store text and the site carry no personal details of the account holder.

## Evidence on Hand

- iOS 2.0 App Store screenshots and slides: `native/AppStore/screenshots/`, `native/AppStore/slides/`.
- Android Play screenshots: `android/play/01.png` to `06.png` (stageshow slides, source in `android/play/slides/`); reef piece drawings: `android/app/src/main/res/drawable/piece_*.xml`
  (from the iOS SVGs).
- App icon, OG image, the app's audio loops: `website/assets/`.
- No testimonials, ratings, press or user numbers to show: none may be invented. One five-star review exists on iOS
  (28 Nov 2026); quote it only with its real text.

## Product Principles

1. The moment of the urge comes first: one tap to a dive, nothing in the way.
2. Nothing resets and nothing shames: every wave counts, even a lost one.
3. Private by construction, not by promise.
4. Honest about what the research does and doesn't show.
5. Free where it matters: the dive never sits behind the paywall.

## Accessibility & Inclusion

Readable at a glance over moving water (WCAG AA contrast for all copy), usable with reduced motion, sound off by default.
