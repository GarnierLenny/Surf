import {
  BlurMask,
  Canvas,
  Circle,
  Group,
  LinearGradient,
  Oval,
  Path,
  Rect,
  Skia,
  vec,
} from '@shopify/react-native-skia';
import * as Haptics from 'expo-haptics';
import { useEffect, useMemo, useState } from 'react';
import { StyleSheet, Text, useWindowDimensions, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Animated, {
  Easing,
  interpolate,
  useAnimatedScrollHandler,
  useAnimatedStyle,
  useSharedValue,
  withTiming,
  type SharedValue,
} from 'react-native-reanimated';
import { CloseOrb } from './CloseOrb';
import { SURFACE_DEPTH } from './DiveScene';
import { WAVE_THEMES, type WaveTheme } from '../theme/cosmetics';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

type Props = {
  depth: SharedValue<number>;
  onClose: () => void;
};

// The theme picker, camera-filter style: the living sea stays full-screen (the
// wordmark steps aside), and a horizontal snap carousel floats at the bottom.
// Each card is a little painted seascape of its world: dawn on fire, aurora
// curtains, a mooned bloom, a brooding storm. Deep-tier looks wear their chip.
// For now only Night Sea is real: the others are coming soon.
const ITEM_W = 128;
const ITEM_H = 168;
const ITEM_GAP = 14;
const SNAP = ITEM_W + ITEM_GAP;
// The painted preview inside the card (card padding 8 on each side).
const PV_W = ITEM_W - 16;
const PV_H = 112;

const GLASS = 'rgba(15,44,64,0.72)';
const GLASS_LINE = 'rgba(27,71,97,0.8)';

// Each theme's little dream: a rich three-stop sky, a light source, and a mood
// of its own (clouds and birds, dawn bands, aurora curtains, violet mist, or a
// brooding storm with falling rain).
type Preview = {
  sky: [string, string, string];
  light: 'sun' | 'lowsun' | 'moon' | 'none';
  lightColor?: string;
  stars?: keyof typeof STAR_FIELDS;
  aurora?: boolean;
  dayClouds?: boolean;
  birds?: boolean;
  dawnBands?: boolean;
  mist?: boolean;
  storm?: boolean;
};

const PREVIEWS: Record<string, Preview> = {
  'night-sea': {
    sky: ['#5aa9d6', '#a8d4ec', '#d6eaf2'],
    light: 'sun',
    lightColor: '#fff6d8',
    dayClouds: true,
    birds: true,
  },
  dawn: { sky: ['#1c1633', '#7a3f63', '#ff9e6b'], light: 'lowsun', lightColor: '#ffd9a0', dawnBands: true },
  aurora: { sky: ['#02060f', '#071a2a', '#0c3033'], light: 'none', stars: 'a', aurora: true },
  'midnight-bloom': {
    sky: ['#060618', '#1a1238', '#2a1a4a'],
    light: 'moon',
    lightColor: '#e8e0ff',
    stars: 'b',
    mist: true,
  },
  storm: { sky: ['#232b33', '#39434c', '#6a7a86'], light: 'none', storm: true },
};

// Deterministic but genuinely scattered star fields (a sin-hash, the classic
// shader trick): no lattice alignment, varied sizes and brightness, and each
// night theme gets its own sky so they never look like the same photo.
function makeStars(seed: number, count: number) {
  const rand = (n: number) => {
    const s = Math.sin(n * 127.1 + seed * 311.7) * 43758.5453;
    return s - Math.floor(s);
  };
  return Array.from({ length: count }, (_, i) => ({
    x: 0.02 + rand(i * 2 + 1) * 0.96,
    y: 0.02 + rand(i * 2 + 2) * 0.56,
    r: 0.35 + rand(i * 3 + 3) * 0.75,
    a: 0.35 + rand(i * 5 + 4) * 0.6,
  }));
}
const STAR_FIELDS = {
  a: makeStars(1, 22),
  b: makeStars(7, 26),
} as const;

// The same two-sine edge formula as DiveScene's swell(), frozen in time, so
// the previews are true miniatures of the real surface.
function edgeY(fx: number, y: number, amp: number, freq: number, phase: number) {
  return (
    y +
    Math.sin(fx * Math.PI * freq + phase) * amp +
    Math.sin(fx * Math.PI * freq * 0.5 + phase * 0.7) * amp * 0.45
  );
}

// A static filled swell: wavy top edge closed to the bottom of the preview.
function swellPath(y: number, amp: number, freq: number, phase: number) {
  const p = Skia.PathBuilder.Make();
  const steps = 24;
  p.moveTo(0, edgeY(0, y, amp, freq, phase));
  for (let i = 1; i <= steps; i++) {
    const fx = i / steps;
    p.lineTo(fx * PV_W, edgeY(fx, y, amp, freq, phase));
  }
  p.lineTo(PV_W, PV_H);
  p.lineTo(0, PV_H);
  p.close();
  return p.detach();
}

// The wavy top edge alone, for the foam line.
function crestPath(y: number, amp: number, freq: number, phase: number) {
  const p = Skia.PathBuilder.Make();
  const steps = 24;
  for (let i = 0; i <= steps; i++) {
    const fx = i / steps;
    const yy = edgeY(fx, y, amp, freq, phase);
    if (i === 0) p.moveTo(0, yy);
    else p.lineTo(fx * PV_W, yy);
  }
  return p.detach();
}

// A real aurora curtain: many thin vertical shafts of light hanging from a
// sinuous baseline, heights breathing along it. Painted with a vertical
// gradient (bright green at the lower edge, dissolving into violet up top).
function auroraCurtain(
  x0: number,
  x1: number,
  baseY: (fx: number) => number,
  height: (fx: number) => number,
  columns: number,
) {
  const p = Skia.PathBuilder.Make();
  for (let i = 0; i <= columns; i++) {
    const fx = i / columns;
    const x = x0 + (x1 - x0) * fx;
    const b = baseY(fx);
    p.moveTo(x, b - height(fx));
    p.lineTo(x, b);
  }
  return p.detach();
}

// The curtain's glowing lower hem.
function auroraHem(x0: number, x1: number, baseY: (fx: number) => number, columns: number) {
  const p = Skia.PathBuilder.Make();
  for (let i = 0; i <= columns; i++) {
    const fx = i / columns;
    const x = x0 + (x1 - x0) * fx;
    if (i === 0) p.moveTo(x, baseY(fx));
    else p.lineTo(x, baseY(fx));
  }
  return p.detach();
}

export function ThemesFlow({ depth, onClose }: Props) {
  const insets = useSafeAreaInsets();
  const { width } = useWindowDimensions();
  const activeThemeId = useWaveStore((s) => s.activeThemeId);
  const [focused, setFocused] = useState(
    Math.max(0, WAVE_THEMES.findIndex((t) => t.id === activeThemeId)),
  );

  // Rest at the surface: the picker previews the sea you actually live on.
  useEffect(() => {
    depth.value = withTiming(SURFACE_DEPTH, { duration: 900, easing: Easing.inOut(Easing.cubic) });
  }, [depth]);

  const scrollX = useSharedValue(0);
  const onScroll = useAnimatedScrollHandler({
    onScroll: (e) => {
      scrollX.value = e.contentOffset.x;
    },
  });

  const sidePad = (width - ITEM_W) / 2;
  const focusedTheme = WAVE_THEMES[focused] ?? WAVE_THEMES[0];
  const isCurrent = focusedTheme.id === activeThemeId;

  return (
    <View style={styles.root} pointerEvents="box-none">
      <CloseOrb onPress={onClose} style={[styles.close, { top: insets.top + 12 }]} />

      <View style={[styles.dock, { paddingBottom: insets.bottom + 22 }]} pointerEvents="box-none">
        <Text style={[styles.title, styles.shadow]}>{focusedTheme.name}</Text>
        <Text style={[styles.status, styles.shadow]}>
          {isCurrent ? 'The sea you live on' : 'Coming soon'}
        </Text>

        <Animated.ScrollView
          horizontal
          showsHorizontalScrollIndicator={false}
          snapToInterval={SNAP}
          decelerationRate="fast"
          onScroll={onScroll}
          scrollEventThrottle={16}
          contentContainerStyle={{ paddingHorizontal: sidePad, gap: ITEM_GAP }}
          onMomentumScrollEnd={(e) => {
            const i = Math.min(
              WAVE_THEMES.length - 1,
              Math.max(0, Math.round(e.nativeEvent.contentOffset.x / SNAP)),
            );
            if (i !== focused) {
              Haptics.selectionAsync();
              setFocused(i);
            }
          }}
        >
          {WAVE_THEMES.map((t, i) => (
            <ThemeCard
              key={t.id}
              theme={t}
              index={i}
              scrollX={scrollX}
              current={t.id === activeThemeId}
            />
          ))}
        </Animated.ScrollView>
      </View>
    </View>
  );
}

// One painted seascape: sky, light, mood layers, then three swells of the
// theme's palette with a glowing crest line.
function SeaPreview({ theme }: { theme: WaveTheme }) {
  const pv = PREVIEWS[theme.id] ?? PREVIEWS['night-sea'];

  // The sky is the hero: the waterline sits low (~66%) so each theme's heavens
  // get room to breathe. The sea keeps the real home's swell character (same
  // two-sine edge, scaled amplitudes), just as a lower band.
  const seaY = PV_H * 0.66;
  const paths = useMemo(() => {
    // two tiny birds, drawn as soft double arcs
    const birds = Skia.PathBuilder.Make();
    const bird = (bx: number, by: number, s: number) => {
      birds.moveTo(bx - s, by);
      birds.quadTo(bx - s / 2, by - s * 0.9, bx, by);
      birds.quadTo(bx + s / 2, by - s * 0.9, bx + s, by);
    };
    bird(PV_W * 0.4, PV_H * 0.3, 3.2);
    bird(PV_W * 0.52, PV_H * 0.24, 2.4);
    // storm rain: short slanted strokes falling from the cloud bank
    // storm rain: many fine slanted strands, two depths (near and far)
    const rrand = (n: number) => {
      const s = Math.sin(n * 127.1 + 3.7) * 43758.5453;
      return s - Math.floor(s);
    };
    const rainNear = Skia.PathBuilder.Make();
    for (let i = 0; i < 16; i++) {
      const rx = PV_W * (0.04 + rrand(i * 2 + 1) * 0.92);
      const ry = PV_H * (0.28 + rrand(i * 2 + 2) * 0.3);
      const len = 8 + rrand(i * 3 + 5) * 5;
      rainNear.moveTo(rx, ry);
      rainNear.lineTo(rx - len * 0.24, ry + len);
    }
    const rainFar = Skia.PathBuilder.Make();
    for (let i = 0; i < 18; i++) {
      const rx = PV_W * (0.04 + rrand(i * 2 + 40) * 0.92);
      const ry = PV_H * (0.26 + rrand(i * 2 + 41) * 0.34);
      const len = 5 + rrand(i * 3 + 42) * 4;
      rainFar.moveTo(rx, ry);
      rainFar.lineTo(rx - len * 0.24, ry + len);
    }
    // the main aurora curtain: a sinuous ribbon sweeping down-right, and a
    // fainter echo higher up
    const mainBase = (fx: number) =>
      PV_H * (0.3 + 0.08 * Math.sin(fx * Math.PI * 1.6 + 0.4) + 0.1 * fx);
    const mainH = (fx: number) =>
      PV_H * (0.15 + 0.1 * (0.5 + 0.5 * Math.sin(fx * Math.PI * 2.3 + 1.2)));
    const echoBase = (fx: number) => PV_H * (0.16 + 0.05 * Math.sin(fx * Math.PI * 2.1 + 2.4));
    const echoH = (fx: number) =>
      PV_H * (0.08 + 0.05 * (0.5 + 0.5 * Math.sin(fx * Math.PI * 1.7 + 0.6)));
    return {
      back: swellPath(seaY - 3, 2.3, 2.0, 0.6),
      mid: swellPath(seaY - 0.5, 2.0, 1.6, 1.3),
      front: swellPath(seaY + 2, 2.6, 2.2, 2.4),
      foam: crestPath(seaY + 2, 2.6, 2.2, 2.4),
      aurMain: auroraCurtain(PV_W * 0.04, PV_W * 0.96, mainBase, mainH, 64),
      aurHem: auroraHem(PV_W * 0.04, PV_W * 0.96, mainBase, 64),
      aurEcho: auroraCurtain(PV_W * 0.4, PV_W * 0.98, echoBase, echoH, 40),
      aurLow: auroraCurtain(
        PV_W * 0.02,
        PV_W * 0.55,
        (fx) => PV_H * (0.5 + 0.04 * Math.sin(fx * Math.PI * 1.3 + 3.1)),
        (fx) => PV_H * (0.06 + 0.04 * (0.5 + 0.5 * Math.sin(fx * Math.PI * 1.9 + 0.9))),
        30,
      ),
      birds: birds.detach(),
      rainNear: rainNear.detach(),
      rainFar: rainFar.detach(),
    };
  }, [seaY]);

  return (
    <Canvas style={{ width: PV_W, height: PV_H }}>
      {/* sky: three stops, the mood of each world */}
      <Rect x={0} y={0} width={PV_W} height={PV_H}>
        <LinearGradient
          start={vec(0, 0)}
          end={vec(0, seaY + 4)}
          colors={pv.sky}
          positions={[0, 0.55, 1]}
        />
      </Rect>

      {pv.stars &&
        STAR_FIELDS[pv.stars].map((s, i) => (
          <Group key={i}>
            {/* the brightest stars get a soft halo */}
            {s.r > 0.85 && (
              <Circle
                cx={s.x * PV_W}
                cy={s.y * PV_H}
                r={s.r * 2.4}
                color={`rgba(255,255,255,${(s.a * 0.25).toFixed(2)})`}
              >
                <BlurMask blur={1.5} style="normal" />
              </Circle>
            )}
            <Circle
              cx={s.x * PV_W}
              cy={s.y * PV_H}
              r={s.r}
              color={`rgba(255,255,255,${s.a.toFixed(2)})`}
            />
          </Group>
        ))}

      {pv.aurora && (
        <Group>
          {/* soft ambient glow behind the curtain */}
          <Path path={paths.aurMain} style="stroke" strokeWidth={4} opacity={0.45}>
            <LinearGradient
              start={vec(0, PV_H * 0.06)}
              end={vec(0, PV_H * 0.52)}
              colors={['rgba(143,124,240,0)', 'rgba(82,242,168,0.55)']}
            />
            <BlurMask blur={5} style="normal" />
          </Path>
          {/* the curtain: thin shafts, violet up high melting into green */}
          <Path path={paths.aurMain} style="stroke" strokeWidth={1.3}>
            <LinearGradient
              start={vec(0, PV_H * 0.06)}
              end={vec(0, PV_H * 0.52)}
              colors={['rgba(143,124,240,0.12)', 'rgba(120,240,190,0.55)', 'rgba(82,242,168,0.95)']}
              positions={[0, 0.6, 1]}
            />
          </Path>
          {/* the glowing lower hem, the brightest line of a real aurora */}
          <Path path={paths.aurHem} style="stroke" strokeWidth={1.8} color="rgba(143,252,224,0.9)">
            <BlurMask blur={2} style="normal" />
          </Path>
          {/* a fainter echo ribbon higher in the sky */}
          <Path path={paths.aurEcho} style="stroke" strokeWidth={1} opacity={0.5}>
            <LinearGradient
              start={vec(0, PV_H * 0.04)}
              end={vec(0, PV_H * 0.3)}
              colors={['rgba(143,124,240,0.1)', 'rgba(120,240,190,0.7)']}
            />
          </Path>
          {/* and a low whisper of a third curtain near the horizon */}
          <Path path={paths.aurLow} style="stroke" strokeWidth={0.9} opacity={0.4}>
            <LinearGradient
              start={vec(0, PV_H * 0.38)}
              end={vec(0, PV_H * 0.55)}
              colors={['rgba(143,124,240,0.15)', 'rgba(82,242,168,0.8)']}
            />
          </Path>
        </Group>
      )}

      {/* Night Sea: a gentle day, soft cumulus and a pair of distant birds */}
      {pv.dayClouds && (
        <Group color="rgba(255,255,255,0.7)">
          <Circle cx={PV_W * 0.24} cy={PV_H * 0.38} r={7}>
            <BlurMask blur={5} style="normal" />
          </Circle>
          <Circle cx={PV_W * 0.33} cy={PV_H * 0.36} r={9}>
            <BlurMask blur={6} style="normal" />
          </Circle>
          <Circle cx={PV_W * 0.62} cy={PV_H * 0.14} r={6}>
            <BlurMask blur={5} style="normal" />
          </Circle>
        </Group>
      )}
      {pv.birds && (
        <Path
          path={paths.birds}
          style="stroke"
          strokeWidth={1}
          strokeCap="round"
          color="rgba(13,50,71,0.55)"
        />
      )}

      {/* Dawn: real sunrise clouds: dark lumpy stratocumulus silhouettes with
          their undersides burning in the low light */}
      {pv.dawnBands && (
        <Group>
          {/* high streak, still in the dark */}
          <Oval x={PV_W * 0.06} y={PV_H * 0.26} width={PV_W * 0.42} height={5.5} color="rgba(46,26,58,0.75)">
            <BlurMask blur={2.5} style="normal" />
          </Oval>
          <Oval x={PV_W * 0.18} y={PV_H * 0.24} width={PV_W * 0.22} height={4} color="rgba(46,26,58,0.6)">
            <BlurMask blur={2.5} style="normal" />
          </Oval>
          {/* mid bank: dark body, lit from below */}
          <Oval x={PV_W * 0.34} y={PV_H * 0.4} width={PV_W * 0.58} height={6.5} color="rgba(58,30,62,0.8)">
            <BlurMask blur={3} style="normal" />
          </Oval>
          <Oval x={PV_W * 0.46} y={PV_H * 0.375} width={PV_W * 0.3} height={5} color="rgba(58,30,62,0.65)">
            <BlurMask blur={3} style="normal" />
          </Oval>
          <Oval x={PV_W * 0.38} y={PV_H * 0.445} width={PV_W * 0.5} height={2.2} color="rgba(255,178,120,0.85)">
            <BlurMask blur={1.5} style="normal" />
          </Oval>
          {/* low shreds right over the sun, edges on fire */}
          <Oval x={PV_W * 0.08} y={PV_H * 0.55} width={PV_W * 0.34} height={4.5} color="rgba(74,36,60,0.85)">
            <BlurMask blur={2.5} style="normal" />
          </Oval>
          <Oval x={PV_W * 0.1} y={PV_H * 0.585} width={PV_W * 0.28} height={1.8} color="rgba(255,150,95,0.9)">
            <BlurMask blur={1.2} style="normal" />
          </Oval>
        </Group>
      )}

      {/* Midnight Bloom: violet mist drifting under the moon */}
      {pv.mist && (
        <Group>
          <Rect x={PV_W * 0.1} y={PV_H * 0.34} width={PV_W * 0.7} height={4} color="rgba(150,120,220,0.28)">
            <BlurMask blur={5} style="normal" />
          </Rect>
          <Rect x={PV_W * 0.35} y={PV_H * 0.48} width={PV_W * 0.6} height={3.5} color="rgba(185,138,240,0.22)">
            <BlurMask blur={5} style="normal" />
          </Rect>
        </Group>
      )}

      {/* Storm: a brooding cloud bank, falling rain, one crack of lightning */}
      {pv.storm && (
        <Group>
          <Group color="rgba(24,30,36,0.6)">
            <Circle cx={PV_W * 0.25} cy={PV_H * 0.2} r={12}>
              <BlurMask blur={7} style="normal" />
            </Circle>
            <Circle cx={PV_W * 0.48} cy={PV_H * 0.15} r={15}>
              <BlurMask blur={8} style="normal" />
            </Circle>
            <Circle cx={PV_W * 0.74} cy={PV_H * 0.21} r={12}>
              <BlurMask blur={7} style="normal" />
            </Circle>
          </Group>
          {/* two depths of fine rain: a faint far veil and sharper near strands */}
          <Path
            path={paths.rainFar}
            style="stroke"
            strokeWidth={0.5}
            strokeCap="round"
            color="rgba(220,235,242,0.18)"
          />
          <Path
            path={paths.rainNear}
            style="stroke"
            strokeWidth={0.7}
            strokeCap="round"
            color="rgba(220,235,242,0.32)"
          />
        </Group>
      )}

      {pv.light === 'sun' && (
        <Group>
          <Circle cx={PV_W * 0.76} cy={PV_H * 0.2} r={11} color={pv.lightColor!}>
            <BlurMask blur={7} style="normal" />
          </Circle>
          <Circle cx={PV_W * 0.76} cy={PV_H * 0.2} r={6} color={pv.lightColor!} />
        </Group>
      )}
      {pv.light === 'lowsun' && (
        <Group>
          {/* a huge sun melting into the horizon */}
          <Circle cx={PV_W * 0.5} cy={seaY - 6} r={15} color={pv.lightColor!}>
            <BlurMask blur={9} style="normal" />
          </Circle>
          <Circle cx={PV_W * 0.5} cy={seaY - 6} r={9} color={pv.lightColor!} />
        </Group>
      )}
      {pv.light === 'moon' && (
        <Group>
          <Circle cx={PV_W * 0.72} cy={PV_H * 0.18} r={8} color={pv.lightColor!}>
            <BlurMask blur={6} style="normal" />
          </Circle>
          <Circle cx={PV_W * 0.72} cy={PV_H * 0.18} r={5} color={pv.lightColor!} />
          {/* the crescent bite */}
          <Circle cx={PV_W * 0.72 + 3} cy={PV_H * 0.18 - 2} r={4.2} color={pv.sky[0]} />
        </Group>
      )}

      {/* the sea, in the theme's own palette: same layering as the real home
          (pale crest-tinted back band, waveTop mid, waveBottom body, then the
          icon-style foam: soft halo under a crisp white line) */}
      <Path path={paths.back} color={theme.crest} opacity={0.35} />
      <Path path={paths.mid} color={theme.waveTop} opacity={0.9} />
      <Path path={paths.front} color={theme.waveBottom} />
      <Path path={paths.foam} style="stroke" strokeWidth={4} strokeCap="round" color="rgba(191,232,242,0.35)" />
      <Path path={paths.foam} style="stroke" strokeWidth={1.4} strokeCap="round" color="rgba(255,255,255,0.85)" />
    </Canvas>
  );
}

function ThemeCard({
  theme,
  index,
  scrollX,
  current,
}: {
  theme: WaveTheme;
  index: number;
  scrollX: SharedValue<number>;
  current: boolean;
}) {
  // Camera-filter feel: the centered card stands tall, neighbours shrink away.
  // The translateY offsets the shrink so every card keeps the same bottom edge,
  // like a row of filter thumbnails resting on one line.
  const style = useAnimatedStyle(() => {
    const center = index * SNAP;
    const scale = interpolate(
      scrollX.value,
      [center - SNAP, center, center + SNAP],
      [0.86, 1, 0.86],
      'clamp',
    );
    const opacity = interpolate(
      scrollX.value,
      [center - SNAP, center, center + SNAP],
      [0.55, 1, 0.55],
      'clamp',
    );
    return { transform: [{ translateY: ((1 - scale) * ITEM_H) / 2 }, { scale }], opacity };
  });

  return (
    <Animated.View style={[styles.card, style]}>
      <View style={styles.swatch}>
        <SeaPreview theme={theme} />
        {/* part of the Deep plan */}
        {theme.tier === 'supporter' && (
          <View style={styles.deepChip}>
            <Text style={styles.deepChipText}>Deep</Text>
          </View>
        )}
      </View>
      {current ? (
        <View style={[styles.pill, styles.currentPill]}>
          <Text style={[styles.pillText, styles.currentText]}>Current</Text>
        </View>
      ) : (
        <View style={styles.pill}>
          <Text style={styles.pillText}>Soon</Text>
        </View>
      )}
    </Animated.View>
  );
}

const styles = StyleSheet.create({
  root: { position: 'absolute', top: 0, left: 0, right: 0, bottom: 0 },
  close: { position: 'absolute', right: 24, zIndex: 2 },
  shadow: { textShadowColor: 'rgba(0,0,0,0.45)', textShadowRadius: 12, textShadowOffset: { width: 0, height: 1 } },
  dock: { position: 'absolute', left: 0, right: 0, bottom: 0, alignItems: 'center', gap: 4 },
  title: { color: ocean.text, fontSize: 24, fontWeight: '800', letterSpacing: -0.4 },
  status: { color: '#9fc3d4', fontSize: 14, fontWeight: '600', marginBottom: 16 },
  card: {
    width: ITEM_W,
    height: ITEM_H,
    borderRadius: 20,
    borderWidth: 1,
    borderColor: GLASS_LINE,
    backgroundColor: GLASS,
    padding: 8,
    gap: 8,
  },
  swatch: { width: PV_W, height: PV_H, borderRadius: 13, overflow: 'hidden' },
  deepChip: {
    position: 'absolute',
    top: 6,
    left: 6,
    paddingHorizontal: 8,
    paddingVertical: 3,
    borderRadius: 999,
    backgroundColor: 'rgba(6,22,32,0.6)',
    borderWidth: 1,
    borderColor: 'rgba(90,209,230,0.5)',
  },
  deepChipText: { color: ocean.crest, fontSize: 10, fontWeight: '800', letterSpacing: 0.4 },
  pill: {
    alignSelf: 'center',
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: 999,
    backgroundColor: 'rgba(6,22,32,0.55)',
  },
  currentPill: { backgroundColor: 'rgba(90,209,230,0.16)' },
  pillText: { color: ocean.textDim, fontSize: 12, fontWeight: '700' },
  currentText: { color: ocean.crest },
});
