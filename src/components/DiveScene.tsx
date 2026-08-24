import {
  BlurMask,
  Canvas,
  Circle,
  Group,
  LinearGradient,
  matchFont,
  Paint,
  Path,
  Rect,
  rect,
  RuntimeShader,
  Skia,
  Text as SkText,
  useClock,
  vec,
} from '@shopify/react-native-skia';
import { useMemo } from 'react';
import { PixelRatio, Platform, StyleSheet, useWindowDimensions } from 'react-native';
import {
  Extrapolation,
  interpolate,
  interpolateColor,
  useDerivedValue,
  useSharedValue,
  type SharedValue,
} from 'react-native-reanimated';

// The dive scene. Two shared values drive everything: `depth` (0 = sky, 1 =
// seabed, moved by the onboarding step) and a free-running `clock` (ms) for
// ambient motion. Each layer fades in over the depth band where it belongs, so
// the world changes as you descend: sky -> surface -> open water -> sand.

// Darkens earlier and holds near-black, so the midnight zone is a long, deep
// stretch before the seabed appears at the very bottom.
// The depth the home sits at: the ocean surface. The ride dives down from here,
// and the onboarding rises back up to here, so every screen is one continuous sea.
export const SURFACE_DEPTH = 0.16;

const GRAD_STOPS = [0, 0.2, 0.4, 0.62, 1];
// At the surface band the sky lightens toward the horizon (like the app icon):
// deep blue up top, near-white haze right above the waterline.
const GRAD_TOP = ['#57a6db', '#6db4dd', '#2c86a0', '#0a3648', '#040d16'];
const GRAD_BOTTOM = ['#dcebf0', '#d6eaf2', '#0e3a4e', '#051520', '#02080e'];

// How far each layer travels vertically per unit of depth (in screen-heights).
// Bigger = a more violent plunge per step. Sky rockets away; sea life rushes up.
const SKY_PARALLAX = 9;
const SEA_PARALLAX = 8;
// Wind hangs lower and drifts up gently, so it lingers into the second step
// instead of rocketing away with the rest of the sky.
const WIND_PARALLAX = 3;

// clamped interpolate, callable from worklets
function band(v: number, input: number[], output: number[]) {
  'worklet';
  return interpolate(v, input, output, Extrapolation.CLAMP);
}

// One filled swell: a wavy top edge closed down to the bottom of the screen.
// Two summed sines at different rates give an overlapping, non-repeating crest.
function swell(
  width: number,
  height: number,
  y: number,
  amp: number,
  freq: number,
  phase: number,
  t: number,
  speed: number,
) {
  'worklet';
  const p = Skia.PathBuilder.Make();
  const steps = 42;
  p.moveTo(0, y);
  for (let i = 0; i <= steps; i++) {
    const fx = i / steps;
    const x = fx * width;
    const yy =
      y +
      Math.sin(fx * Math.PI * freq + t * speed + phase) * amp +
      Math.sin(fx * Math.PI * freq * 0.5 - t * speed * 0.7 + phase) * amp * 0.45;
    p.lineTo(x, yy);
  }
  p.lineTo(width, height);
  p.lineTo(0, height);
  p.close();
  return p.detach();
}

// The sun sits here (fraction of width); the god rays radiate down from it.
const SUN_X = 0.86;

function Sky({ depth, clock, width, height, motion }: LayerProps) {
  const sunOpacity = useDerivedValue(() => band(depth.value, [0, 0.25, 0.4], [1, 1, 0]));
  // The sun has its own gentle parallax (not the full sky plunge), so it stays
  // in the top-right corner through the whole surface band: visible on the
  // home screen and the onboarding alike, sliding up and fading as you dive.
  const sunY = useDerivedValue(() => [
    { translateY: height * (0.18 - depth.value * 0.44 * motion) + Math.sin(clock.value * 0.0004) * 6 },
  ]);
  const cx = width * SUN_X;
  return (
    <Group opacity={sunOpacity}>
      <Group transform={sunY}>
        <Circle cx={cx} cy={0} r={40} color="#fff6d8">
          <BlurMask blur={20} style="normal" />
        </Circle>
        <Circle cx={cx} cy={0} r={30} color="#fff2c0" />
      </Group>
    </Group>
  );
}

// Flat, low-poly clouds (angular silhouettes, no blur).
const CLOUDS = [
  { y: 0.13, s: 1.15, op: 0.95, speed: 0.006, phase: 40 },
  { y: 0.23, s: 0.85, op: 0.8, speed: 0.009, phase: 260 },
  { y: 0.31, s: 1.35, op: 0.6, speed: 0.004, phase: 520 },
  { y: 0.09, s: 0.7, op: 0.75, speed: 0.011, phase: 700 },
];

function Cloud({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof CLOUDS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, [0, 0.22, 0.4], [cfg.op, cfg.op, 0]));
  const transform = useDerivedValue(() => {
    const span = width + 280;
    const x = ((clock.value * cfg.speed + cfg.phase) % span) - 220;
    return [{ translateX: x }, { translateY: height * cfg.y - depth.value * height * SKY_PARALLAX * motion }, { scale: cfg.s }];
  });
  const path = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    // flat bottom, angular bumped top
    p.moveTo(0, 22);
    p.lineTo(10, 8);
    p.lineTo(26, 2);
    p.lineTo(40, 9);
    p.lineTo(54, 0);
    p.lineTo(70, 7);
    p.lineTo(84, 22);
    p.close();
    return p.detach();
  }, []);
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={path} color="#ffffff" />
      <Path path={path} color="rgba(180,210,230,0.5)" style="stroke" strokeWidth={1} />
    </Group>
  );
}

const BIRDS = [
  { y: 0.18, size: 11, speed: 0.05, phase: 0 },
  { y: 0.22, size: 8, speed: 0.06, phase: 180 },
  { y: 0.15, size: 9, speed: 0.045, phase: 420 },
];

