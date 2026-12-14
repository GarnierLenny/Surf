---
name: Surf
description: An urge is a wave. Surf 2.0's sea, from sunlit sky to night water to sand, carried onto the web.
colors:
  sky-top: "#57a6db"
  sky-haze: "#dcebf0"
  shallow-teal: "#2c86a0"
  deep-teal: "#0a3648"
  night-water: "#040d16"
  abyss: "#03101a"
  crest: "#5ad1e6"
  ink-day: "#062230"
  ink-night: "#eaf4fb"
  ink-night-soft: "#dcebf3"
  sand-light: "#f3e2b2"
  sand-warm: "#ecd393"
  sand-ink: "#241704"
  sand-dim: "#43321a"
  sand-accent: "#0e6f57"
  bezel: "#0b141b"
  gauge-slate: "#7d97a8"
  sun-cream: "#fff7db"
typography:
  display:
    fontFamily: "-apple-system, BlinkMacSystemFont, \"SF Pro Text\", system-ui, \"Segoe UI\", Roboto, \"Helvetica Neue\", sans-serif"
    fontSize: "clamp(46px, 5.2vw, 80px)"
    fontWeight: 800
    lineHeight: 1.02
    letterSpacing: "-0.032em"
  headline:
    fontFamily: "-apple-system, BlinkMacSystemFont, \"SF Pro Text\", system-ui, \"Segoe UI\", Roboto, \"Helvetica Neue\", sans-serif"
    fontSize: "clamp(34px, 3.6vw, 56px)"
    fontWeight: 800
    lineHeight: 1.04
    letterSpacing: "-0.028em"
  title:
    fontFamily: "-apple-system, BlinkMacSystemFont, \"SF Pro Text\", system-ui, \"Segoe UI\", Roboto, \"Helvetica Neue\", sans-serif"
    fontSize: "23px"
    fontWeight: 800
    lineHeight: 1.2
    letterSpacing: "-0.015em"
  body:
    fontFamily: "-apple-system, BlinkMacSystemFont, \"SF Pro Text\", system-ui, \"Segoe UI\", Roboto, \"Helvetica Neue\", sans-serif"
    fontSize: "clamp(17px, 1.25vw, 19px)"
    fontWeight: 500
    lineHeight: 1.6
  label:
    fontFamily: "-apple-system, BlinkMacSystemFont, \"SF Pro Text\", system-ui, \"Segoe UI\", Roboto, \"Helvetica Neue\", sans-serif"
    fontSize: "12px"
    fontWeight: 700
    lineHeight: 1
    letterSpacing: "0.08em"
  wordmark:
    fontFamily: "\"Helvetica Neue\", -apple-system, sans-serif"
    fontSize: "up to 310px, fitted to the viewport"
    fontWeight: 500
    letterSpacing: "0.02em"
rounded:
  icon: "10px"
  badge: "12px"
  sheet: "36px"
  pill: "999px"
  phone: "15% of phone width"
spacing:
  gutter-mobile: "7vw"
  gutter-desktop: "8vw"
  copy-gap: "20px"
  stack: "38px"
  chrome-inset: "30px"
components:
  sound-toggle:
    backgroundColor: "rgba(255,255,255,0.32)"
    textColor: "{colors.ink-day}"
    typography: "{typography.label}"
    rounded: "{rounded.pill}"
    padding: "0 18px"
    height: "44px"
  sound-toggle-deep:
    backgroundColor: "rgba(3,16,26,0.58)"
    textColor: "{colors.ink-night}"
  store-badge:
    rounded: "{rounded.badge}"
    height: "56px"
  device-tag:
    textColor: "{colors.ink-night}"
    rounded: "{rounded.pill}"
    padding: "6px 12px"
  phone-frame:
    backgroundColor: "{colors.bezel}"
    rounded: "{rounded.phone}"
    width: "clamp(220px, min(23vw, 33vh), 300px)"
  sand-sheet:
    backgroundColor: "{colors.sand-light}"
    textColor: "{colors.sand-ink}"
    rounded: "{rounded.sheet}"
    padding: "clamp(32px, 5vw, 72px)"
  sand-link:
    textColor: "{colors.sand-accent}"
