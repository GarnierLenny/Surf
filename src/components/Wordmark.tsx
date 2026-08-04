import { StyleSheet, useWindowDimensions, View } from 'react-native';
import Animated, {
  useAnimatedStyle,
  useFrameCallback,
  useSharedValue,
  type SharedValue,
} from 'react-native-reanimated';
import { SURFACE_DEPTH, surfaceScreenY } from './DiveScene';
import { ocean } from '../theme/ocean';

const LETTERS = ['S', 'U', 'R', 'F'];
// The letters are drawn much taller than wide, like a name standing in the sea.
const STRETCH = 1.9;
// The submerged half is cut into thin horizontal bands, each bending on its own
// rhythm: the classic look of type seen through moving water.
const SLICES = 8;

const CREST: [number, number, number] = [90, 209, 230]; // ocean.crest
const DEEP: [number, number, number] = [22, 84, 116]; // dissolving into the deep

function mix(a: [number, number, number], b: [number, number, number], f: number) {
  return `rgb(${a.map((v, i) => Math.round(v + (b[i] - v) * f)).join(',')})`;
}

// A huge, barely-there "SURF" planted across the water surface: the upper part
// stands still in the air, the lower part continues under the waterline where
// each band of it refracts, blurs, and dissolves with depth. Decorative only.
export function Wordmark() {
  const { width, height } = useWindowDimensions();
  const size = Math.min(230, width * 0.42);
  const t = useSharedValue(0);

  // A free-running clock (radians, ~7s per cycle) instead of a repeated timing:
  // no loop boundary means nothing ever snaps back.
  useFrameCallback((info) => {
    const dt = Math.min((info.timeSincePreviousFrame ?? 16.6) / 1000, 0.05);
    t.value += dt * 0.9;
  });

  // Where the sea draws its waterline while resting at the surface: the split
  // between the air copy and the underwater bands of the letters.
  const waterY = surfaceScreenY(SURFACE_DEPTH, height);
  const boxH = size * 3;
  // Caps sit high inside their text box, so nudge the row down a little; kept
  // small so the glyphs ride slightly high, more air than water.
  const rowTop = waterY + size * 0.1 - boxH / 2;
  // Enough bands to cover the submerged half, plus bob and glow.
  const sliceH = (size * 0.75) / SLICES;

  return (
    <View style={StyleSheet.absoluteFill} pointerEvents="none">
      {/* the part standing in the air, clipped at the waterline */}
      <View style={[styles.clip, { top: 0, height: waterY }]}>
        <View style={[styles.row, { top: rowTop, height: boxH }]}>
          {LETTERS.map((l, i) => (
            <Letter key={i} letter={l} index={i} size={size} t={t} style={styles.air} />
          ))}
        </View>
      </View>

      {/* the same letters continued below the surface, band by refracting band */}
      {Array.from({ length: SLICES }, (_, s) => (
        <WaterSlice
          key={s}
          slice={s}
          sliceH={sliceH}
          waterY={waterY}
          rowTop={rowTop}
          boxH={boxH}
          size={size}
          t={t}
        />
      ))}
    </View>
  );
}

// One horizontal band of the submerged letters. Deeper bands bend further,
// answer more slowly, glow softer, and fade darker: light through more water.
function WaterSlice({
  slice,
  sliceH,
  waterY,
  rowTop,
  boxH,
  size,
  t,
}: {
  slice: number;
  sliceH: number;
  waterY: number;
  rowTop: number;
  boxH: number;
  size: number;
  t: SharedValue<number>;
}) {
  const d = slice / (SLICES - 1); // 0 at the waterline, 1 at the deepest band
  const top = waterY + slice * sliceH;

  const refraction = useAnimatedStyle(() => {
    // Two incommensurate sines so the bending never looks like a metronome.
    const amp = size * (0.022 + d * 0.095);
    const x =
      Math.sin(t.value * (1.6 - d * 0.7) + slice * 1.1) * amp +
      Math.sin(t.value * 2.7 + slice * 2.3) * amp * 0.35;
    const breathe = 1 + Math.sin(t.value * 1.9 + slice * 1.4) * 0.02 * (0.3 + d);
    // Caustic shimmer: light dancing over the submerged bands.
    const shimmer = 0.8 + Math.sin(t.value * 2.2 + slice * 0.9) * 0.2;
    return {
      opacity: (0.16 - d * 0.11) * shimmer,
      transform: [{ translateX: x }, { scaleX: breathe }],
    };
  });

  return (
    <View style={[styles.clip, { top, height: sliceH }]}>
      <Animated.View style={[styles.row, { top: rowTop - top, height: boxH }, refraction]}>
        {LETTERS.map((l, i) => (
          <Letter
            key={i}
            letter={l}
            index={i}
            size={size}
            t={t}
            style={{
              color: mix(CREST, DEEP, d),
              textShadowColor: 'rgba(90,209,230,0.55)',
              textShadowRadius: 6 + d * 14,
              textShadowOffset: { width: 0, height: 2 },
            }}
          />
        ))}
      </Animated.View>
    </View>
  );
}

function Letter({
  letter,
  index,
  size,
  t,
  style: variant,
}: {
  letter: string;
  index: number;
  size: number;
  t: SharedValue<number>;
  style: object;
}) {
  // The bob is identical in every band and in the air, so each letter stays one
  // unbroken shape across the waterline; only the bands shear around it.
  const style = useAnimatedStyle(() => ({
    transform: [
      { translateY: Math.sin(t.value + index * 0.85) * size * 0.06 },
      { scaleY: STRETCH },
    ],
  }));

  return (
    <Animated.Text
      style={[styles.letter, { fontSize: size, lineHeight: size * 1.1 }, variant, style]}
      allowFontScaling={false}
    >
      {letter}
    </Animated.Text>
  );
}

const styles = StyleSheet.create({
  clip: { position: 'absolute', left: 0, right: 0, overflow: 'hidden' },
  row: {
    position: 'absolute',
    left: 0,
    right: 0,
    flexDirection: 'row',
    justifyContent: 'center',
    alignItems: 'center',
  },
  letter: { fontWeight: '400', letterSpacing: -2 },
  air: { color: ocean.text, opacity: 0.1 },
});
