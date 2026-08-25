import { Canvas, Circle, Path, Skia } from '@shopify/react-native-skia';
import * as Haptics from 'expo-haptics';
import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { Pressable, StyleSheet, Text, useWindowDimensions, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Animated, {
  Easing,
  FadeIn,
  FadeInDown,
  FadeInUp,
  FadeOut,
  useAnimatedStyle,
  useSharedValue,
  withDelay,
  withTiming,
  type SharedValue,
} from 'react-native-reanimated';
import { ArrowRight } from 'lucide-react-native';
import { REEF_CAP, SURFACE_DEPTH } from './DiveScene';
import { IntensityScale } from './IntensityScale';
import { CloseOrb } from './CloseOrb';
import { LungBar } from './LungBar';
import { useWaveStore, type Outcome } from '../store/useWaveStore';
import { ocean, URGE_TYPES, type UrgeType } from '../theme/ocean';

type Props = {
  depth: SharedValue<number>;
  // Breath filaments in the scene: phase progress 0..1, direction (1 = sinking
  // exhale, -1 = rising inhale), master intensity (0 outside the dive).
  breathT: SharedValue<number>;
  breathDir: SharedValue<number>;
  breathAmp: SharedValue<number>;
  // 0..1 growth of the reef item this wave plants (see DiveScene's Seabed).
  sprout: SharedValue<number>;
  onDone: () => void;
  // Opened by an interception (a distracting app was reached for) rather than
  // tapped from home: greet the ride with a gentle, non-judgmental line.
  intercepted?: boolean;
};

const RIDE_SECONDS = 90;
// The dive lands fully on the seabed by the time the timer ends, so the
// reflection sits on sand from the first frame (dark ink, immediately readable).
const END_DEPTH = 1;
// Breath-driven descent, like a diver's buoyancy: you float up a little on the
// inhale and sink on the exhale, so every cycle nets downward. The pace is the
// user's own (Settings); the net-per-cycle is derived from it so the breaths
// always carry you from the surface to the seabed in exactly the ride time.
// No numeric timer: the descent itself is the clock.
const LIFT = 0.01;

const MICRO_TEXTS = [
  'Where do you feel it in your body?',
  'You don’t have to push it away.',
  'Notice it. It’s already changing.',
  'You don’t have to act on it.',
  'Let it rise, and let it fall.',
  'Deeper now. It’s quieter down here.',
];

// The reflection lands on the seabed, like the last onboarding step: dark ink,
// readable on the yellow sand.
const SAND_INK = '#241704';
const SAND_DIM = '#5a4522';
const SAND_ACCENT = '#0e6f57';

type Phase = 'diving' | 'arrival' | 'strength' | 'now' | 'reveal' | 'temptation' | 'outcome';

// Milestone waves get their own headline; otherwise the ending kind picks it.
// Both endings are wins: holding the full dive, or outlasting the urge.
function headlineFor(waveNo: number, end: 'full' | 'early') {
  if (waveNo === 1) return 'Your first wave.\nIt counts forever.';
  if (waveNo === 5) return 'Five waves ridden.\nThis is becoming yours.';
  if (waveNo === 10) return 'Ten waves.\nYou keep showing up.';
  if (waveNo === 25) return 'Twenty-five waves.\nLook at your reef.';
  if (waveNo === 50) return 'Fifty waves.\nYou changed the tide.';
  return end === 'early' ? 'The wave broke\nbefore you did.' : '90 seconds.\nYou stayed.';
}

export function RideFlow({ depth, breathT, breathDir, breathAmp, sprout, onDone, intercepted }: Props) {
  const insets = useSafeAreaInsets();
  const { width: winW } = useWindowDimensions();
  const addEntry = useWaveStore((s) => s.addEntry);
  const waveNo = useWaveStore((s) => s.entries.length) + 1;
  // The user's own breathing pace (Settings), frozen for the whole ride. The
  // descent step adapts so any pace still lands on the seabed at ride's end.
  const inMs = useRef(useWaveStore.getState().breathInSec * 1000);
  const outMs = useRef(useWaveStore.getState().breathOutSec * 1000);
  const netPerCycle = useRef(
    (END_DEPTH - SURFACE_DEPTH) /
      Math.max(1, (RIDE_SECONDS * 1000) / (inMs.current + outMs.current)),
  );

  const [phase, setPhase] = useState<Phase>('diving');
  const [before, setBefore] = useState<number | null>(null);
  const [after, setAfter] = useState<number | null>(null);
  const [urge, setUrge] = useState<UrgeType | null>(null);
  const [breath, setBreath] = useState<'in' | 'out'>('in');
  const [microIdx, setMicroIdx] = useState(0);
  // The interception greeting shows for a few breaths, then fades so the ride
  // is just the ride.
  const [showIntercept, setShowIntercept] = useState(!!intercepted);
  useEffect(() => {
    if (!intercepted) return;
    const t = setTimeout(() => setShowIntercept(false), 5400);
    return () => clearTimeout(t);
  }, [intercepted]);

  const elapsed = useRef(0);
  const total = useRef(RIDE_SECONDS);
  const baseD = useRef(SURFACE_DEPTH);
  // How the dive ended: the full ride, or the urge broke early. Picks the
  // reveal headline; both are wins.
  const endKind = useRef<'full' | 'early'>('full');
  const tick = useRef<ReturnType<typeof setInterval> | null>(null);
  const breathTimer = useRef<ReturnType<typeof setTimeout> | null>(null);

  // The pacer bar fills as you inhale (fraction 1 = full lungs) and drains as you
  // exhale (0.15). The rising fill is the breath cue, clearer than words.
  const breathFill = useSharedValue(0.15);

  const clearTimers = useCallback(() => {
    if (tick.current) clearInterval(tick.current);
    if (breathTimer.current) clearTimeout(breathTimer.current);
    tick.current = null;
    breathTimer.current = null;
  }, []);

  // The breath drives the descent: inhale and you float up a little, exhale and
  // you let go and sink toward the calm deep.
  const runBreath = useCallback(
    (next: 'in' | 'out') => {
      setBreath(next);
      if (next === 'in') {
        Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Soft);
        // Still water on the inhale: no filaments while you float back up.
        breathAmp.value = 0;
        breathFill.value = withTiming(1, { duration: inMs.current, easing: Easing.inOut(Easing.sin) });
        depth.value = withTiming(Math.max(0, baseD.current - LIFT), {
          duration: inMs.current,
          easing: Easing.inOut(Easing.sin),
        });
        breathTimer.current = setTimeout(() => runBreath('out'), inMs.current);
      } else {
        // Sinking: the water glides up past you, filaments with it.
        breathDir.value = 1;
        breathAmp.value = 1;
        breathT.value = 0;
        breathT.value = withTiming(1, { duration: outMs.current, easing: Easing.linear });
        breathFill.value = withTiming(0.15, { duration: outMs.current, easing: Easing.inOut(Easing.sin) });
        const target = Math.min(END_DEPTH, baseD.current + netPerCycle.current);
        depth.value = withTiming(target, { duration: outMs.current, easing: Easing.inOut(Easing.sin) });
        baseD.current = target;
        breathTimer.current = setTimeout(() => runBreath('in'), outMs.current);
      }
    },
    [depth, breathT, breathDir, breathAmp, breathFill],
  );

  // Start at the surface; the breath carries the whole sea down from there.
  useEffect(() => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    depth.value = SURFACE_DEPTH;
    baseD.current = SURFACE_DEPTH;
    runBreath('in');
    tick.current = setInterval(() => {
      elapsed.current += 1;
      setMicroIdx(Math.floor(elapsed.current / 15) % MICRO_TEXTS.length);
      if (elapsed.current >= total.current) {
        clearTimers();
        endKind.current = 'full';
        breathAmp.value = withTiming(0, { duration: 400 });
        depth.value = withTiming(END_DEPTH, { duration: 900, easing: Easing.inOut(Easing.cubic) });
        setPhase('arrival');
      }
    }, 1000);
    return clearTimers;
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  const endEarly = useCallback(() => {
    clearTimers();
    endKind.current = 'early';
    breathAmp.value = withTiming(0, { duration: 400 });
    depth.value = withTiming(1, { duration: 1800, easing: Easing.inOut(Easing.cubic) });
    setPhase('arrival');
  }, [clearTimers, depth, breathAmp]);

  // The arrival beat: a quiet moment on the sand before any question is asked.
  // The accomplishment lands first; the measuring comes after.
  useEffect(() => {
    if (phase !== 'arrival') return;
    const hap = setTimeout(() => Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Soft), 700);
    const adv = setTimeout(() => setPhase('strength'), 2900);
    return () => {
      clearTimeout(hap);
      clearTimeout(adv);
    };
  }, [phase]);

  // The reveal is a small ceremony: the phone applauds in three quiet taps,
  // timed to the beats (headline, the wave landing, the whole thing settling).
  useEffect(() => {
    if (phase !== 'reveal') return;
    // The reef item this wave planted sprouts from the sand on the last beat.
    sprout.value = 0;
    sprout.value = withDelay(
      3900,
      withTiming(1, { duration: 900, easing: Easing.out(Easing.back(2)) }),
    );
    const t1 = setTimeout(() => Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Soft), 350);
    const t2 = setTimeout(() => Haptics.selectionAsync(), 2780);
    const t3 = setTimeout(
      () => Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success),
      4350,
    );
    return () => {
      clearTimeout(t1);
      clearTimeout(t2);
      clearTimeout(t3);
    };
  }, [phase, sprout]);

  const pickUrge = useCallback((u: UrgeType) => {
    Haptics.selectionAsync();
    setUrge(u);
    setPhase('outcome');
  }, []);

  const commit = useCallback(
    (outcome: Outcome) => {
      Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
      // The planted item now lives in the store's count; reset the sprout so
      // the NEXT item doesn't flash at full size for a frame.
      sprout.value = 0;
      addEntry({
        urgeType: urge ?? 'custom',
        intensityBefore: before ?? 0,
        intensityAfter: after ?? 0,
        outcome,
        secondsRode: elapsed.current,
      });
      onDone();
    },
    [addEntry, after, before, onDone, urge, sprout],
  );

  return (
    <View style={styles.root}>
      <View
        style={[
          styles.content,
          { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 28 },
        ]}
      >
        {phase === 'diving' && (
          <Animated.View style={styles.fill} exiting={FadeOut.duration(500)}>
            <CloseOrb onPress={onDone} style={styles.closeBtn} />
            {showIntercept && (
              <Animated.View
                entering={FadeIn.duration(600)}
                exiting={FadeOut.duration(700)}
                style={styles.intercept}
              >
                <Text style={[styles.interceptText, styles.shadow]}>An urge sent you here.</Text>
                <Text style={[styles.interceptSub, styles.shadow]}>Ride it out first.</Text>
              </Animated.View>
            )}
            <View style={styles.spacer} />
            <View style={styles.breathBlock}>
              <LungBar fill={breathFill} />
              <Text style={[styles.breathLabel, styles.shadow]}>
                {breath === 'in' ? 'Breathe in' : 'Breathe out'}
              </Text>
            </View>
            <View style={styles.spacer} />
            <Text style={[styles.micro, styles.shadow]}>{MICRO_TEXTS[microIdx]}</Text>
            <View style={{ height: 28 }} />
            <Pressable onPress={endEarly} style={styles.ghostCta}>
              <Text style={styles.ghostCtaText}>The urge passed</Text>
              <ArrowRight color={ocean.crest} size={17} strokeWidth={2.4} />
            </Pressable>
          </Animated.View>
        )}

        {phase === 'arrival' && (
          <Animated.View
            style={styles.fill}
            entering={FadeIn.duration(400)}
            exiting={FadeOut.duration(350)}
          >
            <View style={styles.spacer} />
            <Animated.Text
              entering={FadeInDown.duration(700).delay(500)}
              style={[styles.arrival, { color: SAND_INK }]}
            >
              You made it{'\n'}to the bottom.
            </Animated.Text>
            <View style={styles.spacer} />
          </Animated.View>
        )}

        {phase === 'strength' && (
          <Animated.View style={styles.fill} entering={FadeIn.duration(500)}>
            <View style={styles.spacer} />
            <Text style={[styles.kicker, { color: SAND_ACCENT }]}>Looking back</Text>
            <Text style={[styles.h1, { color: SAND_INK }]}>How strong was{'\n'}the pull?</Text>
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
            <Text style={[styles.kicker, { color: SAND_ACCENT }]}>Right now</Text>
            <Text style={[styles.h1, { color: SAND_INK }]}>And where{'\n'}is it now?</Text>
            <View style={{ height: 40 }} />
            <IntensityScale value={after} onChange={setAfter} reference={before} />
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
          <Animated.View style={styles.fill} entering={FadeIn.duration(400)}>
            <View style={styles.spacer} />
            <Animated.Text
              entering={FadeInDown.duration(600).delay(300)}
              style={[styles.revealHead, { color: SAND_INK }]}
            >
              {headlineFor(waveNo, endKind.current)}
            </Animated.Text>
            <Animated.View entering={FadeIn.duration(300).delay(1150)} style={{ marginTop: 26 }}>
              <RevealWave before={before} after={after} width={winW - 56} />
            </Animated.View>
            <Animated.Text
              entering={FadeInDown.duration(500).delay(3250)}
              style={[styles.revealSub, { color: SAND_DIM }]}
            >
              {after < before
                ? 'The wave passed. You didn’t.'
                : after === before
                  ? 'It held, and you held with it. That still counts.'
                  : 'Some waves are bigger. You still stayed with it.'}
            </Animated.Text>
            <Animated.Text entering={FadeIn.duration(500).delay(3750)} style={styles.revealMeta}>
              {`WAVE No. ${waveNo} · ${elapsed.current}S RIDDEN`}
            </Animated.Text>
            {waveNo <= REEF_CAP && (
              <Animated.Text entering={FadeIn.duration(500).delay(4050)} style={styles.revealGrow}>
                + NEW GROWTH ON YOUR REEF
              </Animated.Text>
            )}
            <View style={styles.spacer} />
            <Animated.View entering={FadeInUp.duration(500).delay(4300)}>
              <Pressable onPress={() => setPhase('temptation')} style={styles.cta}>
                <Text style={styles.ctaText}>Continue</Text>
              </Pressable>
            </Animated.View>
          </Animated.View>
        )}

        {phase === 'temptation' && (
          <Animated.View style={styles.fill} entering={FadeIn.duration(400)}>
            <View style={styles.spacer} />
            <Text style={[styles.kicker, { color: SAND_ACCENT }]}>Name it</Text>
            <Text style={[styles.h1, { color: SAND_INK }]}>What was{'\n'}pulling at you?</Text>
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
            <Text style={[styles.kicker, { color: SAND_ACCENT }]}>Honestly</Text>
            <Text style={[styles.h1, { color: SAND_INK }]}>Did you ride{'\n'}it out?</Text>
            <View style={styles.spacer} />
            <Pressable onPress={() => commit('surfed')} style={styles.cta}>
              <Text style={styles.ctaText}>I surfed it</Text>
            </Pressable>
            <Pressable onPress={() => commit('wiped')} hitSlop={10}>
              <Text style={[styles.subtle, { color: SAND_DIM }]}>I gave in this time · no shame</Text>
            </Pressable>
          </Animated.View>
        )}
      </View>
    </View>
  );
}