---

# Design System: Surf

## Overview

**Creative North Star: "The Dive, Unfolded"**

The page is the app's own sea, scrolled. A fixed scene holds the whole world: a sunlit sky with a sun and gulls, a moving two-sine waterline, the SURF wordmark standing half in the water, then teal water that deepens to night navy with god rays, bubbles and creatures, and finally a sand seabed that rises with the illustrated reef. Content floats over that scene and changes ink as the water changes: dark ink on the sky, pale ink in the water, brown ink on sand. Depth is the organising axis; scroll position is depth, and a gauge on the right reads it in metres.

Density is low and cinematic: one screen of the app per scene, one headline and one paragraph beside it, alternating sides. The only dense surface is the sand sheet of plain facts, which reads like a printed card lying on the seabed. Type is the app's heavy system face, tight and confident, never decorative. Real product screens sit in neutral phone frames; the world provides everything else, so the page carries no illustration that is not from the app.

Motion is slow and oceanic (8 to 23 second loops, long ease-out entrances) and all of it stops under reduced motion. Sound is off until asked for.

**Key Characteristics:**
- One continuous fixed sea scene; scroll is depth, from sky (0) to sand.
- Ink follows the water: day ink above the surface, night ink below, sand ink on the seabed.
- Heavy system type (800) with tight negative tracking for every heading.
- Real app screens only, in a neutral dark bezel, no device brand.
- Cyan crest marks focus, selection and the depth gauge; nothing else is cyan in the chrome.
- Slow, looping, reducible motion.

## Colors

A depth palette: blue sky to teal to near-black navy, with warm sand at the floor and one bright cyan crest.

### Primary
- **Crest Cyan** (crest): the foam-bright accent. Focus rings (3px outline, 4px offset), text selection, the gauge's depth dot and its halo, the faint echo line of the foam. It is the one colour that means "you are here / this is active".

### Secondary
- **Sand Light to Sand Warm** (sand-light, sand-warm): a top-to-bottom gradient for the plain-facts sheet, and the colour family of the seabed the page ends on.
- **Kelp Green** (sand-accent): the only link colour on sand, underlined (1.5px, 3px offset), bold.

### Neutral
- **Sky Top / Sky Haze** (sky-top, sky-haze): the first stops of the app's DiveScene gradient; the top and horizon of the sky at depth 0.
- **Shallow Teal, Deep Teal, Night Water** (shallow-teal, deep-teal, night-water): the gradient's later stops (at 40%, 62%, 100% of the dive). The scene interpolates them; content never sets them directly.
- **Abyss** (abyss): the body background behind the scene.
- **Day Ink** (ink-day): every word on the sky: hero headline, sub line, store notes, the micro line, brand name, sound toggle.
- **Night Ink / Night Ink Soft** (ink-night, ink-night-soft): headings and body copy in the water scenes, each with a soft dark text-shadow.
- **Sand Ink / Sand Dim** (sand-ink, sand-dim): headings and body on the sand sheet; dim for paragraphs, table headers and "Not yet" cells.
- **Bezel** (bezel): the phone frame, with a 1px rgba(255,255,255,0.09) edge.
- **Gauge Slate** (gauge-slate): the depth gauge's ticks and metre labels.
- **Sun Cream** (sun-cream): the sun's radial core.

### Named Rules
**The Ink Follows the Water Rule.** Text colour is chosen by what lies behind it at that depth: day ink on sky, night ink in water, sand ink on sand. Fixed chrome (brand, sound toggle) switches from day to night ink once the page is under water (`body.deep`).

