import { useLocalSearchParams, useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { useCallback, useEffect, useRef, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import {
  useSharedValue,
  withTiming,
  Easing,
} from 'react-native-reanimated';
import { IntensityScale } from '../components/IntensityScale';
import { Wave } from '../components/Wave';
import { inferOutcome, useWaveStore, type Outcome } from '../store/useWaveStore';
import { ocean, URGE_TYPES, type UrgeType } from '../theme/ocean';

const RIDE_SECONDS = 90;

const MICRO_TEXTS = [
  'Where do you feel it in your body?',
  'You don’t have to push it away.',
  'Notice it. It’s already changing.',
  'You don’t have to act on it.',
  'Let it rise, and let it fall.',
];

type Phase = 'before' | 'riding' | 'after' | 'reveal';

export default function WaveSession() {
  const router = useRouter();
  const params = useLocalSearchParams<{ urge?: string }>();
  const addEntry = useWaveStore((s) => s.addEntry);

  const urge: UrgeType =
    (URGE_TYPES.find((u) => u.key === params.urge)?.key as UrgeType) ?? 'scroll';
  const urgeLabel = URGE_TYPES.find((u) => u.key === urge)?.label ?? 'this';

  const [phase, setPhase] = useState<Phase>('before');
  const [before, setBefore] = useState<number | null>(null);
  const [after, setAfter] = useState<number | null>(null);
  const [secondsLeft, setSecondsLeft] = useState(RIDE_SECONDS);
  const [breath, setBreath] = useState<'in' | 'out'>('in');
  const [microIdx, setMicroIdx] = useState(0);

  const progress = useSharedValue(0);
  const elapsed = useRef(0);
  const tick = useRef<ReturnType<typeof setInterval> | null>(null);
  const breathTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const clearTimers = useCallback(() => {
    if (tick.current) clearInterval(tick.current);
    if (breathTimer.current) clearTimeout(breathTimer.current);
    tick.current = null;
    breathTimer.current = null;
  }, []);

  useEffect(() => clearTimers, [clearTimers]);

  // Inhale 4s, exhale 6s — a paced-breathing loop that runs while riding.
  const runBreath = useCallback((next: 'in' | 'out') => {
    setBreath(next);
    if (next === 'in') Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Soft);
    breathTimer.current = setTimeout(
      () => runBreath(next === 'in' ? 'out' : 'in'),
      next === 'in' ? 4000 : 6000,
    );
  }, []);

  const startRiding = useCallback(() => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    elapsed.current = 0;
    setSecondsLeft(RIDE_SECONDS);
    setPhase('riding');
    progress.value = 0;
    runBreath('in');
    tick.current = setInterval(() => {
      elapsed.current += 1;
      progress.value = withTiming(Math.min(1, elapsed.current / RIDE_SECONDS), {
        duration: 1000,
        easing: Easing.linear,
      });
      setSecondsLeft((s) => {
        if (s <= 1) {
          clearTimers();
          setPhase('after');
          return 0;
        }
        return s - 1;
      });
      setMicroIdx(Math.floor(elapsed.current / 15) % MICRO_TEXTS.length);
    }, 1000);
  }, [clearTimers, progress, runBreath]);

  const endEarly = useCallback(() => {
    clearTimers();
    setPhase('after');
  }, [clearTimers]);

  const extend = useCallback(() => {
    Haptics.selectionAsync();
    setSecondsLeft((s) => s + 30);
  }, []);

  const commit = useCallback(
    (outcome: Outcome) => {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
      addEntry({
        urgeType: urge,
        intensityBefore: before ?? 0,
        intensityAfter: after ?? 0,
        outcome,
        secondsRode: elapsed.current,
      });
      router.back();
    },
    [addEntry, after, before, router, urge],
  );

  const insets = useSafeAreaInsets();

  return (
    <View style={styles.root}>
      {phase !== 'before' && <Wave progress={progress} />}

      <View
        style={[
          styles.content,
          { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 28 },
        ]}
      >
        {phase === 'before' && (
          <>
            <Pressable onPress={() => router.back()} hitSlop={12}>
              <Text style={styles.close}>Close</Text>
            </Pressable>
            <View style={styles.spacer} />
            <Text style={styles.kicker}>The urge to {urgeLabel.toLowerCase()}</Text>
            <Text style={styles.h1}>How strong{'\n'}is it right now?</Text>
            <View style={{ height: 40 }} />
            <IntensityScale value={before} onChange={setBefore} />
            <View style={styles.spacer} />
            <Pressable
              disabled={before === null}
              onPress={startRiding}
              style={[styles.cta, before === null && styles.ctaDisabled]}
            >
              <Text style={styles.ctaText}>Ride it out</Text>
            </Pressable>
            <Text style={styles.subtle}>90 seconds. You don&rsquo;t have to do anything.</Text>
          </>
        )}

        {phase === 'riding' && (
          <>
            <View style={styles.spacer} />
            <Text style={styles.timer}>{secondsLeft}</Text>
            <Text style={styles.breath}>
              {breath === 'in' ? 'Breathe in…' : 'Breathe out…'}
            </Text>
            <View style={styles.spacer} />
            <Text style={styles.micro}>{MICRO_TEXTS[microIdx]}</Text>
            <View style={{ height: 28 }} />
            <Pressable onPress={endEarly} style={styles.ghostCta}>
              <Text style={styles.ghostCtaText}>The urge passed &rarr;</Text>
            </Pressable>
            <Pressable onPress={extend} hitSlop={10}>
              <Text style={styles.subtle}>still here &middot; stay a little longer</Text>
            </Pressable>
          </>
        )}

        {phase === 'after' && (
          <>
            <View style={styles.spacer} />
            <Text style={styles.kicker}>The wave passed</Text>
            <Text style={styles.h1}>Where is it{'\n'}now?</Text>
            <View style={{ height: 40 }} />
            <IntensityScale value={after} onChange={setAfter} />
            <View style={styles.spacer} />
            <Pressable
              disabled={after === null}
              onPress={() => setPhase('reveal')}
              style={[styles.cta, after === null && styles.ctaDisabled]}
            >
              <Text style={styles.ctaText}>See what happened</Text>
            </Pressable>
          </>
        )}

        {phase === 'reveal' && before !== null && after !== null && (
          <>
            <View style={styles.spacer} />
            <Text style={styles.revealBig}>
              You started at {before}.{'\n'}You&rsquo;re at {after}.
            </Text>
            <Text style={styles.revealSub}>
              {after < before
                ? 'The wave passed. You didn’t.'
                : after === before
                  ? 'It held — and you held with it. That still counts.'
                  : 'Some waves are bigger. You still stayed with it.'}
            </Text>
            <View style={styles.spacer} />
            <Pressable
              onPress={() => commit(inferOutcome(before, after))}
              style={styles.cta}
            >
              <Text style={styles.ctaText}>I surfed it &#127754;</Text>
            </Pressable>
            <Pressable onPress={() => commit('wiped')} hitSlop={10}>
              <Text style={styles.subtle}>I gave in this time &middot; no shame</Text>
            </Pressable>
          </>
        )}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  content: { flex: 1, paddingHorizontal: 28 },
  spacer: { flex: 1 },
  close: { color: ocean.textDim, fontSize: 15, fontWeight: '600' },
  kicker: {
    color: ocean.crest,
    fontSize: 15,
    fontWeight: '700',
    letterSpacing: 0.5,
    textTransform: 'uppercase',
    marginBottom: 14,
  },
  h1: { color: ocean.text, fontSize: 40, fontWeight: '800', lineHeight: 44, letterSpacing: -0.5 },
  timer: {
    color: ocean.text,
    fontSize: 92,
    fontWeight: '200',
    textAlign: 'center',
    fontVariant: ['tabular-nums'],
  },
  breath: { color: ocean.crest, fontSize: 22, fontWeight: '600', textAlign: 'center', marginTop: 4 },
  micro: {
    color: ocean.text,
    fontSize: 26,
    fontWeight: '600',
    textAlign: 'center',
    lineHeight: 34,
    letterSpacing: -0.3,
  },
  revealBig: {
    color: ocean.text,
    fontSize: 44,
    fontWeight: '800',
    lineHeight: 50,
    letterSpacing: -0.6,
  },
  revealSub: { color: ocean.textDim, fontSize: 22, fontWeight: '600', lineHeight: 30, marginTop: 20 },
  cta: {
    backgroundColor: ocean.crest,
    borderRadius: 18,
    paddingVertical: 20,
    alignItems: 'center',
  },
  ctaDisabled: { opacity: 0.3 },
  ctaText: { color: ocean.bgDeep, fontSize: 18, fontWeight: '800' },
  ghostCta: {
    borderWidth: 1.5,
    borderColor: ocean.crest,
    borderRadius: 18,
    paddingVertical: 18,
    alignItems: 'center',
  },
  ghostCtaText: { color: ocean.crest, fontSize: 17, fontWeight: '700' },
  subtle: { color: ocean.textFaint, fontSize: 14, fontWeight: '600', textAlign: 'center', marginTop: 16 },
});
