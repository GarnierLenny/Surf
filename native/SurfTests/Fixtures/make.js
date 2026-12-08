// Writes two AsyncStorage folders exactly as Surf 1.0 leaves them on a phone:
// zustand persist -> JSON.stringify({state, version: 0}) under "surf-store-v1";
// RNCAsyncStorage keeps values up to 1,024 chars inline in manifest.json, larger
// ones in a file named md5(key) with null in the manifest. Run: node make.js
const fs = require('fs');
const crypto = require('crypto');
const KEY = 'surf-store-v1';

function state(o) {
  // Same key order as 1.0's partialize.
  return {
    entries: o.entries, lastUrge: o.lastUrge, hasOnboarded: o.hasOnboarded, guardIntroSeen: o.guardIntroSeen,
    activeThemeId: 'night-sea', isSupporter: false, soundEnabled: o.soundEnabled,
    breathInSec: o.breathInSec, breathOutSec: o.breathOutSec, selectedUrges: o.selectedUrges, reasons: o.reasons,
    whyText: o.whyText, urgeTiming: o.urgeTiming, futureNotes: o.futureNotes,
  };
}

function write(dir, value) {
  const inline = value.length <= 1024;
  const manifest = { 'some-other-key': 'x', [KEY]: inline ? value : null };
  fs.writeFileSync(`${dir}/RCTAsyncLocalStorage_V1/manifest.json`, JSON.stringify(manifest));
  if (!inline) {
    const name = crypto.createHash('md5').update(KEY).digest('hex');
    fs.writeFileSync(`${dir}/RCTAsyncLocalStorage_V1/${name}`, value);
  }
  return inline;
}

// A new user: one wave, short answers. Small enough to sit inline.
const small = JSON.stringify({
  state: state({
    entries: [{ urgeType: 'vape', intensityBefore: 7, intensityAfter: 3, outcome: 'surfed', secondsRode: 90,
                id: '1755430000000-4242', timestamp: 1755430000000 }],
    lastUrge: 'vape', hasOnboarded: true, guardIntroSeen: false, soundEnabled: true,
    breathInSec: 4, breathOutSec: 6, selectedUrges: ['vape'], reasons: [], whyText: '',
    urgeTiming: { vape: ['evening'] }, futureNotes: [],
  }),
  version: 0,
});

// A regular: 30 waves (newest first), notes, answers, a custom pace, sound off.
const urges = ['scroll', 'smoke', 'vape', 'drink', 'snack', 'shop', 'porn', 'weed', 'gamble', 'custom'];
const entries = Array.from({ length: 30 }, (_, i) => {
  const before = 4 + (i % 7);
  const after = i % 9 === 4 ? before + 1 : Math.max(0, before - (i % 5));
  const e = { urgeType: urges[i % urges.length], intensityBefore: before, intensityAfter: after,
              outcome: after <= before ? 'surfed' : 'wiped', secondsRode: i % 4 === 0 ? 37 : 90,
              id: `${1765000000000 - i * 86400000}-${100 + i}`, timestamp: 1765000000000 - i * 86400000 - i * 3600000 };
  if (i === 2) e.note = 'Café, après le déjeuner. Ça passe 🌊';
  return e;
});
const big = JSON.stringify({
  state: state({
    entries, lastUrge: 'scroll', hasOnboarded: true, guardIntroSeen: true, soundEnabled: false,
    breathInSec: 5, breathOutSec: 7, selectedUrges: ['scroll', 'vape', 'custom'],
    reasons: ['Sleep better', 'Be present'], whyText: 'To be “here” for the people I love',
    urgeTiming: { scroll: ['late', 'evening'], vape: ['allday'], custom: [] },
    futureNotes: [{ id: '1755000000000-1', timestamp: 1755000000000, text: 'You’ve got this. Remember why you started.', origin: 'calm' }],
  }),
  version: 0,
});

console.log('inline:', write('inline', small), small.length, '· file:', !write('file', big), big.length);
