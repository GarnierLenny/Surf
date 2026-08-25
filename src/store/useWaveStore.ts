import AsyncStorage from '@react-native-async-storage/async-storage';
import { create } from 'zustand';
import { createJSONStorage, persist } from 'zustand/middleware';
import type { UrgeType } from '../theme/ocean';

export type Outcome = 'surfed' | 'wiped';

// When an urge tends to hit hardest, used later to time gentle check-ins.
export type TimeBucket = 'morning' | 'midday' | 'evening' | 'late' | 'allday';

export interface WaveEntry {
  id: string;
  timestamp: number;
  urgeType: UrgeType;
  intensityBefore: number;
  intensityAfter: number;
  outcome: Outcome;
  secondsRode: number;
  // Optional afterthought, written from the journal's entry detail.
  note?: string;
}

// A message the user leaves for the moment an urge peaks. `calm` notes are
// written in a settled state (onboarding, later editable) and resurface at the
// crest of a hard wave; `crisis` notes are captured mid-urge as ammo for next time.
export interface FutureNote {
  id: string;
  timestamp: number;
  text: string;
  origin: 'calm' | 'crisis';
}

interface WaveState {
  entries: WaveEntry[];
  lastUrge: UrgeType;
  hasOnboarded: boolean;
  // Whether the one-time interception ("The Guard") intro has been surfaced.
  guardIntroSeen: boolean;
  // Cosmetics: which wave theme is active, and whether the user is a Supporter
  // (set from the RevenueCat entitlement once purchases are wired).
  activeThemeId: string;
  isSupporter: boolean;
  // Ocean ambience on/off. On by default; always follows the mute switch too.
  soundEnabled: boolean;
  // Breathing pace for the ride, in seconds. Free for everyone: pacing the
  // breath is part of the help, never a paid extra.
  breathInSec: number;
  breathOutSec: number;
  // Onboarding answers (all optional to fill; onboarding is skippable).
  selectedUrges: UrgeType[];
  reasons: string[];
  whyText: string;
  urgeTiming: Partial<Record<UrgeType, TimeBucket[]>>;
  futureNotes: FutureNote[];
  _hasHydrated: boolean;

  addEntry: (e: Omit<WaveEntry, 'id' | 'timestamp'>) => WaveEntry;
  setEntryNote: (id: string, note: string) => void;
  setLastUrge: (u: UrgeType) => void;
  setOnboarded: (v: boolean) => void;
  setGuardIntroSeen: (v: boolean) => void;
  setActiveTheme: (id: string) => void;
  setSupporter: (v: boolean) => void;
  setSoundEnabled: (v: boolean) => void;
  setBreathPace: (inSec: number, outSec: number) => void;
  toggleUrge: (u: UrgeType) => void;
  toggleReason: (r: string) => void;
  setWhyText: (t: string) => void;
  toggleUrgeTime: (u: UrgeType, b: TimeBucket) => void;
  addFutureNote: (text: string, origin: FutureNote['origin']) => void;
  removeFutureNote: (id: string) => void;
  setHydrated: (v: boolean) => void;
  seedDemo: () => void;
  clear: () => void;
}

function makeId() {
  return `${Date.now()}-${Math.round(Math.random() * 1e6)}`;
}

