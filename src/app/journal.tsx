import { useRouter } from 'expo-router';
import { ChevronLeft } from 'lucide-react-native';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { SwellHeatmap } from '../components/SwellHeatmap';
import { useWaveStore } from '../store/useWaveStore';
import { ocean, URGE_TYPES } from '../theme/ocean';

function urgeLabel(key: string) {
  return URGE_TYPES.find((u) => u.key === key)?.label ?? key;
}

function timeAgo(ts: number) {
  const mins = Math.floor((Date.now() - ts) / 60000);
  if (mins < 1) return 'just now';
  if (mins < 60) return `${mins}m ago`;
  const hrs = Math.floor(mins / 60);
  if (hrs < 24) return `${hrs}h ago`;
  return `${Math.floor(hrs / 24)}d ago`;
}

export default function Journal() {
  const router = useRouter();
  const insets = useSafeAreaInsets();
  const entries = useWaveStore((s) => s.entries);
  const seedDemo = useWaveStore((s) => s.seedDemo);
  const clear = useWaveStore((s) => s.clear);

  const surfed = entries.filter((e) => e.outcome === 'surfed').length;

  return (
    <ScrollView
      style={styles.root}
      contentContainerStyle={[
        styles.content,
        { paddingTop: insets.top + 24, paddingBottom: insets.bottom + 28 },
      ]}
    >
      <View style={styles.header}>
        <Pressable onPress={() => router.back()} hitSlop={12} style={styles.backRow}>
          <ChevronLeft color={ocean.textDim} size={18} strokeWidth={2.2} />
          <Text style={styles.back}>Back</Text>
        </Pressable>
      </View>

      <Text style={styles.h1}>Your waves</Text>
      {entries.length > 0 && (
        <Text style={styles.summary}>
          {surfed} surfed · {entries.length} ridden in all
        </Text>
      )}

      {__DEV__ && (
        <View style={styles.devRow}>
          <Pressable onPress={() => seedDemo()} hitSlop={8}>
            <Text style={styles.devLink}>🌊 seed</Text>
          </Pressable>
          <Pressable onPress={() => clear()} hitSlop={8}>
            <Text style={styles.devLink}>clear</Text>
          </Pressable>
        </View>
      )}

      {entries.length > 0 && (
        <View style={styles.heatmapWrap}>
          <SwellHeatmap entries={entries} />
        </View>
      )}

      {entries.length === 0 ? (
        <Text style={styles.empty}>
          No waves yet. The first one you ride shows up here.
        </Text>
      ) : (
        <View style={styles.list}>
          {entries.map((e) => {
            const dropped = e.intensityBefore - e.intensityAfter;
            return (
              <View key={e.id} style={styles.rowItem}>
                <View
                  style={[
                    styles.crest,
                    { backgroundColor: e.outcome === 'surfed' ? ocean.calm : ocean.surfaceLine },
                  ]}
                />
                <View style={{ flex: 1 }}>
                  <Text style={styles.rowTitle}>{urgeLabel(e.urgeType)}</Text>
                  <Text style={styles.rowSub}>{timeAgo(e.timestamp)}</Text>
                </View>
                <Text style={styles.delta}>
                  {e.intensityBefore} → {e.intensityAfter}
                  {dropped > 0 ? `  (−${dropped})` : ''}
                </Text>
              </View>
            );
          })}
        </View>
      )}
    </ScrollView>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1, backgroundColor: ocean.bg },
  content: { flexGrow: 1, paddingHorizontal: 28 },
  header: { flexDirection: 'row', marginBottom: 20 },
  back: { color: ocean.textDim, fontSize: 16, fontWeight: '600' },
  backRow: { flexDirection: 'row', alignItems: 'center', gap: 2 },
  h1: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  summary: { color: ocean.crest, fontSize: 16, fontWeight: '600', marginTop: 8 },
  devRow: { flexDirection: 'row', gap: 16, marginTop: 10 },
  devLink: { color: ocean.urge, fontSize: 12, fontWeight: '700' },
  heatmapWrap: { marginTop: 22 },
  empty: { color: ocean.textDim, fontSize: 18, lineHeight: 26, marginTop: 32 },
  list: { marginTop: 28, gap: 4 },
  rowItem: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 16,
    paddingVertical: 16,
    borderBottomWidth: 1,
    borderBottomColor: ocean.surface,
  },
  crest: { width: 6, height: 40, borderRadius: 3 },
  rowTitle: { color: ocean.text, fontSize: 18, fontWeight: '700' },
  rowSub: { color: ocean.textFaint, fontSize: 13, fontWeight: '600', marginTop: 3 },
  delta: { color: ocean.textDim, fontSize: 16, fontWeight: '700', fontVariant: ['tabular-nums'] },
});