function Bird({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof BIRDS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, [0, 0.18, 0.32], [0.75, 0.75, 0]));
  const path = useDerivedValue(() => {
    const flap = 5 + Math.sin(clock.value * 0.008 + cfg.phase) * 4;
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    p.moveTo(-s, 0);
    p.quadTo(-s * 0.4, -flap, 0, 0);
    p.quadTo(s * 0.4, -flap, s, 0);
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const span = width + 80;
    const x = ((clock.value * cfg.speed + cfg.phase * 3) % span) - 40;
    const y = height * cfg.y - depth.value * height * SKY_PARALLAX * motion + Math.sin(clock.value * 0.001 + cfg.phase) * 10;
    return [{ translateX: x }, { translateY: y }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={path} style="stroke" strokeWidth={2} strokeCap="round" strokeJoin="round" color="#26435c" />
    </Group>
  );
}

// Wind gusts streaking fast across the sky (visible on the surface steps).
const WINDS = [
  { y: 0.42, len: 90, w: 2, speed: 0.09, phase: 0, op: 0.5 },
  { y: 0.55, len: 130, w: 2.5, speed: 0.12, phase: 200, op: 0.4 },
  { y: 0.68, len: 70, w: 1.5, speed: 0.1, phase: 420, op: 0.45 },
  { y: 0.48, len: 110, w: 2, speed: 0.14, phase: 640, op: 0.35 },
  { y: 0.78, len: 80, w: 1.5, speed: 0.11, phase: 300, op: 0.4 },
];

function Wind({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof WINDS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, [0, 0.14, 0.28], [cfg.op, cfg.op, 0]));
  const transform = useDerivedValue(() => {
    const span = width + cfg.len + 140;
    const x = ((clock.value * cfg.speed + cfg.phase) % span) - cfg.len - 70;
    const y = height * cfg.y - depth.value * height * WIND_PARALLAX * motion;
    return [{ translateX: x }, { translateY: y }];
  });
  // A travelling ripple runs along the streak, so the gust undulates as it drifts.
  const path = useDerivedValue(() => {
    const p = Skia.PathBuilder.Make();
    const steps = 12;
    const t = clock.value;
    for (let i = 0; i <= steps; i++) {
      const fx = i / steps;
      const x = fx * cfg.len;
      // No end-pinning: every point (ends included) rides the travelling wave,
      // so the whole streak serpents rather than flapping about fixed tips.
      const y = Math.sin(fx * Math.PI * 1.6 + t * 0.0035 + cfg.phase) * 1.3;
      if (i === 0) p.moveTo(x, y);
      else p.lineTo(x, y);
    }
    return p.detach();
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={path} style="stroke" strokeWidth={cfg.w} strokeCap="round" color="rgba(255,255,255,0.55)" />
    </Group>
  );
}

// Screen-space y of the waterline at a given depth. Exported so overlays that
// straddle the surface (the Wordmark) can split themselves at the exact line
// the sea is drawn at.
export function surfaceScreenY(depth: number, height: number) {
  'worklet';
  return interpolate(depth, [0.08, 0.28], [height * 0.95, -300], Extrapolation.CLAMP);
}

// The water surface: layered overlapping swells in real water colors, rising up
// and off the top as you dive past it.
function Surface({ depth, clock, width, height }: LayerProps) {
  // Full opacity must be reached ABOVE the resting depth (0.16): the ride's
  // inhale lifts the sea to ~0.15, and a ramp ending at 0.16 made the surface
  // and its foam dip to ~90% on every breath: a visible flash on the white line.
  const opacity = useDerivedValue(() => band(depth.value, [0.05, 0.13, 0.4, 0.54], [0, 1, 1, 0]));
  // Rises high and early, so by the urges step (~depth 0.22) the surface has
  // already swept above the content instead of cutting through the chips.
  const surfaceY = useDerivedValue(() => surfaceScreenY(depth.value, height));

  // One long, calm swell (like the app icon), with two quieter layers behind it
  // for a touch of parallax depth.
  const backSwell = useDerivedValue(() =>
    swell(width, height, surfaceY.value - 10, 8, 2.0, 0.0, clock.value, 0.0012),
  );
  const midSwell = useDerivedValue(() =>
    swell(width, height, surfaceY.value - 2, 7, 1.6, 1.3, clock.value, 0.0016),
  );
  const frontSwell = useDerivedValue(() =>
    swell(width, height, surfaceY.value + 6, 9, 2.2, 2.4, clock.value, 0.0019),
  );
  // The foam rides the front crest exactly: same edge formula as swell().
  const gStart = useDerivedValue(() => vec(0, surfaceY.value));
  const gEnd = useDerivedValue(() => vec(0, height));

  return (
    <Group opacity={opacity}>
      <Path path={backSwell} color="rgba(127,224,238,0.35)" />
      <Path path={midSwell} color="rgba(47,143,168,0.9)" />
      <Path path={frontSwell}>
        <LinearGradient
          start={gStart}
          end={gEnd}
          colors={['#2f8fa8', '#14526b', '#072435']}
          positions={[0, 0.45, 1]}
        />
      </Path>
    </Group>
  );
}

// The foam line rides the front crest exactly (same edge formula as swell()).
// A separate layer so the Wordmark can slide between the sea and its foam: the
// letters pierce the surface, the foam passes in front of them.
function SurfaceFoam({ depth, clock, width, height }: LayerProps) {
  const opacity = useDerivedValue(() => band(depth.value, [0.05, 0.13, 0.4, 0.54], [0, 1, 1, 0]));
  const surfaceY = useDerivedValue(() => surfaceScreenY(depth.value, height));
  const foam = useDerivedValue(() => {
    const y = surfaceY.value + 6;
    const p = Skia.PathBuilder.Make();
    const steps = 42;
    for (let i = 0; i <= steps; i++) {
      const fx = i / steps;
      const x = fx * width;
      const yy =
        y +
        Math.sin(fx * Math.PI * 2.2 + clock.value * 0.0019 + 2.4) * 9 +
        Math.sin(fx * Math.PI * 1.1 - clock.value * 0.00133 + 2.4) * 9 * 0.45;
      if (i === 0) p.moveTo(x, yy);
      else p.lineTo(x, yy);
    }
    return p.detach();
  });
  return (
    <Group opacity={opacity}>
      {/* icon-style foam: a soft wide halo under a crisp white line */}
      <Path path={foam} style="stroke" strokeWidth={14} strokeCap="round" color="rgba(191,232,242,0.35)" />
      <Path path={foam} style="stroke" strokeWidth={4.5} strokeCap="round" color="rgba(255,255,255,0.85)" />
    </Group>
  );
}

// ── The wordmark ────────────────────────────────────────────────────────────
// "SURF" at the scale of the app icon: glyphs bigger than the screen, cropped
// by the frame, standing on the waterline. The submerged half is displaced by
// a runtime shader: the icon's scanline refraction but with infinitely thin
// slices, tinted #7fe0ee -> #1f6684 and dissolving with depth, the ripple
// slowly travelling. Everything renders at half strength so the UI keeps the
// front row. The phase varies with x, so every column of every letter bends
// on its own wave.
// All px-valued uniforms arrive in PHYSICAL pixels: the layer is supersampled
// at the device pixel ratio (see the Groups below), per the documented Skia
// workaround for RuntimeShader ignoring pixel density.
const WORDMARK_SKSL = `
uniform shader image;
uniform float pd;
uniform float waterY;
uniform float span;
uniform float drift;
uniform float amp;
uniform float t;
uniform float fade;

half4 main(float2 xy) {
  float d = (xy.y - waterY) / span;
  if (d <= 0.0) {
    return image.eval(xy) * (0.5 * fade);
  }
  float dc = clamp(d, 0.0, 1.0);
  float wave = sin(dc * 8.17 + xy.x / pd * 0.012 + t)
             + 0.4 * sin(dc * 19.5 - xy.x / pd * 0.007 - t * 1.7);
  float dx = drift * dc + amp * wave * min(1.0, dc * 2.2);
  // Manual bilinear tap: image.eval snaps to the nearest (physical) pixel;
  // sample the two neighbouring texel centers and mix by the fraction so the
  // displacement stays continuous.
  float fx = xy.x - dx - 0.5;
  float f0 = floor(fx);
  half fr = half(fx - f0);
  half4 c = mix(
    image.eval(float2(f0 + 0.5, xy.y)),
    image.eval(float2(f0 + 1.5, xy.y)),
    fr);
  half3 top = half3(0.498, 0.878, 0.933);
  half3 deep = half3(0.122, 0.400, 0.518);
  float a = c.a * (0.5 - 0.24 * dc * dc) * fade;
  return half4(mix(top, deep, dc) * a, a);
}
`;
const wordmarkEffect = Skia.RuntimeEffect.Make(WORDMARK_SKSL);

const WORD = ['S', 'U', 'R', 'F'];

function WordLetter({
  clock,
  letter,
  index,
  x,
  y,
  size,
  font,
}: {
  clock: SharedValue<number>;
  letter: string;
  index: number;
  x: number;
  y: number;
  size: number;
  font: ReturnType<typeof matchFont>;
}) {
  // Each letter rides the swell on its own phase; the bob carries it through
  // the waterline so the refraction eats more or less of it as it moves.
  const transform = useDerivedValue(() => [
    { translateY: Math.sin(clock.value * 0.0009 + index * 0.85) * size * 0.05 },
  ]);
  return (
    <Group transform={transform}>
      <SkText text={letter} x={x} y={y} font={font} color="#f7fbfd" />
    </Group>
  );
}

function WordmarkLayer({
  depth,
  clock,
  width,
  height,
  motion,
  gate,
  active,
}: LayerProps & { gate: SharedValue<number>; active: boolean }) {
  const waterY = surfaceScreenY(SURFACE_DEPTH, height);
  // As big as the frame allows with all four letters visible: measure the word
  // at a probe size, then scale so it runs nearly edge to edge (the icon's
  // monumental feel, without cropping letters away on a narrow phone).
  const { size, font, xs } = useMemo(() => {
    const probe = matchFont({
      fontFamily: Platform.select({ ios: 'Helvetica Neue', default: 'sans-serif' }),
      fontSize: 100,
      fontWeight: '500',
    });
    const probeTotal =
      WORD.reduce((a, l) => a + probe.getTextWidth(l), 0) + 3 * (WORD.length - 1);
    const fontSize = (width * 0.97) / (probeTotal / 100);
    const f = matchFont({
      fontFamily: Platform.select({ ios: 'Helvetica Neue', default: 'sans-serif' }),
      fontSize,
      fontWeight: '500',
    });
    const gap = fontSize * 0.03;
    const widths = WORD.map((l) => f.getTextWidth(l));
    const total = widths.reduce((a, b) => a + b, 0) + gap * (WORD.length - 1);
    let cursor = (width - total) / 2;
    const positions = widths.map((w) => {
      const here = cursor;
      cursor += w + gap;
      return here;
    });
    return { size: fontSize, font: f, xs: positions };
  }, [width]);
  // Only lives around the resting surface; sinks away as soon as you dive. The
  // `gate` keeps it to the home screen: it stays 0 through onboarding and rides.
  // The fade is applied INSIDE the shader (per-pixel alpha), never as a Group
  // opacity: a fractional opacity composited around a saveLayer made the whole
  // clip band (including the foam line drawn after) hitch during transitions.
  const pd = PixelRatio.get();
  const uniforms = useDerivedValue(() => ({
    pd,
    waterY: waterY * pd,
    span: size * 0.4 * pd,
    drift: size * 0.03 * pd,
    amp: size * 0.05 * pd,
    t: clock.value * 0.00055 * motion,
    fade: gate.value * band(depth.value, [0.12, 0.15, 0.175, 0.205], [0, 1, 1, 0]),
  }));
  if (!wordmarkEffect) return null;
  // Supersampling (the documented workaround): the layer rasterizes at logical
  // resolution, which quantizes the slow bob to whole device pixels and makes
  // the letters visibly step. Drawing the content scaled up by the pixel ratio
  // inside the layer, then scaling the result back down, renders the layer at
  // true device resolution: sub-pixel motion survives.
  // The outer clip (in canvas dp space, before any scaling) keeps the
  // expensive, supersampled layer to the letters' band around the waterline
  // instead of the whole screen: ~6x fewer shaded pixels.
  // When `active` is false (everywhere but the resting home) the node tree
  // stays EXACTLY the same but the layer/shader is dropped: removing the whole
  // subtree mid-scene made the foam line (the next sibling) skip a frame.
  // Binary opacity only (1 on home, 0 elsewhere): it hides the raw letters once
  // the shader is dropped, and being never-fractional it never triggers the
  // animated-compositing path that caused the hitch.
  return (
    <Group clip={rect(0, waterY - size * 0.5, width, size)}>
      <Group opacity={active ? 1 : 0} transform={[{ scale: 1 / pd }]}>
        <Group
          layer={
            active ? (
              <Paint>
                <RuntimeShader source={wordmarkEffect} uniforms={uniforms} />
              </Paint>
            ) : undefined
          }
          transform={[{ scale: pd }]}
        >
          {WORD.map((l, i) => (
            <WordLetter
              key={l}
              clock={clock}
              letter={l}
              index={i}
              x={xs[i]}
              y={waterY + size * 0.36}
              size={size}
              font={font}
            />
          ))}
        </Group>
      </Group>
    </Group>
  );
}

// Sun shafts fanning down from the sun's direction, shimmering, fading with
// depth. `spread` is how far a shaft splays out at the bottom (negative = left of
// the sun, positive = right), so all shafts radiate from the same point.
const RAYS = [
  { spread: -1.15, w: 42, sway: 0.0007, phase: 0 },
  { spread: -0.7, w: 34, sway: 0.0009, phase: 1.5 },
  { spread: -0.35, w: 30, sway: 0.0006, phase: 3 },
  { spread: 0.05, w: 46, sway: 0.001, phase: 4.5 },
  { spread: 0.4, w: 28, sway: 0.0011, phase: 2.2 },
];

function Beam({ clock, width, height, cfg }: LayerProps & { cfg: (typeof RAYS)[number] }) {
  const opacity = useDerivedValue(() => 0.1 + 0.14 * (0.5 + 0.5 * Math.sin(clock.value * 0.0009 + cfg.phase * 2)));
  const transform = useDerivedValue(() => [
    { translateX: Math.sin(clock.value * cfg.sway + cfg.phase) * 26 },
  ]);
  const path = useMemo(() => {
    const sunX = width * SUN_X;
    const topX = sunX + cfg.spread * width * 0.12; // tight near the sun
    const botX = sunX + cfg.spread * width * 0.85; // splayed out at depth
    const p = Skia.PathBuilder.Make();
    p.moveTo(topX - cfg.w * 0.4, -40);
    p.lineTo(topX + cfg.w * 0.4, -40);
    p.lineTo(botX + cfg.w * 1.1, height);
    p.lineTo(botX - cfg.w * 1.1, height);
    p.close();
    return p.detach();
  }, [width, height, cfg]);
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={path} color="#d4f0ff">
        <BlurMask blur={20} style="normal" />
      </Path>
    </Group>
  );
}

function GodRays({ depth, clock, width, height, motion }: LayerProps) {
  const opacity = useDerivedValue(() => band(depth.value, [0.26, 0.42, 0.6, 0.76], [0, 1, 0.4, 0]));
  return (
    <Group opacity={opacity}>
      {RAYS.map((cfg) => (
        <Beam key={`ray-${cfg.phase}`} depth={depth} clock={clock} width={width} height={height} motion={motion} cfg={cfg} />
      ))}
    </Group>
  );
}

