# Renders Surf's home piano loop (Surf/Audio/home-music.m4a).
#
# The chords follow Gaeko's "Vacation (feat. SOLE)", from Chordify's automatic
# transcription (key of C): the first 27 changes, so the loop ends on Fm and
# falls back to C. Only the chords are reused, never the melody or the record.
#
# The sound: a felt-soft keys voice doubled and detuned, a slow tape wobble, a
# pad an octave down, a long dark hall. 60 bpm, a chord every 4 beats: 3 played,
# the 4th left to the reverb.
#
# The loop is seamless: the sequence is rendered three times with the same
# voicings, the wobble fits a whole number of cycles in the loop, and the middle
# pass is kept, so its opening already carries the previous pass's tail.
#
#   python3 -m venv /tmp/v && /tmp/v/bin/pip install numpy
#   /tmp/v/bin/python home_music.py /tmp/home.wav
#   afconvert -f m4af -d aac -b 160000 /tmp/home.wav ../Surf/Audio/home-music.m4a
#
# --deep renders the same loop heard from under water (the Journal, Reef and You tabs):
# muffled, washier, sample-for-sample the same length, so the app crossfades the two in step.
#   /tmp/v/bin/python home_music.py /tmp/home-deep.wav --deep
#   afconvert -f m4af -d aac -b 128000 /tmp/home-deep.wav ../Surf/Audio/home-music-deep.m4a
import sys, wave
import numpy as np

SR = 44100
BEAT = 1.0                       # 60 bpm
BAR = 4 * BEAT                   # one chord per 4 beats
HOLD = 3 * BEAT                  # played for 3, the 4th breathes

PCS = {
    'C': [0, 4, 7], 'Cmaj7': [0, 4, 7, 11], 'C7': [0, 4, 7, 10],
    'F': [5, 9, 0], 'Fm': [5, 8, 0], 'Am': [9, 0, 4], 'Em': [4, 7, 11],
    'Bb7': [10, 2, 5, 8],
}
SEQ = ('C Cmaj7 C7 F Am  C Cmaj7 C7 F Am  C Cmaj7 C7 Fm Am  C C7 Am  '
       'C Em Bb7 Am  C Em Bb7 C7 Fm').split()
LOOP = len(SEQ) * BAR            # 108 s

WOB_HZ = 25 / LOOP               # about 0.23 Hz, a whole number of cycles per loop
WOB = 0.0025                     # about 4 cents


def voicings(pcs):
    """Close voicings of the chord with the lowest note between G3 and F#4."""
    out = []
    for lo in range(55, 67):
        if lo % 12 in pcs:
            v = [lo]
            for pc in sorted(pcs, key=lambda p: (p - lo) % 12)[1:]:
                v.append(lo + (pc - lo) % 12)
            out.append(sorted(v))
    return out


