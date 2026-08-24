import * as Haptics from 'expo-haptics';
import { ChevronLeft, ChevronRight } from 'lucide-react-native';
import { useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import type { WaveEntry } from '../store/useWaveStore';
import { ocean } from '../theme/ocean';

type Props = { entries: WaveEntry[] };
type DayInfo = { count: number; surfed: number };

const WEEKDAYS = ['S', 'M', 'T', 'W', 'T', 'F', 'S'];

// A month calendar where each day is your sea that day: teal crests for waves you
// surfed (brighter the more you rode), a soft grey for a day you gave in but still
// showed up, calm empty water otherwise. A blank day is never a red mark of shame.
export function SwellHeatmap({ entries }: Props) {
  const [offset, setOffset] = useState(0); // months back from the current one

  const now = new Date();
  const view = new Date(now.getFullYear(), now.getMonth() + offset, 1);
  const year = view.getFullYear();
  const month = view.getMonth();
  const daysInMonth = new Date(year, month + 1, 0).getDate();
  const firstWeekday = new Date(year, month, 1).getDay();
  const atCurrentMonth = offset === 0;

  const byDay: Record<number, DayInfo> = {};
  entries.forEach((e) => {
    const d = new Date(e.timestamp);
    if (d.getFullYear() === year && d.getMonth() === month) {
      const day = d.getDate();
      const info = byDay[day] ?? { count: 0, surfed: 0 };
      info.count += 1;
      if (e.outcome === 'surfed') info.surfed += 1;
      byDay[day] = info;
    }
  });

  const isToday = (day: number) =>
    atCurrentMonth && day === now.getDate();

  const cells: (number | null)[] = [
    ...Array.from({ length: firstWeekday }, () => null),
    ...Array.from({ length: daysInMonth }, (_, i) => i + 1),
  ];

  const step = (delta: number) => {
    Haptics.selectionAsync();
    setOffset((o) => Math.min(0, o + delta));
  };

  const monthLabel = view.toLocaleDateString('en-US', { month: 'long', year: 'numeric' });

  return (
    <View style={styles.card}>
      <View style={styles.nav}>
        <Pressable onPress={() => step(-1)} hitSlop={10}>
          <ChevronLeft color={ocean.textDim} size={20} strokeWidth={2.4} />
        </Pressable>
        <Text style={styles.month}>{monthLabel}</Text>
        <Pressable onPress={() => step(1)} hitSlop={10} disabled={atCurrentMonth}>
          <ChevronRight color={atCurrentMonth ? ocean.textFaint : ocean.textDim} size={20} strokeWidth={2.4} />
        </Pressable>
      </View>

      <View style={styles.weekRow}>
        {WEEKDAYS.map((w, i) => (
          <Text key={i} style={styles.weekLabel}>
            {w}
          </Text>
        ))}
      </View>

      <View style={styles.grid}>
        {cells.map((day, i) => {
          if (day === null) return <View key={`b-${i}`} style={styles.cell} />;
          const info = byDay[day];
          const fill = fillFor(info);
          return (
            <View key={day} style={styles.cell}>
              <View style={[styles.tileInner, fill.box, isToday(day) && styles.today]}>
                <Text style={[styles.dayNum, { color: fill.text }]}>{day}</Text>
              </View>
            </View>
          );
        })}
      </View>

      <View style={styles.legend}>
        <LegendDot color="rgba(90,209,230,0.85)" label="surfed" />
        <LegendDot color="rgba(143,176,198,0.22)" label="gave in" />
        <LegendDot color="transparent" label="calm" bordered />
      </View>
    </View>
  );
}

function fillFor(info: DayInfo | undefined) {
  if (!info) return { box: styles.empty, text: ocean.textFaint };
  if (info.surfed > 0) {
    const a = Math.min(1, 0.4 + info.surfed * 0.25);
    return { box: { backgroundColor: `rgba(90,209,230,${a})` }, text: ocean.bgDeep };
  }
  return { box: { backgroundColor: 'rgba(143,176,198,0.22)' }, text: ocean.textDim };
}

function LegendDot({ color, label, bordered }: { color: string; label: string; bordered?: boolean }) {
  return (
    <View style={styles.legendItem}>
      <View
        style={[
          styles.legendDot,
          { backgroundColor: color },
          bordered && { borderWidth: 1, borderColor: ocean.surfaceLine },
        ]}
      />
      <Text style={styles.legendLabel}>{label}</Text>
    </View>
  );
}

const styles = StyleSheet.create({
  card: {
    // Translucent glass: the living sea stays visible through the calendar.
    backgroundColor: 'rgba(15,44,64,0.72)',
    borderRadius: 20,
    borderWidth: 1,
    borderColor: 'rgba(27,71,97,0.8)',
    padding: 16,
  },
  nav: { flexDirection: 'row', alignItems: 'center', justifyContent: 'space-between', marginBottom: 14 },
  navArrow: { color: ocean.textDim, fontSize: 20, fontWeight: '700' },
  navArrowOff: { color: ocean.textFaint, opacity: 0.4 },
  month: { color: ocean.text, fontSize: 17, fontWeight: '800', letterSpacing: -0.3 },
  weekRow: { flexDirection: 'row', marginBottom: 6 },
  weekLabel: {
    width: `${100 / 7}%`,
    textAlign: 'center',
    color: ocean.textFaint,
    fontSize: 12,
    fontWeight: '700',
  },
  grid: { flexDirection: 'row', flexWrap: 'wrap' },
  cell: { width: `${100 / 7}%`, aspectRatio: 1, padding: 3 },
  tileInner: { flex: 1, borderRadius: 8, alignItems: 'center', justifyContent: 'center' },
  empty: { backgroundColor: 'transparent', borderWidth: 1, borderColor: ocean.surface },
  today: { borderWidth: 2, borderColor: ocean.crest },
  dayNum: { fontSize: 12, fontWeight: '700', fontVariant: ['tabular-nums'] },
  legend: { flexDirection: 'row', gap: 16, marginTop: 14, justifyContent: 'center' },
  legendItem: { flexDirection: 'row', alignItems: 'center', gap: 6 },
  legendDot: { width: 12, height: 12, borderRadius: 4 },
  legendLabel: { color: ocean.textFaint, fontSize: 12, fontWeight: '600' },
});
