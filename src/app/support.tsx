import { useRouter } from 'expo-router';
import { ChevronLeft } from 'lucide-react-native';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { ocean } from '../theme/ocean';

// J4 wires these to RevenueCat consumables. For now the screen exists so the
// flow is navigable; the tip is never a wall — the whole app works without it.
const TIPS = ['€2', '€5', '€10'];

export default function Support() {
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

      <Text style={styles.h1}>Surf stays free</Text>
      <Text style={styles.lede}>
        No paywall, no subscription, no ads. If riding a wave here helped and you want
        to keep it going, you can leave whatever feels right. Zero pressure.
      </Text>

      <View style={styles.tips}>
        {TIPS.map((t) => (
          <Pressable key={t} style={styles.tip} disabled>
            <Text style={styles.tipText}>{t}</Text>
          </Pressable>
        ))}
      </View>
      <Text style={styles.note}>Tip jar opens once payments are wired up.</Text>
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
  tips: { flexDirection: 'row', gap: 12, marginTop: 32 },
  tip: {
    flex: 1,
    borderWidth: 1.5,
    borderColor: ocean.surfaceLine,
    borderRadius: 16,
    paddingVertical: 22,
    alignItems: 'center',
    opacity: 0.5,
  },
  tipText: { color: ocean.text, fontSize: 20, fontWeight: '800' },
  note: { color: ocean.textFaint, fontSize: 13, fontWeight: '600', marginTop: 16, textAlign: 'center' },
});
