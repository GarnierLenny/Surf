import AsyncStorage from '@react-native-async-storage/async-storage';
import { create } from 'zustand';
import { createJSONStorage, persist } from 'zustand/middleware';
import type { UrgeType } from '../theme/ocean';

export type Outcome = 'surfed' | 'wiped';

export interface WaveEntry {
  id: string;
  timestamp: number;
  urgeType: UrgeType;
  intensityBefore: number;
  intensityAfter: number;
  outcome: Outcome;
  secondsRode: number;
}

interface WaveState {
  entries: WaveEntry[];
  lastUrge: UrgeType;
  hasOnboarded: boolean;
  addEntry: (e: Omit<WaveEntry, 'id' | 'timestamp'>) => WaveEntry;
  setLastUrge: (u: UrgeType) => void;
  setOnboarded: (v: boolean) => void;
  clear: () => void;
}

export const useWaveStore = create<WaveState>()(
  persist(
    (set) => ({
      entries: [],
      lastUrge: 'scroll',
      hasOnboarded: false,
      addEntry: (e) => {
        const entry: WaveEntry = {
          ...e,
          id: `${Date.now()}-${Math.round(Math.random() * 1e6)}`,
          timestamp: Date.now(),
        };
        set((s) => ({ entries: [entry, ...s.entries], lastUrge: e.urgeType }));
        return entry;
      },
      setLastUrge: (u) => set({ lastUrge: u }),
      setOnboarded: (v) => set({ hasOnboarded: v }),
      clear: () => set({ entries: [] }),
    }),
    {
      name: 'surf-store-v1',
      storage: createJSONStorage(() => AsyncStorage),
      partialize: (s) => ({
        entries: s.entries,
        lastUrge: s.lastUrge,
        hasOnboarded: s.hasOnboarded,
      }),
    },
  ),
);

// Surfed = you felt the urge and let it pass. Falling intensity is the signal,
// but the user always gets the final say on the reveal screen.
export function inferOutcome(before: number, after: number): Outcome {
  return after <= before ? 'surfed' : 'wiped';
}
