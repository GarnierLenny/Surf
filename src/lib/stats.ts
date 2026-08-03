import type { WaveEntry } from '../store/useWaveStore';

function dayKey(ts: number) {
  const d = new Date(ts);
  return `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
}

export function computeStats(entries: WaveEntry[]) {
  const total = entries.length;
  const surfed = entries.filter((e) => e.outcome === 'surfed').length;
  const avgDrop = total
    ? entries.reduce((s, e) => s + (e.intensityBefore - e.intensityAfter), 0) / total
    : 0;
  const minutes = Math.round(entries.reduce((s, e) => s + e.secondsRode, 0) / 60);
  return { total, surfed, avgDrop, minutes };
}

// Days in a row, up to today, where you showed up (rode at least one wave). If
// today has no wave yet, the streak still counts from yesterday: it never scolds
// you mid-day for not having surfed yet.
export function dayStreak(entries: WaveEntry[]): number {
  if (entries.length === 0) return 0;
  const days = new Set(entries.map((e) => dayKey(e.timestamp)));
  const d = new Date();
  d.setHours(0, 0, 0, 0);
  const key = () => `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
  if (!days.has(key())) d.setDate(d.getDate() - 1);
  let streak = 0;
  while (days.has(key())) {
    streak++;
    d.setDate(d.getDate() - 1);
  }
  return streak;
}

const WEEK_MS = 7 * 86400000;

// Waves ridden per week, oldest week first, for the last `weeks` weeks.
export function weeklyCounts(entries: WaveEntry[], weeks = 8): number[] {
  const now = Date.now();
  const out = new Array(weeks).fill(0) as number[];
  entries.forEach((e) => {
    const w = Math.floor((now - e.timestamp) / WEEK_MS);
    if (w >= 0 && w < weeks) out[weeks - 1 - w] += 1;
  });
  return out;
}

// Average intensity drop (before - after) per week, oldest first. The progress
// signal: is the pull getting easier to ride out over time.
export function weeklyAvgDrop(entries: WaveEntry[], weeks = 8): number[] {
  const now = Date.now();
  const sum = new Array(weeks).fill(0) as number[];
  const count = new Array(weeks).fill(0) as number[];
  entries.forEach((e) => {
    const w = Math.floor((now - e.timestamp) / WEEK_MS);
    if (w >= 0 && w < weeks) {
      const idx = weeks - 1 - w;
      sum[idx] += e.intensityBefore - e.intensityAfter;
      count[idx] += 1;
    }
  });
  return sum.map((s, i) => (count[i] ? s / count[i] : 0));
}

export function hardestHourLabel(entries: WaveEntry[]): string | null {
  if (entries.length < 3) return null;
  const buckets = new Array(24).fill(0) as number[];
  entries.forEach((e) => (buckets[new Date(e.timestamp).getHours()] += 1));
  const max = Math.max(...buckets);
  if (max === 0) return null;
  const hour = buckets.indexOf(max);
  const period = hour < 12 ? 'am' : 'pm';
  const twelve = hour % 12 === 0 ? 12 : hour % 12;
  return `${twelve}${period}`;
}