// Fish drift UP as you descend (parallax): each rises out the top through its
// depth band while a new species fades in from below.
// `appear` is [in0, in1, out0, out1] on depth; a fish is centred (most visible)
// around the middle of that band, so lower bands = fish higher up / earlier in
// the dive. Bright reef fish live in the shallows, dark silhouettes in the deep.
const FISH = [
  { y: 0.5, size: 24, color: '#ffb15a', speed: 0.03, dir: 1, phase: 0, appear: [0.18, 0.26, 0.4, 0.5] },
  { y: 0.58, size: 17, color: '#ffd27a', speed: 0.045, dir: -1, phase: 120, appear: [0.22, 0.3, 0.46, 0.56] },
  { y: 0.44, size: 14, color: '#7fe3f0', speed: 0.06, dir: 1, phase: 300, appear: [0.26, 0.36, 0.52, 0.62] },
  { y: 0.62, size: 12, color: '#9fe8b0', speed: 0.07, dir: -1, phase: 900, appear: [0.3, 0.4, 0.56, 0.66] },
  { y: 0.52, size: 20, color: '#5aa0b8', speed: 0.028, dir: 1, phase: 220, appear: [0.38, 0.5, 0.66, 0.78] },
  { y: 0.58, size: 30, color: '#3f6f86', speed: 0.022, dir: -1, phase: 80, appear: [0.55, 0.68, 0.9, 1] },
  { y: 0.54, size: 20, color: '#2f5a72', speed: 0.035, dir: 1, phase: 500, appear: [0.6, 0.72, 0.92, 1] },
  { y: 0.6, size: 16, color: '#456f88', speed: 0.05, dir: -1, phase: 640, appear: [0.64, 0.76, 0.94, 1] },
];

function Fish({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof FISH)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 1, 1, 0]));
  const path = useMemo(() => {
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    p.addOval(Skia.XYWHRect(-s * 0.5, -s * 0.3, s, s * 0.6));
    // forked tail
    p.moveTo(-s * 0.42, 0);
    p.lineTo(-s * 0.85, -s * 0.34);
    p.lineTo(-s * 0.64, 0);
    p.lineTo(-s * 0.85, s * 0.34);
    p.close();
    // dorsal fin
    p.moveTo(-s * 0.05, -s * 0.26);
    p.lineTo(s * 0.14, -s * 0.52);
    p.lineTo(s * 0.26, -s * 0.24);
    p.close();
    return p.detach();
  }, [cfg.size]);
  const transform = useDerivedValue(() => {
    const span = width + cfg.size * 3;
    const p = (clock.value * cfg.speed + cfg.phase) % span;
    const x = cfg.dir > 0 ? p - cfg.size * 1.5 : width - p + cfg.size * 1.5;
    // parallax: centre of the appear band sits at cfg.y; below it the fish is
    // lower, past it the fish has risen up and out.
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.002 + cfg.phase) * 7;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={path} color={cfg.color} />
      <Circle cx={cfg.size * 0.28} cy={-cfg.size * 0.05} r={1.6} color="#0b1a22" />
    </Group>
  );
}

// Dolphins in the sunlit blue: the first life you meet on the way down, close
// enough to the surface to glide past the home screen now and then.
const DOLPHINS = [
  { y: 0.42, size: 74, speed: 0.06, dir: 1, phase: 60, appear: [0.14, 0.18, 0.34, 0.44] },
  { y: 0.52, size: 56, speed: 0.055, dir: 1, phase: 520, appear: [0.16, 0.22, 0.38, 0.48] },
];

function Dolphin({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof DOLPHINS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.95, 0.95, 0]));
  const body = useMemo(() => {
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    // rostrum -> melon -> dorsal fin -> tail stock -> flukes -> belly
    p.moveTo(s * 0.56, -s * 0.01);
    p.quadTo(s * 0.4, -s * 0.14, s * 0.12, -s * 0.16);
    p.lineTo(s * 0.02, -s * 0.36);
    p.quadTo(-s * 0.08, -s * 0.22, -s * 0.16, -s * 0.15);
    p.quadTo(-s * 0.38, -s * 0.1, -s * 0.5, -s * 0.03);
    p.lineTo(-s * 0.64, -s * 0.18);
    p.quadTo(-s * 0.56, -s * 0.01, -s * 0.64, s * 0.14);
    p.lineTo(-s * 0.48, s * 0.04);
    p.quadTo(-s * 0.2, s * 0.15, s * 0.1, s * 0.15);
    p.quadTo(s * 0.38, s * 0.12, s * 0.56, -s * 0.01);
    p.close();
    // pectoral fin
    p.moveTo(s * 0.16, s * 0.06);
    p.quadTo(s * 0.05, s * 0.3, -s * 0.06, s * 0.34);
    p.quadTo(s * 0.02, s * 0.16, s * 0.1, s * 0.05);
    p.close();
    return p.detach();
  }, [cfg.size]);
  const transform = useDerivedValue(() => {
    const span = width + cfg.size * 4;
    const prog = (clock.value * cfg.speed + cfg.phase * 4) % span;
    const x = cfg.dir > 0 ? prog - cfg.size * 2 : width - prog + cfg.size * 2;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    // porpoising: a long swimming undulation, the nose pitching along it
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.0016 + cfg.phase) * 16;
    const pitch = Math.cos(clock.value * 0.0016 + cfg.phase) * 0.12;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }, { rotate: pitch }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={body} color="#7fb2d0" />
      <Circle cx={cfg.size * 0.34} cy={-cfg.size * 0.05} r={1.8} color="#0b1a22" />
    </Group>
  );
}

const BUBBLES = [
  { x: 0.2, r: 3, speed: 0.03, wobble: 10, phase: 0 },
  { x: 0.35, r: 2, speed: 0.045, wobble: 8, phase: 300 },
  { x: 0.5, r: 4, speed: 0.025, wobble: 14, phase: 600 },
  { x: 0.62, r: 2.5, speed: 0.05, wobble: 9, phase: 150 },
  { x: 0.78, r: 3.5, speed: 0.035, wobble: 12, phase: 450 },
  { x: 0.28, r: 2, speed: 0.055, wobble: 7, phase: 800 },
  { x: 0.7, r: 3, speed: 0.03, wobble: 11, phase: 950 },
  { x: 0.45, r: 2.5, speed: 0.042, wobble: 9, phase: 1100 },
  { x: 0.86, r: 2, speed: 0.048, wobble: 8, phase: 260 },
  { x: 0.15, r: 3, speed: 0.033, wobble: 13, phase: 720 },
];