**The Borrowed Gradient Rule.** Sky and water colours come only from the app's DiveScene gradient stops, sampled by depth. Do not add a sea colour the app does not have.

## Typography

**Display Font:** the system UI face (SF Pro on Apple devices; Segoe UI, Roboto, Helvetica Neue elsewhere)
**Body Font:** the same system stack
**Wordmark:** Helvetica Neue 500, set only in the SURF wordmark

**Character:** the app's own type: heavy, tightly tracked headlines over medium-weight body. It reads like the iOS app, not like a marketing site.

### Hierarchy
- **Display** (800, clamp(46px, 5.2vw, 80px), 1.02, -0.032em; 44px under 820px): the hero headline only, balanced wrap.
- **Headline** (800, clamp(34px, 3.6vw, 56px), 1.04, -0.028em): each scene's heading, the sheet heading (to 52px) and the closing heading (clamp(38px, 3.8vw, 58px)). Balanced wrap.
- **Title** (800, 23px, 1.2, -0.015em): fact headings on the sand sheet.
- **Body** (500, clamp(17px, 1.25vw, 19px), 1.6, max 32em): scene paragraphs; facts at 17px, ledes at 18px/1.55, hero sub at clamp(17px, 1.4vw, 21px)/1.5. Emphasis is bold 700 in the stronger ink, never colour.
- **Label** (700, 12 to 13px, 0.04 to 0.08em, uppercase for controls): the sound toggle, the "Scroll to dive" hint, table headers (800, 13px, 0.04em). Store notes and the footer use the same 700 weight with 0.04em tracking in sentence case.

### Named Rules
**The Heavy Head Rule.** Every heading is weight 800 with negative tracking between -0.015em and -0.032em; nothing between body (500) and heading (800) except bold emphasis (700).

**The One Wordmark Rule.** Helvetica Neue 500 appears only in the SURF wordmark standing in the water; never set copy in it.

## Layout

The scene layer is fixed (z 0 to 3); content scrolls above it (z 5); chrome sits on top (z 9 to 10). The hero is one viewport (min 560px) with the copy pinned left at 7vw / 15vh, max 600px, and the waterline resting at 62% of the viewport (74% on phones).

Story scenes are a two-column grid (max 1240px, padding 9vh 8vw, gap 6vw, min-height 92vh), copy and phones alternating sides (`flip`). Copy is capped at 520px. Under 820px every scene becomes one column (padding 12vh 7vw 6vh, gap 44px), copy always above the phones, the gauge and brand name hide, chrome insets drop from 30px to 18px, and the wordmark centres under the headline.

The facts sheet is max 1120px with two columns of facts (gap clamp(30px, 4vw, 64px)), one column on phones. The closing section is centred, max 640px, pushed down by 61vh (50vh on phones) so the seabed rises before it.

Vertical rhythm inside copy: 20px from heading to paragraph, 22px to a tag, 30px to badges, 34px to the micro line, 38px between fact blocks.

## Elevation & Depth

Depth is literal: it is the water. Layers stack as sky, sea surface, wordmark, bubbles, foam and sand, all fixed, and depth is conveyed by colour (the gradient), light (god rays fading in), and parallax of the sand layers. Content copy in water gets a soft blurred dark pool behind it (rgba(2,18,28,0.4), blur 44px) rather than a card. Shadows are soft, long and dark-blue, used only on objects that physically sit in the scene.

### Shadow Vocabulary
- **Phone in water** (`box-shadow: 0 34px 60px -26px rgba(1,8,14,0.75), 0 14px 26px -14px rgba(1,8,14,0.5)`): every phone frame.
- **Sheet on sand** (`box-shadow: 0 40px 80px -40px rgba(1,8,14,0.8)`): the facts sheet.
- **Badge lift** (`filter: drop-shadow(0 12px 22px rgba(4,24,36,0.32))`): store badge on hover; on sand it rests at `drop-shadow(0 12px 26px rgba(42,28,8,0.32))`.
- **Icon** (`box-shadow: 0 4px 12px -2px rgba(2,12,18,0.35)`): the app icon in the brand mark.

