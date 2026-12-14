package com.garnierlenny.surf

import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.view.HapticFeedbackConstants
import android.view.View
import kotlin.math.PI
import kotlin.math.cos

// The timed values every layer reads (Reanimated's withTiming, as in Kit.swift), the one shared sea,
// and haptics. One clock for all of it: the same one Compose's frames run on.

fun nowMs() = System.nanoTime() / 1e6

typealias Ease = (Double) -> Double

object Easing {
    val linear: Ease = { it }
    val quad: Ease = { it * it }
    val cubic: Ease = { it * it * it }
    val sin: Ease = { 1 - cos(it * PI / 2) }
    fun back(s: Double): Ease = { t -> t * t * ((s + 1) * t - s) }
    fun inOut(f: Ease): Ease = { t -> if (t < 0.5) f(t * 2) / 2 else 1 - f((1 - t) * 2) / 2 }
    fun out(f: Ease): Ease = { t -> 1 - f(1 - t) }

    val inOutQuad = inOut(quad) // Reanimated's default
    val inOutCubic = inOut(cubic)
    val inOutSin = inOut(sin)
    val inCubic = cubic
    val outCubic = out(cubic)
}

/** A number that animates like a Reanimated shared value: start a timing (or a sequence, optionally looping)
 *  from wherever it is now, and sample it on any frame. */
class Driven(private var base: Double) {
    class Seg(val to: Double, val ms: Double, val ease: Ease = Easing.inOutQuad, val delay: Double = 0.0)

    private var t0 = 0.0
    private var segs = emptyList<Seg>()
    private var loops = false

    val value get() = at(nowMs())

    fun at(now: Double): Double {
        if (segs.isEmpty()) return base
        var t = now - t0
        var v = base
        if (loops) {
            val total = segs.sumOf { it.delay + it.ms }
            if (total > 0) t %= total
        }
        for (s in segs) {
            if (t < s.delay) return v
            t -= s.delay
            if (t < s.ms) return v + (s.to - v) * s.ease(t / s.ms)
            t -= s.ms
            v = s.to
        }
        return v
    }

    fun set(v: Double) {
        base = v
        segs = emptyList()
        loops = false
    }

    fun run(list: List<Seg>, loop: Boolean = false) {
        val now = nowMs()
        base = at(now)
        t0 = now
        segs = list
        loops = loop
    }

    fun to(v: Double, ms: Double, ease: Ease = Easing.inOutQuad, delay: Double = 0.0) = run(listOf(Seg(v, ms, ease, delay)))
}

/** The shared sea's moving parts (DiveScene's props in 1.0). One sea under every screen. */
object Sea {
    val depth = Driven(SURFACE_DEPTH) // 0 = sky, 1 = seabed
    val surge = Driven(0.0)           // speed streaks between first-run steps
    var direction = 1.0               // 1 diving, -1 surfacing
    val breathT = Driven(0.0)         // breath filaments: phase progress 0…1
    var breathDir = 1.0               // 1 = sinking exhale, -1 = rising inhale
    val breathAmp = Driven(0.0)       // filaments' master intensity
    val wordmark = Driven(0.0)        // the SURF wordmark's gate, 1 only on home
    var urge = 0.0                    // the first run's wave: 0 calm → 1 its crest
    var urgeX = 0.5                   // where its crest is, rolling from 1 (right) to 0 (left)
    var quake = 0.0                   // how hard the screen shakes with it (0 with the thumb off)
}

// Haptics: iOS's impact / selection / success, on Android's feedback constants (they follow the system setting).
object Haptic {
    var view: View? = null
    private fun play(c: Int) { view?.performHapticFeedback(c) }

    fun selection() = play(HapticFeedbackConstants.CLOCK_TICK)
    fun soft() = play(HapticFeedbackConstants.KEYBOARD_TAP)
    fun medium() = play(HapticFeedbackConstants.VIRTUAL_KEY)
    fun success() = play(if (Build.VERSION.SDK_INT >= 30) HapticFeedbackConstants.CONFIRM else HapticFeedbackConstants.LONG_PRESS)

    /** The first run's urge as vibration, from `from` seconds to the end: a rumble that swells to the crest and fades,
     *  with a pulse that quickens as it builds. Plain on/off on phones without amplitude control. */
    fun urge(vibrator: Vibrator?, from: Double, pull: (Double) -> Double, length: Double) {
        vibrator ?: return
        val timings = mutableListOf<Long>()
        val amps = mutableListOf<Int>()
        var t = from
        var nextPulse = from + 0.4
        while (t < length) {
            val f = pull(t)
            val pulse = t >= nextPulse
            if (pulse) nextPulse = t + 0.95 - 0.65 * f
            timings += 50
            amps += if (pulse) (90 + 165 * f).toInt().coerceIn(1, 255) else (10 + 150 * f).toInt().coerceIn(1, 255)
            t += 0.05
        }
        if (timings.isEmpty()) return
        val effect = if (vibrator.hasAmplitudeControl()) VibrationEffect.createWaveform(timings.toLongArray(), amps.toIntArray(), -1)
        else VibrationEffect.createWaveform(timings.toLongArray(), amps.map { if (it > 120) 255 else 0 }.toIntArray(), -1)
        vibrator.vibrate(effect)
    }
}