function Bubble({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof BUBBLES)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, [0.42, 0.55, 1], [0, 0.55, 0.55]));
  const transform = useDerivedValue(() => {
    const total = height + 60;
    // Modulo includes the depth term so bubbles rush up as you dive and wrap
    // back in from below, keeping the column full at every depth.
    const y =
      height +
      30 -
      ((clock.value * cfg.speed + cfg.phase + depth.value * height * SEA_PARALLAX * motion) % total);
    const x = width * cfg.x + Math.sin(clock.value * 0.003 + cfg.phase) * cfg.wobble;
    return [{ translateX: x }, { translateY: y }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Circle cx={0} cy={0} r={cfg.r} style="stroke" strokeWidth={1.2} color="rgba(255,255,255,0.6)" />
    </Group>
  );
}

// Jellyfish drift and pulse in the twilight/midnight zones.
const JELLIES = [
  { x: 0.25, size: 46, color: 'rgba(184,150,232,0.5)', drift: 0.0009, phase: 0, appear: [0.42, 0.55, 0.72, 0.85] },
  { x: 0.72, size: 34, color: 'rgba(150,202,236,0.5)', drift: 0.0011, phase: 2, appear: [0.5, 0.62, 0.8, 0.92] },
  { x: 0.5, size: 56, color: 'rgba(202,160,224,0.42)', drift: 0.0007, phase: 4, appear: [0.56, 0.68, 0.86, 0.97] },
];

function Jelly({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof JELLIES)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.85, 0.85, 0]));
  const bell = useMemo(() => {
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    p.moveTo(-s * 0.5, 0);
    p.quadTo(-s * 0.55, -s * 0.8, 0, -s * 0.8);
    p.quadTo(s * 0.55, -s * 0.8, s * 0.5, 0);
    p.quadTo(s * 0.33, s * 0.1, s * 0.16, 0);
    p.quadTo(s * 0.08, s * 0.1, 0, 0);
    p.quadTo(-s * 0.08, s * 0.1, -s * 0.16, 0);
    p.quadTo(-s * 0.33, s * 0.1, -s * 0.5, 0);
    p.close();
    return p.detach();
  }, [cfg.size]);
  const tentacles = useDerivedValue(() => {
    const s = cfg.size;
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    for (let i = -2; i <= 2; i++) {
      const bx = i * s * 0.15;
      p.moveTo(bx, 0);
      p.quadTo(bx + Math.sin(t * 0.003 + i + cfg.phase) * 6, s * 0.5, bx + Math.sin(t * 0.002 + i) * 9, s * 0.95);
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const pulse = 1 + Math.sin(clock.value * 0.002 + cfg.phase) * 0.12;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    const x = width * cfg.x + Math.sin(clock.value * cfg.drift + cfg.phase) * 22;
    const y = height * 0.5 + rise + Math.sin(clock.value * 0.0012 + cfg.phase) * 14;
    return [{ translateX: x }, { translateY: y }, { scaleY: pulse }, { scaleX: 2 - pulse }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={tentacles} style="stroke" strokeWidth={2} strokeCap="round" color={cfg.color} />
      <Path path={bell} color={cfg.color}>
        <BlurMask blur={4} style="normal" />
      </Path>
    </Group>
  );
}

// Bioluminescent plankton: tiny glowing specks that twinkle in the deep.
const GLOW = Array.from({ length: 16 }, (_, i) => ({
  x: (i * 0.0417 + 0.05) % 1,
  y: (i * 0.137 + 0.08) % 1,
  r: 1.2 + (i % 3) * 0.9,
  phase: i * 0.9,
  tw: 0.0016 + (i % 4) * 0.0008,
}));

function Glow({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof GLOW)[number] }) {
  const opacity = useDerivedValue(() => {
    const dband = band(depth.value, [0.55, 0.68, 0.95, 1], [0, 1, 1, 0.3]);
    const twinkle = 0.35 + 0.65 * (0.5 + 0.5 * Math.sin(clock.value * cfg.tw + cfg.phase));
    return dband * twinkle;
  });
  const transform = useDerivedValue(() => {
    const rise = (0.8 - depth.value) * height * 4.5 * motion;
    const drift = Math.sin(clock.value * 0.0006 + cfg.phase) * 10;
    return [{ translateX: width * cfg.x + drift }, { translateY: height * cfg.y + rise }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Circle cx={0} cy={0} r={cfg.r} color="#8ffce0" />
    </Group>
  );
}

// A shoal of tiny fish moving as one shimmering cluster (twilight zone).
const SHOAL_OFFSETS = [
  { ox: 0, oy: 0 }, { ox: 16, oy: -8 }, { ox: 30, oy: 4 }, { ox: 44, oy: -6 },
  { ox: 12, oy: 12 }, { ox: 28, oy: -14 }, { ox: 50, oy: 8 }, { ox: 60, oy: -4 },
  { ox: 8, oy: -18 }, { ox: 40, oy: 16 }, { ox: 56, oy: -16 }, { ox: 20, oy: 20 },
  { ox: 68, oy: 6 }, { ox: 36, oy: -2 },
];
const SHOALS = [
  { y: 0.48, size: 10, color: 'rgba(178,226,240,0.9)', speed: 0.022, dir: 1, phase: 0, appear: [0.4, 0.52, 0.68, 0.8] },
  { y: 0.62, size: 8, color: 'rgba(150,210,228,0.8)', speed: 0.03, dir: -1, phase: 400, appear: [0.46, 0.58, 0.74, 0.86] },
];

function Shoal({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof SHOALS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.85, 0.85, 0]));
  const fishPath = useDerivedValue(() => {
    const p = Skia.PathBuilder.Make();
    const t = clock.value;
    const s = cfg.size;
    for (let k = 0; k < SHOAL_OFFSETS.length; k++) {
      const o = SHOAL_OFFSETS[k];
      const cx = o.ox;
      const cy = o.oy + Math.sin(t * 0.004 + k) * 3;
      // little fish: oval body + a forked-ish tail, pointing +x
      p.addOval(Skia.XYWHRect(cx - s * 0.55, cy - s * 0.32, s * 1.1, s * 0.64));
      p.moveTo(cx - s * 0.45, cy);
      p.lineTo(cx - s * 1.05, cy - s * 0.5);
      p.lineTo(cx - s * 1.05, cy + s * 0.5);
      p.close();
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const span = width + 200;
    const prog = (clock.value * cfg.speed + cfg.phase) % span;
    const x = cfg.dir > 0 ? prog - 90 : width - prog + 90;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    const y = height * cfg.y + rise;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={fishPath} color={cfg.color} />
    </Group>
  );
}

// A bait ball: a ring of tiny fish swirling as one silver vortex, each one
// pointed along its own orbit. Hovers and wanders instead of crossing.
const BAITBALLS = [
  { x: 0.5, y: 0.5, r: 62, n: 16, size: 7, speed: 0.0011, phase: 0, appear: [0.32, 0.44, 0.6, 0.7] },
];

function BaitBall({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof BAITBALLS)[number] }) {
  const opacity = useDerivedValue(() => {
    const dband = band(depth.value, cfg.appear, [0, 0.9, 0.9, 0]);
    // the whole ball catches the light in slow flashes, like real sardines
    const shimmer = 0.72 + 0.28 * Math.sin(clock.value * 0.0014 + cfg.phase);
    return dband * shimmer;
  });
  const fish = useDerivedValue(() => {
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    const s = cfg.size;
    for (let k = 0; k < cfg.n; k++) {
      const a = t * cfg.speed + (k / cfg.n) * Math.PI * 2 + Math.sin(t * 0.0009 + k * 2.1) * 0.18;
      const rx = cfg.r * (1 + Math.sin(t * 0.0007 + k) * 0.14);
      const ry = cfg.r * 0.58 * (1 + Math.cos(t * 0.0008 + k * 1.7) * 0.14);
      const cx = Math.cos(a) * rx;
      const cy = Math.sin(a) * ry;
      // point each fish along its orbit tangent
      const tx = -Math.sin(a) * rx;
      const ty = Math.cos(a) * ry;
      const len = Math.sqrt(tx * tx + ty * ty) || 1;
      const dx = (tx / len) * s;
      const dy = (ty / len) * s;
      const px = -dy * 0.38;
      const py = dx * 0.38;
      p.moveTo(cx + dx, cy + dy);
      p.lineTo(cx + px, cy + py);
      p.lineTo(cx - dx * 1.1, cy - dy * 1.1);
      p.lineTo(cx - px, cy - py);
      p.close();
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    const x = width * cfg.x + Math.sin(clock.value * 0.0003 + cfg.phase) * width * 0.16;
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.0005 + cfg.phase) * 18;
    return [{ translateX: x }, { translateY: y }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={fish} color="rgba(196,226,238,0.9)" />
    </Group>
  );
}

// A whale silhouette drifting through the abyss: huge, slow, a shadow that sells
// the depth. Gentler parallax so it lingers across the deep steps.
const WHALES = [
  { y: 0.52, size: 0.42, color: 'rgba(24,58,78,0.72)', speed: 0.006, dir: 1, phase: 120, appear: [0.72, 0.82, 0.94, 1] },
];

function Whale({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof WHALES)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.7, 0.7, 0]));
  const body = useMemo(() => {
    const s = width * cfg.size;
    const p = Skia.PathBuilder.Make();
    p.moveTo(s * 0.9, 0);
    p.quadTo(s * 0.9, -s * 0.4, s * 0.2, -s * 0.4);
    p.quadTo(-s * 0.6, -s * 0.34, -s * 0.95, -s * 0.12);
    p.lineTo(-s * 1.28, -s * 0.34);
    p.quadTo(-s * 1.05, 0, -s * 1.28, s * 0.34);
    p.lineTo(-s * 0.95, s * 0.12);
    p.quadTo(-s * 0.6, s * 0.38, s * 0.2, s * 0.44);
    p.quadTo(s * 0.9, s * 0.46, s * 0.9, 0);
    p.close();
    // pectoral fin
    p.moveTo(s * 0.1, s * 0.3);
    p.quadTo(-s * 0.1, s * 0.72, -s * 0.35, s * 0.6);
    p.quadTo(-s * 0.12, s * 0.42, s * 0.1, s * 0.3);
    p.close();
    return p.detach();
  }, [width, cfg.size]);
  const transform = useDerivedValue(() => {
    const s = width * cfg.size;
    const span = width + s * 3.2;
    const prog = (clock.value * cfg.speed + cfg.phase) % span;
    const x = cfg.dir > 0 ? prog - s * 1.6 : width - prog + s * 1.6;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * 3 * motion;
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.0006 + cfg.phase) * 12;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={body} color={cfg.color} />
      <Circle cx={width * cfg.size * 0.52} cy={-width * cfg.size * 0.08} r={2.4} color="rgba(10,26,36,0.9)" />
      {/* her calf, tucked above her wake, moving as one with her */}
      <Group
        transform={[
          { translateX: -width * cfg.size * 0.5 },
          { translateY: -width * cfg.size * 0.62 },
          { scale: 0.42 },
        ]}
      >
        <Path path={body} color="rgba(30,68,90,0.66)" />
        <Circle cx={width * cfg.size * 0.52} cy={-width * cfg.size * 0.08} r={2.2} color="rgba(10,26,36,0.8)" />
      </Group>
    </Group>
  );
}

// A sea turtle rowing through the sunlit zone, flippers pulling in slow strokes.
const TURTLES = [
  { y: 0.5, size: 58, speed: 0.016, dir: 1, phase: 90, appear: [0.28, 0.38, 0.54, 0.64] },
];

function Turtle({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof TURTLES)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.95, 0.95, 0]));
  const body = useMemo(() => {
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    p.addOval(Skia.XYWHRect(-s * 0.5, -s * 0.12, s, s * 0.3));
    p.addOval(Skia.XYWHRect(s * 0.42, -s * 0.14, s * 0.3, s * 0.26));
    return p.detach();
  }, [cfg.size]);
  const shell = useMemo(() => {
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    p.moveTo(-s * 0.48, -s * 0.02);
    p.quadTo(-s * 0.3, -s * 0.46, 0, -s * 0.48);
    p.quadTo(s * 0.34, -s * 0.44, s * 0.44, -s * 0.02);
    p.close();
    return p.detach();
  }, [cfg.size]);
  const flippers = useDerivedValue(() => {
    const s = cfg.size;
    const stroke = Math.sin(clock.value * 0.0021 + cfg.phase);
    const p = Skia.PathBuilder.Make();
    p.moveTo(s * 0.16, s * 0.06);
    p.quadTo(s * 0.02, s * 0.28 + stroke * s * 0.1, -s * 0.1, s * 0.44 + stroke * s * 0.16);
    p.quadTo(s * 0.12, s * 0.3, s * 0.24, s * 0.1);
    p.close();
    p.moveTo(-s * 0.3, s * 0.08);
    p.quadTo(-s * 0.42, s * 0.2 + stroke * s * 0.06, -s * 0.54, s * 0.24 + stroke * s * 0.08);
    p.quadTo(-s * 0.38, s * 0.16, -s * 0.26, s * 0.1);
    p.close();
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const span = width + cfg.size * 4;
    const prog = (clock.value * cfg.speed + cfg.phase * 5) % span;
    const x = cfg.dir > 0 ? prog - cfg.size * 2 : width - prog + cfg.size * 2;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.0011 + cfg.phase) * 10;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={flippers} color="#3f8f6e" />
      <Path path={body} color="#57b389" />
      <Path path={shell} color="#2f7d5f" />
      <Circle cx={cfg.size * 0.6} cy={-cfg.size * 0.04} r={2} color="#0b1a22" />
    </Group>
  );
}

// A manta ray gliding across the twilight boundary: slow wingbeats, a long tail.
const MANTAS = [
  { y: 0.52, size: 0.36, speed: 0.011, dir: -1, phase: 45, appear: [0.44, 0.56, 0.72, 0.84] },
];

function Manta({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof MANTAS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.85, 0.85, 0]));
  const wings = useDerivedValue(() => {
    const s = width * cfg.size;
    const flap = Math.sin(clock.value * 0.0014 + cfg.phase);
    const p = Skia.PathBuilder.Make();
    // far wing, below
    p.moveTo(-s * 0.2, s * 0.01);
    p.quadTo(s * 0.02, s * 0.12, s * 0.14, s * 0.3 + flap * s * 0.09);
    p.quadTo(-s * 0.06, s * 0.14, -s * 0.3, s * 0.04);
    p.close();
    // body
    p.moveTo(s * 0.48, 0);
    p.quadTo(s * 0.2, -s * 0.09, -s * 0.34, -s * 0.03);
    p.quadTo(-s * 0.44, 0, -s * 0.34, s * 0.05);
    p.quadTo(s * 0.2, s * 0.09, s * 0.48, 0);
    p.close();
    // near wing, above
    p.moveTo(-s * 0.26, -s * 0.02);
    p.quadTo(0, -s * 0.14, s * 0.18, -s * 0.36 - flap * s * 0.13);
    p.quadTo(-s * 0.04, -s * 0.16, -s * 0.4, -s * 0.03);
    p.close();
    return p.detach();
  });
  const tail = useDerivedValue(() => {
    const s = width * cfg.size;
    const flap = Math.sin(clock.value * 0.0014 + cfg.phase);
    const p = Skia.PathBuilder.Make();
    p.moveTo(-s * 0.4, 0);
    p.quadTo(-s * 0.62, flap * 6, -s * 0.85, -flap * 8);
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const s = width * cfg.size;
    const span = width + s * 3;
    const prog = (clock.value * cfg.speed + cfg.phase * 8) % span;
    const x = cfg.dir > 0 ? prog - s * 1.5 : width - prog + s * 1.5;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * 4 * motion;
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.0008 + cfg.phase) * 14;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={wings} color="rgba(38,72,96,0.85)" />
      <Path path={tail} style="stroke" strokeWidth={2.5} strokeCap="round" color="rgba(38,72,96,0.85)" />
    </Group>
  );
}

// A small squid drifting through the twilight, tentacles trailing behind.
const SQUIDS = [
  { y: 0.56, size: 30, speed: 0.02, dir: 1, phase: 210, appear: [0.5, 0.6, 0.76, 0.86] },
];

