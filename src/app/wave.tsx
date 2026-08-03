import { useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { useCallback, useEffect, useRef, useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Animated, { Easing, FadeIn, FadeOut, withTiming } from 'react-native-reanimated';
import { DiveScene, SURFACE_DEPTH } from '../components/DiveScene';
import { IntensityScale } from '../components/IntensityScale';
import { useReduceMotion } from '../hooks/useReduceMotion';
import { seaDepth, seaDirection, seaSurge } from '../lib/sea';
import { useWaveStore, type Outcome } from '../store/useWaveStore';
import { ocean, URGE_TYPES, type UrgeType } from '../theme/ocean';

const RIDE_SECONDS = 90;
const END_DEPTH = 0.92;

const MICRO_TEXTS = [
  'Where do you feel it in your body?',
  'You don’t have to push it away.',
  'Notice it. It’s already changing.',
  'You don’t have to act on it.',
  'Let it rise, and let it fall.',
  'Deeper now. It’s quieter down here.',
];

type Phase = 'diving' | 'strength' | 'now' | 'reveal' | 'temptation' | 'outcome';

export default function WaveSession() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const reduceMotion = useReduceMotion();
  const addEntry = useWaveStore((s) => s.addEntry);

  const [phase, setPhase] = useState<Phase>('diving');
  const [before, setBefore] = useState<number | null>(null);
  const [after, setAfter] = useState<number | null>(null);
  const [urge, setUrge] = useState<UrgeType | null>(null);
  const [secondsLeft, setSecondsLeft] = useState(RIDE_SECONDS);
  const [breath, setBreath] = useState<'in' | 'out'>('in');
  const [microIdx, setMicroIdx] = useState(0);

  const elapsed = useRef(0);
  const total = useRef(RIDE_SECONDS);
  const tick = useRef<ReturnType<typeof setInterval> | null>(null);
  const breathTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  const clearTimers = useCallback(() => {
    if (tick.current) clearInterval(tick.current);
    if (breathTimer.current) clearTimeout(breathTimer.current);
    tick.current = null;
    breathTimer.current = null;
  }, []);

  const runBreath = useCallback((next: 'in' | 'out') => {
    setBreath(next);
    if (next === 'in') Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Soft);
    breathTimer.current = setTimeout(
      () => runBreath(next === 'in' ? 'out' : 'in'),
      next === 'in' ? 4000 : 6000,
    );
  }, []);

  // Descend the shared sea from the surface to the calm deep over 90 seconds.
  useEffect(() => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    seaDepth.value = SURFACE_DEPTH;
    seaDepth.value = withTiming(END_DEPTH, {
      duration: RIDE_SECONDS * 1000,
      easing: Easing.inOut(Easing.quad),
    });
    runBreath('in');
    tick.current = setInterval(() => {
      elapsed.current += 1;
      setSecondsLeft(Math.max(0, total.current - elapsed.current));
      setMicroIdx(Math.floor(elapsed.current / 15) % MICRO_TEXTS.length);
      if (elapsed.current >= total.current) {
        clearTimers();
        setPhase('strength');
      }
    }, 1000);
    return clearTimers;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const endEarly = useCallback(() => {
    clearTimers();
    setPhase('strength');
  }, [clearTimers]);

  const extend = useCallback(() => {
    Haptics.selectionAsync();
    total.current += 30;
    setSecondsLeft((s) => s + 30);
  }, []);

  const pickUrge = useCallback((u: UrgeType) => {
    Haptics.selectionAsync();
    setUrge(u);
    setPhase('outcome');
  }, []);

  const commit = useCallback(
    (outcome: Outcome) => {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
      addEntry({
        urgeType: urge ?? 'custom',
        intensityBefore: before ?? 0,
        intensityAfter: after ?? 0,
        outcome,
        secondsRode: elapsed.current,
      });
      router.back();
    },
    [addEntry, after, before, router, urge],
  );

  return (
    <View style={styles.root}>
      <DiveScene
        depth={seaDepth}
        surge={seaSurge}
        direction={seaDirection}
        motion={reduceMotion ? 0.15 : 1}
      />
      <View
        style={[
          styles.content,
          { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 28 },
        ]}
      >
        {phase === 'diving' && (
          <Animated.View style={styles.fill} exiting={FadeOut.duration(500)}>
            <Pressable onPress={() => router.back()} hitSlop={12}>
              <Text style={[styles.close, styles.shadow]}>Close</Text>
            </Pressable>
            <View style={styles.spacer} />
            <Text style={[styles.timer, styles.shadow]}>{secondsLeft}</Text>
            <Text style={[styles.breath, styles.shadow]}>
              {breath === 'in' ? 'Breathe in…' : 'Breathe out…'}
            </Text>
            <View style={styles.spacer} />
            <Text style={[styles.micro, styles.shadow]}>{MICRO_TEXTS[microIdx]}</Text>
            <View style={{ height: 28 }} />
            <Pressable onPress={endEarly} style={styles.ghostCta}>
              <Text style={styles.ghostCtaText}>The urge passed &rarr;</Text>
            </Pressable>
            <Pressable onPress={extend} hitSlop={10}>
              <Text style={[styles.subtle, styles.shadow]}>still here · stay a little longer</Text>
            </Pressable>
          </Animated.View>
        )}

        {phase === 'strength' && (
          <Animated.View style={styles.fill} entering={FadeIn.duration(500)}>
            <View style={styles.spacer} />
            <Text style={[styles.kicker, styles.shadow]}>Looking back</Text>
            <Text style={[styles.h1, styles.shadow]}>How strong was{'\n'}the pull?</Text>
            <View style={{ height: 40 }} />
            <IntensityScale value={before} onChange={setBefore} />
            <View style={styles.spacer} />
            <Pressable
              disabled={before === null}
              onPress={() => setPhase('now')}
              style={[styles.cta, before === null && styles.ctaDisabled]}
            >
              <Text style={styles.ctaText}>Continue</Text>
            </Pressable>
          </Animated.View>
        )}

        {phase === 'now' && (
          <Animated.View style={styles.fill} entering={FadeIn.duration(400)}>
            <View style={styles.spacer} />
            <Text style={[styles.kicker, styles.shadow]}>Right now</Text>
            <Text style={[styles.h1, styles.shadow]}>And where{'\n'}is it now?</Text>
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
          </Animated.View>
        )}

        {phase === 'reveal' && before !== null && after !== null && (
          <Animated.View style={styles.fill} entering={FadeIn.duration(500)}>
            <View style={styles.spacer} />
            <Text style={[styles.revealBig, styles.shadow]}>
              You started at {before}.{'\n'}You’re at {after}.
            </Text>
            <Text style={[styles.revealSub, styles.shadow]}>
              {after < before
                ? 'The wave passed. You didn’t.'
                : after === before
                  ? 'It held, and you held with it. That still counts.'
                  : 'Some waves are bigger. You still stayed with it.'}
            </Text>
            <View style={styles.spacer} />
            <Pressable onPress={() => setPhase('temptation')} style={styles.cta}>
              <Text style={styles.ctaText}>Continue</Text>
            </Pressable>
          </Animated.View>
        )}

        {phase === 'temptation' && (
          <Animated.View style={styles.fill} entering={FadeIn.duration(400)}>
            <View style={styles.spacer} />
            <Text style={[styles.kicker, styles.shadow]}>Name it</Text>
            <Text style={[styles.h1, styles.shadow]}>What was{'\n'}pulling at you?</Text>
            <View style={styles.chips}>
              {URGE_TYPES.map((u) => (
                <Pressable key={u.key} style={styles.chip} onPress={() => pickUrge(u.key)}>
                  <Text style={styles.chipText}>{u.label}</Text>
                </Pressable>
              ))}
            </View>
            <View style={styles.spacer} />
          </Animated.View>
        )}

        {phase === 'outcome' && (
          <Animated.View style={styles.fill} entering={FadeIn.duration(400)}>
            <View style={styles.spacer} />
            <Text style={[styles.kicker, styles.shadow]}>Honestly</Text>
            <Text style={[styles.h1, styles.shadow]}>Did you ride{'\n'}it out?</Text>
            <View style={styles.spacer} />
            <Pressable onPress={() => commit('surfed')} style={styles.cta}>
              <Text style={styles.ctaText}>I surfed it &#127754;</Text>
            </Pressable>
            <Pressable onPress={() => commit('wiped')} hitSlop={10}>
              <Text style={[styles.subtle, styles.shadow]}>I gave in this time · no shame</Text>
            </Pressable>
          </Animated.View>
        )}
      </View>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  content: { flex: 1, paddingHorizontal: 28 },
  fill: { flex: 1 },
  spacer: { flex: 1 },
  shadow: { textShadowColor: 'rgba(0,0,0,0.4)', textShadowRadius: 10, textShadowOffset: { width: 0, height: 1 } },
  close: { color: ocean.text, fontSize: 15, fontWeight: '600' },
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
  revealBig: { color: ocean.text, fontSize: 44, fontWeight: '800', lineHeight: 50, letterSpacing: -0.6 },
  revealSub: { color: ocean.textDim, fontSize: 22, fontWeight: '600', lineHeight: 30, marginTop: 20 },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 10, marginTop: 26 },
  chip: {
    borderWidth: 1.5,
    borderColor: ocean.surfaceLine,
    borderRadius: 999,
    paddingHorizontal: 20,
    paddingVertical: 12,
    backgroundColor: 'rgba(6,22,34,0.5)',
  },
  chipText: { color: ocean.text, fontSize: 16, fontWeight: '600' },
  cta: { backgroundColor: ocean.crest, borderRadius: 18, paddingVertical: 20, alignItems: 'center' },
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
