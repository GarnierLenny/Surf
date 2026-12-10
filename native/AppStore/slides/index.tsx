import type { ReactNode } from 'react'
import { LockScreen, Notification, Phone, Stage } from '../../kit'
import './slides.css'
import dive from './img/dive.png'
import note from './img/note.png'
import reef from './img/reef.png'
import bloom from './img/bloom.png'
import you from './img/you.png'
import face from './img/face.png'
import icon from './img/icon.png'

// Surf 2.0's App Store screenshots: seven 660 × 1434 stages, filmed at 2x to
// 1320 × 2868 (the 6.9" iPhone size App Store Connect asks for).
//
// One figure language for the set: the deep-sea ground, a two-line headline
// over one quiet line, and the phone pinned under it, a gutter from each side,
// running off the bottom over filler only. The screens are real Simulator
// captures of Surf 2.0 (iPhone 17 Pro, seeded with 65 days of waves) laid on
// the kit's phone in true points. Two screens can't be captured in the
// Simulator and are built from the kit instead: the lock screen with a real
// check-in (CheckIns.swift's copy, the real app icon) and the Guard's shield
// (ShieldLook.swift's words and colours on Apple's shield layout).
//
// Real strings: each headline and its line. Everything on the screens is the
// app's own.

const W = 660
const H = 1434
const PHONE_W = 520
const PHONE_X = (W - PHONE_W) / 2

/** A real capture is the screen's own surface, edge to edge under the glass */
const shot = (src: string) => `url(${src}) center / 402px 874px no-repeat`

/** The Guard's shield, from ShieldLook.swift: a dark material, your face, the
 *  note you wrote in the first run, Ride the wave first, Continue second. */
function Shield() {
  return (
    <div className="sl-shield">
      <img className="sl-shield__face" src={face} alt="" width={84} height={84} />
      <div className="sl-shield__title">A wave is rising</div>
      <div className="sl-shield__sub">
        “It always passes. You always feel better after.”
        <br />
        From the calm you, for right now.
      </div>
      <div className="sl-shield__actions">
        <div className="sl-shield__primary">Ride the wave</div>
        <div className="sl-shield__secondary">Continue to Safari</div>
      </div>
    </div>
  )
}

function CheckIn() {
  return (
    <LockScreen date="Thursday, December 10" time="21:30" controls={false}>
      <Notification
        icon={<img src={icon} alt="" className="sl-appicon" />}
        title="A gentle check-in 🌊"
        body="Stressed? 😮‍💨 Breathe with the sea for 90 seconds before anything else."
        time="now"
      />
    </LockScreen>
  )
}

type Slide = { id: string; title: ReactNode; line: string; screen?: ReactNode; dark?: boolean; wall: string; time?: string }

const SLIDES: Slide[] = [
  { id: 'dive', title: <>An urge is a wave.</>, line: 'Ride it out in 90 seconds.', wall: shot(dive) },
  { id: 'reef', title: <>Every wave grows<br />your reef.</>, line: 'Nothing resets, not even after a slip.', wall: shot(reef) },
  { id: 'guard', title: <>Guard the apps<br />that pull you.</>, line: 'When one opens, a wave rises first.', screen: <Shield />, dark: true, wall: '#061620' },
  { id: 'note', title: <>Your calm self,<br />at the peak.</>, line: 'A note you wrote comes back mid-wave.', wall: shot(note) },
  { id: 'checkin', title: <>A check-in when<br />it hits hardest.</>, line: 'It never names the urge.', screen: <CheckIn />, dark: true, wall: 'var(--sl-night)', time: '' },
  { id: 'seas', title: <>Seas to earn,<br />seas that move.</>, line: 'Four night seas come with Surf Deep.', wall: shot(bloom) },
  { id: 'private', title: <>Everything stays<br />on your phone.</>, line: 'No account. No tracking. No ads.', wall: shot(you) },
]

function SlideStage({ s }: { s: Slide }) {
  return (
    <div id={`slide-${s.id}`} className="sl-slot">
      <Stage width={W} height={H} initial={{}} className="sl">
        {() => (
          <>
            <div className="sl-copy">
              <div className="sl-title">{s.title}</div>
              <div className="sl-line">{s.line}</div>
            </div>
            <div className="sl-device" style={{ left: PHONE_X }}>
              <Phone width={PHONE_W} frame="pro" time={s.time ?? '09:41'} status={!!s.dark} island={!!s.dark} dark={!!s.dark} wallpaper={s.wall}>
                {s.screen}
              </Phone>
            </div>
          </>
        )}
      </Stage>
    </div>
  )
}

export default function SurfSlides() {
  return (
    <div className="sl-set">
      {SLIDES.map((s) => (
        <SlideStage key={s.id} s={s} />
      ))}
    </div>
  )
}
