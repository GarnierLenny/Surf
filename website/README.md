# surfurge.com

The Surf landing page. Fully static, self-contained: one `index.html` plus `assets/` (app icon, OG image, the app's real audio loops). No build step.

- Local preview: `npm run site` from the repo root, then open http://localhost:8777
- Deploy: upload this folder to Cloudflare Pages / Netlify (output dir = `website/`), point `surfurge.com` at it.
- Debug: `index.html?fix=N` freezes the dive at depth N vh (used for screenshot sweeps).
- The audio files are copies of `assets/audio/` from the app (`src/lib/sound.ts` mirrors the same volumes/behavior).
