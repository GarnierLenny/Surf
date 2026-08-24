import * as Haptics from 'expo-haptics';
import { useEffect, useMemo, useState } from 'react';
import {
  Pressable,
  ScrollView,
  StyleSheet,
  Text,
  TextInput,
  View,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Easing, withTiming, type SharedValue } from 'react-native-reanimated';
import { CloseOrb } from './CloseOrb';
import { SwellHeatmap } from './SwellHeatmap';
import { useWaveStore, type WaveEntry } from '../store/useWaveStore';
import { ocean, URGE_TYPES, type UrgeType } from '../theme/ocean';

type Props = {
  depth: SharedValue<number>;
  onClose: () => void;
};

// The journal: a shallow dive through your history, layered over the living
// sea. The big numbers first, then the month of swells, then every wave
// grouped by day. Tap a wave to open it: full details, plus a note you can
// leave after the fact. Everything stays on the one shared ocean.
const JOURNAL_DEPTH = 0.42;

const GLASS = 'rgba(15,44,64,0.72)';
const GLASS_LINE = 'rgba(27,71,97,0.8)';

function urgeLabel(key: string) {
  return URGE_TYPES.find((u) => u.key === key)?.label ?? key;
}

function timeOf(ts: number) {
  return new Date(ts).toLocaleTimeString('en-US', { hour: 'numeric', minute: '2-digit' });
}

