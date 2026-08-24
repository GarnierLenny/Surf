import { AppState } from 'react-native';
import { createAudioPlayer, setAudioModeAsync } from 'expo-audio';

// The base ocean ambience, driven by DEPTH so it is correct everywhere the sea
// is: quiet up in the sky (onboarding's first slides), full at the waterline
// (home), muffled and underwater as you go deep (a ride, or the "why 90
// seconds" deep-dive). A ride adds a slow time-based diminishing on top. Two
// loops run at once and are blended by volume. Nothing here is the help: it is
// atmosphere, fully under the user's control and the hardware mute switch.

type Player = ReturnType<typeof createAudioPlayer>;

const SURFACE_SRC = require('../../assets/audio/ocean-surface.m4a');
const DEEP_SRC = require('../../assets/audio/ocean-deep.m4a');
// Six short bubble variants, each a different pitch, so no two pops sound alike.
const BUBBLE_SRCS = [
  require('../../assets/audio/bubble-1.m4a'),
  require('../../assets/audio/bubble-2.m4a'),
  require('../../assets/audio/bubble-3.m4a'),
  require('../../assets/audio/bubble-4.m4a'),
  require('../../assets/audio/bubble-5.m4a'),
  require('../../assets/audio/bubble-6.m4a'),
];

const MUSIC_SRC = require('../../assets/audio/home-music.m4a');

// Mirrors DiveScene.SURFACE_DEPTH (the depth the home rests at).
const SURFACE = 0.16;
const BASE = 0.16; // surface loop: very discreet, barely there
const DEEP = 0.32; // underwater loop when fully submerged
const SKY_GAIN = 0.3; // surface presence up in the sky: quieter still
const MUSIC = 0.3; // the home's gentle piano loop
const RIDE_FLOOR = 0.06; // the ambience all but disappears once you are down
const RIDE_FADE_MS = 20000; // and it gets there fast, leaving mostly bubbles

let surface: Player | null = null;
let deep: Player | null = null;
let music: Player | null = null;
let bubbles: Player[] = [];
let ready = false;
let enabled = true;
let depthProvider: (() => number) | null = null;
// The piano only belongs to the resting home: index tells us when we are there,
// so it stays out of the onboarding, the ride and the deep-dive.
let onHomeNow = false;

// Intermittent, random bubbles during a ride: a random variant, at a random
// volume, spaced by a random gap. Never rhythmic, never the same twice.
let bubbling = false;
let bubbleTimer: ReturnType<typeof setTimeout> | null = null;
function scheduleBubble() {
  if (bubbleTimer) {
    clearTimeout(bubbleTimer);
    bubbleTimer = null;
  }
  const gap = 2600 + Math.random() * 6200; // 2.6 - 8.8s apart
  bubbleTimer = setTimeout(() => {
    if (bubbling && ready && enabled && bubbles.length) {
      const p = bubbles[Math.floor(Math.random() * bubbles.length)];
      try {
        p.volume = 0.12 + Math.random() * 0.22; // random loudness
        p.seekTo(0);
        p.play();
      } catch {
        // player may be gone; ignore
      }
    }
    if (bubbling) scheduleBubble();
  }, gap);
}
function startBubbles() {
  if (bubbling) return;
  bubbling = true;
  scheduleBubble();
}
function stopBubbles() {
  bubbling = false;
  if (bubbleTimer) {
    clearTimeout(bubbleTimer);
    bubbleTimer = null;
  }
}

const clamp01 = (v: number) => Math.max(0, Math.min(1, v));

// Surface presence: rises from the sky down to the waterline, then fades out as
// you sink below it.
function surfaceGain(d: number): number {
  if (d <= SURFACE) return SKY_GAIN + (1 - SKY_GAIN) * clamp01(d / SURFACE);
  return 1 - clamp01((d - SURFACE) / (0.42 - SURFACE));
}
// Underwater presence: silent above the surface, rising as you descend.
function deepGain(d: number): number {
  if (d <= SURFACE) return 0;
  return clamp01((d - SURFACE) / (0.5 - SURFACE));
}

