import { useRouter } from 'expo-router';
import { ArrowRight, ChevronLeft } from 'lucide-react-native';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { ocean } from '../theme/ocean';

const RECEIPTS = [
  {
    claim: 'An urge is a wave, not a command.',
    body: 'Urge surfing comes from Mindfulness-Based Relapse Prevention (Bowen, Marlatt). Cravings rise, peak, and fall on their own — usually within minutes — if you watch them instead of fighting or feeding them.',
  },
  {
    claim: 'A short pause changes what you do next.',
    body: 'In a field study of the one sec app (PNAS, 2023), adding a brief pause before opening an app led people to abandon about 36% of those impulsive opens.',
  },
  {
    claim: 'Naming the feeling turns the volume down.',
    body: 'Putting feelings into words (“affect labelling”) lowers activity in the brain’s threat centre (Lieberman et al.). Rating the urge 0–10 is a small version of that.',
  },
];

export default function About() {
  const router = useRouter();
  const insets = useSafeAreaInsets();

  return (
    <ScrollView
      style={styles.root}
      contentContainerStyle={[
        styles.content,
        { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 40 },
      ]}
    >
      <Pressable onPress={() => router.back()} hitSlop={12} style={styles.backRow}>
        <ChevronLeft color={ocean.textDim} size={18} strokeWidth={2.2} />
        <Text style={styles.back}>Back</Text>
      </Pressable>

      <Text style={styles.h1}>Why 90 seconds</Text>
      <Text style={styles.lede}>
        Surf doesn’t block anything or track you. It just gives the wave somewhere to
        break. Here’s what that’s built on.
      </Text>

      <View style={styles.list}>
        {RECEIPTS.map((r) => (
          <View key={r.claim} style={styles.card}>
            <Text style={styles.claim}>{r.claim}</Text>
            <Text style={styles.body}>{r.body}</Text>
          </View>
        ))}
      </View>

      <Text style={styles.honest}>
        Honest limits: these studies are about attention and craving in general, not
        proof that Surf specifically will change your habits. It’s a tool for the
        moment, not a cure. Nothing you enter ever leaves your phone.
      </Text>

      <Pressable onPress={() => router.push('/support')} style={styles.tip}>
        <Text style={styles.tipText}>Surf is free. Leave a tip if it helped</Text>
        <ArrowRight color={ocean.crest} size={16} strokeWidth={2.4} />
      </Pressable>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  content: { paddingHorizontal: 28 },
  back: { color: ocean.textDim, fontSize: 16, fontWeight: '600' },
  backRow: { flexDirection: 'row', alignItems: 'center', gap: 2, marginBottom: 20 },
  h1: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  lede: { color: ocean.textDim, fontSize: 18, lineHeight: 27, marginTop: 14 },
  list: { marginTop: 28, gap: 16 },
  card: {
    backgroundColor: ocean.surface,
    borderRadius: 18,
    padding: 22,
    borderWidth: 1,
    borderColor: ocean.surfaceLine,
  },
  claim: { color: ocean.text, fontSize: 20, fontWeight: '700', letterSpacing: -0.3 },
  body: { color: ocean.textDim, fontSize: 16, lineHeight: 24, marginTop: 10 },
  honest: { color: ocean.textFaint, fontSize: 14, lineHeight: 22, marginTop: 28, fontStyle: 'italic' },
  tip: {
    marginTop: 32,
    borderWidth: 1.5,
    borderColor: ocean.crest,
    borderRadius: 16,
    paddingVertical: 18,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
  },
  tipText: { color: ocean.crest, fontSize: 16, fontWeight: '700' },
});
