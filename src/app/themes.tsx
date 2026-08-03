import { useRouter } from 'expo-router';
import * as Haptics from 'expo-haptics';
import { ChevronLeft } from 'lucide-react-native';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { useWaveStore } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';
import { isThemeUnlocked, WAVE_THEMES } from '../theme/cosmetics';

export default function Themes() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const activeThemeId = useWaveStore((s) => s.activeThemeId);
  const isSupporter = useWaveStore((s) => s.isSupporter);
  const setActiveTheme = useWaveStore((s) => s.setActiveTheme);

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

      <Text style={styles.h1}>Make it yours</Text>
      <Text style={styles.lede}>
        The wave you ride, your way. Surf works exactly the same on every look, and
        always will. These are just for the joy of it.
      </Text>

      <View style={styles.list}>
        {WAVE_THEMES.map((t) => {
          const unlocked = isThemeUnlocked(t, isSupporter);
          const active = t.id === activeThemeId;
          return (
            <Pressable
              key={t.id}
              disabled={!unlocked}
              onPress={() => {
                Haptics.selectionAsync();
                setActiveTheme(t.id);
              }}
              style={[styles.card, active && styles.cardActive, !unlocked && styles.cardLocked]}
            >
              <View style={[styles.swatch, { backgroundColor: t.waveTop }]}>
                <View style={[styles.swatchWater, { backgroundColor: t.waveBottom }]} />
                <View style={[styles.crestDot, { backgroundColor: t.crest }]} />
              </View>
              <View style={{ flex: 1 }}>
                <Text style={styles.name}>{t.name}</Text>
                <Text style={styles.tag}>{t.tier === 'free' ? 'Free' : 'Supporter'}</Text>
              </View>
              {active && <Text style={styles.active}>Active</Text>}
              {!active && !unlocked && <Text style={styles.lock}>Supporter</Text>}
            </Pressable>
          );
        })}
      </View>

      {__DEV__ && (
        <Text style={styles.dev}>Dev: all unlocked. Supporter gating turns on with RevenueCat.</Text>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  content: { paddingHorizontal: 28 },
  back: { color: ocean.textDim, fontSize: 16, fontWeight: '600' },
  backRow: { flexDirection: 'row', alignItems: 'center', gap: 2, marginBottom: 20 },
  h1: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  lede: { color: ocean.textDim, fontSize: 17, lineHeight: 25, marginTop: 12 },
  list: { marginTop: 28, gap: 12 },
  card: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 16,
    padding: 14,
    borderRadius: 18,
    borderWidth: 1.5,
    borderColor: ocean.surfaceLine,
    backgroundColor: ocean.surface,
  },
  cardActive: { borderColor: ocean.crest },
  cardLocked: { opacity: 0.55 },
  swatch: {
    width: 56,
    height: 56,
    borderRadius: 14,
    overflow: 'hidden',
    justifyContent: 'flex-end',
  },
  swatchWater: { height: '55%', width: '100%' },
  crestDot: {
    position: 'absolute',
    top: 9,
    right: 9,
    width: 12,
    height: 12,
    borderRadius: 6,
  },
  name: { color: ocean.text, fontSize: 18, fontWeight: '700' },
  tag: { color: ocean.textFaint, fontSize: 13, fontWeight: '600', marginTop: 3 },
  active: { color: ocean.crest, fontSize: 14, fontWeight: '800' },
  lock: { color: ocean.textDim, fontSize: 13, fontWeight: '700' },
  dev: { color: ocean.textFaint, fontSize: 12, fontWeight: '600', marginTop: 24, textAlign: 'center' },
});
