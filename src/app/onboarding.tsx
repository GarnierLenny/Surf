import { useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { useCallback, useEffect, useRef, useState } from 'react';
import { useReduceMotion } from '../hooks/useReduceMotion';
import {
  KeyboardAvoidingView,
  Platform,
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Animated, {
  Easing,
  useAnimatedStyle,
  useSharedValue,
  withSequence,
  withTiming,
  type EntryAnimationsValues,
  type ExitAnimationsValues,
} from 'react-native-reanimated';
import { DiveScene, SURFACE_DEPTH } from '../components/DiveScene';
import { seaDepth, seaDirection, seaSurge } from '../lib/sea';
import { useWaveStore } from '../store/useWaveStore';
import { ocean, URGE_TYPES, type UrgeType } from '../theme/ocean';
import type { TimeBucket } from '../store/useWaveStore';

const REASONS = [
  'Reclaim my time',
  'Sleep better',
  'Save money',
  'Feel in control',
  'My health',
  'Be present',
  'Self-respect',
  'Less anxiety',
];

const TIME_BUCKETS: { key: TimeBucket; label: string }[] = [
  { key: 'morning', label: 'Morning' },
  { key: 'midday', label: 'Midday' },
  { key: 'evening', label: 'Evening' },
  { key: 'late', label: 'Late night' },
  { key: 'allday', label: 'All day' },
];
const TIME_PHRASE: Record<TimeBucket, string> = {
  morning: 'in the morning',
  midday: 'around midday',
  evening: 'in the evening',
  late: 'late at night',
  allday: 'all day long',
};

// The dive as a journey through the ocean's zones, sunlight down to the seabed.
type Step =
  | 'welcome'
  | 'science'
  | 'urges'
  | 'timing'
  | 'why'
  | 'vision'
  | 'future'
  | 'mirror'
  | 'privacy'
  | 'arrival';
const STEPS: Step[] = [
  'welcome',
  'science',
  'urges',
  'timing',
  'why',
  'vision',
  'future',
  'mirror',
  'privacy',
  'arrival',
];

// Ink per step. Dark on the bright sky, light through the deep water, dark again
// on the yellow seabed of the last step.
type Scheme = { ink: string; inkDim: string; accent: string; line: string; inputBg: string };
const SCHEMES: Scheme[] = [
  { ink: '#0a2a3a', inkDim: '#35617a', accent: '#0e6f96', line: '#a9cfe0', inputBg: '#eef6fa' }, // sky
  { ink: '#0a2a3a', inkDim: '#35617a', accent: '#0e7c99', line: '#8fbdd4', inputBg: '#e6f2f7' }, // surface
  { ink: '#f2fbfe', inkDim: '#cfeaf4', accent: '#7fe6f2', line: 'rgba(255,255,255,0.35)', inputBg: 'rgba(4,24,36,0.45)' }, // upper twilight
  { ink: '#eaf4fb', inkDim: '#b9d6e4', accent: '#6fddee', line: 'rgba(255,255,255,0.3)', inputBg: 'rgba(4,22,32,0.5)' }, // twilight
  { ink: '#eaf4fb', inkDim: '#a9c6d6', accent: '#5ad1e6', line: 'rgba(255,255,255,0.26)', inputBg: 'rgba(4,20,30,0.5)' }, // twilight deep
  { ink: '#eaf4fb', inkDim: '#9fbccc', accent: '#5ad1e6', line: 'rgba(255,255,255,0.22)', inputBg: 'rgba(5,18,28,0.55)' }, // pre-midnight
  { ink: '#eaf4fb', inkDim: '#8fb0c6', accent: '#5ad1e6', line: '#1b4761', inputBg: '#0f2c40' }, // midnight
  { ink: '#eaf4fb', inkDim: '#8fb0c6', accent: '#5ad1e6', line: '#163a50', inputBg: '#0d2636' }, // midnight deep
  { ink: '#eaf4fb', inkDim: '#8fb0c6', accent: '#5ad1e6', line: '#12303f', inputBg: '#0b2230' }, // abyss
  { ink: '#241704', inkDim: '#5a4522', accent: '#0e6f57', line: '#b8974e', inputBg: '#f0e2b0' }, // seabed
];

function urgesSentence(urges: UrgeType[]) {
  const labels = urges.map((u) => (URGE_TYPES.find((t) => t.key === u)?.label ?? u).toLowerCase());
  if (labels.length === 0) return 'the pulls that catch you';
  if (labels.length === 1) return labels[0];
  if (labels.length === 2) return `${labels[0]} and ${labels[1]}`;
  return `${labels.slice(0, -1).join(', ')}, and ${labels[labels.length - 1]}`;
}

function hardestPhrase(timing: Partial<Record<UrgeType, TimeBucket[]>>) {
  const vals = Object.values(timing).flat().filter(Boolean) as TimeBucket[];
  if (vals.length === 0) return null;
  const counts: Partial<Record<TimeBucket, number>> = {};
  vals.forEach((v) => (counts[v] = (counts[v] ?? 0) + 1));
  const top = (Object.entries(counts).sort((a, b) => (b[1] ?? 0) - (a[1] ?? 0))[0][0]) as TimeBucket;
  return TIME_PHRASE[top];
}

export default function Onboarding() {
  const router = useRouter();
  const insets = useSafeAreaInsets();

  const selectedUrges = useWaveStore((s) => s.selectedUrges);
  const reasons = useWaveStore((s) => s.reasons);
  const whyText = useWaveStore((s) => s.whyText);
  const urgeTiming = useWaveStore((s) => s.urgeTiming);
  const toggleUrge = useWaveStore((s) => s.toggleUrge);
  const toggleReason = useWaveStore((s) => s.toggleReason);
  const setWhyText = useWaveStore((s) => s.setWhyText);
  const toggleUrgeTime = useWaveStore((s) => s.toggleUrgeTime);
  const addFutureNote = useWaveStore((s) => s.addFutureNote);
  const setOnboarded = useWaveStore((s) => s.setOnboarded);

  const [index, setIndex] = useState(0);
  const [noteText, setNoteText] = useState('');
  const step = STEPS[index];

  // Reduce Motion: soften the parallax and drop the wordless plunge.
  const reduceMotion = useReduceMotion();
  const motionScale = reduceMotion ? 0.15 : 1;

  // Drive the shared sea (the DiveScene lives in the root layout).
  const depth = seaDepth;
  const direction = seaDirection;
  const surge = seaSurge;

  // Start the journey at the sky.
  useEffect(() => {
    depth.value = 0;
    surge.value = 0;
  }, [depth, surge]);
  const [diving, setDiving] = useState(false);
  const divingRef = useRef(false);
  const [surfacing, setSurfacing] = useState(false);

  const { ink, inkDim, accent, line, inputBg } = SCHEMES[index] ?? SCHEMES[SCHEMES.length - 1];

  const chromeStyle = useAnimatedStyle(() => ({ opacity: 1 - surge.value }));

  const slideIn = useCallback(
    (values: EntryAnimationsValues) => {
      'worklet';
      return {
        initialValues: { opacity: 0, originY: values.targetOriginY + direction.value * 34 },
        animations: {
          opacity: withTiming(1, { duration: 300 }),
          originY: withTiming(values.targetOriginY, { duration: 340, easing: Easing.out(Easing.cubic) }),
        },
      };
    },
    [direction],
  );

  const slideOut = useCallback(
    (values: ExitAnimationsValues) => {
      'worklet';
      return {
        initialValues: { opacity: 1, originY: values.currentOriginY },
        animations: {
          opacity: withTiming(0, { duration: 220 }),
          originY: withTiming(values.currentOriginY - direction.value * 34, { duration: 240, easing: Easing.in(Easing.cubic) }),
        },
      };
    },
    [direction],
  );

  // Between sections: a short wordless plunge, then the next card settles in.
  const go = useCallback(
    (delta: 1 | -1) => {
      if (divingRef.current) return;
      const target = index + delta;
      if (target < 0 || target > STEPS.length - 1) return;
      direction.value = delta;
      Haptics.impactAsync(
        delta > 0 ? Haptics.ImpactFeedbackStyle.Medium : Haptics.ImpactFeedbackStyle.Light,
      );
      const d = STEPS.length > 1 ? target / (STEPS.length - 1) : 0;

      // Reduce Motion: gentle crossfade, no plunge, no speed streaks.
      if (reduceMotion) {
        depth.value = withTiming(d, { duration: 420, easing: Easing.inOut(Easing.cubic) });
        setIndex(target);
        return;
      }

      divingRef.current = true;
      setDiving(true);
      surge.value = withSequence(
        withTiming(1, { duration: 320, easing: Easing.in(Easing.cubic) }),
        withTiming(0, { duration: 360, easing: Easing.out(Easing.cubic) }),
      );
      depth.value = withTiming(d, { duration: 680, easing: Easing.inOut(Easing.cubic) });
      setTimeout(() => {
        setIndex(target);
        setDiving(false);
        divingRef.current = false;
      }, 560);
    },
    [depth, direction, index, reduceMotion, surge],
  );

  const next = useCallback(() => go(1), [go]);
  const back = useCallback(() => go(-1), [go]);

  // End of the journey: rise back up from the seabed to the surface, then hand
  // off to the home (which sits at that exact surface depth), seamlessly.
  const surface = useCallback(() => {
    Haptics.notificationAsync(Haptics.NotificationFeedbackType.Success);
    if (noteText.trim().length > 0) {
      addFutureNote(noteText, 'calm');
    }
    setOnboarded(true);
    setSurfacing(true);
    direction.value = -1;
    depth.value = withTiming(SURFACE_DEPTH, { duration: 2600, easing: Easing.inOut(Easing.cubic) });
    setTimeout(() => router.replace('/'), 2600);
  }, [addFutureNote, depth, direction, noteText, router, setOnboarded]);

  const skip = useCallback(() => {
    setOnboarded(true);
    router.replace('/');
  }, [router, setOnboarded]);

  const hardest = hardestPhrase(urgeTiming);
  const whyLine = whyText.trim().length > 0
    ? `You said: “${whyText.trim()}”.`
    : reasons.length > 0
      ? `You want to ${reasons[0].toLowerCase()}.`
      : '';

  // Footer row: the primary action, with Back to its left from the second step on.
  const foot = (label: string, onPress: () => void) => (
    <View style={styles.footer}>
      {index > 0 && (
        <Pressable style={styles.backBtn} onPress={back} hitSlop={8}>
          <Text style={[styles.backBtnText, { color: inkDim }]}>Back</Text>
        </Pressable>
      )}
      <Pressable style={[styles.cta, styles.ctaFlex, { backgroundColor: accent }]} onPress={onPress}>
        <Text style={styles.ctaText}>{label}</Text>
      </Pressable>
    </View>
  );

  return (
    <View style={styles.root}>
      <DiveScene depth={depth} surge={surge} direction={direction} motion={motionScale} />

      <KeyboardAvoidingView
        style={styles.flex}
        behavior={Platform.OS === 'ios' ? 'padding' : undefined}
      >
        <View
          style={[
            styles.content,
            { paddingTop: insets.top + 16, paddingBottom: insets.bottom + 24 },
          ]}
        >
          {!surfacing && (
          <Animated.View style={[styles.topRow, chromeStyle]}>
            <View style={styles.progress}>
              {STEPS.map((s, i) => (
                <View key={s} style={[styles.seg, { backgroundColor: i <= index ? accent : line }]} />
              ))}
            </View>
            <Pressable onPress={skip} hitSlop={12}>
              <Text style={[styles.skip, { color: inkDim }]}>Skip</Text>
            </Pressable>
          </Animated.View>
          )}

          {!diving && !surfacing && (
            <Animated.View key={step} entering={slideIn} exiting={slideOut} style={styles.stepWrap}>
              {step === 'welcome' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.h1, { color: ink }]}>An urge is a{'\n'}wave.</Text>
                  <Text style={[styles.lede, { color: inkDim }]}>
                    You don’t have to fight it. You can ride it, and watch it pass.
                  </Text>
                  <View style={styles.spacer} />
                  {foot('Show me', next)}
                </>
              )}

              {step === 'science' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>Why it works</Text>
                  <Text style={[styles.h1, { color: ink }]}>
                    Most urges crest and fall in about 90 seconds.
                  </Text>
                  <Text style={[styles.lede, { color: inkDim }]}>
                    Ride one out instead of fighting or feeding it, and it passes on its
                    own. Surf just gives it somewhere to break.
                  </Text>
                  <View style={styles.spacer} />
                  {foot('Continue', next)}
                </>
              )}

              {step === 'urges' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>What you ride</Text>
                  <Text style={[styles.h1, { color: ink }]}>What do you{'\n'}want to surf?</Text>
                  <Text style={[styles.hint, { color: inkDim }]}>Pick any. You can change this later.</Text>
                  <View style={styles.chips}>
                    {URGE_TYPES.map((u) => {
                      const on = selectedUrges.includes(u.key);
                      return (
                        <Pressable
                          key={u.key}
                          onPress={() => {
                            Haptics.selectionAsync();
                            toggleUrge(u.key);
                          }}
                          style={[styles.chip, { borderColor: on ? accent : line, backgroundColor: on ? accent : 'transparent' }]}
                        >
                          <Text style={[styles.chipText, { color: on ? ocean.bgDeep : ink }]}>{u.label}</Text>
                        </Pressable>
                      );
                    })}
                  </View>
                  <View style={styles.spacer} />
                  {foot('Continue', next)}
                </>
              )}

              {step === 'timing' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>When it hits</Text>
                  <Text style={[styles.h1, { color: ink }]}>When does it{'\n'}hit hardest?</Text>
                  {selectedUrges.length === 0 ? (
                    <Text style={[styles.hint, { color: inkDim }]}>
                      Go back and pick an urge, then you can set this.
                    </Text>
                  ) : (
                    <ScrollView
                      style={styles.timingScroll}
                      contentContainerStyle={styles.timingList}
                      showsVerticalScrollIndicator={false}
                    >
                      {selectedUrges.map((u) => {
                        const label = URGE_TYPES.find((t) => t.key === u)?.label ?? u;
                        const chosen = Array.isArray(urgeTiming[u]) ? urgeTiming[u] : [];
                        return (
                          <View key={u}>
                            <Text style={[styles.timingUrge, { color: ink }]}>{label}</Text>
                            <View style={styles.timeRow}>
                              {TIME_BUCKETS.map((b) => {
                                const on = chosen.includes(b.key);
                                return (
                                  <Pressable
                                    key={b.key}
                                    onPress={() => {
                                      Haptics.selectionAsync();
                                      toggleUrgeTime(u, b.key);
                                    }}
                                    style={[styles.timePill, { borderColor: on ? accent : line, backgroundColor: on ? accent : 'transparent' }]}
                                  >
                                    <Text style={[styles.timePillText, { color: on ? ocean.bgDeep : ink }]}>{b.label}</Text>
                                  </Pressable>
                                );
                              })}
                            </View>
                          </View>
                        );
                      })}
                    </ScrollView>
                  )}
                  <View style={styles.spacer} />
                  {foot('Continue', next)}
                </>
              )}

              {step === 'why' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>Your why</Text>
                  <Text style={[styles.h1, { color: ink }]}>What’s this for?</Text>
                  <View style={styles.chips}>
                    {REASONS.map((r) => {
                      const on = reasons.includes(r);
                      return (
                        <Pressable
                          key={r}
                          onPress={() => {
                            Haptics.selectionAsync();
                            toggleReason(r);
                          }}
                          style={[styles.chip, { borderColor: on ? accent : line, backgroundColor: on ? accent : 'transparent' }]}
                        >
                          <Text style={[styles.chipText, { color: on ? ocean.bgDeep : ink }]}>{r}</Text>
                        </Pressable>
                      );
                    })}
                  </View>
                  <TextInput
                    style={[styles.input, { backgroundColor: inputBg, borderColor: line, color: ink }]}
                    placeholder="In your words (optional)"
                    placeholderTextColor={inkDim}
                    value={whyText}
                    onChangeText={setWhyText}
                    multiline
                  />
                  <View style={styles.spacer} />
                  {foot('Continue', next)}
                </>
              )}

              {step === 'vision' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>What you get back</Text>
                  <Text style={[styles.h1, { color: ink }]}>Picture what{'\n'}comes back.</Text>
                  <Text style={[styles.lede, { color: inkDim }]}>
                    The hours you don’t lose. The clearer mornings. The money you don’t
                    spend without thinking. The version of you that feels a little more
                    free.
                  </Text>
                  <View style={styles.spacer} />
                  {foot('Continue', next)}
                </>
              )}

              {step === 'future' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>A note for the hard moment</Text>
                  <Text style={[styles.h1, { color: ink }]}>Write to your{'\n'}future self.</Text>
                  <Text style={[styles.lede, { color: inkDim }]}>
                    When an urge is at its peak, we’ll show you this. From the calm you,
                    to the you who’s about to cave.
                  </Text>
                  <TextInput
                    style={[styles.input, styles.inputTall, { backgroundColor: inputBg, borderColor: line, color: ink }]}
                    placeholder="You’ve got this. Remember why you started…"
                    placeholderTextColor={inkDim}
                    value={noteText}
                    onChangeText={setNoteText}
                    multiline
                  />
                  <View style={styles.spacer} />
                  {foot(noteText.trim().length > 0 ? 'Save it' : 'Skip this', next)}
                </>
              )}

              {step === 'mirror' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>Here’s what we heard</Text>
                  <Text style={[styles.h1, { color: ink }]}>This is you,{'\n'}right now.</Text>
                  <Text style={[styles.lede, { color: inkDim }]}>
                    You’re here to ride {urgesSentence(selectedUrges)}.
                    {hardest ? ` It’s hardest ${hardest}.` : ''} {whyLine}
                  </Text>
                  <Text style={[styles.lede, { color: inkDim, marginTop: 14 }]}>
                    We’ll be here for those moments. No fixing, no judging. Just the wave,
                    and you, riding it.
                  </Text>
                  <View style={styles.spacer} />
                  {foot('Continue', next)}
                </>
              )}

              {step === 'privacy' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>Yours alone</Text>
                  <Text style={[styles.h1, { color: ink }]}>Nothing ever{'\n'}leaves your phone.</Text>
                  <Text style={[styles.lede, { color: inkDim }]}>
                    No account, no cloud, no tracking. Your waves, your notes, your why:
                    stored only here. When you’re ready, a gentle check-in around your
                    hardest time is something you can turn on later.
                  </Text>
                  <View style={styles.spacer} />
                  {foot('Continue', next)}
                </>
              )}

              {step === 'arrival' && (
                <>
                  <View style={styles.spacer} />
                  <Text style={[styles.kicker, { color: accent }]}>You’ve seen the deep</Text>
                  <Text style={[styles.h1, { color: ink }]}>Now rise, and{'\n'}Surf is yours.</Text>
                  <Text style={[styles.lede, { color: inkDim }]}>
                    Come back up to the surface. That’s where you’ll ride, whenever an urge comes.
                  </Text>
                  <View style={styles.spacer} />
                  {foot('Rise to the surface 🌊', surface)}
                </>
              )}
            </Animated.View>
          )}
        </View>
      </KeyboardAvoidingView>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg, overflow: 'hidden' },
  flex: { flex: 1 },
  content: { flex: 1, paddingHorizontal: 28 },
  stepWrap: { flex: 1 },
  spacer: { flex: 1, minHeight: 24 },
  topRow: { flexDirection: 'row', alignItems: 'center', gap: 16 },
  progress: { flex: 1, flexDirection: 'row', gap: 5 },
  seg: { flex: 1, height: 3, borderRadius: 2 },
  skip: { fontSize: 15, fontWeight: '600' },
  kicker: {
    fontSize: 15,
    fontWeight: '700',
    letterSpacing: 0.5,
    textTransform: 'uppercase',
    marginBottom: 14,
  },
  h1: { fontSize: 40, fontWeight: '800', lineHeight: 44, letterSpacing: -0.5 },
  lede: { fontSize: 18, lineHeight: 27, marginTop: 16 },
  hint: { fontSize: 14, fontWeight: '600', marginTop: 12 },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 10, marginTop: 22 },
  chip: { borderWidth: 1.5, borderRadius: 999, paddingHorizontal: 18, paddingVertical: 11 },
  chipText: { fontSize: 16, fontWeight: '600' },
  timingScroll: { flexGrow: 0, maxHeight: 300, marginTop: 4 },
  timingList: { gap: 20, paddingTop: 16, paddingBottom: 8 },
  timingUrge: { fontSize: 18, fontWeight: '700', marginBottom: 10 },
  timeRow: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  timePill: { borderWidth: 1.5, borderRadius: 999, paddingHorizontal: 16, paddingVertical: 9 },
  timePillText: { fontSize: 15, fontWeight: '700' },
  input: {
    marginTop: 20,
    borderWidth: 1,
    borderRadius: 16,
    padding: 16,
    fontSize: 17,
    minHeight: 52,
  },
  inputTall: { minHeight: 120, textAlignVertical: 'top' },
  cta: { borderRadius: 18, paddingVertical: 20, alignItems: 'center' },
  ctaFlex: { flex: 1 },
  ctaText: { color: ocean.bgDeep, fontSize: 18, fontWeight: '800' },
  footer: { flexDirection: 'row', alignItems: 'stretch', gap: 12 },
  backBtn: { paddingHorizontal: 14, justifyContent: 'center' },
  backBtnText: { fontSize: 16, fontWeight: '700' },
  subtle: { fontSize: 14, fontWeight: '600', textAlign: 'center', marginTop: 16 },
});
