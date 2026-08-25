import * as Haptics from 'expo-haptics';
import * as Linking from 'expo-linking';
import { useEffect } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Easing, withTiming, type SharedValue } from 'react-native-reanimated';
import { ArrowRight } from 'lucide-react-native';
import { CloseOrb } from './CloseOrb';
import { ocean } from '../theme/ocean';

type Props = {
  depth: SharedValue<number>;
  onClose: () => void;
  // Fires a wave straight away so the user can feel the interception once set up.
  onTest: () => void;
};

// The deep link a Shortcuts automation (or, later, the Screen Time shield) opens.
const RIDE_URL = 'surf://?action=ride';

// A calm mid-depth behind the screen: dark enough that the dense steps stay
// readable over the sea.
const GUARD_DEPTH = 0.5;

const STEPS: { t: string; d: string }[] = [
  { t: 'Open the Shortcuts app', d: 'Then go to the Automation tab at the bottom.' },
  { t: 'New automation → App', d: 'Tap +, choose Create Personal Automation, then App.' },
  { t: 'Pick the apps that pull you', d: 'Instagram, TikTok, X… Set it to Is Opened, and Run Immediately.' },
  { t: 'Add action → Open URL', d: 'Search “Open URL”, add it, and paste the link below.' },
  { t: 'Done', d: 'Now opening those apps rides a wave first. You can always continue after.' },
];

export function GuardFlow({ depth, onClose, onTest }: Props) {
  const insets = useSafeAreaInsets();

  useEffect(() => {
    depth.value = withTiming(GUARD_DEPTH, { duration: 1400, easing: Easing.inOut(Easing.cubic) });
  }, [depth]);

  const openShortcuts = () => {
    Haptics.selectionAsync();
    Linking.openURL('shortcuts://').catch(() => {});
  };

  const test = () => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    onTest();
  };

  return (
    <View style={styles.root}>
      <View style={[styles.top, { paddingTop: insets.top + 16 }]}>
        <CloseOrb onPress={onClose} style={{ opacity: 0.8 }} />
      </View>
      <ScrollView
        contentContainerStyle={[styles.content, { paddingBottom: insets.bottom + 40 }]}
        showsVerticalScrollIndicator={false}
      >
        <Text style={styles.kicker}>THE GUARD</Text>
        <Text style={[styles.h1, styles.shadow]}>Catch the urge{'\n'}before it catches you.</Text>
        <Text style={[styles.intro, styles.shadow]}>
          The moment you reach for a distracting app <Text style={styles.introB}>is</Text> the urge.
          With one iOS automation, Surf can meet you right there — a wave before the scroll.
        </Text>

        <View style={styles.steps}>
          {STEPS.map((s, i) => (
            <View key={i} style={styles.step}>
              <Text style={styles.num}>{String(i + 1).padStart(2, '0')}</Text>
              <View style={styles.stepText}>
                <Text style={styles.stepT}>{s.t}</Text>
                <Text style={styles.stepD}>{s.d}</Text>
              </View>
            </View>
          ))}
        </View>

        <Text style={styles.pasteLabel}>PASTE THIS AS THE URL</Text>
        <View style={styles.urlBox}>
          <Text style={styles.url} selectable>
            {RIDE_URL}
          </Text>
        </View>

        <Pressable onPress={openShortcuts} style={styles.cta}>
          <Text style={styles.ctaText}>Open the Shortcuts app</Text>
        </Pressable>

        <Pressable onPress={test} style={styles.ghostCta}>
          <Text style={styles.ghostCtaText}>Test a wave now</Text>
          <ArrowRight color={ocean.crest} size={17} strokeWidth={2.4} />
        </Pressable>

        <Text style={styles.footnote}>
          A gentle pause, never a block. You can always continue to the app — Surf just gives the
          urge its 90 seconds first.
        </Text>
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  top: { paddingHorizontal: 24, alignItems: 'flex-end' },
  content: { paddingHorizontal: 28, paddingTop: 6 },
  shadow: {
    textShadowColor: 'rgba(0,0,0,0.4)',
    textShadowRadius: 10,
    textShadowOffset: { width: 0, height: 1 },
  },
  kicker: {
    color: ocean.crest,
    fontSize: 14,
    fontWeight: '700',
    letterSpacing: 1,
    textTransform: 'uppercase',
    marginBottom: 12,
  },
  h1: { color: ocean.text, fontSize: 34, fontWeight: '800', lineHeight: 39, letterSpacing: -0.6 },
  intro: {
    color: ocean.textDim,
    fontSize: 17,
    fontWeight: '500',
    lineHeight: 25,
    marginTop: 18,
  },
  introB: { color: ocean.text, fontStyle: 'italic', fontWeight: '700' },
  steps: { marginTop: 34, gap: 22 },
  step: { flexDirection: 'row', gap: 16, alignItems: 'flex-start' },
  num: {
    color: ocean.crest,
    fontSize: 16,
    fontWeight: '800',
    letterSpacing: 1,
    marginTop: 2,
    width: 26,
  },
  stepText: { flex: 1 },
  stepT: { color: ocean.text, fontSize: 18, fontWeight: '700', letterSpacing: -0.3 },
  stepD: { color: ocean.textDim, fontSize: 15, fontWeight: '500', lineHeight: 21, marginTop: 4 },
  pasteLabel: {
    color: ocean.textFaint,
    fontSize: 12,
    fontWeight: '800',
    letterSpacing: 1.6,
    marginTop: 34,
    marginBottom: 10,
  },
  urlBox: {
    borderWidth: 1.5,
    borderColor: ocean.surfaceLine,
    borderRadius: 14,
    backgroundColor: 'rgba(6,22,34,0.55)',
    paddingHorizontal: 18,
    paddingVertical: 16,
  },
  url: {
    color: ocean.crest,
    fontSize: 18,
    fontWeight: '600',
    fontFamily: 'Menlo',
    letterSpacing: 0.2,
  },
  cta: {
    backgroundColor: ocean.crest,
    borderRadius: 18,
    paddingVertical: 19,
    alignItems: 'center',
    marginTop: 26,
  },
  ctaText: { color: ocean.bgDeep, fontSize: 17, fontWeight: '800' },
  ghostCta: {
    marginTop: 6,
    paddingVertical: 14,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
  },
  ghostCtaText: { color: ocean.crest, fontSize: 16, fontWeight: '700' },
  footnote: {
    color: ocean.textFaint,
    fontSize: 14,
    fontWeight: '500',
    lineHeight: 20,
    marginTop: 20,
    textAlign: 'center',
  },
});
