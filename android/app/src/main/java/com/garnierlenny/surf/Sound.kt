package com.garnierlenny.surf

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.SoundPool
import android.os.Handler
import android.os.Looper
import kotlin.random.Random

// The ocean ambience (Sound.swift), driven by DEPTH so it is right wherever the sea is: quiet up in the sky, full at the
// waterline (home), muffled as you go deep. A ride adds a slow fade on top and random bubbles. The piano plays clear on
// the resting home, muffled on the other tabs, never in a dive, and rests 10 to 20 s between plays. Atmosphere only,
// under the home's speaker button. No audio focus asked: it mixes with the user's own music, as on the iPhone.
object Sound {
    enum class Place { home, below, none }

    private const val BASE = 0.16       // surface loop: very discreet, barely there
    private const val DEEP_VOL = 0.32   // underwater loop when fully submerged
    private const val SKY_GAIN = 0.3    // surface presence up in the sky
    private const val MUSIC_VOL = 0.4   // the home's piano loop
    private const val BELOW_VOL = 0.24  // the same loop heard from under water, on Journal and Reef
    private const val RIDE_FLOOR = 0.06 // the ambience all but disappears once you are down
    private const val RIDE_FADE_MS = 20_000.0

    private class Track(val player: MediaPlayer) { var volume = 0.0 }

    private var surface: Track? = null
    private var deep: Track? = null
    private var music: Track? = null
    private var musicBelow: Track? = null // the --deep take: same length, played in step
    private var pool: SoundPool? = null
    private var bubbleIds = emptyList<Int>()
    private var ready = false
    private var enabled = true
    private var active = true
    private var place = Place.none
    private var musicOn = false
    private var restUntil: Double? = null
    private var bubbling = false
    private var bubbleRun = 0
    private val atten = Driven(1.0)
    private val main = Handler(Looper.getMainLooper())

    private val attrs = AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME)
        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC).build()

    fun start(context: Context) {
        if (ready) return
        fun player(res: Int, loop: Boolean) = MediaPlayer.create(context, res, attrs, 0)?.apply {
            isLooping = loop
            setVolume(0f, 0f)
        }?.let { Track(it) }
        surface = player(R.raw.ocean_surface, true)
        deep = player(R.raw.ocean_deep, true)
        music = player(R.raw.home_music, false)
        musicBelow = player(R.raw.home_music_deep, false)
        // The piano reached its end: rest, ocean only; then tick plays it again from the top.
        music?.player?.setOnCompletionListener {
            musicOn = false
            restUntil = nowMs() + Random.nextDouble(10_000.0, 20_000.0)
        }
        pool = SoundPool.Builder().setMaxStreams(2).setAudioAttributes(attrs).build().also { p ->
            bubbleIds = listOf(R.raw.bubble_1, R.raw.bubble_2, R.raw.bubble_3, R.raw.bubble_4, R.raw.bubble_5, R.raw.bubble_6)
                .map { p.load(context, it, 1) }
        }
        ready = true
        if (enabled) playLoops()
        // 12.5 times a second, blend the loops toward what depth and the ride call for.
        main.post(object : Runnable {
            override fun run() {
                tick()
                main.postDelayed(this, 80)
            }
        })
    }

    // Surface presence: rises from the sky to the waterline, fades as you sink.
    private fun surfaceGain(d: Double) =
        if (d <= SURFACE_DEPTH) SKY_GAIN + (1 - SKY_GAIN) * (d / SURFACE_DEPTH).coerceIn(0.0, 1.0)
        else 1 - ((d - SURFACE_DEPTH) / (0.42 - SURFACE_DEPTH)).coerceIn(0.0, 1.0)

    // Underwater presence: silent above the surface, rising as you descend.
    private fun deepGain(d: Double) = if (d <= SURFACE_DEPTH) 0.0 else ((d - SURFACE_DEPTH) / (0.5 - SURFACE_DEPTH)).coerceIn(0.0, 1.0)

    private fun lerp(t: Track?, target: Double) {
        t ?: return
        t.volume = (t.volume + (target - t.volume) * 0.25).coerceIn(0.0, 1.0)
        t.player.setVolume(t.volume.toFloat(), t.volume.toFloat())
    }

    private fun tick() {
        if (!ready || !enabled) return
        val d = Sea.depth.value
        val a = atten.value
        lerp(surface, surfaceGain(d) * BASE * a)
        lerp(deep, deepGain(d) * DEEP_VOL * a)
        lerp(music, if (place == Place.home) surfaceGain(d) * MUSIC_VOL else 0.0)
        lerp(musicBelow, if (place == Place.below) BELOW_VOL else 0.0)
        val r = restUntil
        if (!musicOn && active && r != null && nowMs() >= r) startMusic()
    }

    /** Both takes of the piano from where they are (the top after a rest), together, so crossfading only muffles it. */
    private fun startMusic() {
        val r = restUntil
        if (r != null && nowMs() < r) return
        restUntil = null
        music?.player?.start()
        musicBelow?.player?.start()
        musicOn = true
    }

    private fun playLoops() {
        surface?.player?.start()
        deep?.player?.start()
        startMusic()
    }

    private fun pauseLoops() {
        listOf(surface, deep, music, musicBelow).forEach { t -> t?.player?.takeIf { it.isPlaying }?.pause() }
        musicOn = false // paused, not finished
    }

    /** Master on/off, from the home's speaker button. */
    fun setEnabled(on: Boolean) {
        enabled = on
        if (!ready) return
        if (on) playLoops() else {
            listOf(surface, deep, music, musicBelow).forEach { it?.volume = 0.0; it?.player?.setVolume(0f, 0f) }
            pauseLoops()
            bubbling = false
        }
    }

    /** The app went to the background or came back. */
    fun setActive(on: Boolean) {
        active = on
        if (!ready || !enabled) return
        if (on) playLoops() else pauseLoops()
    }

    fun setPlace(p: Place) { place = p }

    /** A ride begins: the ambience fades to near-silence, then intermittent bubbles carry the deep. */
    fun beginRide() {
        atten.to(RIDE_FLOOR, RIDE_FADE_MS, Easing.linear)
        if (!enabled || bubbling) return
        bubbling = true
        bubble(++bubbleRun)
    }

    // A random variant at a random volume, 2.6 to 8.8 s apart: never rhythmic.
    private fun bubble(run: Int) {
        main.postDelayed({
            if (!bubbling || run != bubbleRun) return@postDelayed
            if (ready && enabled && active && bubbleIds.isNotEmpty()) {
                val v = (0.12 + Random.nextDouble(0.22)).toFloat()
                pool?.play(bubbleIds.random(), v, v, 1, 0, 1f)
            }
            bubble(run)
        }, 2600L + Random.nextLong(6200))
    }

    /** Back to rest (home, the reveal): restore the ambience, stop the bubbles. */
    fun endRide() {
        atten.to(1.0, 1400.0, Easing.linear)
        bubbling = false
    }
}