### Named Rules
**The Copy Pool Rule.** Text in the water sits on a blurred dark pool, never on a bordered card, so the sea stays continuous behind it.

## Shapes

Soft and rounded throughout, matched to the objects they stand for: phone corners at 15% of the phone's width with the screen inset by 3.2%, a generously rounded sand sheet (36px), pills (999px) for the sound toggle and device tag, 12px for store badges, 10px for the app icon. The scene supplies the organic shapes: the two-sine waterline, the sand dunes, the reef pieces. No sharp corners, no hairline-bordered boxes except the facts table's row rules (1px rgba(36,23,4,0.14)).

## Components

### Store Badges
- **Shape:** the official App Store SVG and Google Play PNG, unaltered, 56px tall (50px on phones), 12px radius on the link.
- **Primary:** they are the primary action, in the hero and again at the bottom. Google Play carries a small "Early access" note centred beneath it.
- **Hover / Focus:** rise 2px with a soft drop-shadow over 0.25s (cubic-bezier(.16,1,.3,1)); crest focus ring.

### Sound Toggle
- **Style:** a 44px pill, uppercase label with three equaliser bars; translucent white on the sky, translucent abyss with a crest-tinted border under water.
- **State:** `aria-pressed`; when on, the bars animate (1.1s loop). Off by default.

### Device Tag
- **Style:** a pill outlined in 1.5px rgba(234,244,251,0.55), 13px bold night ink. Marks platform limits ("On iPhone") under a scene.

### Phone Frame
- **Style:** neutral dark bezel, no notch or brand, the real 2.0 screen inside (object-fit cover, top). Single phones at clamp(220px, min(23vw, 33vh), 300px); pairs smaller with the second offset down 12%.

### Sand Sheet
- **Corner Style:** 36px.
- **Background:** sand-light to sand-warm gradient.
- **Shadow Strategy:** Sheet on sand (see Elevation).
- **Internal Padding:** clamp(32px, 5vw, 72px). Holds headings, paragraphs, kelp-green links and a tabular-numbers comparison table with right-aligned value columns.

### Navigation
- **Style:** no nav bar. A fixed brand mark top-left (40px icon, "Surf" at 17px/800) that returns to the top, and the sound toggle top-right. Once under water, a gradient bar sampled from the current water colour fades in behind them so content never collides with chrome.

### SURF Wordmark (signature)
Helvetica Neue 500 letters standing in the waterline: white above, a cyan-to-teal gradient below, displaced by turbulence filters and clipped by the moving surface. On desktop it sits right with the hero phone standing in the water at the end of the word; on phones it centres under the copy.

### Depth Gauge (signature)
A 54×380 vertical scale on the right edge, 0m to -40, slate ticks, a crest dot that travels with scroll. Appears once under water; hidden under 820px.

## Do's and Don'ts

### Do:
- **Do** take every sky and water colour from the DiveScene stops and let depth choose the ink (day, night, sand).
- **Do** show only real app screens, in the neutral bezel.
- **Do** set headings at 800 with negative tracking, body at 500 with line-height 1.5 to 1.6.
- **Do** put text in the water on the blurred copy pool with a soft text-shadow, keeping WCAG AA over moving water.
- **Do** reserve crest cyan for focus, selection and the depth indicator.
- **Do** stop every loop and entrance under `prefers-reduced-motion`, and keep sound off until pressed.
- **Do** label iPhone-only features with the device tag.

### Don't:
- **Don't** put copy on bordered cards in the water; the sea stays continuous.
- **Don't** set copy in Helvetica Neue; it belongs to the wordmark.
- **Don't** add a sea colour, illustration or creature the app does not already have.
- **Don't** restyle the store badges.