// The ride's slow diminishing, as a 0..1 multiplier ramped over time.
let atten = 1;
let attenFrom = 1;
let attenTo = 1;
let attenStart = 0;
let attenDur = 0;
function rampAtten(to: number, ms: number) {
  attenFrom = atten;
  attenTo = to;
  attenStart = Date.now();
  attenDur = ms;
}
function currentAtten(): number {
  if (attenDur <= 0) return attenTo;
  return attenFrom + (attenTo - attenFrom) * clamp01((Date.now() - attenStart) / attenDur);
}

function lerpVol(player: Player | null, target: number) {
  if (!player) return;
  const cur = player.volume ?? 0;
  try {
    player.volume = clamp01(cur + (target - cur) * 0.25);
  } catch {
    // player may be gone; ignore
  }
}

// The render loop: 12.5x per second, blend the two loops toward the volumes the
// current depth and diminishing call for. Cheap, and glitch-free.
let loop: ReturnType<typeof setInterval> | null = null;
function startLoop() {
  if (loop) return;
  loop = setInterval(() => {
    if (!ready || !enabled) return;
    const d = depthProvider ? depthProvider() : SURFACE;
    atten = currentAtten();
    lerpVol(surface, surfaceGain(d) * BASE * atten);
    lerpVol(deep, deepGain(d) * DEEP * atten);
    // The piano lives on the home surface only, and dips away as you dive.
    lerpVol(music, onHomeNow ? surfaceGain(d) * MUSIC : 0);
  }, 80);
}

// Configure and create the players once, at app start. Safe on builds without
// the native module: it no-ops and the app runs the same.
export async function initSound(): Promise<void> {
  if (ready) return;
  try {
    await setAudioModeAsync({
      playsInSilentMode: false, // follow the hardware mute switch
      interruptionMode: 'mixWithOthers', // never fight the user's music
      shouldPlayInBackground: false,
    });
    surface = createAudioPlayer(SURFACE_SRC);
    deep = createAudioPlayer(DEEP_SRC);
    surface.loop = true;
    deep.loop = true;
    surface.volume = 0;
    deep.volume = 0;
    music = createAudioPlayer(MUSIC_SRC);
    music.loop = true;
    music.volume = 0;
    bubbles = BUBBLE_SRCS.map((src) => {
      const p = createAudioPlayer(src);
      p.loop = false;
      p.volume = 0;
      return p;
    });
    ready = true;
    if (enabled) {
      surface.play();
      deep.play();
      music.play();
    }
    startLoop();
    AppState.addEventListener('change', (s) => {
      if (!ready || !enabled) return;
      if (s === 'active') {
        surface?.play();
        deep?.play();
        music?.play();
      } else {
        surface?.pause();
        deep?.pause();
        music?.pause();
      }
    });
  } catch (e) {
    if (__DEV__) console.warn('[sound] init failed (needs a build with expo-audio)', e);
  }
}

// index passes () => depth.value so the ambience tracks the shared sea anywhere.
export function setDepthProvider(fn: () => number) {
  depthProvider = fn;
}

// Master on/off, driven by the Settings toggle.
export function setSoundEnabled(on: boolean) {
  enabled = on;
  if (!ready) return;
  if (on) {
    surface?.play();
    deep?.play();
    music?.play();
  } else {
    if (surface) surface.volume = 0;
    if (deep) deep.volume = 0;
    if (music) music.volume = 0;
    surface?.pause();
    deep?.pause();
    music?.pause();
    stopBubbles();
  }
}

// index tells us when the resting home is on screen: the piano only lives there.
export function setOnHome(v: boolean) {
  onHomeNow = v;
}

// A ride begins: the ambience fades fast to near-silence, then intermittent
// bubbles carry the deep.
export function beginRide() {
  rampAtten(RIDE_FLOOR, RIDE_FADE_MS);
  if (enabled) startBubbles();
}

// Back to rest (home, about, reveal): restore the ambience, stop the bubbles.
export function endRide() {
  rampAtten(1, 1400);
  stopBubbles();
}