function Squid({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof SQUIDS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.8, 0.8, 0]));
  const mantle = useMemo(() => {
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    p.moveTo(s * 0.7, 0);
    p.quadTo(s * 0.3, -s * 0.26, -s * 0.1, -s * 0.2);
    p.quadTo(-s * 0.32, 0, -s * 0.1, s * 0.2);
    p.quadTo(s * 0.3, s * 0.26, s * 0.7, 0);
    p.close();
    p.moveTo(s * 0.44, -s * 0.1);
    p.lineTo(s * 0.66, -s * 0.32);
    p.lineTo(s * 0.7, -s * 0.02);
    p.close();
    return p.detach();
  }, [cfg.size]);
  const tentacles = useDerivedValue(() => {
    const s = cfg.size;
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    for (let i = -2; i <= 2; i++) {
      p.moveTo(-s * 0.22, i * s * 0.07);
      p.quadTo(
        -s * 0.55,
        i * s * 0.12 + Math.sin(t * 0.003 + i + cfg.phase) * 4,
        -s * 0.9,
        i * s * 0.16 + Math.sin(t * 0.0024 + i * 1.7 + cfg.phase) * 6,
      );
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const span = width + cfg.size * 4;
    const prog = (clock.value * cfg.speed + cfg.phase * 3) % span;
    const x = cfg.dir > 0 ? prog - cfg.size * 2 : width - prog + cfg.size * 2;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.0013 + cfg.phase) * 9;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={tentacles} style="stroke" strokeWidth={2} strokeCap="round" color="rgba(214,164,222,0.6)" />
      <Path path={mantle} color="rgba(214,164,222,0.55)" />
      <Circle cx={-cfg.size * 0.06} cy={0} r={2.6} color="#0b1a22" />
    </Group>
  );
}

// Comb jellies: glassy little bells with rows of running rainbow lights, the
// most hypnotic residents of the twilight zone.
const COMBJELLIES = [
  { x: 0.3, y: 0.46, size: 36, drift: 0.0008, phase: 1.2, appear: [0.52, 0.62, 0.78, 0.88] },
  { x: 0.76, y: 0.56, size: 27, drift: 0.001, phase: 4.4, appear: [0.58, 0.68, 0.84, 0.94] },
];

const COMB_ROWS = [-0.66, -0.22, 0.22, 0.66];
const COMB_COLORS = ['#ff9ed2', '#9ff2ff', '#ffe9a6'];

// One color-group of beads running down the comb rows: bead j on row r belongs
// to color (j + r) % 3, and every bead slides toward the tail forever, which is
// exactly how real ctenophore combs scatter light.
function useCombBeads(clock: SharedValue<number>, size: number, phase: number, ci: number) {
  return useDerivedValue(() => {
    const t = clock.value;
    const a = size * 0.5;
    const b = size * 0.62;
    const p = Skia.PathBuilder.Make();
    for (let r = 0; r < COMB_ROWS.length; r++) {
      for (let j = 0; j < 6; j++) {
        if ((j + r) % 3 !== ci) continue;
        const tt = ((j / 6 + t * 0.00035 + r * 0.17 + phase) % 1 + 1) % 1;
        const y = -b + tt * b * 2;
        const bulge = Math.sqrt(Math.max(0, 1 - (y / b) * (y / b)));
        const x = COMB_ROWS[r] * a * bulge;
        p.addOval(Skia.XYWHRect(x - 1.6, y - 1.6, 3.2, 3.2));
      }
    }
    return p.detach();
  });
}

function CombJelly({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof COMBJELLIES)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.9, 0.9, 0]));
  const bell = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.addOval(Skia.XYWHRect(-cfg.size * 0.5, -cfg.size * 0.62, cfg.size, cfg.size * 1.24));
    return p.detach();
  }, [cfg.size]);
  const beadsA = useCombBeads(clock, cfg.size, cfg.phase, 0);
  const beadsB = useCombBeads(clock, cfg.size, cfg.phase, 1);
  const beadsC = useCombBeads(clock, cfg.size, cfg.phase, 2);
  const transform = useDerivedValue(() => {
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    const x = width * cfg.x + Math.sin(clock.value * cfg.drift + cfg.phase) * 26;
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.0009 + cfg.phase) * 12;
    const tilt = Math.sin(clock.value * 0.0005 + cfg.phase) * 0.16;
    return [{ translateX: x }, { translateY: y }, { rotate: tilt }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={bell} color="rgba(190,222,236,0.14)">
        <BlurMask blur={3} style="normal" />
      </Path>
      <Path path={bell} style="stroke" strokeWidth={1.2} color="rgba(196,230,242,0.45)" />
      <Path path={beadsA} color={COMB_COLORS[0]} />
      <Path path={beadsB} color={COMB_COLORS[1]} />
      <Path path={beadsC} color={COMB_COLORS[2]} />
    </Group>
  );
}

// Lanternfish: small dark bodies stitched with glowing photophores, deep zone.
const LANTERN_OFFSETS = [
  { ox: 0, oy: 0 }, { ox: 18, oy: -10 }, { ox: 34, oy: 3 }, { ox: 12, oy: 12 },
  { ox: 30, oy: -20 }, { ox: 48, oy: -7 }, { ox: 44, oy: 13 },
];
const LANTERNS = [
  { y: 0.54, size: 9, speed: 0.026, dir: -1, phase: 340, appear: [0.62, 0.72, 0.88, 0.96] },
];

