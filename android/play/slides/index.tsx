import { useEffect, useRef, type ReactNode } from 'react'
import { Phone, Stage } from '../../kit'
import './slides.css'
import './sea.js'
import home from './img/home.png'
import dive from './img/dive.png'
import note from './img/note.png'
import journal from './img/journal.png'
import reef from './img/reef.png'
import you from './img/you.png'

// Surf for Android's Play Store set: six 540 × 960 stages, filmed at 2x to
// 1080 × 1920 (9:16, the size Play's recommendations ask for), and a 512 × 250
// feature graphic filmed to 1024 × 500.
//
// The iOS 2.0 slides' figure language (examples/surf-slides): the deep-sea
// ground, a two-line headline over one quiet line, the phone pinned under it on
// the copy's own gutter. Here the phone is a Pixel, and it runs about 10% off
// the foot, cut just above the tab bar: on every screen that line falls in open
// water or background, under the last words ("The urge passed" and the tab bar
// sit at the same height, so both go). The
// screens are real emulator captures of the Android build (Pixel, 1080 × 2400,
// demo-mode status bar, seeded journal). Only Android features: no Guard,
// check-ins, seas or Deep.
//
// The feature graphic carries no device (Play asks for none): the app's own sea,
// drawn by the site's port of the dive scene, with the headline in the sky.

const W = 540
const H = 960
const PHONE_W = 372
const PHONE_X = (W - PHONE_W) / 2

type Slide = { id: string; title: ReactNode; line: string; shot: string }

const SLIDES: Slide[] = [
  { id: 'home', title: <>An urge<br />is a wave.</>, line: 'Ride it out in 90 seconds.', shot: home },
  { id: 'dive', title: <>Breathe<br />with the sea.</>, line: 'It carries you down and back up.', shot: dive },
  { id: 'note', title: <>Your calm self,<br />at the peak.</>, line: 'A note you wrote comes back mid-wave.', shot: note },
  { id: 'journal', title: <>Your waves,<br />in your journal.</>, line: 'Rate the pull before and after.', shot: journal },
  { id: 'reef', title: <>Every wave grows<br />your reef.</>, line: 'Nothing resets, not even after a slip.', shot: reef },
  { id: 'private', title: <>Everything stays<br />on your phone.</>, line: 'No account. No ads. No internet access.', shot: you },
]

function SlideStage({ s }: { s: Slide }) {
  return (
    <div id={`slide-${s.id}`} className="sl-slot">
      <Stage width={W} height={H} initial={{}} className="sl">
        {() => (
          <>
            <div className="sl-copy" style={{ left: PHONE_X, right: PHONE_X }}>
              <div className="sl-title">{s.title}</div>
              <div className="sl-line">{s.line}</div>
            </div>
            <div className="sl-device" style={{ left: PHONE_X }}>
              <Phone width={PHONE_W} frame="android" status={false}>
                {/* A real capture is the screen's own surface, edge to edge under the glass */}
                <img className="sl-shot" src={s.shot} alt="" />
              </Phone>
            </div>
          </>
        )}
      </Stage>
    </div>
  )
}

/** The app's sea at the home depth: sky, sun, the three swells, the water. */
function Sea({ width, height, waterY }: { width: number; height: number; waterY: number }) {
  const ref = useRef<HTMLCanvasElement>(null)
  useEffect(() => {
    const sea = (window as unknown as { SurfSea: { create(c: HTMLCanvasElement): { resize(w: number, h: number, dpr: number): void; draw(t: number, s: object): void } } }).SurfSea.create(ref.current!)
    sea.resize(width, height, 4)
    // A fixed moment, so the still is the same every time; the clear box keeps birds off the words
    sea.draw(T, { depth: 0.16, waterY, motion: 1, swellT: T, clear: { x: 60, y: 40, w: width - 120, h: 110 } })
  }, [width, height, waterY])
  return <canvas ref={ref} className="fg-sea" style={{ width, height }} />
}

const T = 41000
/** The front swell's crest, the formula sea.js and the site share (scale 1 at this size) */
const crest = (x: number) => 6 + Math.sin((x / 390) * Math.PI * 2.2 + T * 0.0019 + 2.4) * 9 + Math.sin((x / 390) * Math.PI * 1.1 - T * 0.0019 * 0.7 + 2.4) * 9 * 0.45

/** The site's foam: a soft halo, the crisp white line, a faint echo under it, glints riding the crest */
function Foam({ width, waterY }: { width: number; waterY: number }) {
  const line = (dy: number) => Array.from({ length: Math.ceil(width / 8) + 1 }, (_, i) => `${i ? 'L' : 'M'} ${i * 8} ${(waterY + dy + crest(i * 8)).toFixed(1)}`).join(' ')
  return (
    <svg className="fg-foam" width={width} height={250} aria-hidden>
      <defs>
        <filter id="fg-glow"><feGaussianBlur stdDeviation="4" result="b" /><feMerge><feMergeNode in="b" /><feMergeNode in="SourceGraphic" /></feMerge></filter>
      </defs>
      <path d={line(0)} fill="none" stroke="#bfe8f2" strokeOpacity={0.35} strokeWidth={14} strokeLinecap="round" filter="url(#fg-glow)" />
      <path d={line(0)} fill="none" stroke="#fff" strokeOpacity={0.85} strokeWidth={4.5} strokeLinecap="round" />
      <path d={line(7)} fill="none" stroke="#5ad1e6" strokeOpacity={0.18} strokeWidth={1.6} />
      {Array.from({ length: 9 }, (_, i) => {
        const x = width * (0.06 + i * 0.11)
        return <ellipse key={i} cx={x} cy={waterY - 1 + crest(x)} rx={5 + (i % 3) * 3} ry={1.4} fill="#eaf4fb" opacity={0.3 + (i % 2) * 0.25} />
      })}
    </svg>
  )
}

function Feature() {
  return (
    <div id="slide-feature" className="sl-slot">
      <Stage width={512} height={250} initial={{}} className="fg">
        {() => (
          <>
            <Sea width={512} height={250} waterY={168} />
            <Foam width={512} waterY={168} />
            <div className="fg-title">An urge is a wave.</div>
            <div className="fg-line">Ride out cravings in 90 seconds.</div>
          </>
        )}
      </Stage>
    </div>
  )
}

export default function SurfPlay() {
  return (
    <div className="sl-set">
      {SLIDES.map((s) => (
        <SlideStage key={s.id} s={s} />
      ))}
      <Feature />
    </div>
  )
}
