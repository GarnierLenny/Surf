import { Redirect, useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useWaveStore } from '../store/useWaveStore';
import { ocean, URGE_TYPES, type UrgeType } from '../theme/ocean';

function isToday(ts: number) {
  const d = new Date(ts);
  const n = new Date();
  return (
    d.getFullYear() === n.getFullYear() &&
    d.getMonth() === n.getMonth() &&
    d.getDate() === n.getDate()
  );
}

export default function Home() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const entries = useWaveStore((s) => s.entries);
  const lastUrge = useWaveStore((s) => s.lastUrge);
  const hasOnboarded = useWaveStore((s) => s.hasOnboarded);
  const hasHydrated = useWaveStore((s) => s._hasHydrated);
  const setOnboarded = useWaveStore((s) => s.setOnboarded);

  // Wait for the persisted store to load before deciding, so returning users
  // never flash the onboarding on cold start.
  if (!hasHydrated) return null;
  if (!hasOnboarded) return <Redirect href="/onboarding" />;

  const today = entries.filter((e) => isToday(e.timestamp));
  const surfedToday = today.filter((e) => e.outcome === 'surfed').length;

  const ride = (urge: UrgeType) => {
    Haptics.impactAsync(Haptics.ImpactFeedbackStyle.Medium);
    router.push({ pathname: '/wave', params: { urge } });
  };

  return (
    <ScrollView
      style={styles.root}
      contentContainerStyle={[
        styles.content,
        { paddingTop: insets.top + 28, paddingBottom: insets.bottom + 28 },
      ]}
    >
      <View style={styles.header}>
        <Text style={styles.wordmark}>Surf</Text>
        <View style={styles.headerLinks}>
          {__DEV__ && (
            <Pressable onPress={() => setOnboarded(false)} hitSlop={10}>
              <Text style={styles.devLink}>↺ onboarding</Text>
            </Pressable>
          )}
          <Pressable onPress={() => router.push('/themes')} hitSlop={10}>
            <Text style={styles.link}>Themes</Text>
          </Pressable>
          <Pressable onPress={() => router.push('/journal')} hitSlop={10}>
            <Text style={styles.link}>Journal</Text>
          </Pressable>
        </View>
      </View>

      <Text style={styles.swell}>
        {entries.length === 0
          ? 'When an urge comes, you don’t have to fight it. You can ride it.'
          : surfedToday > 0
            ? `You’ve ridden ${surfedToday} wave${surfedToday > 1 ? 's' : ''} today.`
            : 'A new day. The next wave, whenever it comes.'}
      </Text>

      <Pressable style={styles.bigCta} onPress={() => ride(lastUrge)}>
        <Text style={styles.bigCtaText}>Ride a wave</Text>
        <Text style={styles.bigCtaSub}>90 seconds · free, always</Text>
      </Pressable>

      <Text style={styles.chipsLabel}>or name it</Text>
      <View style={styles.chips}>
        {URGE_TYPES.map((u) => (
          <Pressable key={u.key} style={styles.chip} onPress={() => ride(u.key)}>
            <Text style={styles.chipText}>{u.label}</Text>
          </Pressable>
        ))}
      </View>

      <View style={styles.spacer} />
      <Pressable onPress={() => router.push('/about')} hitSlop={10}>
        <Text style={styles.aboutLink}>Why 90 seconds works &rarr;</Text>
      </Pressable>
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  content: { flexGrow: 1, paddingHorizontal: 28 },
  header: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'center' },
  wordmark: { color: ocean.text, fontSize: 26, fontWeight: '800', letterSpacing: -0.5 },
  link: { color: ocean.textDim, fontSize: 15, fontWeight: '600' },
  headerLinks: { flexDirection: 'row', alignItems: 'center', gap: 16 },
  devLink: { color: ocean.urge, fontSize: 13, fontWeight: '700' },
  swell: {
    color: ocean.text,
    fontSize: 30,
    fontWeight: '700',
    lineHeight: 38,
    letterSpacing: -0.5,
    marginTop: 40,
  },
  bigCta: {
    backgroundColor: ocean.crest,
    borderRadius: 24,
    paddingVertical: 30,
    alignItems: 'center',
    marginTop: 44,
  },
  bigCtaText: { color: ocean.bgDeep, fontSize: 26, fontWeight: '800', letterSpacing: -0.3 },
  bigCtaSub: { color: ocean.waveBottom, fontSize: 14, fontWeight: '700', marginTop: 6 },
  chipsLabel: {
    color: ocean.textFaint,
    fontSize: 13,
    fontWeight: '700',
    textTransform: 'uppercase',
    letterSpacing: 1,
    marginTop: 36,
    marginBottom: 14,
  },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 10 },
  chip: {
    borderWidth: 1.5,
    borderColor: ocean.surfaceLine,
    borderRadius: 999,
    paddingHorizontal: 20,
    paddingVertical: 12,
  },
  chipText: { color: ocean.text, fontSize: 16, fontWeight: '600' },
  spacer: { flex: 1, minHeight: 40 },
  aboutLink: { color: ocean.textDim, fontSize: 15, fontWeight: '600', textAlign: 'center' },
});