function Lanternfish({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof LANTERNS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.9, 0.9, 0]));
  const bodies = useDerivedValue(() => {
    const p = Skia.PathBuilder.Make();
    const t = clock.value;
    const s = cfg.size;
    for (let k = 0; k < LANTERN_OFFSETS.length; k++) {
      const o = LANTERN_OFFSETS[k];
      const cx = o.ox;
      const cy = o.oy + Math.sin(t * 0.004 + k * 1.3) * 2.5;
      p.addOval(Skia.XYWHRect(cx - s * 0.55, cy - s * 0.3, s * 1.1, s * 0.6));
      p.moveTo(cx - s * 0.45, cy);
      p.lineTo(cx - s * 1.0, cy - s * 0.45);
      p.lineTo(cx - s * 1.0, cy + s * 0.45);
      p.close();
    }
    return p.detach();
  });
  const lights = useDerivedValue(() => {
    const p = Skia.PathBuilder.Make();
    const t = clock.value;
    const s = cfg.size;
    for (let k = 0; k < LANTERN_OFFSETS.length; k++) {
      const o = LANTERN_OFFSETS[k];
      const cx = o.ox;
      const cy = o.oy + Math.sin(t * 0.004 + k * 1.3) * 2.5;
      p.addOval(Skia.XYWHRect(cx - s * 0.25 - 1.1, cy + s * 0.16 - 1.1, 2.2, 2.2));
      p.addOval(Skia.XYWHRect(cx + s * 0.2 - 1.1, cy + s * 0.18 - 1.1, 2.2, 2.2));
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const span = width + 220;
    const prog = (clock.value * cfg.speed + cfg.phase) % span;
    const x = cfg.dir > 0 ? prog - 100 : width - prog + 100;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * SEA_PARALLAX * motion;
    const y = height * cfg.y + rise;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={bodies} color="rgba(28,50,68,0.95)" />
      <Path path={lights} color="rgba(143,252,224,0.95)" />
    </Group>
  );
}

// A siphonophore: a drifting chain of linked glowing bells, pure abyss.
const SIPHONOPHORES = [
  { x: 0.66, len: 120, drift: 0.0006, phase: 3.1, appear: [0.68, 0.78, 0.93, 1] },
];

function Siphonophore({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof SIPHONOPHORES)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.75, 0.75, 0]));
  const line = useDerivedValue(() => {
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    for (let i = 0; i <= 10; i++) {
      const y = (i / 10) * cfg.len;
      const x = Math.sin(i * 0.8 + t * 0.0012 + cfg.phase) * 9;
      if (i === 0) p.moveTo(x, y);
      else p.lineTo(x, y);
    }
    return p.detach();
  });
  const beads = useDerivedValue(() => {
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    for (let i = 0; i <= 10; i++) {
      const y = (i / 10) * cfg.len;
      const x = Math.sin(i * 0.8 + t * 0.0012 + cfg.phase) * 9;
      const r = i % 2 === 0 ? 2.4 : 1.4;
      p.addOval(Skia.XYWHRect(x - r, y - r, r * 2, r * 2));
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => {
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * 5 * motion;
    const x = width * cfg.x + Math.sin(clock.value * cfg.drift + cfg.phase) * 20;
    const y = height * 0.35 + rise + Math.sin(clock.value * 0.0009 + cfg.phase) * 10;
    return [{ translateX: x }, { translateY: y }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={line} style="stroke" strokeWidth={1.5} color="rgba(150,220,255,0.4)" />
      <Path path={beads} color="rgba(174,242,255,0.85)" />
    </Group>
  );
}

// The anglerfish: the darkest stretch of the dive gets its famous lantern.
const ANGLERS = [
  { y: 0.5, size: 54, speed: 0.009, dir: -1, phase: 130, appear: [0.78, 0.87, 0.96, 1] },
];

function Angler({ depth, clock, width, height, motion, cfg }: LayerProps & { cfg: (typeof ANGLERS)[number] }) {
  const opacity = useDerivedValue(() => band(depth.value, cfg.appear, [0, 0.95, 0.95, 0]));
  const body = useMemo(() => {
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    p.moveTo(s * 0.52, -s * 0.06);
    p.quadTo(s * 0.18, -s * 0.44, -s * 0.16, -s * 0.36);
    p.quadTo(-s * 0.52, -s * 0.22, -s * 0.66, -s * 0.02);
    p.lineTo(-s * 0.9, -s * 0.2);
    p.quadTo(-s * 0.8, 0, -s * 0.9, s * 0.2);
    p.lineTo(-s * 0.66, s * 0.06);
    p.quadTo(-s * 0.3, s * 0.4, s * 0.12, s * 0.34);
    p.quadTo(s * 0.4, s * 0.3, s * 0.58, s * 0.2);
    p.quadTo(s * 0.3, s * 0.08, s * 0.52, -s * 0.06);
    p.close();
    return p.detach();
  }, [cfg.size]);
  const teeth = useMemo(() => {
    const s = cfg.size;
    const p = Skia.PathBuilder.Make();
    p.moveTo(s * 0.42, -s * 0.03); p.lineTo(s * 0.45, s * 0.06); p.lineTo(s * 0.48, -s * 0.01); p.close();
    p.moveTo(s * 0.3, s * 0.02); p.lineTo(s * 0.33, s * 0.1); p.lineTo(s * 0.37, s * 0.03); p.close();
    p.moveTo(s * 0.5, s * 0.16); p.lineTo(s * 0.5, s * 0.06); p.lineTo(s * 0.55, s * 0.14); p.close();
    p.moveTo(s * 0.38, s * 0.22); p.lineTo(s * 0.4, s * 0.12); p.lineTo(s * 0.45, s * 0.2); p.close();
    return p.detach();
  }, [cfg.size]);
  const rod = useDerivedValue(() => {
    const s = cfg.size;
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    p.moveTo(s * 0.14, -s * 0.38);
    p.quadTo(
      s * 0.3,
      -s * 0.72,
      s * 0.52 + Math.sin(t * 0.0016 + cfg.phase) * 3,
      -s * 0.56 + Math.sin(t * 0.002 + cfg.phase) * 4,
    );
    return p.detach();
  });
  const lureT = useDerivedValue(() => [
    { translateX: cfg.size * 0.52 + Math.sin(clock.value * 0.0016 + cfg.phase) * 3 },
    { translateY: -cfg.size * 0.56 + Math.sin(clock.value * 0.002 + cfg.phase) * 4 },
  ]);
  const pulse = useDerivedValue(() => 0.65 + 0.35 * Math.sin(clock.value * 0.003 + cfg.phase));
  const transform = useDerivedValue(() => {
    const s = cfg.size;
    const span = width + s * 4;
    const prog = (clock.value * cfg.speed + cfg.phase * 6) % span;
    const x = cfg.dir > 0 ? prog - s * 2 : width - prog + s * 2;
    const dCenter = (cfg.appear[1] + cfg.appear[2]) / 2;
    const rise = (dCenter - depth.value) * height * 3.5 * motion;
    const y = height * cfg.y + rise + Math.sin(clock.value * 0.0009 + cfg.phase) * 9;
    return [{ translateX: x }, { translateY: y }, { scaleX: cfg.dir }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={body} color="#0d1e2c" />
      <Path path={teeth} color="#cfe8f0" />
      <Circle cx={cfg.size * 0.2} cy={-cfg.size * 0.14} r={2.6} color="#9fd2e2" />
      <Path path={rod} style="stroke" strokeWidth={2} strokeCap="round" color="rgba(174,242,255,0.65)" />
      <Group opacity={pulse} transform={lureT}>
        <Circle cx={0} cy={0} r={8} color="#aef2ff">
          <BlurMask blur={10} style="normal" />
        </Circle>
        <Circle cx={0} cy={0} r={3.2} color="#eefcff" />
      </Group>
    </Group>
  );
}

// Marine snow: pale specks sinking through the deep, rushing up as you descend.
const SNOWFLAKES = Array.from({ length: 18 }, (_, i) => ({
  fx: (i * 0.053 + 0.03) % 1,
  r: 0.8 + (i % 3) * 0.5,
  speed: 0.008 + (i % 5) * 0.005,
  phase: i * 137,
  wob: 5 + (i % 4) * 4,
}));

function MarineSnow({ depth, clock, width, height, motion }: LayerProps) {
  const opacity = useDerivedValue(() => band(depth.value, [0.48, 0.6, 0.96, 1], [0, 0.45, 0.45, 0.2]));
  const flakes = useDerivedValue(() => {
    const p = Skia.PathBuilder.Make();
    const total = height + 40;
    for (let i = 0; i < SNOWFLAKES.length; i++) {
      const c = SNOWFLAKES[i];
      let y = (clock.value * c.speed + c.phase - depth.value * height * 5 * motion) % total;
      if (y < 0) y += total;
      y -= 20;
      const x = width * c.fx + Math.sin(clock.value * 0.0006 + c.phase) * c.wob;
      p.addOval(Skia.XYWHRect(x - c.r, y - c.r, c.r * 2, c.r * 2));
    }
    return p.detach();
  });
  return (
    <Group opacity={opacity}>
      <Path path={flakes} color="rgba(224,240,248,0.7)" />
    </Group>
  );
}

// A current of bioluminescent plankton: glowing motes flowing along a standing
// wave through the midnight zone, like a river of light in the dark.
function GlowRibbon({ depth, clock, width, height, motion }: LayerProps) {
  const opacity = useDerivedValue(() => band(depth.value, [0.62, 0.72, 0.94, 1], [0, 0.9, 0.9, 0.35]));
  const motes = useDerivedValue(() => {
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    const span = width + 160;
    const rise = (0.82 - depth.value) * height * 5 * motion;
    const yBase = height * 0.5 + rise;
    for (let k = 0; k < 26; k++) {
      const x = (((k / 26) * span + t * 0.014) % span) - 80;
      // the wave is fixed in space; the motes flow through it like a current
      const y = yBase + Math.sin(x * 0.016 + t * 0.0009) * 34 + Math.sin(x * 0.007 - t * 0.0006) * 18;
      const r = 1 + (k % 3) * 0.7;
      p.addOval(Skia.XYWHRect(x - r, y - r, r * 2, r * 2));
    }
    return p.detach();
  });
  return (
    <Group opacity={opacity}>
      <Path path={motes} color="rgba(143,252,224,0.5)">
        <BlurMask blur={6} style="normal" />
      </Path>
      <Path path={motes} color="rgba(214,255,244,0.9)" />
    </Group>
  );
}

// ── The living reef ─────────────────────────────────────────────────────────
// Every wave you ride plants one piece of life on your seabed, in a fixed
// deterministic sequence: bare sand slowly becomes your reef. Nothing here is
// random and nothing ever dies. Milestone waves (5, 10, 25, 50) plant rarer
// creatures. The crab is a permanent resident and keeps you company from wave
// zero.
export const REEF_CAP = 56;

type ReefKind =
  | 'algae'
  | 'coral'
  | 'shell'
  | 'anemone'
  | 'starfish'
  | 'seahorse'
  | 'clownfish'
  | 'octopus'
  | 'anchor';

interface ReefCfg {
  kind: ReefKind;
  x: number;
  yOff: number;
  s: number;
  phase: number;
  hue: number;
}

const REEF_CYCLE: ReefKind[] = ['algae', 'coral', 'shell', 'anemone', 'starfish'];
const REEF_MILESTONES: Record<number, ReefKind> = {
  4: 'seahorse',
  9: 'clownfish',
  24: 'octopus',
  49: 'anchor',
};
// These plant their base under the sand line (drawn before the sand); the rest
// rest on top of it.
const REEF_BURIED: ReefKind[] = ['algae', 'coral', 'anemone', 'seahorse', 'octopus', 'anchor'];

const ALGAE_HUES = ['#2f9e6a', '#37b277', '#3fbc82'];
const CORAL_HUES = ['#e0745a', '#d95f7a', '#e88a4a'];
const ANEMONE_HUES = ['#d95f9a', '#c86fb4', '#b878d6'];
const SHELL_HUES = ['#eadfc0', '#e4cfa4', '#dfc092'];
const STAR_HUES = ['#e8875a', '#d97a4a', '#e89a6a'];

// Deterministic layout: golden-ratio spacing spreads plants evenly with no
// clumping; depth rows and sizes vary; stable across sessions forever.
function reefCfg(i: number): ReefCfg {
  const kind = REEF_MILESTONES[i] ?? REEF_CYCLE[i % REEF_CYCLE.length];
  const yOff = 8 + ((i * 37) % 26);
  return {
    kind,
    x: 0.06 + ((i * 0.618034) % 1) * 0.88,
    yOff,
    s: (0.78 + ((i * 53) % 40) / 100) * (0.88 + yOff / 220),
    phase: i * 97,
    hue: i % 3,
  };
}

type ReefProps = SeabedChildProps & { cfg: ReefCfg; grow?: SharedValue<number> };

function ReefAlgae({ clock, seabedY, width, cfg, grow }: ReefProps) {
  const path = useDerivedValue(() => {
    const sway = Math.sin(clock.value * 0.0018 + cfg.phase) * 10;
    const p = Skia.PathBuilder.Make();
    p.moveTo(0, 0);
    p.quadTo(sway * 0.5, -36, sway, -66);
    return p.detach();
  });
  const transform = useDerivedValue(() => [
    { translateX: width * cfg.x },
    { translateY: seabedY.value + cfg.yOff },
    { scale: cfg.s * (grow ? grow.value : 1) },
  ]);
  return (
    <Group transform={transform}>
      <Path path={path} style="stroke" strokeWidth={5.5} strokeCap="round" color={ALGAE_HUES[cfg.hue]} />
    </Group>
  );
}

function ReefCoral({ clock, seabedY, width, cfg, grow }: ReefProps) {
  const staticPath = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    const s = 24;
    p.moveTo(0, 0);
    p.lineTo(0, -s);
    p.moveTo(0, -s * 0.5);
    p.lineTo(-s * 0.6, -s * 1.1);
    p.moveTo(0, -s * 0.6);
    p.lineTo(s * 0.6, -s * 1.2);
    p.moveTo(0, -s * 0.85);
    p.lineTo(-s * 0.3, -s * 1.4);
    return p.detach();
  }, []);
  const transform = useDerivedValue(() => {
    const sway = Math.sin(clock.value * 0.0015 + cfg.phase) * 0.04;
    return [
      { translateX: width * cfg.x },
      { translateY: seabedY.value + cfg.yOff },
      { scale: cfg.s * (grow ? grow.value : 1) },
      { rotate: sway },
    ];
  });
  return (
    <Group transform={transform}>
      <Path
        path={staticPath}
        style="stroke"
        strokeWidth={4.5}
        strokeCap="round"
        strokeJoin="round"
        color={CORAL_HUES[cfg.hue]}
      />
    </Group>
  );
}

function ReefAnemone({ clock, seabedY, width, cfg, grow }: ReefProps) {
  const path = useDerivedValue(() => {
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    for (let i = 0; i < 8; i++) {
      const a = -Math.PI / 2 + (i / 7 - 0.5) * 1.9;
      const sway = Math.sin(t * 0.002 + cfg.phase + i) * 3;
      const bx = Math.cos(a) * 4;
      p.moveTo(bx, 0);
      p.quadTo(
        bx + Math.cos(a) * 11 + sway * 0.5,
        Math.sin(a) * 11,
        bx + Math.cos(a) * 22 + sway,
        Math.sin(a) * 22,
      );
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => [
    { translateX: width * cfg.x },
    { translateY: seabedY.value + cfg.yOff },
    { scale: cfg.s * (grow ? grow.value : 1) },
  ]);
  return (
    <Group transform={transform}>
      <Path path={path} style="stroke" strokeWidth={3.5} strokeCap="round" color={ANEMONE_HUES[cfg.hue]} />
    </Group>
  );
}

function ReefShell({ seabedY, width, cfg, grow }: ReefProps) {
  const body = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.moveTo(-11, 0);
    p.quadTo(-11, -16, 0, -17);
    p.quadTo(11, -16, 11, 0);
    p.close();
    return p.detach();
  }, []);
  const ridges = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.moveTo(0, -1);
    p.lineTo(-5.5, -14);
    p.moveTo(0, -1);
    p.lineTo(0, -16);
    p.moveTo(0, -1);
    p.lineTo(5.5, -14);
    return p.detach();
  }, []);
  const transform = useDerivedValue(() => [
    { translateX: width * cfg.x },
    { translateY: seabedY.value + cfg.yOff },
    { scale: cfg.s * (grow ? grow.value : 1) },
  ]);
  return (
    <Group transform={transform}>
      <Path path={body} color={SHELL_HUES[cfg.hue]} />
      <Path path={ridges} style="stroke" strokeWidth={1.4} strokeCap="round" color="rgba(36,23,4,0.28)" />
    </Group>
  );
}

function ReefStarfish({ seabedY, width, cfg, grow }: ReefProps) {
  const path = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    const R = 10;
    const r = 4.2;
    for (let i = 0; i < 10; i++) {
      const a = (i * Math.PI) / 5 - Math.PI / 2;
      const rad = i % 2 === 0 ? R : r;
      const x = Math.cos(a) * rad;
      const y = Math.sin(a) * rad;
      if (i === 0) p.moveTo(x, y);
      else p.lineTo(x, y);
    }
    p.close();
    return p.detach();
  }, []);
  const transform = useDerivedValue(() => [
    { translateX: width * cfg.x },
    { translateY: seabedY.value + cfg.yOff },
    { scale: cfg.s * (grow ? grow.value : 1) },
    { rotate: cfg.phase * 0.01 },
  ]);
  return (
    <Group transform={transform}>
      <Path path={path} color={STAR_HUES[cfg.hue]} />
    </Group>
  );
}

