// Surf's visual identity: a calm night sea. Warm coral only ever marks "the urge".
export const ocean = {
  bg: '#061620',
  bgDeep: '#03101a',
  surface: '#0f2c40',
  surfaceLine: '#1b4761',
  text: '#eaf4fb',
  textDim: '#8fb0c6',
  textFaint: '#4d6b7e',
  waveTop: '#2f8fa8',
  waveBottom: '#0e3c52',
  crest: '#5ad1e6',
  calm: '#2a9d8f',
  urge: '#e8615a',
  urgeSoft: 'rgba(232,97,90,0.16)',
} as const;

export const URGE_TYPES = [
  { key: 'scroll', label: 'Scroll' },
  { key: 'smoke', label: 'Smoke' },
  { key: 'vape', label: 'Vape' },
  { key: 'drink', label: 'Drink' },
  { key: 'snack', label: 'Snack' },
  { key: 'shop', label: 'Shop' },
  { key: 'porn', label: 'Porn' },
  { key: 'weed', label: 'Weed' },
  { key: 'gamble', label: 'Bet' },
  { key: 'custom', label: 'Other' },
] as const;

export type UrgeType = (typeof URGE_TYPES)[number]['key'];
