// Cosmetics catalog. Everything a Supporter can unlock lives here as data, with
// a single `tier` flag per item. Nothing here is help: the core app is identical
// on every theme. The free / supporter boundary is decided last, by editing
// `tier`, and gated in ONE place via isUnlocked().

export type WaveTheme = {
  id: string;
  name: string;
  tier: 'free' | 'supporter';
  waveTop: string;
  waveBottom: string;
  crest: string;
  calm: string;
};

export const WAVE_THEMES: WaveTheme[] = [
  // The default is free and deliberately gorgeous: free users never feel short-changed.
  { id: 'night-sea', name: 'Night Sea', tier: 'free', waveTop: '#2f8fa8', waveBottom: '#0e3c52', crest: '#5ad1e6', calm: '#2a9d8f' },
  { id: 'dawn', name: 'Dawn', tier: 'supporter', waveTop: '#e8956b', waveBottom: '#4a2f4e', crest: '#ffd9a0', calm: '#e0745a' },
  { id: 'aurora', name: 'Aurora', tier: 'supporter', waveTop: '#3fbc82', waveBottom: '#12304a', crest: '#8ffce0', calm: '#37b277' },
  { id: 'midnight-bloom', name: 'Midnight Bloom', tier: 'supporter', waveTop: '#4a3f86', waveBottom: '#0a1226', crest: '#b98af0', calm: '#6a5acd' },
  { id: 'storm', name: 'Storm', tier: 'supporter', waveTop: '#4a5a66', waveBottom: '#141e26', crest: '#9fb4c2', calm: '#5a7080' },
];

export function themeById(id: string): WaveTheme {
  return WAVE_THEMES.find((t) => t.id === id) ?? WAVE_THEMES[0];
}

// The single gate. In dev, everything is unlocked so the whole catalog is testable
// before any RevenueCat wiring exists and before the free/supporter split is set.
export function isThemeUnlocked(theme: WaveTheme, isSupporter: boolean): boolean {
  if (__DEV__) return true;
  return theme.tier === 'free' || isSupporter;
}