// Milestone, wave 5: a seahorse anchors itself in your reef.
function ReefSeahorse({ clock, seabedY, width, cfg, grow }: ReefProps) {
  const body = useDerivedValue(() => {
    const lean = Math.sin(clock.value * 0.0012 + cfg.phase) * 2;
    const p = Skia.PathBuilder.Make();
    p.moveTo(-6 + lean, -40);
    p.quadTo(8 + lean, -36, 6, -22);
    p.quadTo(4, -10, 2, -7);
    p.quadTo(-5, 0, 1, 3);
    p.quadTo(6, 5, 3, 1);
    return p.detach();
  });
  const snout = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.moveTo(-6, -40);
    p.lineTo(-15, -37);
    return p.detach();
  }, []);
  const transform = useDerivedValue(() => [
    { translateX: width * cfg.x },
    { translateY: seabedY.value + cfg.yOff },
    { scale: cfg.s * (grow ? grow.value : 1) },
  ]);
  return (
    <Group transform={transform}>
      <Path path={body} style="stroke" strokeWidth={7} strokeCap="round" color="#e8c060" />
      <Path path={snout} style="stroke" strokeWidth={3.5} strokeCap="round" color="#e8c060" />
      <Circle cx={-4} cy={-41} r={1.6} color="#0b1a22" />
    </Group>
  );
}

// Milestone, wave 10: a clownfish moves in and hovers over the reef.
function ReefClownfish({ clock, seabedY, width, cfg, grow }: ReefProps) {
  const body = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.addOval(Skia.XYWHRect(-9, -6, 18, 12));
    p.moveTo(-8, 0);
    p.lineTo(-14, -5);
    p.lineTo(-14, 5);
    p.close();
    return p.detach();
  }, []);
  const stripes = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.addOval(Skia.XYWHRect(-4.4, -5.6, 3.2, 11.2));
    p.addOval(Skia.XYWHRect(3.2, -4.8, 2.8, 9.6));
    return p.detach();
  }, []);
  const transform = useDerivedValue(() => [
    { translateX: width * cfg.x + Math.sin(clock.value * 0.0009 + cfg.phase) * 8 },
    { translateY: seabedY.value + cfg.yOff - 30 + Math.sin(clock.value * 0.0015 + cfg.phase) * 5 },
    { scale: cfg.s * (grow ? grow.value : 1) },
  ]);
  return (
    <Group transform={transform}>
      <Path path={body} color="#e8823f" />
      <Path path={stripes} color="#f4efe2" />
      <Circle cx={5.5} cy={-1.5} r={1.3} color="#0b1a22" />
    </Group>
  );
}

// Milestone, wave 25: an octopus settles in.
function ReefOctopus({ clock, seabedY, width, cfg, grow }: ReefProps) {
  const head = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.moveTo(-10, 0);
    p.quadTo(-11, -17, 0, -17);
    p.quadTo(11, -17, 10, 0);
    p.close();
    return p.detach();
  }, []);
  const arms = useDerivedValue(() => {
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    for (let i = -2; i <= 2; i++) {
      p.moveTo(i * 4.2, -2);
      p.quadTo(
        i * 5 + Math.sin(t * 0.003 + i + cfg.phase) * 3,
        6,
        i * 6.4 + Math.sin(t * 0.002 + i * 1.4 + cfg.phase) * 4,
        12,
      );
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => [
    { translateX: width * cfg.x },
    { translateY: seabedY.value + cfg.yOff },
    { scale: cfg.s * (grow ? grow.value : 1) },
  ]);
  return (
    <Group transform={transform}>
      <Path path={arms} style="stroke" strokeWidth={3} strokeCap="round" color="#9a6fc0" />
      <Path path={head} color="#9a6fc0" />
      <Circle cx={-3.5} cy={-8} r={1.4} color="#0b1a22" />
      <Circle cx={3.5} cy={-8} r={1.4} color="#0b1a22" />
    </Group>
  );
}

// Milestone, wave 50: an old anchor, half-keeled in your sand. You held.
function ReefAnchor({ seabedY, width, cfg, grow }: ReefProps) {
  const path = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.addOval(Skia.XYWHRect(-3.5, -37, 7, 7));
    p.moveTo(0, -30);
    p.lineTo(0, 6);
    p.moveTo(-8, -24);
    p.lineTo(8, -24);
    p.moveTo(-14, -8);
    p.quadTo(0, 12, 14, -8);
    return p.detach();
  }, []);
  const transform = useDerivedValue(() => [
    { translateX: width * cfg.x },
    { translateY: seabedY.value + cfg.yOff },
    { scale: cfg.s * (grow ? grow.value : 1) },
    { rotate: -0.14 },
  ]);
  return (
    <Group transform={transform}>
      <Path path={path} style="stroke" strokeWidth={3.5} strokeCap="round" color="rgba(52,72,92,0.9)" />
    </Group>
  );
}

function ReefItem(props: ReefProps) {
  switch (props.cfg.kind) {
    case 'algae':
      return <ReefAlgae {...props} />;
    case 'coral':
      return <ReefCoral {...props} />;
    case 'shell':
      return <ReefShell {...props} />;
    case 'anemone':
      return <ReefAnemone {...props} />;
    case 'starfish':
      return <ReefStarfish {...props} />;
    case 'seahorse':
      return <ReefSeahorse {...props} />;
    case 'clownfish':
      return <ReefClownfish {...props} />;
    case 'octopus':
      return <ReefOctopus {...props} />;
    case 'anchor':
      return <ReefAnchor {...props} />;
  }
}

// Garden eels: shy slender bodies swaying out of the sand, each easing back
// into its burrow and out again on its own slow rhythm.
const EELS = [
  { fx: 0.09, h: 34, phase: 0.5 },
  { fx: 0.15, h: 26, phase: 2.1 },
  { fx: 0.46, h: 38, phase: 3.9 },
  { fx: 0.87, h: 30, phase: 1.3 },
  { fx: 0.94, h: 24, phase: 5.2 },
];

function GardenEels({ clock, seabedY, width }: SeabedChildProps) {
  const bodies = useDerivedValue(() => {
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    for (let i = 0; i < EELS.length; i++) {
      const e = EELS[i];
      const x = width * e.fx;
      const base = seabedY.value + 26 + i * 2;
      const out = 0.55 + 0.45 * Math.sin(t * 0.00042 + e.phase * 2);
      const h = e.h * out;
      const sway = Math.sin(t * 0.0016 + e.phase) * 5;
      const sway2 = Math.sin(t * 0.0011 + e.phase * 1.7) * 8;
      p.moveTo(x, base);
      p.quadTo(x + sway, base - h * 0.55, x + sway2, base - h);
    }
    return p.detach();
  });
  return <Path path={bodies} style="stroke" strokeWidth={3} strokeCap="round" color="#9fb08e" />;
}

// A little crab pacing the sand, legs twitching. The reef's permanent
// resident: it keeps you company from wave zero.
function Crab({ clock, seabedY, width }: SeabedChildProps) {
  const legs = useDerivedValue(() => {
    const t = clock.value;
    const p = Skia.PathBuilder.Make();
    for (let i = -1; i <= 1; i++) {
      const lift = Math.sin(t * 0.004 + i * 2) * 1.5;
      p.moveTo(-6 + i * 2, 2);
      p.quadTo(-12 + i * 3, 6 + lift, -15 + i * 3, 10);
      p.moveTo(6 - i * 2, 2);
      p.quadTo(12 - i * 3, 6 - lift, 15 - i * 3, 10);
    }
    return p.detach();
  });
  const transform = useDerivedValue(() => [
    { translateX: width * 0.78 + Math.sin(clock.value * 0.0004) * 24 },
    { translateY: seabedY.value + 30 },
  ]);
  return (
    <Group transform={transform}>
      <Path path={legs} style="stroke" strokeWidth={2} strokeCap="round" color="#b34a36" />
      <Circle cx={0} cy={0} r={7} color="#cf5a3f" />
      <Circle cx={-8} cy={-3} r={2.6} color="#cf5a3f" />
      <Circle cx={8} cy={-3} r={2.6} color="#cf5a3f" />
      <Circle cx={-3} cy={-2} r={1.1} color="#2a1208" />
      <Circle cx={3} cy={-2} r={1.1} color="#2a1208" />
    </Group>
  );
}

function Seabed({
  depth,
  clock,
  width,
  height,
  reefCount,
  sprout,
}: LayerProps & { reefCount: number; sprout?: SharedValue<number> }) {
  const opacity = useDerivedValue(() => band(depth.value, [0.9, 0.97, 1], [0, 1, 1]));
  // Only surfaces on the final step, and sits high so all the copy rests on sand.
  const topY = useDerivedValue(() => band(depth.value, [0.9, 1], [height + 120, height * 0.16]));
  const sand = useDerivedValue(() => {
    const y = topY.value;
    const p = Skia.PathBuilder.Make();
    const steps = 14;
    p.moveTo(0, y + 14);
    for (let i = 0; i <= steps; i++) {
      const x = (i / steps) * width;
      const yy = y + Math.sin((i / steps) * Math.PI * 3) * 10;
      p.lineTo(x, yy);
    }
    p.lineTo(width, height);
    p.lineTo(0, height);
    p.close();
    return p.detach();
  });
  const sandStart = useDerivedValue(() => vec(0, topY.value - 10));
  const sandEnd = useMemo(() => vec(0, height), [height]);
  // One reef item per wave ridden, in fixed order; the next one stands by to
  // sprout (scaled by `sprout`) during the reveal ceremony.
  const planted = useMemo(
    () => Array.from({ length: Math.min(reefCount, REEF_CAP) }, (_, i) => reefCfg(i)),
    [reefCount],
  );
  const sprouting = useMemo(
    () => (reefCount < REEF_CAP ? reefCfg(reefCount) : null),
    [reefCount],
  );
  return (
    <Group opacity={opacity}>
      {planted.map((c, i) =>
        REEF_BURIED.includes(c.kind) ? (
          <ReefItem key={`rb-${i}`} clock={clock} seabedY={topY} width={width} cfg={c} />
        ) : null,
      )}
      {sprouting && sprout && REEF_BURIED.includes(sprouting.kind) && (
        <ReefItem clock={clock} seabedY={topY} width={width} cfg={sprouting} grow={sprout} />
      )}
      <Path path={sand}>
        <LinearGradient start={sandStart} end={sandEnd} colors={['#e8c878', '#c79a4e']} />
      </Path>
      {planted.map((c, i) =>
        !REEF_BURIED.includes(c.kind) ? (
          <ReefItem key={`rs-${i}`} clock={clock} seabedY={topY} width={width} cfg={c} />
        ) : null,
      )}
      {sprouting && sprout && !REEF_BURIED.includes(sprouting.kind) && (
        <ReefItem clock={clock} seabedY={topY} width={width} cfg={sprouting} grow={sprout} />
      )}
      <GardenEels clock={clock} seabedY={topY} width={width} />
      <Crab clock={clock} seabedY={topY} width={width} />
    </Group>
  );
}