export const useWaveStore = create<WaveState>()(
  persist(
    (set) => ({
      entries: [],
      lastUrge: 'scroll',
      hasOnboarded: false,
      guardIntroSeen: false,
      activeThemeId: 'night-sea',
      isSupporter: false,
      soundEnabled: true,
      breathInSec: 4,
      breathOutSec: 6,
      selectedUrges: [],
      reasons: [],
      whyText: '',
      urgeTiming: {},
      futureNotes: [],
      _hasHydrated: false,

      addEntry: (e) => {
        const entry: WaveEntry = {
          ...e,
          id: makeId(),
          timestamp: Date.now(),
        };
        set((s) => ({ entries: [entry, ...s.entries], lastUrge: e.urgeType }));
        return entry;
      },
      setEntryNote: (id, note) =>
        set((s) => ({
          entries: s.entries.map((e) =>
            e.id === id ? { ...e, note: note.trim() || undefined } : e,
          ),
        })),
      setLastUrge: (u) => set({ lastUrge: u }),
      setOnboarded: (v) => set({ hasOnboarded: v }),
      setGuardIntroSeen: (v) => set({ guardIntroSeen: v }),
      setActiveTheme: (id) => set({ activeThemeId: id }),
      setSupporter: (v) => set({ isSupporter: v }),
      setSoundEnabled: (v) => set({ soundEnabled: v }),
      setBreathPace: (inSec, outSec) => set({ breathInSec: inSec, breathOutSec: outSec }),
      toggleUrge: (u) =>
        set((s) => ({
          selectedUrges: s.selectedUrges.includes(u)
            ? s.selectedUrges.filter((x) => x !== u)
            : [...s.selectedUrges, u],
        })),
      toggleReason: (r) =>
        set((s) => ({
          reasons: s.reasons.includes(r)
            ? s.reasons.filter((x) => x !== r)
            : [...s.reasons, r],
        })),
      setWhyText: (t) => set({ whyText: t }),
      // Multi-select time slots per urge. "All day" is exclusive: it clears the
      // specific slots, and picking a specific slot clears "All day".
      toggleUrgeTime: (u, b) =>
        set((s) => {
          // Guard against stale single-value data from before this was a list.
          const existing = s.urgeTiming[u];
          const cur = Array.isArray(existing) ? existing : [];
          let next: TimeBucket[];
          if (b === 'allday') {
            next = cur.includes('allday') ? [] : ['allday'];
          } else {
            const base = cur.filter((x) => x !== 'allday');
            next = base.includes(b) ? base.filter((x) => x !== b) : [...base, b];
          }
          return { urgeTiming: { ...s.urgeTiming, [u]: next } };
        }),
      addFutureNote: (text, origin) =>
        set((s) => ({
          futureNotes: [
            { id: makeId(), timestamp: Date.now(), text: text.trim(), origin },
            ...s.futureNotes,
          ],
        })),
      removeFutureNote: (id) =>
        set((s) => ({ futureNotes: s.futureNotes.filter((n) => n.id !== id) })),
      setHydrated: (v) => set({ _hasHydrated: v }),
      // Dev only: fill the journal with plausible waves so the dashboard can be
      // judged full. Wired behind a __DEV__ button, never shipped.
      seedDemo: () =>
        set((s) => {
          const urges: UrgeType[] = ['scroll', 'smoke', 'vape', 'drink', 'snack', 'shop', 'porn', 'weed', 'gamble'];
          const DAY = 86400000;
          const now = Date.now();
          const gen: WaveEntry[] = [];
          for (let i = 0; i < 48; i++) {
            const daysAgo = Math.floor(Math.random() * 35);
            const ts = now - daysAgo * DAY - Math.floor(Math.random() * 20) * 3600000;
            const before = 5 + Math.floor(Math.random() * 6);
            const drop = Math.floor(Math.random() * 6);
            const after = Math.max(0, before - drop + (Math.random() < 0.18 ? 2 : 0));
            gen.push({
              id: `seed-${i}-${Math.round(Math.random() * 1e6)}`,
              timestamp: ts,
              urgeType: urges[Math.floor(Math.random() * urges.length)],
              intensityBefore: before,
              intensityAfter: after,
              outcome: after <= before ? 'surfed' : 'wiped',
              secondsRode: 60 + Math.floor(Math.random() * 40),
            });
          }
          return { entries: [...gen, ...s.entries].sort((a, b) => b.timestamp - a.timestamp) };
        }),
      clear: () => set({ entries: [] }),
    }),
    {
      name: 'surf-store-v1',
      storage: createJSONStorage(() => AsyncStorage),
      partialize: (s) => ({
        entries: s.entries,
        lastUrge: s.lastUrge,
        hasOnboarded: s.hasOnboarded,
        guardIntroSeen: s.guardIntroSeen,
        activeThemeId: s.activeThemeId,
        isSupporter: s.isSupporter,
        soundEnabled: s.soundEnabled,
        breathInSec: s.breathInSec,
        breathOutSec: s.breathOutSec,
        selectedUrges: s.selectedUrges,
        reasons: s.reasons,
        whyText: s.whyText,
        urgeTiming: s.urgeTiming,
        futureNotes: s.futureNotes,
      }),
      onRehydrateStorage: () => (state) => {
        state?.setHydrated(true);
      },
    },
  ),
);

// Surfed = you felt the urge and let it pass. Falling intensity is the signal,
// but the user always gets the final say on the reveal screen.
export function inferOutcome(before: number, after: number): Outcome {
  return after <= before ? 'surfed' : 'wiped';
}