// The wave you just rode, traced in the sand: rises from the "before" score,
// crests, and settles on the "after". Drawn left to right with a path trim; the
// coral dot is where you started, the green one is where you landed. If the
// intensity did not drop, the curve honestly rises and holds — never faked.
const CHART_H = 150;
const CHART_PAD_X = 14;
const CHART_PAD_TOP = 30;
const CHART_PAD_BOT = 34;

function smooth(u: number) {
  return u * u * (3 - 2 * u);
}

function RevealWave({ before, after, width }: { before: number; after: number; width: number }) {
  const trim = useSharedValue(0);
  const startOp = useSharedValue(0);
  const endR = useSharedValue(0);

  const x0 = CHART_PAD_X;
  const x1 = width - CHART_PAD_X;
  const yFor = (v: number) =>
    CHART_PAD_TOP + (1 - v / 10) * (CHART_H - CHART_PAD_TOP - CHART_PAD_BOT);
  const yB = yFor(before);
  const yA = yFor(after);

  const path = useMemo(() => {
    const crest = Math.min(10, Math.max(before, after) + 1);
    const p = Skia.PathBuilder.Make();
    p.moveTo(x0, yB);
    const steps = 40;
    for (let i = 1; i <= steps; i++) {
      const t = i / steps;
      const v =
        t <= 0.3
          ? before + (crest - before) * smooth(t / 0.3)
          : crest + (after - crest) * smooth((t - 0.3) / 0.7);
      p.lineTo(x0 + (x1 - x0) * t, yFor(v));
    }
    return p.detach();
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [before, after, width]);

  useEffect(() => {
    startOp.value = withDelay(1300, withTiming(1, { duration: 300 }));
    trim.value = withDelay(
      1300,
      withTiming(1, { duration: 1500, easing: Easing.inOut(Easing.cubic) }),
    );
    endR.value = withDelay(
      2750,
      withTiming(6, { duration: 380, easing: Easing.out(Easing.back(3)) }),
    );
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, []);

  return (
    <View style={{ height: CHART_H, width }}>
      <Canvas style={{ position: 'absolute', width, height: CHART_H }}>
        <Path
          path={path}
          style="stroke"
          strokeWidth={3.5}
          strokeCap="round"
          strokeJoin="round"
          color="rgba(36,23,4,0.8)"
          start={0}
          end={trim}
        />
        <Circle cx={x0} cy={yB} r={6} color="#e8615a" opacity={startOp} />
        <Circle cx={x1} cy={yA} r={endR} color="#0e6f57" />
      </Canvas>
      <Animated.Text
        entering={FadeIn.duration(300).delay(1450)}
        style={[styles.chartLbl, { left: x0 - 10, top: yB - 30 }]}
      >
        {before}
      </Animated.Text>
      <Animated.Text
        entering={FadeIn.duration(300).delay(2900)}
        style={[styles.chartLbl, { left: x1 - 10, top: yA + 12 }]}
      >
        {after}
      </Animated.Text>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  content: { flex: 1, paddingHorizontal: 28 },
  fill: { flex: 1 },
  spacer: { flex: 1 },
  shadow: { textShadowColor: 'rgba(0,0,0,0.4)', textShadowRadius: 10, textShadowOffset: { width: 0, height: 1 } },
  closeBtn: { alignSelf: 'flex-end', opacity: 0.75 },
  kicker: {
    color: ocean.crest,
    fontSize: 15,
    fontWeight: '700',
    letterSpacing: 0.5,
    textTransform: 'uppercase',
    marginBottom: 14,
  },
  h1: { color: ocean.text, fontSize: 40, fontWeight: '800', lineHeight: 44, letterSpacing: -0.5 },
  revealHead: {
    fontSize: 40,
    fontWeight: '800',
    lineHeight: 46,
    letterSpacing: -0.8,
  },
  revealMeta: {
    fontSize: 12,
    fontWeight: '800',
    letterSpacing: 1.6,
    color: 'rgba(36,23,4,0.45)',
    marginTop: 16,
  },
  revealGrow: {
    fontSize: 12,
    fontWeight: '800',
    letterSpacing: 1.6,
    color: SAND_ACCENT,
    marginTop: 8,
  },
  arrival: {
    fontSize: 34,
    fontWeight: '800',
    lineHeight: 41,
    letterSpacing: -0.7,
    textAlign: 'center',
  },
  chartLbl: {
    position: 'absolute',
    width: 20,
    textAlign: 'center',
    fontSize: 15,
    fontWeight: '800',
    color: SAND_INK,
  },
  intercept: { alignItems: 'center', marginTop: 10, paddingHorizontal: 8 },
  interceptText: { color: ocean.text, fontSize: 20, fontWeight: '700', textAlign: 'center', letterSpacing: -0.2 },
  interceptSub: { color: ocean.crest, fontSize: 16, fontWeight: '600', textAlign: 'center', marginTop: 4 },
  breathBlock: { alignItems: 'center', gap: 20 },
  breathLabel: { color: ocean.crest, fontSize: 16, fontWeight: '600', letterSpacing: 0.5 },
  micro: {
    color: ocean.textDim,
    fontSize: 20,
    fontWeight: '500',
    textAlign: 'center',
    lineHeight: 28,
    letterSpacing: -0.2,
    opacity: 0.9,
  },
  revealSub: { color: ocean.textDim, fontSize: 21, fontWeight: '600', lineHeight: 29, marginTop: 24 },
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
    paddingVertical: 12,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
  },
  ghostCtaText: { color: ocean.crest, fontSize: 17, fontWeight: '700' },
  subtle: { color: ocean.textFaint, fontSize: 14, fontWeight: '600', textAlign: 'center', marginTop: 16 },
});