def lead(prev, pcs):
    vs = voicings(pcs)
    if prev is None:
        return vs[len(vs) // 2]
    return min(vs, key=lambda v: abs(np.mean(v) - np.mean(prev)) + abs(v[-1] - prev[-1]))


def cyclic_voicings(seq):
    """Voice-lead around the loop until a pass starts where the last one ended."""
    prev, passes = None, []
    for _ in range(4):
        vs = []
        for name in seq:
            prev = lead(prev, PCS[name])
            vs.append(prev)
        passes.append(vs)
    assert passes[-1] == passes[-2], 'voicings never settle into a cycle'
    return passes[-1]


def phase(f, start, t):
    w = 2 * np.pi * WOB_HZ
    return 2 * np.pi * f * (t + WOB / w * (np.cos(w * start) - np.cos(w * (start + t))))


def keys(midi, vel, start, dur):
    f = 440 * 2 ** ((midi - 69) / 12)
    t = np.arange(int((dur + 1.2) * SR)) / SR
    y = np.zeros(len(t))
    for cents in (-7, 7):                              # two voices, chorused
        fc = f * 2 ** (cents / 1200)
        for k in range(1, 7):
            if k * fc > 6000:
                break
            amp = (1 / k ** 2) * (0.35 + 0.4 * vel) ** (k - 1)
            y += amp * np.sin(k * phase(fc, start, t) + k * cents) * np.exp(-t * (0.25 + 0.3 * k))
    y *= 1 - np.exp(-t / 0.018)                        # soft, felted attack
    y *= np.clip(1 - (t - dur) / 1.2, 0, 1)            # slow release into the rest
    return vel * y / 2


def pad(midis, start, dur):
    t = np.arange(int((dur + 1.5) * SR)) / SR
    y = np.zeros(len(t))
    for m in midis:
        f = 440 * 2 ** ((m - 69) / 12)
        for cents in (-10, 0, 10):
            p = phase(f * 2 ** (cents / 1200), start, t)
            y += np.sin(p) + 0.15 * np.sin(2 * p) + 0.05 * np.sin(3 * p)
    env = np.minimum(1, t / 0.9) * np.clip(1 - (t - dur) / 1.5, 0, 1)
    return y * env / (3 * len(midis))


def render(deep=False):
    vs = cyclic_voicings(SEQ)
    passes = 3
    out = np.zeros((int((passes * LOOP + 8) * SR), 2))

    def put(y, start, pan):
        i = int(round(start * SR))
        out[i:i + len(y), 0] += y * (1 - 0.4 * pan)
        out[i:i + len(y), 1] += y * (0.6 + 0.4 * pan)

    for p in range(passes):
        for b, (name, v) in enumerate(zip(SEQ, vs)):
            t0 = p * LOOP + b * BAR
            root = 36 + PCS[name][0]
            put(0.8 * keys(root, 0.6, t0, HOLD), t0, 0.3)
            for j, m in enumerate(v):                   # slow roll on 1
                s = t0 + 0.07 * j
                put(keys(m, 0.38, s, HOLD), s, (m - 48) / 36)
            put(keys(v[-1] + 12, 0.2, t0 + BEAT, 2 * BEAT), t0 + BEAT, 0.9)          # a high bell on 2
            put(keys(v[1] + 12, 0.14, t0 + 2 * BEAT, BEAT), t0 + 2 * BEAT, 0.75)     # and a softer one on 3
            put(0.55 * pad([m - 12 for m in v], t0, HOLD), t0, 0.5)

    # a long, dark hall
    n = len(out)
    ir_t = np.arange(int(6 * SR)) / SR
    rng = np.random.default_rng(11)
    size = 1 << int(np.ceil(np.log2(n + len(ir_t))))
    freqs = np.fft.rfftfreq(size, 1 / SR)
    dark = 1 / (1 + (freqs / 2200) ** 2) * (1 - np.exp(-freqs / 150))
    wet = np.zeros_like(out)
    for c in range(2):
        ir = rng.standard_normal(len(ir_t)) * np.exp(-ir_t / (2.0 if deep else 1.3)) * np.minimum(1, ir_t / 0.08)
        ir[: int(0.045 * SR)] = 0                       # pre-delay
        wet[:, c] = np.fft.irfft(np.fft.rfft(out[:, c], size) * np.fft.rfft(ir, size) * dark, size)[:n]
    cut = 650 if deep else 4500                        # under water, the highs are the first to go
    lp = 1 / (1 + (freqs / cut) ** (4 if deep else 2))
    dry = np.fft.irfft(np.fft.rfft(out, size, axis=0) * lp[:, None], size, axis=0)[:n]
    if deep:
        wet = np.fft.irfft(np.fft.rfft(wet, size, axis=0) * (1 / (1 + (freqs / 1100) ** 4))[:, None], size, axis=0)[:n]

    a, b = int(round(LOOP * SR)), int(round(2 * LOOP * SR))   # the middle pass
    dry, wet = dry[a:b], wet[a:b]
    mix = (0.6 if deep else 1) * dry / np.max(np.abs(dry)) + (1.1 if deep else 0.75) * wet / np.max(np.abs(wet))
    mix = np.tanh(1.6 * mix / np.max(np.abs(mix)))      # gentle glue
    return 0.95 * mix / np.max(np.abs(mix))


if __name__ == '__main__':
    y = render(deep='--deep' in sys.argv)
    with wave.open(sys.argv[1], 'wb') as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((y * 32767).astype('<i2').tobytes())
    print(f'{len(SEQ)} chords, {len(y) / SR:.1f} s, seam jump {np.max(np.abs(y[0] - y[-1])):.4f}')