function dayKey(ts: number) {
  const d = new Date(ts);
  return `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
}

function dayLabel(ts: number) {
  const d = new Date(ts);
  const now = new Date();
  const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
  const that = new Date(d.getFullYear(), d.getMonth(), d.getDate());
  const diff = Math.round((today.getTime() - that.getTime()) / 86400000);
  if (diff === 0) return 'Today';
  if (diff === 1) return 'Yesterday';
  return d.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric' });
}

export function JournalFlow({ depth, onClose }: Props) {
  const insets = useSafeAreaInsets();
  const entries = useWaveStore((s) => s.entries);
  const setEntryNote = useWaveStore((s) => s.setEntryNote);
  const seedDemo = useWaveStore((s) => s.seedDemo);
  const clear = useWaveStore((s) => s.clear);

  const [filter, setFilter] = useState<UrgeType | 'all'>('all');
  const [openId, setOpenId] = useState<string | null>(null);
  const [draft, setDraft] = useState('');

  // Entry: sink from the surface down to the memory zone.
  useEffect(() => {
    depth.value = withTiming(JOURNAL_DEPTH, { duration: 1400, easing: Easing.inOut(Easing.cubic) });
  }, [depth]);

  // The urges that actually appear in the history, for the filter chips.
  const presentUrges = useMemo(() => {
    const seen = new Set(entries.map((e) => e.urgeType));
    return URGE_TYPES.filter((u) => seen.has(u.key)).map((u) => u.key);
  }, [entries]);

  const filtered = useMemo(
    () => (filter === 'all' ? entries : entries.filter((e) => e.urgeType === filter)),
    [entries, filter],
  );

  // Hero numbers, over the filtered view so the filters tell their own story.
  const stats = useMemo(() => {
    const total = filtered.length;
    const surfed = filtered.filter((e) => e.outcome === 'surfed').length;
    const drops = filtered.map((e) => e.intensityBefore - e.intensityAfter);
    const avgDrop = total ? drops.reduce((a, b) => a + b, 0) / total : 0;
    return {
      total,
      surfedPct: total ? Math.round((surfed / total) * 100) : 0,
      avgDrop: Math.round(avgDrop * 10) / 10,
    };
  }, [filtered]);

  // Grouped by calendar day, newest first (entries already are).
  const groups = useMemo(() => {
    const out: { key: string; label: string; items: WaveEntry[] }[] = [];
    filtered.forEach((e) => {
      const key = dayKey(e.timestamp);
      const last = out[out.length - 1];
      if (last && last.key === key) last.items.push(e);
      else out.push({ key, label: dayLabel(e.timestamp), items: [e] });
    });
    return out;
  }, [filtered]);

  const toggleEntry = (e: WaveEntry) => {
    Haptics.selectionAsync();
    if (openId === e.id) {
      setOpenId(null);
    } else {
      setOpenId(e.id);
      setDraft(e.note ?? '');
    }
  };

  const saveNote = (id: string) => {
    setEntryNote(id, draft);
  };

  const pickFilter = (f: UrgeType | 'all') => {
    Haptics.selectionAsync();
    setFilter(f);
    setOpenId(null);
  };

  return (
    <View style={styles.root}>
      <ScrollView
        style={styles.scroll}
        contentContainerStyle={[
          styles.content,
          { paddingTop: insets.top + 64, paddingBottom: insets.bottom + 48 },
        ]}
        showsVerticalScrollIndicator={false}
      >
        <Text style={[styles.h1, styles.shadow]}>Your waves</Text>

        {__DEV__ && (
          <View style={styles.devRow}>
            <Pressable onPress={() => seedDemo()} hitSlop={8}>
              <Text style={styles.devLink}>seed</Text>
            </Pressable>
            <Pressable onPress={() => clear()} hitSlop={8}>
              <Text style={styles.devLink}>clear</Text>
            </Pressable>
          </View>
        )}

        {entries.length === 0 ? (
          <Text style={[styles.empty, styles.shadow]}>
            No waves yet. The first one you ride shows up here.
          </Text>
        ) : (
          <>
            {/* the big numbers */}
            <View style={styles.heroRow}>
              <Hero value={`${stats.total}`} label={stats.total === 1 ? 'wave' : 'waves'} />
              <Hero value={`${stats.surfedPct}%`} label="surfed" />
              <Hero value={stats.avgDrop > 0 ? `−${stats.avgDrop}` : `${stats.avgDrop}`} label="avg. intensity" />
            </View>

            {/* filter chips, only when there is something to filter */}
            {presentUrges.length > 1 && (
              <ScrollView
                horizontal
                showsHorizontalScrollIndicator={false}
                style={styles.filters}
                contentContainerStyle={styles.filtersRow}
              >
                <Chip label="All" on={filter === 'all'} onPress={() => pickFilter('all')} />
                {presentUrges.map((u) => (
                  <Chip key={u} label={urgeLabel(u)} on={filter === u} onPress={() => pickFilter(u)} />
                ))}
              </ScrollView>
            )}

            <View style={styles.heatmapWrap}>
              <SwellHeatmap entries={filtered} />
            </View>

            {/* every wave, day by day */}
            {groups.map((g) => (
              <View key={g.key} style={styles.group}>
                <Text style={[styles.groupLabel, styles.shadow]}>{g.label}</Text>
                <View style={styles.card}>
                  {g.items.map((e, i) => {
                    const open = openId === e.id;
                    const dropped = e.intensityBefore - e.intensityAfter;
                    return (
                      <View key={e.id}>
                        <Pressable
                          onPress={() => toggleEntry(e)}
                          style={[styles.rowItem, i > 0 && styles.rowDivider]}
                        >
                          <View
                            style={[
                              styles.crest,
                              { backgroundColor: e.outcome === 'surfed' ? ocean.crest : 'rgba(143,176,198,0.35)' },
                            ]}
                          />
                          <View style={{ flex: 1 }}>
                            <Text style={styles.rowTitle}>{urgeLabel(e.urgeType)}</Text>
                            <Text style={styles.rowSub}>{timeOf(e.timestamp)}</Text>
                          </View>
                          <Text style={styles.delta}>
                            {e.intensityBefore} → {e.intensityAfter}
                            {dropped > 0 ? `  (−${dropped})` : ''}
                          </Text>
                        </Pressable>

                        {open && (
                          <View style={styles.detail}>
                            <View style={styles.detailRow}>
                              <Detail label="Rode" value={`${e.secondsRode}s`} />
                              <Detail label="Came in at" value={`${e.intensityBefore}`} />
                              <Detail label="Left at" value={`${e.intensityAfter}`} />
                              <Detail
                                label="Outcome"
                                value={e.outcome === 'surfed' ? 'Surfed' : 'Wiped'}
                                tint={e.outcome === 'surfed' ? ocean.crest : ocean.textDim}
                              />
                            </View>
                            <TextInput
                              style={styles.note}
                              placeholder="Leave yourself a note about this one…"
                              placeholderTextColor={ocean.textFaint}
                              value={draft}
                              onChangeText={setDraft}
                              onEndEditing={() => saveNote(e.id)}
                              multiline
                            />
                          </View>
                        )}
                      </View>
                    );
                  })}
                </View>
              </View>
            ))}
          </>
        )}
      </ScrollView>

      {/* close, floating over everything */}
      <CloseOrb onPress={onClose} style={[styles.close, { top: insets.top + 12 }]} />
    </View>
  );
}

function Hero({ value, label }: { value: string; label: string }) {
  return (
    <View style={styles.hero}>
      {/* one line always: "100%" or a 3-digit count shrinks instead of wrapping */}
      <Text style={[styles.heroValue, styles.shadow]} numberOfLines={1} adjustsFontSizeToFit>
        {value}
      </Text>
      <Text style={[styles.heroLabel, styles.shadow]}>{label}</Text>
    </View>
  );
}

function Chip({ label, on, onPress }: { label: string; on: boolean; onPress: () => void }) {
  return (
    <Pressable onPress={onPress} style={[styles.chip, on && styles.chipOn]}>
      <Text style={[styles.chipText, on && styles.chipTextOn]}>{label}</Text>
    </Pressable>
  );
}

function Detail({ label, value, tint }: { label: string; value: string; tint?: string }) {
  return (
    <View style={styles.detailCell}>
      <Text style={styles.detailLabel}>{label}</Text>
      <Text style={[styles.detailValue, tint ? { color: tint } : null]}>{value}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  root: { flex: 1 },
  scroll: { flex: 1 },
  content: { paddingHorizontal: 24 },
  shadow: { textShadowColor: 'rgba(0,0,0,0.45)', textShadowRadius: 12, textShadowOffset: { width: 0, height: 1 } },
  h1: { color: ocean.text, fontSize: 36, fontWeight: '800', letterSpacing: -0.5 },
  devRow: { flexDirection: 'row', gap: 16, marginTop: 10 },
  devLink: { color: ocean.urge, fontSize: 12, fontWeight: '700' },
  empty: { color: '#cfe3ee', fontSize: 18, lineHeight: 26, marginTop: 28 },
  heroRow: { flexDirection: 'row', marginTop: 24, gap: 12 },
  hero: { flex: 1 },
  heroValue: { color: ocean.text, fontSize: 40, fontWeight: '800', letterSpacing: -1, fontVariant: ['tabular-nums'] },
  heroLabel: { color: '#9fc3d4', fontSize: 13, fontWeight: '700', marginTop: 2 },
  filters: { marginTop: 24, marginHorizontal: -24 },
  filtersRow: { paddingHorizontal: 24, gap: 8 },
  chip: {
    paddingHorizontal: 14,
    height: 36,
    borderRadius: 999,
    borderWidth: 1,
    borderColor: GLASS_LINE,
    backgroundColor: GLASS,
    alignItems: 'center',
    justifyContent: 'center',
  },
  chipOn: { borderColor: ocean.crest, backgroundColor: 'rgba(90,209,230,0.18)' },
  chipText: { color: ocean.textDim, fontSize: 14, fontWeight: '700' },
  chipTextOn: { color: ocean.crest },
  heatmapWrap: { marginTop: 18 },
  group: { marginTop: 26 },
  groupLabel: { color: '#9fc3d4', fontSize: 13, fontWeight: '800', letterSpacing: 0.6, textTransform: 'uppercase', marginBottom: 10 },
  card: {
    backgroundColor: GLASS,
    borderRadius: 20,
    borderWidth: 1,
    borderColor: GLASS_LINE,
    overflow: 'hidden',
  },
  rowItem: { flexDirection: 'row', alignItems: 'center', gap: 14, paddingVertical: 15, paddingHorizontal: 16 },
  rowDivider: { borderTopWidth: 1, borderTopColor: 'rgba(27,71,97,0.5)' },
  crest: { width: 5, height: 38, borderRadius: 3 },
  rowTitle: { color: ocean.text, fontSize: 17, fontWeight: '700' },
  rowSub: { color: ocean.textFaint, fontSize: 13, fontWeight: '600', marginTop: 2 },
  delta: { color: ocean.textDim, fontSize: 15, fontWeight: '700', fontVariant: ['tabular-nums'] },
  detail: { paddingHorizontal: 16, paddingBottom: 16, gap: 12 },
  detailRow: { flexDirection: 'row', gap: 10 },
  detailCell: { flex: 1 },
  detailLabel: { color: ocean.textFaint, fontSize: 11, fontWeight: '700', textTransform: 'uppercase', letterSpacing: 0.4 },
  detailValue: { color: ocean.text, fontSize: 16, fontWeight: '700', marginTop: 3 },
  note: {
    minHeight: 64,
    borderRadius: 14,
    borderWidth: 1,
    borderColor: GLASS_LINE,
    backgroundColor: 'rgba(6,22,32,0.5)',
    color: ocean.text,
    fontSize: 15,
    lineHeight: 21,
    padding: 12,
    textAlignVertical: 'top',
  },
  close: { position: 'absolute', right: 24 },
});