// Vertical speed streaks, only visible during the between-section dive `surge`.
// They rush the way the world moves past you: upward while diving, down while
// surfacing (direction < 0).
const STREAKS = [
  { x: 0.1, len: 60, w: 2, speed: 1.1, phase: 0 },
  { x: 0.22, len: 90, w: 2.5, speed: 1.4, phase: 130 },
  { x: 0.34, len: 50, w: 1.5, speed: 1.0, phase: 260 },
  { x: 0.46, len: 110, w: 3, speed: 1.6, phase: 60 },
  { x: 0.56, len: 70, w: 2, speed: 1.2, phase: 300 },
  { x: 0.66, len: 95, w: 2.5, speed: 1.5, phase: 180 },
  { x: 0.78, len: 55, w: 1.5, speed: 1.1, phase: 90 },
  { x: 0.88, len: 100, w: 3, speed: 1.7, phase: 240 },
  { x: 0.16, len: 80, w: 2, speed: 1.3, phase: 350 },
  { x: 0.72, len: 65, w: 2, speed: 1.2, phase: 400 },
];

function Streak({
  surge,
  direction,
  clock,
  width,
  height,
  cfg,
}: {
  surge: SharedValue<number>;
  direction: SharedValue<number>;
  clock: SharedValue<number>;
  width: number;
  height: number;
  cfg: (typeof STREAKS)[number];
}) {
  const opacity = useDerivedValue(() => surge.value * 0.35);
  const transform = useDerivedValue(() => {
    const total = height + cfg.len + 60;
    const base = (clock.value * cfg.speed + cfg.phase * 40) % total;
    const y = direction.value >= 0 ? height + 30 - base : base - cfg.len - 30;
    return [{ translateX: width * cfg.x }, { translateY: y }];
  });
  const path = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.moveTo(0, 0);
    p.lineTo(0, cfg.len);
    return p.detach();
  }, [cfg.len]);
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={path} style="stroke" strokeWidth={cfg.w} strokeCap="round" color="#dbf3ff" />
    </Group>
  );
}

// Breath filaments: soft one-shot light streaks that ride the water past you as
// you breathe. On the exhale you sink, so they glide up (same physics as the
// bubbles); on the inhale you float a little and a few drift back down, fainter.
// Each fires once per breath, staggered, with a bell-curve fade — no loops.
const BREATH_STREAKS = [
  { x: 0.08, sf: 0.15, len: 92, w: 2, d: 0.0, dur: 0.52, inhale: true },
  { x: 0.2, sf: 0.75, len: 60, w: 1.4, d: 0.22, dur: 0.48, inhale: false },
  { x: 0.32, sf: 0.35, len: 112, w: 2.4, d: 0.1, dur: 0.55, inhale: false },
  { x: 0.57, sf: 0.9, len: 70, w: 1.5, d: 0.3, dur: 0.45, inhale: true },
  { x: 0.7, sf: 0.2, len: 100, w: 2, d: 0.05, dur: 0.52, inhale: false },
  { x: 0.84, sf: 0.55, len: 82, w: 1.8, d: 0.26, dur: 0.5, inhale: true },
  { x: 0.93, sf: 0.05, len: 64, w: 1.4, d: 0.16, dur: 0.48, inhale: false },
  { x: 0.45, sf: 0.62, len: 56, w: 1.2, d: 0.34, dur: 0.45, inhale: true },
];

function BreathStreak({
  breathT,
  breathDir,
  breathAmp,
  width,
  height,
  motion,
  cfg,
}: {
  breathT: SharedValue<number>;
  breathDir: SharedValue<number>;
  breathAmp: SharedValue<number>;
  width: number;
  height: number;
  motion: number;
  cfg: (typeof BREATH_STREAKS)[number];
}) {
  const path = useMemo(() => {
    const p = Skia.PathBuilder.Make();
    p.moveTo(0, -cfg.len / 2);
    p.lineTo(0, cfg.len / 2);
    return p.detach();
  }, [cfg.len]);
  const opacity = useDerivedValue(() => {
    const u = Math.min(1, Math.max(0, (breathT.value - cfg.d) / cfg.dur));
    const active = breathDir.value >= 0 ? 1 : cfg.inhale ? 1 : 0;
    return Math.sin(Math.PI * u) * breathAmp.value * active * 0.26 * (0.4 + 0.6 * motion);
  });
  const transform = useDerivedValue(() => {
    const u = Math.min(1, Math.max(0, (breathT.value - cfg.d) / cfg.dur));
    const up = breathDir.value >= 0;
    const travel = (up ? height * 0.5 : height * 0.3) * (0.5 + 0.5 * motion);
    const y0 = up ? height * (0.45 + cfg.sf * 0.45) : height * (0.1 + cfg.sf * 0.35);
    const y = up ? y0 - u * travel : y0 + u * travel;
    const sway = Math.sin(u * Math.PI * 2 + cfg.sf * 7) * 3;
    const stretch = 0.7 + Math.sin(Math.PI * u) * 0.5;
    return [{ translateX: width * cfg.x + sway }, { translateY: y }, { scaleY: stretch }];
  });
  return (
    <Group opacity={opacity} transform={transform}>
      <Path path={path} style="stroke" strokeWidth={cfg.w} strokeCap="round" color="#dbf3ff" />
    </Group>
  );
}

type LayerProps = {
  depth: SharedValue<number>;
  clock: SharedValue<number>;
  width: number;
  height: number;
  // Parallax scale: 1 = full plunge, ~0.15 when Reduce Motion is on.
  motion: number;
};

type SeabedChildProps = {
  clock: SharedValue<number>;
  seabedY: SharedValue<number>;
  width: number;
};

export function DiveScene({
  depth,
  surge,
  direction,
  motion,
  breathT,
  breathDir,
  breathAmp,
  reefCount = 0,
  sprout,
  wordmark,
  showWordmark = true,
}: {
  depth: SharedValue<number>;
  surge: SharedValue<number>;
  direction: SharedValue<number>;
  motion: number;
  // Optional breath-pacer hookup (the ride): phase progress 0..1, direction
  // (1 = sinking exhale, -1 = rising inhale), and master intensity.
  breathT?: SharedValue<number>;
  breathDir?: SharedValue<number>;
  breathAmp?: SharedValue<number>;
  // The living reef: how many waves have been ridden (one item each), and the
  // 0..1 growth of the item being planted right now.
  reefCount?: number;
  sprout?: SharedValue<number>;
  // 0..1 master gate for the "SURF" wordmark: 1 only on the home surface, so it
  // never flashes when depth crosses the surface band during onboarding/rides.
  wordmark?: SharedValue<number>;
  // Mount switch for the wordmark subtree. The gate fades it; this removes its
  // (supersampled, shader-heavy) layer entirely once faded, so rides and other
  // screens never pay for an invisible effect.
  showWordmark?: boolean;
}) {
  const { width, height } = useWindowDimensions();
  const clock = useClock();
  const wordmarkFallback = useSharedValue(1);
  const wordmarkGate = wordmark ?? wordmarkFallback;

  const gradTop = useDerivedValue(() => interpolateColor(depth.value, GRAD_STOPS, GRAD_TOP));
  const gradBottom = useDerivedValue(() => interpolateColor(depth.value, GRAD_STOPS, GRAD_BOTTOM));
  const colors = useDerivedValue(() => [gradTop.value, gradBottom.value]);
  const end = useMemo(() => vec(0, height), [height]);

  const layer: LayerProps = { depth, clock, width, height, motion };

  return (
    <Canvas style={StyleSheet.absoluteFill} pointerEvents="none">
      <Rect x={0} y={0} width={width} height={height}>
        <LinearGradient start={vec(0, 0)} end={end} colors={colors} />
      </Rect>

      <Sky {...layer} />
      {CLOUDS.map((cfg) => (
        <Cloud key={`cl-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {BIRDS.map((cfg) => (
        <Bird key={`bi-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {WINDS.map((cfg) => (
        <Wind key={`wi-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      <Surface {...layer} />
      <WordmarkLayer {...layer} gate={wordmarkGate} active={showWordmark} />
      <SurfaceFoam {...layer} />
      <GodRays {...layer} />
      {WHALES.map((cfg) => (
        <Whale key={`wh-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {MANTAS.map((cfg) => (
        <Manta key={`ma-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {FISH.map((cfg) => (
        <Fish key={`fi-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {DOLPHINS.map((cfg) => (
        <Dolphin key={`do-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {TURTLES.map((cfg) => (
        <Turtle key={`tu-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {SHOALS.map((cfg) => (
        <Shoal key={`sh-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {BAITBALLS.map((cfg) => (
        <BaitBall key={`bb-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {JELLIES.map((cfg) => (
        <Jelly key={`je-${cfg.x}`} {...layer} cfg={cfg} />
      ))}
      {SQUIDS.map((cfg) => (
        <Squid key={`sq-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {COMBJELLIES.map((cfg) => (
        <CombJelly key={`cj-${cfg.x}`} {...layer} cfg={cfg} />
      ))}
      {BUBBLES.map((cfg) => (
        <Bubble key={`bu-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {GLOW.map((cfg, i) => (
        <Glow key={`gl-${i}`} {...layer} cfg={cfg} />
      ))}
      {LANTERNS.map((cfg) => (
        <Lanternfish key={`la-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      {SIPHONOPHORES.map((cfg) => (
        <Siphonophore key={`si-${cfg.x}`} {...layer} cfg={cfg} />
      ))}
      {ANGLERS.map((cfg) => (
        <Angler key={`ang-${cfg.phase}`} {...layer} cfg={cfg} />
      ))}
      <MarineSnow {...layer} />
      <GlowRibbon {...layer} />
      {breathT && breathDir && breathAmp &&
        BREATH_STREAKS.map((cfg) => (
          <BreathStreak
            key={`bs-${cfg.x}`}
            breathT={breathT}
            breathDir={breathDir}
            breathAmp={breathAmp}
            width={width}
            height={height}
            motion={motion}
            cfg={cfg}
          />
        ))}
      <Seabed {...layer} reefCount={reefCount} sprout={sprout} />

      {STREAKS.map((cfg) => (
        <Streak
          key={`st-${cfg.x}`}
          surge={surge}
          direction={direction}
          clock={clock}
          width={width}
          height={height}
          cfg={cfg}
        />
      ))}
    </Canvas>
  );
}
