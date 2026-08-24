import * as Haptics from 'expo-haptics';
import { useEffect } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import {
  cancelAnimation,
  Easing,
  useSharedValue,
  withRepeat,
  withSequence,
  withTiming,
} from 'react-native-reanimated';
import { LungBar } from './LungBar';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

// The breathing pace picker. The preview is the ride's own pacer bar (LungBar),
// breathing live at the chosen rhythm, plus one row of chips per phase.
// Free for everyone: pacing your breath is part of the help.

const CHOICES = [3, 4, 5, 6, 7, 8];
// The pace Surf ships with: the ride's original 4s in / 6s out.
const DEFAULT_IN = 4;
const DEFAULT_OUT = 6;

export function BreathPicker() {
  const breathInSec = useWaveStore((s) => s.breathInSec);
  const breathOutSec = useWaveStore((s) => s.breathOutSec);
  const setBreathPace = useWaveStore((s) => s.setBreathPace);

  // The live preview: fill over the inhale, drain over the exhale, exactly like
  // the ride (same 0.15 floor, same easing).
  const fill = useSharedValue(0.15);
  useEffect(() => {
    fill.value = 0.15;
    fill.value = withRepeat(
      withSequence(
        withTiming(1, { duration: breathInSec * 1000, easing: Easing.inOut(Easing.sin) }),
        withTiming(0.15, { duration: breathOutSec * 1000, easing: Easing.inOut(Easing.sin) }),
      ),
      -1,
      false,
    );
    return () => cancelAnimation(fill);
  }, [breathInSec, breathOutSec, fill]);

  const pick = (which: 'in' | 'out', v: number) => {
    Haptics.selectionAsync();
    if (which === 'in') setBreathPace(v, breathOutSec);
    else setBreathPace(breathInSec, v);
  };

  const isDefault = breathInSec === DEFAULT_IN && breathOutSec === DEFAULT_OUT;
  const reset = () => {
    Haptics.selectionAsync();
    setBreathPace(DEFAULT_IN, DEFAULT_OUT);
  };

  return (
    <View style={styles.card}>
      <View style={styles.preview}>
        <LungBar fill={fill} />
        <Text style={styles.previewLabel}>
          {breathInSec}s in · {breathOutSec}s out
        </Text>
      </View>

      <Row label="Breathe in" value={breathInSec} onPick={(v) => pick('in', v)} />
      <Row label="Breathe out" value={breathOutSec} onPick={(v) => pick('out', v)} />

      {/* only shown when the pace differs from Surf's default */}
      {!isDefault && (
        <Pressable onPress={reset} hitSlop={8} style={styles.reset}>
          <Text style={styles.resetText}>
            Reset to default ({DEFAULT_IN}s in · {DEFAULT_OUT}s out)
          </Text>
        </Pressable>
      )}
    </View>
  );
}

function Row({
  label,
  value,
  onPick,
}: {
  label: string;
  value: number;
  onPick: (v: number) => void;
}) {
  return (
    <View style={styles.rowWrap}>
      <Text style={styles.rowLabel}>{label}</Text>
      <View style={styles.chips}>
        {CHOICES.map((v) => {
          const on = v === value;
          return (
            <Pressable
              key={v}
              onPress={() => onPick(v)}
              hitSlop={6}
              style={[styles.chip, on && styles.chipOn]}
            >
              <Text style={[styles.chipText, on && styles.chipTextOn]}>{v}</Text>
            </Pressable>
          );
        })}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  card: {
    borderRadius: 20,
    borderWidth: 1,
    borderColor: 'rgba(27,71,97,0.8)',
    // Translucent glass: lives over the shared sea in the settings layer.
    backgroundColor: 'rgba(15,44,64,0.72)',
    padding: 18,
    gap: 14,
  },
  preview: { alignItems: 'center', gap: 10, paddingVertical: 4 },
  previewLabel: {
    color: ocean.textDim,
    fontSize: 13,
    fontWeight: '600',
  },
  rowWrap: { gap: 8 },
  rowLabel: { color: ocean.textDim, fontSize: 13, fontWeight: '700' },
  chips: { flexDirection: 'row', gap: 8 },
  chip: {
    flex: 1,
    height: 40,
    borderRadius: 12,
    borderWidth: 1.5,
    borderColor: ocean.surfaceLine,
    alignItems: 'center',
    justifyContent: 'center',
  },
  chipOn: { borderColor: ocean.crest, backgroundColor: 'rgba(90,209,230,0.14)' },
  chipText: { color: ocean.textDim, fontSize: 16, fontWeight: '700' },
  chipTextOn: { color: ocean.crest },
  reset: { alignItems: 'center', paddingTop: 2 },
  resetText: { color: ocean.textFaint, fontSize: 13, fontWeight: '600' },
});
