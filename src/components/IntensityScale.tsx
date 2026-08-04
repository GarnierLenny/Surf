import * as Haptics from 'expo-haptics';
import { useRef } from 'react';
import { StyleSheet, Text, View, type LayoutChangeEvent } from 'react-native';

type Props = {
  value: number | null;
  onChange: (v: number) => void;
  // Where the pull started (the "before" score). Shown as a ghost marker on the
  // swell plus a delta line under the readout, so the drop is visible the
  // moment you pick.
  reference?: number | null;
};

// The pull, rendered as a swell: eleven bars rising from calm to storm. Tap or
// slide anywhere across; the crest you stop on is your intensity. The big
// readout takes the crest's color. This screen lives on the seabed, so the
// chrome is sand ink.
const STEPS = 11;
const INK = '#241704';
const CALM = [42, 157, 143];
const URGE = [232, 97, 90];

const WORDS = [
  'barely there',
  'a whisper',
  'faint',
  'mild',
  'pulling',
  'nagging',
  'insistent',
  'strong',
  'gripping',
  'roaring',
  'overwhelming',
];

const COLORS = Array.from({ length: STEPS }, (_, i) => {
  const t = i / (STEPS - 1);
  const c = CALM.map((v, k) => Math.round(v + (URGE[k] - v) * t));
  return `rgb(${c[0]},${c[1]},${c[2]})`;
});

const HEIGHTS = Array.from(
  { length: STEPS },
  (_, i) => 20 + 46 * Math.pow(i / (STEPS - 1), 1.2),
);

export function IntensityScale({ value, onChange, reference }: Props) {
  const trackW = useRef(0);
  const last = useRef<number | null>(value);

  const pick = (x: number) => {
    if (trackW.current <= 0) return;
    const v = Math.max(0, Math.min(STEPS - 1, Math.floor((x / trackW.current) * STEPS)));
    if (v !== last.current) {
      last.current = v;
      Haptics.selectionAsync();
      onChange(v);
    }
  };

  return (
    <View style={styles.wrap}>
      <View style={styles.readout}>
        <Text style={[styles.num, value !== null && { color: COLORS[value] }]}>
          {value === null ? ' ' : value}
        </Text>
        <Text style={[styles.word, value === null && styles.hint]}>
          {value === null ? 'tap or slide the swell' : WORDS[value]}
        </Text>
        {value !== null && reference != null && (
          <Text style={[styles.delta, value < reference && styles.deltaDown]}>
            {value < reference
              ? `down ${reference - value} from the start`
              : value === reference
                ? 'right where you started'
                : `up ${value - reference}, and you stayed with it`}
          </Text>
        )}
      </View>

      <View
        style={styles.swell}
        onLayout={(e: LayoutChangeEvent) => {
          trackW.current = e.nativeEvent.layout.width;
        }}
        onStartShouldSetResponder={() => true}
        onMoveShouldSetResponder={() => true}
        onResponderGrant={(e) => pick(e.nativeEvent.locationX)}
        onResponderMove={(e) => pick(e.nativeEvent.locationX)}
      >
        {Array.from({ length: STEPS }, (_, i) => {
          const active = value !== null && i <= value;
          const crest = value === i;
          const ghost = reference != null && i === reference && !crest;
          return (
            <View key={i} style={styles.slot} pointerEvents="none">
              <View
                style={[
                  styles.dot,
                  crest && { backgroundColor: COLORS[i] },
                  ghost && styles.dotGhost,
                ]}
              />
              <View
                style={[
                  styles.bar,
                  { height: HEIGHTS[i] },
                  active
                    ? { backgroundColor: COLORS[i], opacity: crest ? 1 : 0.55 }
                    : ghost
                      ? styles.barGhost
                      : styles.barIdle,
                ]}
              />
            </View>
          );
        })}
      </View>

      <View style={styles.ends}>
        <Text style={styles.end}>calm</Text>
        <Text style={styles.end}>storm</Text>
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  wrap: { width: '100%', gap: 16 },
  readout: { alignItems: 'center', gap: 4, minHeight: 88 },
  num: {
    fontSize: 58,
    lineHeight: 62,
    fontWeight: '800',
    letterSpacing: -1.5,
    color: INK,
    fontVariant: ['tabular-nums'],
  },
  word: {
    fontSize: 13,
    fontWeight: '800',
    letterSpacing: 1.6,
    textTransform: 'uppercase',
    color: 'rgba(36,23,4,0.55)',
  },
  hint: { color: 'rgba(36,23,4,0.35)' },
  delta: {
    fontSize: 13,
    fontWeight: '700',
    letterSpacing: 0.2,
    color: 'rgba(36,23,4,0.5)',
    marginTop: 2,
  },
  deltaDown: { color: '#0e6f57' },
  swell: {
    flexDirection: 'row',
    alignItems: 'flex-end',
    gap: 5,
    height: 82,
  },
  slot: { flex: 1, alignItems: 'center', justifyContent: 'flex-end', gap: 6 },
  dot: { width: 5, height: 5, borderRadius: 3, backgroundColor: 'transparent' },
  dotGhost: { backgroundColor: 'rgba(36,23,4,0.45)' },
  bar: { width: '100%', borderRadius: 7 },
  barIdle: { backgroundColor: 'rgba(36,23,4,0.12)' },
  barGhost: {
    backgroundColor: 'rgba(36,23,4,0.12)',
    borderWidth: 1.5,
    borderColor: 'rgba(36,23,4,0.45)',
  },
  ends: { flexDirection: 'row', justifyContent: 'space-between', paddingHorizontal: 2 },
  end: {
    fontSize: 12,
    fontWeight: '700',
    letterSpacing: 1,
    textTransform: 'uppercase',
    color: 'rgba(36,23,4,0.35)',
  },
});
