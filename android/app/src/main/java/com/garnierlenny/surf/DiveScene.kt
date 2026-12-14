package com.garnierlenny.surf

import android.content.res.Resources
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RuntimeShader
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.Drawable
import android.provider.Settings
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.drawscope.drawIntoCanvas
import androidx.compose.ui.graphics.nativeCanvas
import androidx.compose.ui.platform.LocalContext
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin
import kotlin.math.sqrt
import kotlin.math.tan

// The dive scene, ported from DiveScene.swift with every number kept (the Sunlit sea; the other seas come later).
// One value drives the world: depth (0 = sky, 1 = seabed), plus a free-running clock (ms) for ambient motion. Each
// layer fades in over the depth band where it belongs: sky, surface, open water, twilight, midnight, sand. Layers whose
// band is out of view are skipped. It draws in dp, so the iPhone's point numbers carry over as they are.

const val SURFACE_DEPTH = 0.16

/** One clock for every copy of the sea. */
private val seaEpoch = nowMs()

/** Screen-space y of the waterline at a given depth. */
fun surfaceY(depth: Double, h: Double) = band(depth, d(0.08, 0.28), d(h * 0.95, -300.0))

/** Screen-space y of the sand line at a given depth (the journal lays its sand on it). */
fun sandTop(depth: Double, h: Double) = band(depth, d(0.9, 1.0), d(h + 120, h * 0.16))

/** Where each reef slot stands, for a screen w wide whose sand starts at top: (x, base, k). */
fun reefSpots(w: Double, top: Double): List<Triple<Double, Double, Double>> {
    val u = w / 390
    return listOf(0.22 to 30.0, 0.5 to 22.0, 0.78 to 30.0, 0.13 to 100.0, 0.38 to 108.0, 0.62 to 108.0, 0.87 to 100.0)
        .mapIndexed { i, (fx, base) -> Triple(w * fx, top + base * u, (if (i < 3) 2.0 else 2.4) * u) }
}

private fun d(vararg v: Double) = v

/** Clamped piecewise-linear interpolation (Reanimated's interpolate with CLAMP). */
fun band(v: Double, input: DoubleArray, output: DoubleArray): Double {
    if (v <= input[0]) return output[0]
    for (k in 1 until input.size) if (v <= input[k]) {
        val span = input[k] - input[k - 1]
        if (span == 0.0) return output[k]
        return output[k - 1] + (output[k] - output[k - 1]) * (v - input[k - 1]) / span
    }
    return output[output.size - 1]
}

fun hexA(v: Int, a: Double = 1.0): Int =
    Color.argb((a * 255).roundToInt().coerceIn(0, 255), (v shr 16) and 0xff, (v shr 8) and 0xff, v and 0xff)

private fun rgba(r: Int, g: Int, b: Int, a: Double) = Color.argb((a * 255).roundToInt().coerceIn(0, 255), r, g, b)

/** Reanimated's interpolateColor in RGB: blended in linear light (gamma 2.2). */
private class Ramp(stops: DoubleArray, hexes: IntArray) {
    private val s = stops
    private val ch = IntArray(3) { 16 - it * 8 }.map { shift -> DoubleArray(hexes.size) { ((hexes[it] shr shift and 0xff) / 255.0).pow(2.2) } }
    fun at(v: Double): Int {
        val c = ch.map { (band(v, s, it).pow(1 / 2.2) * 255).roundToInt() }
        return Color.rgb(c[0], c[1], c[2])
    }
}

// MARK: - Rigs (SeaRigs.kt holds the shapes)

enum class RigKind { swing, stroke, skew, bell, skirt }
class RigShape(val path: Path, val color: Int, val clip: Path? = null, val stroke: Double = 0.0)
class RigMotion(val kind: RigKind, val x: Double, val y: Double, val a: Double, val t: Double, val d: Double)
class RigPart(val shapes: List<RigShape>, val motion: RigMotion?)
class Rig(val parts: List<RigPart>, val root: RigMotion? = null, val shiftY: Double = 0.0)

fun P(build: Path.() -> Unit) = Path().apply(build)
fun Path.M(x: Double, y: Double) = moveTo(x.toFloat(), y.toFloat())
fun Path.L(x: Double, y: Double) = lineTo(x.toFloat(), y.toFloat())
fun Path.Q(cx: Double, cy: Double, x: Double, y: Double) = quadTo(cx.toFloat(), cy.toFloat(), x.toFloat(), y.toFloat())
fun Path.C(ax: Double, ay: Double, bx: Double, by: Double, x: Double, y: Double) =
    cubicTo(ax.toFloat(), ay.toFloat(), bx.toFloat(), by.toFloat(), x.toFloat(), y.toFloat())
fun Path.E(cx: Double, cy: Double, r: Double) = addOval((cx - r).toFloat(), (cy - r).toFloat(), (cx + r).toFloat(), (cy + r).toFloat(), Path.Direction.CW)
fun Path.Z() = close()

// MARK: - The sea, as a composable

/** The living sea. `reef`: your placed pieces, slot by slot ("" = empty). */
@Composable
fun SeaView(reef: List<String>, modifier: Modifier = Modifier, residents: Boolean = true, paused: Boolean = false) {
    val context = LocalContext.current
    val painter = remember { SeaPainter(context.resources) }
    // "Remove animations" on: the plunge's parallax shrinks to 0.15, as with Reduce Motion on iOS.
    val motion = remember {
        if (Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) == 0f) 0.15 else 1.0
    }
    var frame by remember { mutableLongStateOf(System.nanoTime()) }
    LaunchedEffect(paused) { if (!paused) while (true) withFrameNanos { frame = it } }
    Canvas(modifier.fillMaxSize()) {
        val now = frame / 1e6
        drawIntoCanvas { painter.draw(it.nativeCanvas, size.width, size.height, density, now, motion, reef, residents) }
    }
}

// MARK: - Layer data (1.0's tables, unchanged)

private val gradStops = d(0.0, 0.2, 0.4, 0.62, 1.0)
private val gradTop = Ramp(gradStops, intArrayOf(0x57a6db, 0x6db4dd, 0x2c86a0, 0x0a3648, 0x040d16))
private val gradBottom = Ramp(gradStops, intArrayOf(0xdcebf0, 0xd6eaf2, 0x0e3a4e, 0x051520, 0x02080e))

// The Sunlit sea (Seas.swift).
private const val SWELL_BACK = 0x7fe0ee
private const val SWELL_MID = 0x2f8fa8
private val swellFront = intArrayOf(0x2f8fa8, 0x14526b, 0x072435)
private const val FOAM_SOFT = 0xbfe8f2
private const val RAY = 0xd4f0ff
private const val WORD_TOP = 0xcdf5fb
private const val WORD_DEEP = 0x2a7f9c
private const val WORD_SHADE = 0x1f6684
private const val WORD_ICE = 0xc4e6f1
private const val WORD_MIST = 0xeef8fc
private const val WORD_SHADOW = 0x062230

private const val RAY_Q = 0.5f // pixels per point in the rays' cached blur

// How far layers travel per unit of depth, in screen heights.
private const val SKY_PARALLAX = 9.0
private const val SEA_PARALLAX = 8.0
private const val WIND_PARALLAX = 3.0
private const val SUN_X = 0.86

private class Cloud(val y: Double, val s: Double, val op: Double, val speed: Double, val phase: Double)
private val clouds = listOf(
    Cloud(0.13, 1.15, 0.95, 0.006, 40.0), Cloud(0.23, 0.85, 0.8, 0.009, 260.0),
    Cloud(0.31, 1.35, 0.6, 0.004, 520.0), Cloud(0.09, 0.7, 0.75, 0.011, 700.0),
)
private val cloudPath = P { M(0.0, 22.0); L(10.0, 8.0); L(26.0, 2.0); L(40.0, 9.0); L(54.0, 0.0); L(70.0, 7.0); L(84.0, 22.0); Z() }

private class Bird(val y: Double, val size: Double, val speed: Double, val phase: Double)
private val birds = listOf(Bird(0.18, 11.0, 0.05, 0.0), Bird(0.22, 8.0, 0.06, 180.0), Bird(0.15, 9.0, 0.045, 420.0))

private class Wind(val y: Double, val len: Double, val w: Double, val speed: Double, val phase: Double, val op: Double)
private val winds = listOf(
    Wind(0.42, 90.0, 2.0, 0.09, 0.0, 0.5), Wind(0.55, 130.0, 2.5, 0.12, 200.0, 0.4), Wind(0.68, 70.0, 1.5, 0.1, 420.0, 0.45),
    Wind(0.48, 110.0, 2.0, 0.14, 640.0, 0.35), Wind(0.78, 80.0, 1.5, 0.11, 300.0, 0.4),
)

private class Ray(val spread: Double, val w: Double, val sway: Double, val phase: Double)
private val rays = listOf(
    Ray(-1.15, 42.0, 0.0007, 0.0), Ray(-0.7, 34.0, 0.0009, 1.5), Ray(-0.35, 30.0, 0.0006, 3.0),
    Ray(0.05, 46.0, 0.001, 4.5), Ray(0.4, 28.0, 0.0011, 2.2),
)

/** A creature that crosses the screen through its depth band `appear` [in0, in1, out0, out1]. */
private class Swimmer(
    val x: Double = 0.0, val y: Double = 0.0, val size: Double, val speed: Double = 0.0, val dir: Double = 1.0,
    val phase: Double, val drift: Double = 0.0, val color: Int = Color.WHITE, val appear: DoubleArray,
) {
    val center get() = (appear[1] + appear[2]) / 2
}

private val fish = listOf(
    Swimmer(y = 0.5, size = 24.0, speed = 0.03, dir = 1.0, phase = 0.0, color = hexA(0xffb15a), appear = d(0.18, 0.26, 0.4, 0.5)),
    Swimmer(y = 0.58, size = 17.0, speed = 0.045, dir = -1.0, phase = 120.0, color = hexA(0xffd27a), appear = d(0.22, 0.3, 0.46, 0.56)),
    Swimmer(y = 0.44, size = 14.0, speed = 0.06, dir = 1.0, phase = 300.0, color = hexA(0x7fe3f0), appear = d(0.26, 0.36, 0.52, 0.62)),
    Swimmer(y = 0.62, size = 12.0, speed = 0.07, dir = -1.0, phase = 900.0, color = hexA(0x9fe8b0), appear = d(0.3, 0.4, 0.56, 0.66)),
    Swimmer(y = 0.52, size = 20.0, speed = 0.028, dir = 1.0, phase = 220.0, color = hexA(0x5aa0b8), appear = d(0.38, 0.5, 0.66, 0.78)),
    Swimmer(y = 0.58, size = 30.0, speed = 0.022, dir = -1.0, phase = 80.0, color = hexA(0x3f6f86), appear = d(0.55, 0.68, 0.9, 1.0)),
    Swimmer(y = 0.54, size = 20.0, speed = 0.035, dir = 1.0, phase = 500.0, color = hexA(0x2f5a72), appear = d(0.6, 0.72, 0.92, 1.0)),
    Swimmer(y = 0.6, size = 16.0, speed = 0.05, dir = -1.0, phase = 640.0, color = hexA(0x456f88), appear = d(0.64, 0.76, 0.94, 1.0)),
)
/** The four bright shallow fish and the mid one, as rigs with their haze (the three deep fish stay silhouettes). */
private val reefFish = listOf(
    SeaRigs.clownfish to 0.1, SeaRigs.butterflyfish to 0.2, SeaRigs.parrotfish to 0.3, SeaRigs.butterflyfish to 0.4, SeaRigs.lanternfish to 0.5,
)
private val dolphins = listOf(
    Swimmer(y = 0.42, size = 74.0, speed = 0.06, dir = 1.0, phase = 60.0, appear = d(0.14, 0.18, 0.34, 0.44)),
    Swimmer(y = 0.52, size = 56.0, speed = 0.055, dir = 1.0, phase = 520.0, appear = d(0.16, 0.22, 0.38, 0.48)),
)
private val whale = Swimmer(y = 0.52, size = 0.42, speed = 0.006, dir = 1.0, phase = 120.0, appear = d(0.72, 0.82, 0.94, 1.0))
private val turtle = Swimmer(y = 0.5, size = 58.0, speed = 0.016, dir = 1.0, phase = 90.0, appear = d(0.28, 0.38, 0.54, 0.64))
private val manta = Swimmer(y = 0.52, size = 0.36, speed = 0.011, dir = -1.0, phase = 45.0, appear = d(0.44, 0.56, 0.72, 0.84))
private val squid = Swimmer(y = 0.56, size = 30.0, speed = 0.02, dir = 1.0, phase = 210.0, appear = d(0.5, 0.6, 0.76, 0.86))
private val angler = Swimmer(y = 0.5, size = 54.0, speed = 0.009, dir = -1.0, phase = 130.0, appear = d(0.78, 0.87, 0.96, 1.0))
private val shoals = listOf(
    Swimmer(y = 0.48, size = 10.0, speed = 0.022, dir = 1.0, phase = 0.0, color = rgba(178, 226, 240, 0.9), appear = d(0.4, 0.52, 0.68, 0.8)),
    Swimmer(y = 0.62, size = 8.0, speed = 0.03, dir = -1.0, phase = 400.0, color = rgba(150, 210, 228, 0.8), appear = d(0.46, 0.58, 0.74, 0.86)),
)
private val lanterns = Swimmer(y = 0.54, size = 9.0, speed = 0.026, dir = -1.0, phase = 340.0, appear = d(0.62, 0.72, 0.88, 0.96))
private val baitBall = Swimmer(x = 0.5, y = 0.5, size = 7.0, speed = 0.0011, phase = 0.0, appear = d(0.32, 0.44, 0.6, 0.7))
private val jellies = listOf(
    Swimmer(x = 0.25, size = 46.0, phase = 0.0, drift = 0.0009, color = rgba(184, 150, 232, 0.5), appear = d(0.42, 0.55, 0.72, 0.85)),
    Swimmer(x = 0.72, size = 34.0, phase = 2.0, drift = 0.0011, color = rgba(150, 202, 236, 0.5), appear = d(0.5, 0.62, 0.8, 0.92)),
    Swimmer(x = 0.5, size = 56.0, phase = 4.0, drift = 0.0007, color = rgba(202, 160, 224, 0.42), appear = d(0.56, 0.68, 0.86, 0.97)),
)
private val combJellies = listOf(
    Swimmer(x = 0.3, y = 0.46, size = 36.0, phase = 1.2, drift = 0.0008, appear = d(0.52, 0.62, 0.78, 0.88)),
    Swimmer(x = 0.76, y = 0.56, size = 27.0, phase = 4.4, drift = 0.001, appear = d(0.58, 0.68, 0.84, 0.94)),
)
private val siphonophore = Swimmer(x = 0.66, size = 120.0, phase = 3.1, drift = 0.0006, appear = d(0.68, 0.78, 0.93, 1.0))

private val shoalOffsets = listOf(
    0 to 0, 16 to -8, 30 to 4, 44 to -6, 12 to 12, 28 to -14, 50 to 8, 60 to -4, 8 to -18, 40 to 16, 56 to -16, 20 to 20, 68 to 6, 36 to -2,
)
private val lanternOffsets = listOf(0 to 0, 18 to -10, 34 to 3, 12 to 12, 30 to -20, 48 to -7, 44 to 13)
private val combRows = d(-0.66, -0.22, 0.22, 0.66)
private val combColors = intArrayOf(hexA(0xff9ed2), hexA(0x9ff2ff), hexA(0xffe9a6))

private class BubbleCfg(val x: Double, val r: Double, val speed: Double, val wobble: Double, val phase: Double)
private val bubbles = listOf(
    BubbleCfg(0.2, 3.0, 0.03, 10.0, 0.0), BubbleCfg(0.35, 2.0, 0.045, 8.0, 300.0), BubbleCfg(0.5, 4.0, 0.025, 14.0, 600.0),
    BubbleCfg(0.62, 2.5, 0.05, 9.0, 150.0), BubbleCfg(0.78, 3.5, 0.035, 12.0, 450.0), BubbleCfg(0.28, 2.0, 0.055, 7.0, 800.0),
    BubbleCfg(0.7, 3.0, 0.03, 11.0, 950.0), BubbleCfg(0.45, 2.5, 0.042, 9.0, 1100.0), BubbleCfg(0.86, 2.0, 0.048, 8.0, 260.0),
    BubbleCfg(0.15, 3.0, 0.033, 13.0, 720.0),
)

// Bioluminescent plankton and marine snow, generated as in 1.0: (x, y, r, phase, tw) and (fx, r, speed, phase, wob).
private val glow = (0 until 16).map { i ->
    val v = i.toDouble()
    doubleArrayOf((v * 0.0417 + 0.05) % 1, (v * 0.137 + 0.08) % 1, 1.2 + (i % 3) * 0.9, v * 0.9, 0.0016 + (i % 4) * 0.0008)
}
private val snow = (0 until 18).map { i ->
    val v = i.toDouble()
    doubleArrayOf((v * 0.053 + 0.03) % 1, 0.8 + (i % 3) * 0.5, 0.008 + (i % 5) * 0.005, v * 137, 5.0 + (i % 4) * 4)
}

private class Streak(val x: Double, val len: Double, val w: Double, val speed: Double, val phase: Double)
private val streaks = listOf(
    Streak(0.1, 60.0, 2.0, 1.1, 0.0), Streak(0.22, 90.0, 2.5, 1.4, 130.0), Streak(0.34, 50.0, 1.5, 1.0, 260.0),
    Streak(0.46, 110.0, 3.0, 1.6, 60.0), Streak(0.56, 70.0, 2.0, 1.2, 300.0), Streak(0.66, 95.0, 2.5, 1.5, 180.0),
    Streak(0.78, 55.0, 1.5, 1.1, 90.0), Streak(0.88, 100.0, 3.0, 1.7, 240.0), Streak(0.16, 80.0, 2.0, 1.3, 350.0),
    Streak(0.72, 65.0, 2.0, 1.2, 400.0),
)

// Breath filaments: one-shot light streaks that ride past you as you breathe.
private class BreathStreak(val x: Double, val sf: Double, val len: Double, val w: Double, val d: Double, val dur: Double, val inhale: Boolean)
private val breathStreaks = listOf(
    BreathStreak(0.08, 0.15, 92.0, 2.0, 0.0, 0.52, true), BreathStreak(0.2, 0.75, 60.0, 1.4, 0.22, 0.48, false),
    BreathStreak(0.32, 0.35, 112.0, 2.4, 0.1, 0.55, false), BreathStreak(0.57, 0.9, 70.0, 1.5, 0.3, 0.45, true),
    BreathStreak(0.7, 0.2, 100.0, 2.0, 0.05, 0.52, false), BreathStreak(0.84, 0.55, 82.0, 1.8, 0.26, 0.5, true),
    BreathStreak(0.93, 0.05, 64.0, 1.4, 0.16, 0.48, false), BreathStreak(0.45, 0.62, 56.0, 1.2, 0.34, 0.45, true),
)

/** Pieces that swim rather than stand: they bob instead of sway. */
private val reefSwimmers = setOf("clownfish", "jellyfish", "turtle", "ray", "puffer", "lanternfish", "butterflyfish", "parrotfish",
    "dolphin", "manta", "otter", "moonjelly", "whaleshark", "bluewhale", "cuttlefish", "shrimp", "seadragon")

private val eels = listOf(Triple(0.09, 34.0, 0.5), Triple(0.15, 26.0, 2.1), Triple(0.46, 38.0, 3.9), Triple(0.87, 30.0, 1.3), Triple(0.94, 24.0, 5.2))

// MARK: - The wordmark: "SURF" at the scale of the app icon, standing on the waterline at the home depth.

private val WORD = arrayOf("S", "U", "R", "F")
private val wordFace: Typeface = Typeface.create("sans-serif-medium", Typeface.NORMAL)

private class WordLayout(val size: Double, val xs: DoubleArray, val widths: DoubleArray) {
    companion object {
        private val cache = HashMap<Double, WordLayout>()
        private val probe = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = wordFace }

        /** As big as the frame allows with all four letters visible. */
        fun forWidth(width: Double): WordLayout = cache.getOrPut(width) {
            fun advance(s: String, size: Double): Double {
                probe.textSize = size.toFloat()
                return probe.measureText(s).toDouble()
            }
            val probeTotal = WORD.sumOf { advance(it, 100.0) } + 3.0 * (WORD.size - 1)
            val size = width * 0.97 / (probeTotal / 100)
            val gap = size * 0.03
            val widths = DoubleArray(WORD.size) { advance(WORD[it], size) }
            var cursor = (width - (widths.sum() + gap * (WORD.size - 1))) / 2
            val xs = DoubleArray(WORD.size) { i -> cursor.also { cursor += widths[i] + gap } }
            WordLayout(size, xs, widths)
        }
    }
}

/** The underwater half of the SURF wordmark: Wordmark.metal, in AGSL. Below the moving crest, every row of every letter
 *  bends on its own slow wave (the phase varies with x and depth), tinted from the sea's light colour near the surface to
 *  its water deeper down, dissolving with depth. Above the crest it draws nothing. Points throughout. `atlas` holds the
 *  four letters at rest, in pixels (`atlasAt` maps points to them); `offs` lifts each letter (bob and rise), `ups` fades it in, `bounds` splits them. */
private const val WORDMARK_AGSL = """
uniform shader atlas;
uniform float4 offs;
uniform float4 ups;
uniform float3 bounds;
uniform float crestBase;
uniform float width;
uniform float p1;
uniform float p2;
uniform float span;
uniform float drift;
uniform float amp;
uniform float t;
uniform float fade;
uniform float4 topColor;
uniform float4 deepColor;
uniform float2 atlasAt; // the atlas's top (points) and its pixels per point

half4 main(float2 xy) {
    float crest = crestBase + sin(xy.x / width * 6.9115 + p1) * 9.0 + sin(xy.x / width * 3.4558 + p2) * 4.05;
    float d = (xy.y - crest) / span;
    if (d <= 0.0) { return half4(0.0); }
    float dc = clamp(d, 0.0, 1.0);
    float wave = sin(dc * 8.17 + xy.x * 0.012 + t) + 0.4 * sin(dc * 19.5 - xy.x * 0.007 - t * 1.7);
    float dx = drift * dc + amp * wave * min(1.0, dc * 2.2);
    float sx = xy.x - dx;
    float off = offs.w;
    float up = ups.w;
    if (sx < bounds.x) { off = offs.x; up = ups.x; } else if (sx < bounds.y) { off = offs.y; up = ups.y; } else if (sx < bounds.z) { off = offs.z; up = ups.z; }
    float a = atlas.eval(float2(sx, xy.y - off - atlasAt.x) * atlasAt.y).a * up * (0.92 - 0.62 * dc) * fade;
    return half4(half3(mix(topColor.rgb, deepColor.rgb, dc) * a), half(a));
}
"""

// MARK: - Painter

private class SeaPainter(private val res: Resources) {
    private lateinit var c: Canvas
    private var w = 0.0
    private var h = 0.0
    private var t = 0.0   // clock, ms
    private var d = 0.0   // depth
    private var m = 1.0   // motion (parallax scale)
    private var now = 0.0
    private var reef: List<String> = emptyList()
    private var residents = true

    // A context's state, as in SwiftUI: every draw is multiplied by `alpha` and softened by `blur`.
    private var alpha = 1.0
    private var blur = 0.0
    private val fillP = Paint(Paint.ANTI_ALIAS_FLAG)
    private val strokeP = Paint(Paint.ANTI_ALIAS_FLAG).apply { style = Paint.Style.STROKE }
    private val textP = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = wordFace }
    private val atopP = Paint().apply { xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_ATOP) }
    private val blurs = HashMap<Int, BlurMaskFilter>()
    private val drawables = HashMap<String, Drawable>()
    private val rigM = Matrix()
    private val maskP = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
    private val refrP = Paint(Paint.ANTI_ALIAS_FLAG)
    private val dstR = android.graphics.RectF()
    private var density = 1f
    private var word: Word? = null
    private var refraction: Any? = null // a RuntimeShader, from Android 13

    /** The wordmark's pieces, made once per size: the four letters in one white image (the refraction samples it), and
     *  each letter's soft masks, blurred once rather than every frame (the deep copy, σ 2.6, and the shadow, σ 7). In
     *  points: `ascent` from the baseline (negative), each mask's `pad` around its letter. */
    private class Word(val size: Double, val atlas: android.graphics.Bitmap, val ascent: Float,
                       val deep: List<android.graphics.Bitmap>, val deepPad: Float, val shadow: List<android.graphics.Bitmap>, val shadowPad: Float) {
        val atlasShader = android.graphics.BitmapShader(atlas, Shader.TileMode.CLAMP, Shader.TileMode.CLAMP) // its edges are clear
    }

    private fun word(L: WordLayout): Word {
        word?.let { if (it.size == L.size * density) return it }
        val px = (L.size * density).toFloat()
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { typeface = wordFace; textSize = px; color = Color.WHITE }
        val fm = p.fontMetrics
        val atlas = android.graphics.Bitmap.createBitmap((w * density).toInt() + 1, (fm.descent - fm.ascent).toInt() + 1, android.graphics.Bitmap.Config.ARGB_8888)
        val atlasCanvas = Canvas(atlas) // (not apply: Canvas has a `density` of its own)
        WORD.forEachIndexed { i, ch -> atlasCanvas.drawText(ch, (L.xs[i] * density).toFloat(), -fm.ascent, p) }
        fun masks(sigma: Float): Pair<List<android.graphics.Bitmap>, Float> {
            val pad = 3 * sigma * density + 2
            val mp = Paint(p).apply { maskFilter = BlurMaskFilter((sigma * density - 0.5f) / 0.57735f, BlurMaskFilter.Blur.NORMAL) }
            return WORD.mapIndexed { i, ch ->
                android.graphics.Bitmap.createBitmap((L.widths[i] * density + pad * 2).toInt() + 1, (fm.descent - fm.ascent + pad * 2).toInt() + 1,
                    android.graphics.Bitmap.Config.ALPHA_8).also { Canvas(it).drawText(ch, pad, pad - fm.ascent, mp) }
            } to pad / density
        }
        val (deep, deepPad) = masks(2.6f)
        val (shadow, shadowPad) = masks(7f)
        return Word(L.size * density, atlas, fm.ascent / density, deep, deepPad, shadow, shadowPad).also { word = it }
    }

    /** A letter's soft mask at its place: (x, baseline) of the letter, in points. */
    private fun drawMask(bmp: android.graphics.Bitmap, pad: Float, ascent: Float, x: Float, base: Float, color: Int) {
        maskP.color = color
        val l = x - pad
        val t = base + ascent - pad
        dstR.set(l, t, l + bmp.width / density, t + bmp.height / density)
        c.drawBitmap(bmp, null, dstR, maskP)
    }

    // Paths are reused frame to frame: no garbage while the sea moves.
    private val pool = ArrayList<Path>()
    private var used = 0
    private fun path(): Path {
        if (used == pool.size) pool += Path()
        return pool[used++].apply { reset() }
    }

    fun draw(canvas: Canvas, wPx: Float, hPx: Float, density: Float, frameMs: Double, motion: Double, reef: List<String>, residents: Boolean) {
        c = canvas
        this.density = density
        w = (wPx / density).toDouble()
        h = (hPx / density).toDouble()
        now = frameMs
        t = frameMs - seaEpoch
        d = Sea.depth.at(frameMs)
        m = motion
        this.reef = reef
        this.residents = residents
        used = 0
        alpha = 1.0
        blur = 0.0
        c.save()
        c.scale(density, density)
        fillShader(rect(0.0, 0.0, w, h), LinearGradient(0f, 0f, 0f, h.toFloat(), gradTop.at(d), gradBottom.at(d), Shader.TileMode.CLAMP))
        dressing()
        clouds.forEach { cloud(it) }
        birds.forEach { bird(it) }
        winds.forEach { wind(it) }
        surface()
        wordmark()
        foam()
        specks()
        godRays()
        whaleLayer()
        mantaLayer()
        fish.forEachIndexed { i, f -> fishLayer(f, i) }
        dolphins.forEach { dolphin(it) }
        turtleLayer()
        shoals.forEach { shoal(it) }
        baitBallLayer()
        jellies.forEachIndexed { i, j -> jelly(j, i) }
        squidLayer()
        combJellies.forEach { combJelly(it) }
        bubbles.forEach { bubble(it) }
        glowLayer()
        lanternLayer()
        siphonophoreLayer()
        anglerLayer()
        marineSnow()
        glowRibbon()
        breath()
        seabed()
        speedStreaks()
        c.restore()
    }

    // MARK: Drawing helpers (GraphicsContext's, on a native canvas)

    private fun Double.f() = toFloat()
    private fun deg(rad: Double) = Math.toDegrees(rad).toFloat()
    private fun a255(op: Double) = (op * 255).roundToInt().coerceIn(0, 255)

    /** Skia's BlurMask: σ in points, as SwiftUI's blur radius. */
    private fun mask(): BlurMaskFilter? {
        if (blur <= 0.5) return null
        val key = (blur * 10).roundToInt()
        return blurs.getOrPut(key) { BlurMaskFilter(((blur - 0.5) / 0.57735).toFloat(), BlurMaskFilter.Blur.NORMAL) }
    }

    private fun withAlpha(color: Int, op: Double = 1.0) =
        (color and 0xffffff) or (((Color.alpha(color) * alpha * op).roundToInt().coerceIn(0, 255)) shl 24)

    private fun fill(p: Path, color: Int) {
        fillP.shader = null
        fillP.color = withAlpha(color)
        fillP.maskFilter = mask()
        c.drawPath(p, fillP)
    }

    private fun fillShader(p: Path, shader: Shader) {
        fillP.shader = shader
        fillP.color = Color.BLACK
        fillP.alpha = a255(alpha)
        fillP.maskFilter = mask()
        c.drawPath(p, fillP)
        fillP.shader = null
    }

    private fun stroke(p: Path, color: Int, width: Double, round: Boolean = false, roundJoin: Boolean = false) {
        strokeP.color = withAlpha(color)
        strokeP.strokeWidth = width.f()
        strokeP.strokeCap = if (round) Paint.Cap.ROUND else Paint.Cap.BUTT
        strokeP.strokeJoin = if (roundJoin) Paint.Join.ROUND else Paint.Join.MITER
        strokeP.maskFilter = mask()
        c.drawPath(p, strokeP)
    }

    private fun circle(x: Double, y: Double, r: Double, color: Int) {
        fillP.shader = null
        fillP.color = withAlpha(color)
        fillP.maskFilter = mask()
        c.drawCircle(x.f(), y.f(), r.f(), fillP)
    }

    private fun rect(x: Double, y: Double, rw: Double, rh: Double) =
        path().apply { addRect(x.f(), y.f(), (x + rw).f(), (y + rh).f(), Path.Direction.CW) }

    private fun oval(p: Path, x: Double, y: Double, ow: Double, oh: Double) =
        p.addOval(x.f(), y.f(), (x + ow).f(), (y + oh).f(), Path.Direction.CW)

    /** A Group with opacity and a transform list (translate, then scale, then rotate). */
    private inline fun group(op: Double, x: Double = 0.0, y: Double = 0.0, sx: Double = 1.0, sy: Double = 1.0, rot: Double = 0.0, body: () -> Unit) {
        val a0 = alpha
        val b0 = blur
        alpha *= op
        c.save()
        c.translate(x.f(), y.f())
        if (sx != 1.0 || sy != 1.0) c.scale(sx.f(), sy.f())
        if (rot != 0.0) c.rotate(deg(rot))
        body()
        c.restore()
        alpha = a0
        blur = b0
    }

    private inline fun blurred(r: Double, body: () -> Unit) {
        val b0 = blur
        blur = r
        body()
        blur = b0
    }

    /** Draws at op as one composite, so overlapping parts never show through each other while fading. */
    private inline fun layered(op: Double, l: Double, t: Double, r: Double, b: Double, body: () -> Unit) {
        if (op <= 0) return
        c.saveLayerAlpha(l.f(), t.f(), r.f(), b.f(), a255(op * alpha))
        val a0 = alpha
        alpha = 1.0
        body()
        alpha = a0
        c.restore()
    }

    private fun mod(a: Double, b: Double) = a % b

    /** Parallax for creatures: centred at cfg.y in the middle of their band. */
    private fun rise(s: Swimmer, k: Double = SEA_PARALLAX) = (s.center - d) * h * k * m

    /** x of a creature crossing the screen. */
    private fun crossX(s: Swimmer, phaseK: Double, margin: Double, size: Double): Double {
        val span = w + size * margin * 2
        val p = mod(t * s.speed + s.phase * phaseK, span)
        return if (s.dir > 0) p - size * margin else w - p + size * margin
    }

    // MARK: Rigged swimmers

    /** The water's own colour at this depth: creatures are mixed toward it, so they sit in the sea. */
    private val waterColor get() = gradTop.at(max(d, 0.4))

    /** Where a part is at `clock` seconds: sine-eased, around its pivot. `amp` scales the gesture. */
    private fun rigMatrix(mo: RigMotion, clock: Double, amp: Double): Matrix {
        val tau = clock - mo.d
        fun frac(v: Double) = v - floor(v)
        fun ease(v: Double) = (1 - cos(PI * v)) / 2
        val a = mo.a * amp * PI / 180
        rigM.setTranslate(-mo.x.f(), -mo.y.f())
        when (mo.kind) {
            RigKind.swing -> rigM.postRotate(deg(-a * cos(PI * tau / mo.t)))
            RigKind.stroke -> { // out in 42% of the cycle, back in the rest
                val u = frac(tau / (mo.t * 2))
                rigM.postRotate(deg(a * (if (u < 0.42) -cos(PI * u / 0.42) else cos(PI * (u - 0.42) / 0.58))))
            }
            RigKind.skew -> rigM.postSkew(0f, tan(-a * cos(PI * tau / mo.t)).f())
            RigKind.bell -> {
                val u = frac(tau / mo.t)
                val e = (if (u < 0.3) ease(u / 0.3) else 1 - ease((u - 0.3) / 0.7)) * amp
                rigM.postScale((1 - 0.12 * e).f(), (1 + 0.07 * e).f())
            }
            RigKind.skirt -> rigM.postScale(1f, (1 + (0.05 - 0.19 * ease(tau / mo.t)) * amp).f())
        }
        rigM.postTranslate(mo.x.f(), mo.y.f())
        return rigM
    }

    /** A rigged creature at (x, y), k points per art unit, facing the way it moves (the art faces left). Its parts move
     *  on `clock` (seconds; the scene's own by default). `haze` mixes it toward the water. */
    private fun drawRig(rig: Rig, x: Double, y: Double, k: Double, dir: Double, op: Double, haze: Double = 0.0,
                        clock: Double? = null, amp: Double = 1.0, rot: Double = 0.0) {
        val clk = clock ?: (t / 1000)
        val a = amp * min(m, 1.0)
        val r = 40 * k
        layered(op, x - r, y - r, x + r, y + r) {
            val b0 = blur
            blur = 0.0
            c.save()
            c.translate(x.f(), y.f())
            c.scale((-dir * k).f(), k.f())
            if (rot != 0.0) c.rotate(deg(rot))
            if (rig.shiftY != 0.0) c.translate(0f, rig.shiftY.f())
            rig.root?.let { c.concat(rigMatrix(it, clk, a)) }
            for (part in rig.parts) {
                c.save()
                part.motion?.let { c.concat(rigMatrix(it, clk, a)) }
                for (s in part.shapes) {
                    if (s.clip != null) {
                        c.save()
                        c.clipPath(s.clip)
                    }
                    if (s.stroke > 0) stroke(s.path, s.color, s.stroke, round = true) else fill(s.path, s.color)
                    if (s.clip != null) c.restore()
                }
                c.restore()
            }
            c.restore()
            blur = b0
            if (haze > 0) { // only where the creature is: the background is untouched
                atopP.color = hexA(waterColor, haze)
                c.drawRect((x - r).f(), (y - r).f(), (x + r).f(), (y + r).f(), atopP)
            }
        }
    }

    // MARK: Sky (Sunlit's own, as its picker card draws it)

    private fun dressing() {
        val op = band(d, d(0.0, 0.25, 0.4), d(1.0, 1.0, 0.0))
        val sy = surfaceY(d, h)
        if (op <= 0 || sy <= 0) return
        val k = w / 112
        val drift = sin(t * 0.00004) * w * 0.03 // clouds drift a little
        fun y(fy: Double) = fy * 112 / 74 * sy
        group(op) {
            fillShader(rect(0.0, 0.0, w, sy + 24), LinearGradient(0f, 0f, 0f, (sy + 10).f(),
                intArrayOf(hexA(0x5aa9d6), hexA(0xa8d4ec), hexA(0xd6eaf2)), floatArrayOf(0f, 0.55f, 1f), Shader.TileMode.CLAMP))
            blurred(5 * k) { circle(w * 0.24 + drift, y(0.38), 7 * k, rgba(255, 255, 255, 0.7)) }
            blurred(6 * k) { circle(w * 0.33 + drift, y(0.36), 9 * k, rgba(255, 255, 255, 0.7)) }
            blurred(5 * k) { circle(w * 0.62 + drift, y(0.14), 6 * k, rgba(255, 255, 255, 0.7)) }
            blurred(7 * k) { circle(w * 0.76, y(0.2), 11 * k, hexA(0xfff6d8)) }
            circle(w * 0.76, y(0.2), 6 * k, hexA(0xfff6d8))
        }
    }

    private fun cloud(cfg: Cloud) {
        val op = band(d, d(0.0, 0.22, 0.4), d(cfg.op, cfg.op, 0.0))
        if (op <= 0) return
        val x = mod(t * cfg.speed + cfg.phase, w + 280) - 220
        group(op, x, h * cfg.y - d * h * SKY_PARALLAX * m, cfg.s, cfg.s) {
            fill(cloudPath, Color.WHITE)
            stroke(cloudPath, rgba(180, 210, 230, 0.5), 1.0)
        }
    }

    private fun bird(cfg: Bird) {
        val op = band(d, d(0.0, 0.18, 0.32), d(0.75, 0.75, 0.0))
        if (op <= 0) return
        val flap = 5 + sin(t * 0.008 + cfg.phase) * 4
        val s = cfg.size
        val p = path().apply { M(-s, 0.0); Q(-s * 0.4, -flap, 0.0, 0.0); Q(s * 0.4, -flap, s, 0.0) }
        val x = mod(t * cfg.speed + cfg.phase * 3, w + 80) - 40
        val y = h * cfg.y - d * h * SKY_PARALLAX * m + sin(t * 0.001 + cfg.phase) * 10
        group(op, x, y) { stroke(p, hexA(0x26435c), 2.0, round = true, roundJoin = true) }
    }

    private fun wind(cfg: Wind) {
        val op = band(d, d(0.0, 0.14, 0.28), d(cfg.op, cfg.op, 0.0))
        if (op <= 0) return
        val x = mod(t * cfg.speed + cfg.phase, w + cfg.len + 140) - cfg.len - 70
        val y = h * cfg.y - d * h * WIND_PARALLAX * m
        // A travelling ripple along the streak: the whole gust serpents.
        val p = path()
        for (i in 0..12) {
            val fx = i / 12.0
            val yy = sin(fx * PI * 1.6 + t * 0.0035 + cfg.phase) * 1.3
            if (i == 0) p.M(fx * cfg.len, yy) else p.L(fx * cfg.len, yy)
        }
        group(op, x, y) { stroke(p, rgba(255, 255, 255, 0.55), cfg.w, round = true) }
    }

    // MARK: Surface

    private val surfaceOpacity get() = band(d, d(0.05, 0.13, 0.4, 0.54), d(0.0, 1.0, 1.0, 0.0))

    /** The first run's urge: one big swell rolls in from the right, crests under your thumb and rolls out to the left,
     *  its front steeper than its back. */
    private fun heave(fx: Double): Double {
        val dx = fx - Sea.urgeX
        return Sea.urge * h * 0.2 * (0.4 + 0.6 * exp(-(dx / (if (dx < 0) 0.2 else 0.36)).pow(2)))
    }

    /** The chop grows with the urge, up to three times at its crest. */
    private val chop get() = 1 + 2 * Sea.urge

    /** A swell's top edge at fx: two summed sines. */
    private fun wave(fx: Double, amp: Double, freq: Double, phase: Double, speed: Double): Double {
        val a = amp * chop
        return sin(fx * PI * freq + t * speed + phase) * a + sin(fx * PI * freq * 0.5 - t * speed * 0.7 + phase) * a * 0.45
    }

    /** One filled swell: a wavy top edge closed to the bottom. */
    private fun swell(y: Double, amp: Double, freq: Double, phase: Double, speed: Double): Path {
        val p = path()
        p.M(0.0, y)
        for (i in 0..42) {
            val fx = i / 42.0
            p.L(fx * w, y - heave(fx) + wave(fx, amp, freq, phase, speed))
        }
        p.L(w, h); p.L(0.0, h); p.Z()
        return p
    }

    private fun surface() {
        val op = surfaceOpacity
        if (op <= 0) return
        val sy = surfaceY(d, h)
        group(op) {
            fill(swell(sy - 10, 8.0, 2.0, 0.0, 0.0012), hexA(SWELL_BACK, 0.35))
            fill(swell(sy - 2, 7.0, 1.6, 1.3, 0.0016), hexA(SWELL_MID, 0.9))
            fillShader(swell(sy + 6, 9.0, 2.2, 2.4, 0.0019), LinearGradient(0f, sy.f(), 0f, h.f(),
                intArrayOf(hexA(swellFront[0]), hexA(swellFront[1]), hexA(swellFront[2])), floatArrayOf(0f, 0.45f, 1f), Shader.TileMode.CLAMP))
        }
    }

    /** The front crest: the foam line's y at x, the front swell's own edge. */
    private fun crestY(x: Double): Double {
        val fx = x / w
        return surfaceY(d, h) + 6 - heave(fx) + wave(fx, 9.0, 2.2, 2.4, 0.0019)
    }

    private fun crestPath(): Path {
        val p = path()
        for (i in 0..42) {
            val x = i / 42.0 * w
            if (i == 0) p.M(x, crestY(x)) else p.L(x, crestY(x))
        }
        return p
    }

    /** The foam rides the front crest exactly; drawn after the wordmark so the letters pierce the surface and the foam
     *  passes in front of them. */
    private fun foam() {
        val op = surfaceOpacity
        if (op <= 0) return
        val p = crestPath()
        group(op) {
            stroke(p, hexA(FOAM_SOFT, 0.35), 14.0, round = true)
            stroke(p, hexA(0xffffff, 0.85), 4.5, round = true)
        }
    }

    /** How far letter i has surfaced, 0 to 1: S, U, R, F one after another, each over half the gate. */
    private fun letterUp(i: Int): Double {
        val n = WORD.size.toDouble()
        val span = 0.5
        val x = ((Sea.wordmark.at(now) - i * (1 - span) / max(1.0, n - 1)) / span).coerceIn(0.0, 1.0)
        return x * x * (3 - 2 * x)
    }

    /** Draws each surfaced letter with `paint`, bobbing on its own phase, rising out of the water as it surfaces. */
    private inline fun letters(L: WordLayout, dy: Double = 0.0, each: (i: Int, x: Float, baseline: Float, up: Double) -> Unit) {
        val waterY = surfaceY(SURFACE_DEPTH, h)
        for (i in WORD.indices) {
            val up = letterUp(i)
            if (up <= 0.001) continue
            val lift = if (m < 0.5) 0.0 else (1 - up) * L.size * 0.22
            val bob = sin(t * 0.0009 + i * 0.85) * L.size * 0.05
            each(i, L.xs[i].f(), (waterY + L.size * 0.36 + bob + dy + lift).f(), up)
        }
    }

    private fun wordmark() {
        // Only around the resting home; sinks away as soon as you dive.
        val fade = band(d, d(0.12, 0.15, 0.175, 0.205), d(0.0, 1.0, 1.0, 0.0))
        if (fade <= 0.001 || Sea.wordmark.at(now) <= 0.001) return
        val L = WordLayout.forWidth(w)
        val size = L.size
        val waterY = surfaceY(SURFACE_DEPTH, h)
        val top = waterY - size * 0.5
        val wd = word(L)
        // Split along the moving crest, so the letters really sit in the swell.
        val below = crestPath().apply { L(w, h); L(0.0, h); Z() }
        val above = crestPath().apply { L(w, top); L(0.0, top); Z() }

        // Under the water: a dim, blurred deep copy...
        c.save()
        c.clipRect(0f, top.f(), w.f(), (top + size).f())
        c.clipPath(below)
        letters(L, dy = 14.0) { i, x, base, up -> drawMask(wd.deep[i], wd.deepPad, wd.ascent, x, base, hexA(WORD_SHADE, 0.35 * fade * up)) }

        // ...then the clear letters, refracted: every row of every letter bends on its own slow wave (the iPhone's shader,
        // in AGSL), tinted from light near the surface to the water's colour, dissolving with depth. Before Android 13,
        // the same tint without the bend.
        val crestBase = surfaceY(d, h) + 6
        val span = size * 0.4
        if (android.os.Build.VERSION.SDK_INT >= 33) refract(L, wd, waterY, crestBase, span, fade) else {
            textP.textSize = size.f()
            letters(L) { i, x, base, up ->
                textP.shader = LinearGradient(0f, crestBase.f(), 0f, (crestBase + span).f(), hexA(WORD_TOP, 0.92 * fade * up),
                    hexA(WORD_DEEP, 0.30 * fade * up), Shader.TileMode.CLAMP)
                textP.color = Color.WHITE
                c.drawText(WORD[i], x, base, textP)
            }
        }
        refrP.shader = null
        textP.shader = null
        c.restore()

        // Above it: solid white, shading to ice blue toward the water, a soft shadow on the sky.
        c.save()
        c.clipRect(0f, top.f(), w.f(), (top + size).f())
        c.clipPath(above)
        letters(L) { i, x, base, up -> drawMask(wd.shadow[i], wd.shadowPad, wd.ascent, x, base + 5, hexA(WORD_SHADOW, 0.28 * fade * up)) }
        val baseline = waterY + size * 0.36
        textP.textSize = size.f()
        textP.shader = LinearGradient(0f, (baseline - size * 0.75).f(), 0f, (waterY + 8).f(),
            intArrayOf(Color.WHITE, hexA(WORD_MIST), hexA(WORD_ICE)), floatArrayOf(0f, 0.72f, 1f), Shader.TileMode.CLAMP)
        letters(L) { i, x, base, up ->
            textP.color = hexA(0xffffff, fade * up)
            c.drawText(WORD[i], x, base, textP)
        }
        textP.shader = null
        c.restore()
    }

    @androidx.annotation.RequiresApi(33)
    private fun refract(L: WordLayout, wd: Word, waterY: Double, crestBase: Double, span: Double, fade: Double) {
        val size = L.size
        val top = waterY - size * 0.5
        val r = refraction as? RuntimeShader ?: RuntimeShader(WORDMARK_AGSL).also { refraction = it }
        val offs = FloatArray(4)
        val ups = FloatArray(4)
        letters(L) { i, _, base, up ->
            offs[i] = (base - (waterY + size * 0.36)).f()
            ups[i] = up.f()
        }
        if (wd.atlasShader.filterMode != android.graphics.BitmapShader.FILTER_MODE_LINEAR) wd.atlasShader.filterMode = android.graphics.BitmapShader.FILTER_MODE_LINEAR
        r.setInputShader("atlas", wd.atlasShader)
        r.setFloatUniform("atlasAt", (waterY + size * 0.36 + wd.ascent).f(), density)
        r.setFloatUniform("offs", offs)
        r.setFloatUniform("ups", ups)
        r.setFloatUniform("bounds", FloatArray(3) { ((L.xs[it] + L.widths[it] + L.xs[it + 1]) / 2).f() })
        r.setFloatUniform("crestBase", crestBase.f())
        r.setFloatUniform("width", w.f())
        r.setFloatUniform("p1", ((t * 0.0019 + 2.4) % (2 * PI)).f())
        r.setFloatUniform("p2", ((-t * 0.00133 + 2.4) % (2 * PI)).f())
        r.setFloatUniform("span", span.f())
        r.setFloatUniform("drift", (size * 0.03).f())
        r.setFloatUniform("amp", (size * 0.05).f())
        r.setFloatUniform("t", ((t * 0.00055 * m) % (2000 * PI)).f())
        r.setFloatUniform("fade", fade.f())
        r.setFloatUniform("topColor", rgb(WORD_TOP))
        r.setFloatUniform("deepColor", rgb(WORD_DEEP))
        refrP.shader = r
        c.drawRect(0f, top.f(), w.f(), (top + size).f(), refrP)
    }

    private fun rgb(v: Int) = floatArrayOf(((v shr 16) and 0xff) / 255f, ((v shr 8) and 0xff) / 255f, (v and 0xff) / 255f, 1f)

    /** A few faint specks on the water under the letters, drifting and twinkling slowly. */
    private fun specks() {
        val fade = Sea.wordmark.at(now) * band(d, d(0.12, 0.15, 0.175, 0.205), d(0.0, 1.0, 1.0, 0.0))
        if (fade <= 0.001) return
        val L = WordLayout.forWidth(w)
        for (i in WORD.indices) for (k in 0 until 3) {
            val seed = (i * 3 + k).toDouble()
            val x = L.xs[i] + L.widths[i] * (0.15 + 0.35 * k) + sin(t * 0.0004 + seed * 2.1) * 3
            val twinkle = 0.5 + 0.5 * sin(t * 0.0012 + seed * 1.7)
            group(fade * (0.1 + 0.2 * twinkle)) { circle(x, crestY(x) + 3 + (k % 2) * 2, 0.7 + ((i + k) % 3) * 0.25, Color.WHITE) }
        }
    }

    // MARK: Open water

    private fun godRays() {
        val op = band(d, d(0.26, 0.42, 0.6, 0.76), d(0.0, 1.0, 0.4, 0.0))
        if (op <= 0) return
        rayImages().forEachIndexed { i, img ->
            val r = rays[i]
            val beam = 0.1 + 0.14 * (0.5 + 0.5 * sin(t * 0.0009 + r.phase * 2))
            val sway = sin(t * r.sway + r.phase) * 26
            maskP.color = hexA(RAY, op * beam * alpha)
            dstR.set((img.left + sway).f(), img.top, (img.left + sway).f() + img.bmp.width / RAY_Q, img.top + img.bmp.height / RAY_Q)
            c.drawBitmap(img.bmp, null, dstR, maskP)
        }
    }

    /** Each ray blurred once per screen size, at half a pixel per point (σ 20 leaves nothing finer): the rays only sway
     *  sideways, so blurring their polygons every frame was most of the dive's cost. */
    private class RayImage(val bmp: android.graphics.Bitmap, val left: Double, val top: Float)
    private var rayCache: Pair<Double, List<RayImage>>? = null

    private fun rayImages(): List<RayImage> {
        rayCache?.let { if (it.first == w * 10_000 + h) return it.second }
        val pad = 60.0 // 3σ
        val blurP = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.WHITE; maskFilter = BlurMaskFilter(((20 - 0.5) / 0.57735).toFloat(), BlurMaskFilter.Blur.NORMAL) }
        val list = rays.map { r ->
            val sx = w * SUN_X
            val topX = sx + r.spread * w * 0.12 // tight near the sun
            val botX = sx + r.spread * w * 0.85 // splayed out at depth
            val p = Path().apply { M(topX - r.w * 0.4, -40.0); L(topX + r.w * 0.4, -40.0); L(botX + r.w * 1.1, h); L(botX - r.w * 1.1, h); Z() }
            val b = android.graphics.RectF().also { p.computeBounds(it, true) }
            val left = b.left - pad
            val top = b.top - pad
            val bmp = android.graphics.Bitmap.createBitmap(((b.width() + pad * 2) * RAY_Q).toInt() + 1, ((b.height() + pad * 2) * RAY_Q).toInt() + 1,
                android.graphics.Bitmap.Config.ALPHA_8)
            Canvas(bmp).let { rc ->
                rc.scale(RAY_Q, RAY_Q)
                rc.translate((-left).toFloat(), (-top).toFloat())
                rc.drawPath(p, blurP)
            }
            RayImage(bmp, left, top.toFloat())
        }
        rayCache = (w * 10_000 + h) to list
        return list
    }

    // A whale and her calf drifting through the abyss.
    private fun whaleLayer() {
        val cfg = whale
        val op = band(d, cfg.appear, d(0.0, 0.9, 0.9, 0.0))
        if (op <= 0) return
        val s = w * cfg.size
        val span = w + s * 3.2
        val prog = mod(t * cfg.speed + cfg.phase, span)
        val x = if (cfg.dir > 0) prog - s * 1.6 else w - prog + s * 1.6
        val y = h * cfg.y + rise(cfg, 3.0) + sin(t * 0.0006 + cfg.phase) * 12
        // The calf swims behind and above, beating faster (2.4 s against 4).
        drawRig(SeaRigs.whale, x - cfg.dir * s * 0.5, y - s * 0.62 + sin(t * 0.0006 + cfg.phase - 1.5) * 4, s / 68, cfg.dir,
            op * 0.9, haze = 0.7, clock = t / 1000 * 1.67)
        drawRig(SeaRigs.whale, x, y, s / 27, cfg.dir, op, haze = 0.7)
    }

    // A manta ray gliding across the twilight boundary.
    private fun mantaLayer() {
        val cfg = manta
        val op = band(d, cfg.appear, d(0.0, 0.9, 0.9, 0.0))
        if (op <= 0) return
        val s = w * cfg.size
        val span = w + s * 3
        val prog = mod(t * cfg.speed + cfg.phase * 8, span)
        val x = if (cfg.dir > 0) prog - s * 1.5 else w - prog + s * 1.5
        val y = h * cfg.y + rise(cfg, 4.0) + sin(t * 0.0008 + cfg.phase) * 14
        // Seen from above: banked toward the way it glides.
        drawRig(SeaRigs.manta, x, y, s * 0.0255, cfg.dir, op, haze = 0.3, rot = -0.6)
    }

    // Fish drift up as you descend; bright reef fish in the shallows, dark ones deep.
    private fun fishLayer(cfg: Swimmer, i: Int) {
        val op = band(d, cfg.appear, d(0.0, 1.0, 1.0, 0.0))
        if (op <= 0) return
        val s = cfg.size
        val x = crossX(cfg, 1.0, 1.5, s)
        val y = h * cfg.y + rise(cfg) + sin(t * 0.002 + cfg.phase) * 7
        if (i < reefFish.size) {
            drawRig(reefFish[i].first, x, y, s / 32, cfg.dir, op, haze = reefFish[i].second, clock = t / 1000 + cfg.phase * 0.37)
            return
        }
        // The deep ones stay silhouettes, with a tail that beats at its joint.
        val body = path().apply {
            oval(this, -s * 0.5, -s * 0.3, s, s * 0.6)
            M(-s * 0.05, -s * 0.26); L(s * 0.14, -s * 0.52); L(s * 0.26, -s * 0.24); Z() // dorsal fin
        }
        val tail = path().apply { M(-s * 0.4, 0.0); L(-s * 0.85, -s * 0.34); L(-s * 0.64, 0.0); L(-s * 0.85, s * 0.34); Z() } // forked
        layered(op, x - s, y - s, x + s, y + s) {
            group(1.0, x, y, cfg.dir) {
                c.save()
                c.translate((-s * 0.42).f(), 0f)
                c.rotate(deg(sin(t * 0.009 + cfg.phase) * 0.26 * min(m, 1.0)))
                c.translate((s * 0.42).f(), 0f)
                fill(tail, cfg.color)
                c.restore()
                fill(body, cfg.color)
                circle(s * 0.28, -s * 0.05, 1.6, hexA(0x0b1a22))
            }
        }
    }

    // Dolphins in the sunlit blue: close enough to glide past the home now and then.
    private fun dolphin(cfg: Swimmer) {
        val op = band(d, cfg.appear, d(0.0, 0.95, 0.95, 0.0))
        if (op <= 0) return
        val s = cfg.size
        val x = crossX(cfg, 4.0, 2.0, s)
        // Porpoising: a long swimming undulation, the nose pitching along it, the tail beating in time.
        val swim = t * 0.0016 + cfg.phase
        val y = h * cfg.y + rise(cfg) + sin(swim) * 16
        drawRig(SeaRigs.dolphin, x, y, s / 38, cfg.dir, op, haze = 0.2, clock = swim * 1.8 / PI, rot = -cos(swim) * 0.12)
    }

    // A sea turtle rowing through the sunlit zone.
    private fun turtleLayer() {
        val cfg = turtle
        val op = band(d, cfg.appear, d(0.0, 0.95, 0.95, 0.0))
        if (op <= 0) return
        val s = cfg.size
        val x = crossX(cfg, 5.0, 2.0, s)
        val y = h * cfg.y + rise(cfg) + sin(t * 0.0011 + cfg.phase) * 10
        drawRig(SeaRigs.turtle, x, y, s / 35, cfg.dir, op, haze = 0.1)
    }

    // A shoal of tiny fish moving as one shimmering cluster.
    private fun shoal(cfg: Swimmer) {
        val op = band(d, cfg.appear, d(0.0, 0.85, 0.85, 0.0))
        if (op <= 0) return
        val s = cfg.size
        val p = path()
        shoalOffsets.forEachIndexed { k, (ox, oy) ->
            val cx = ox.toDouble()
            val cy = oy + sin(t * 0.004 + k) * 3
            oval(p, cx - s * 0.55, cy - s * 0.32, s * 1.1, s * 0.64)
            p.M(cx - s * 0.45, cy); p.L(cx - s * 1.05, cy - s * 0.5); p.L(cx - s * 1.05, cy + s * 0.5); p.Z()
        }
        val prog = mod(t * cfg.speed + cfg.phase, w + 200)
        val x = if (cfg.dir > 0) prog - 90 else w - prog + 90
        group(op, x, h * cfg.y + rise(cfg), cfg.dir) { fill(p, cfg.color) }
    }

    // A bait ball: a ring of tiny fish swirling as one silver vortex.
    private fun baitBallLayer() {
        val cfg = baitBall
        val op = band(d, cfg.appear, d(0.0, 0.9, 0.9, 0.0)) * (0.72 + 0.28 * sin(t * 0.0014 + cfg.phase))
        if (op <= 0) return
        val n = 16
        val r = 62.0
        val s = cfg.size
        val p = path()
        for (k in 0 until n) {
            val dk = k.toDouble()
            val a = t * cfg.speed + dk / n * PI * 2 + sin(t * 0.0009 + dk * 2.1) * 0.18
            val rx = r * (1 + sin(t * 0.0007 + dk) * 0.14)
            val ry = r * 0.58 * (1 + cos(t * 0.0008 + dk * 1.7) * 0.14)
            val cx = cos(a) * rx
            val cy = sin(a) * ry
            val tx = -sin(a) * rx
            val ty = cos(a) * ry // along the orbit
            val len = sqrt(tx * tx + ty * ty)
            val l = if (len == 0.0) 1.0 else len
            val dx = tx / l * s
            val dy = ty / l * s
            val px = -dy * 0.38
            val py = dx * 0.38
            p.M(cx + dx, cy + dy); p.L(cx + px, cy + py); p.L(cx - dx * 1.1, cy - dy * 1.1); p.L(cx - px, cy - py); p.Z()
        }
        val x = w * cfg.x + sin(t * 0.0003 + cfg.phase) * w * 0.16
        val y = h * cfg.y + rise(cfg) + sin(t * 0.0005 + cfg.phase) * 18
        group(op, x, y) { fill(p, rgba(196, 226, 238, 0.9)) }
    }

    // Jellyfish drift and pulse in the twilight and midnight zones.
    private fun jelly(cfg: Swimmer, i: Int) {
        val op = band(d, cfg.appear, d(0.0, 0.9, 0.9, 0.0))
        if (op <= 0) return
        val s = cfg.size
        val k = s / 34
        val clock = t / 1000 + cfg.phase
        // The push: after the bell squeezes it rises, then sinks back (2.8 s, with the bell).
        val u = clock / 2.8 - floor(clock / 2.8)
        fun ease(v: Double) = (1 - cos(PI * v)) / 2
        val lift = (if (u < 0.3) 2 * ease(u / 0.3) else if (u < 0.65) 2 - 12 * ease((u - 0.3) / 0.35) else -10 + 10 * ease((u - 0.65) / 0.35)) * k * min(m, 1.0)
        val x = w * cfg.x + sin(t * cfg.drift + cfg.phase) * 22
        val y = h * 0.5 + rise(cfg) + sin(t * 0.0012 + cfg.phase) * 14 + lift
        group(op * 0.7) { blurred(s * 0.3) { circle(x, y - s * 0.15, s * 0.6, cfg.color) } }
        drawRig(if (i == 1) SeaRigs.moonjelly else SeaRigs.jellyfish, x, y, k, -1.0, op, haze = if (i == 0) 0.1 else 0.3, clock = clock)
    }

    // A cuttlefish hovering through the twilight: its fin skirt ripples, its arms sway.
    private fun squidLayer() {
        val cfg = squid
        val op = band(d, cfg.appear, d(0.0, 0.9, 0.9, 0.0))
        if (op <= 0) return
        val s = cfg.size
        val x = crossX(cfg, 3.0, 2.0, s)
        val y = h * cfg.y + rise(cfg) + sin(t * 0.0013 + cfg.phase) * 9
        drawRig(SeaRigs.cuttlefish, x, y, s / 29, cfg.dir, op, haze = 0.5)
    }

    // Comb jellies: glassy bells with rows of running rainbow lights.
    private fun combJelly(cfg: Swimmer) {
        val op = band(d, cfg.appear, d(0.0, 0.9, 0.9, 0.0))
        if (op <= 0) return
        val s = cfg.size
        val bell = path().apply { oval(this, -s * 0.5, -s * 0.62, s, s * 1.24) }
        val x = w * cfg.x + sin(t * cfg.drift + cfg.phase) * 26
        val y = h * cfg.y + rise(cfg) + sin(t * 0.0009 + cfg.phase) * 12
        group(op, x, y, rot = sin(t * 0.0005 + cfg.phase) * 0.16) {
            blurred(3.0) { fill(bell, rgba(190, 222, 236, 0.14)) }
            stroke(bell, rgba(196, 230, 242, 0.45), 1.2)
            // Bead j on row r belongs to color (j + r) % 3; every bead slides toward the tail.
            val a = s * 0.5
            val b = s * 0.62
            for (ci in 0 until 3) {
                val p = path()
                for (r in combRows.indices) for (j in 0 until 6) if ((j + r) % 3 == ci) {
                    val tt = mod(mod(j / 6.0 + t * 0.00035 + r * 0.17 + cfg.phase, 1.0) + 1, 1.0)
                    val by = -b + tt * b * 2
                    val bulge = sqrt(max(0.0, 1 - (by / b) * (by / b)))
                    oval(p, combRows[r] * a * bulge - 1.6, by - 1.6, 3.2, 3.2)
                }
                fill(p, combColors[ci])
            }
        }
    }

    private fun bubble(cfg: BubbleCfg) {
        val op = band(d, d(0.42, 0.55, 1.0), d(0.0, 0.55, 0.55))
        if (op <= 0) return
        // The depth term makes bubbles rush up as you dive, wrapping in from below.
        val y = h + 30 - mod(t * cfg.speed + cfg.phase + d * h * SEA_PARALLAX * m, h + 60)
        val x = w * cfg.x + sin(t * 0.003 + cfg.phase) * cfg.wobble
        group(op, x, y) { stroke(path().apply { oval(this, -cfg.r, -cfg.r, cfg.r * 2, cfg.r * 2) }, rgba(255, 255, 255, 0.6), 1.2) }
    }

    // Bioluminescent plankton twinkling in the deep.
    private fun glowLayer() {
        val dband = band(d, d(0.55, 0.68, 0.95, 1.0), d(0.0, 1.0, 1.0, 0.3))
        if (dband <= 0) return
        val r0 = (0.8 - d) * h * 4.5 * m
        for (g in glow) {
            val op = dband * (0.35 + 0.65 * (0.5 + 0.5 * sin(t * g[4] + g[3])))
            val x = w * g[0] + sin(t * 0.0006 + g[3]) * 10
            group(op, x, h * g[1] + r0) { circle(0.0, 0.0, g[2], hexA(0x8ffce0)) }
        }
    }

    // Lanternfish: small dark bodies stitched with glowing photophores.
    private fun lanternLayer() {
        val cfg = lanterns
        val op = band(d, cfg.appear, d(0.0, 0.9, 0.9, 0.0))
        if (op <= 0) return
        val s = cfg.size
        val bodies = path()
        val lights = path()
        lanternOffsets.forEachIndexed { k, (ox, oy) ->
            val cx = ox.toDouble()
            val cy = oy + sin(t * 0.004 + k * 1.3) * 2.5
            oval(bodies, cx - s * 0.55, cy - s * 0.3, s * 1.1, s * 0.6)
            bodies.M(cx - s * 0.45, cy); bodies.L(cx - s * 1.0, cy - s * 0.45); bodies.L(cx - s * 1.0, cy + s * 0.45); bodies.Z()
            oval(lights, cx - s * 0.25 - 1.1, cy + s * 0.16 - 1.1, 2.2, 2.2)
            oval(lights, cx + s * 0.2 - 1.1, cy + s * 0.18 - 1.1, 2.2, 2.2)
        }
        val prog = mod(t * cfg.speed + cfg.phase, w + 220)
        val x = if (cfg.dir > 0) prog - 100 else w - prog + 100
        group(op, x, h * cfg.y + rise(cfg), cfg.dir) {
            fill(bodies, rgba(28, 50, 68, 0.95))
            fill(lights, rgba(143, 252, 224, 0.95))
        }
    }

    // A siphonophore: a drifting chain of linked glowing bells.
    private fun siphonophoreLayer() {
        val cfg = siphonophore
        val op = band(d, cfg.appear, d(0.0, 0.75, 0.75, 0.0))
        if (op <= 0) return
        val line = path()
        val beads = path()
        for (i in 0..10) {
            val y = i / 10.0 * cfg.size
            val x = sin(i * 0.8 + t * 0.0012 + cfg.phase) * 9
            if (i == 0) line.M(x, y) else line.L(x, y)
            val r = if (i % 2 == 0) 2.4 else 1.4
            oval(beads, x - r, y - r, r * 2, r * 2)
        }
        val x = w * cfg.x + sin(t * cfg.drift + cfg.phase) * 20
        val y = h * 0.35 + rise(cfg, 5.0) + sin(t * 0.0009 + cfg.phase) * 10
        group(op, x, y) {
            stroke(line, rgba(150, 220, 255, 0.4), 1.5)
            fill(beads, rgba(174, 242, 255, 0.85))
        }
    }

    // The anglerfish: the darkest stretch of the dive gets its lantern.
    private fun anglerLayer() {
        val cfg = angler
        val op = band(d, cfg.appear, d(0.0, 0.95, 0.95, 0.0))
        if (op <= 0) return
        val s = cfg.size
        // An open mouth: upper jaw tip (0.58, -0.06), corner (0.28, 0.07), jutting lower jaw (0.64, 0.24).
        val body = path().apply {
            M(s * 0.58, -s * 0.06)
            Q(s * 0.2, -s * 0.46, -s * 0.16, -s * 0.36)
            Q(-s * 0.52, -s * 0.22, -s * 0.66, -s * 0.02)
            L(-s * 0.66, s * 0.06)
            Q(-s * 0.3, s * 0.4, s * 0.12, s * 0.34)
            Q(s * 0.42, s * 0.31, s * 0.64, s * 0.24)
            L(s * 0.28, s * 0.07)
            Z()
        }
        // Fangs rooted on each jaw, pointing into the gape and interlocking.
        val teeth = path().apply {
            M(s * 0.38, s * 0.027); L(s * 0.44, s * 0.001); L(s * 0.41, s * 0.099); Z()
            M(s * 0.48, -s * 0.017); L(s * 0.54, -s * 0.043); L(s * 0.51, s * 0.055); Z()
            M(s * 0.43, s * 0.141); L(s * 0.49, s * 0.169); L(s * 0.46, s * 0.07); Z()
            M(s * 0.53, s * 0.188); L(s * 0.59, s * 0.216); L(s * 0.56, s * 0.117); Z()
        }
        // The tail fin is its own part, overlapping the joint: it swings 12° each way in 1.4 s.
        val tail = path().apply { M(-s * 0.6, -s * 0.07); L(-s * 0.9, -s * 0.2); Q(-s * 0.8, 0.0, -s * 0.9, s * 0.2); L(-s * 0.6, s * 0.11); Z() }
        val lx = s * 0.52
        val ly = -s * 0.56
        val rod = path().apply { M(s * 0.14, -s * 0.32); Q(s * 0.3, -s * 0.72, lx, ly) } // rooted in the head
        val gesture = min(m, 1.0)
        val x = crossX(cfg, 6.0, 2.0, s)
        val y = h * cfg.y + rise(cfg, 3.5) + sin(t * 0.0009 + cfg.phase) * 9
        group(op, x, y, cfg.dir) {
            c.save()
            c.translate((-s * 0.6).f(), (s * 0.02).f())
            c.rotate(deg(-cos(PI * t / 1400) * 0.21 * gesture))
            c.translate((s * 0.6).f(), (-s * 0.02).f())
            fill(tail, hexA(0x0d1e2c))
            c.restore()
            fill(body, hexA(0x0d1e2c))
            fill(teeth, hexA(0xcfe8f0))
            circle(s * 0.2, -s * 0.14, 2.6, hexA(0x9fd2e2))
            // The rod and its lure sway 7° each way around the rod's base, 3.2 s.
            c.save()
            c.translate((s * 0.14).f(), (-s * 0.32).f())
            c.rotate(deg(-cos(PI * t / 3200 + cfg.phase) * 0.122 * gesture))
            c.translate((-s * 0.14).f(), (s * 0.32).f())
            stroke(rod, rgba(174, 242, 255, 0.65), 2.0, round = true)
            group(0.65 + 0.35 * sin(t * 0.003 + cfg.phase), lx, ly) {
                blurred(10.0) { circle(0.0, 0.0, 8.0, hexA(0xaef2ff)) }
                circle(0.0, 0.0, 3.2, hexA(0xeefcff))
            }
            c.restore()
        }
    }

    // Marine snow: pale specks sinking through the deep, rushing up as you descend.
    private fun marineSnow() {
        val op = band(d, d(0.48, 0.6, 0.96, 1.0), d(0.0, 0.45, 0.45, 0.2))
        if (op <= 0) return
        val p = path()
        val total = h + 40
        for (s in snow) {
            var y = mod(t * s[2] + s[3] - d * h * 5 * m, total)
            if (y < 0) y += total
            y -= 20
            val x = w * s[0] + sin(t * 0.0006 + s[3]) * s[4]
            oval(p, x - s[1], y - s[1], s[1] * 2, s[1] * 2)
        }
        group(op) { fill(p, rgba(224, 240, 248, 0.7)) }
    }

    // A current of glowing motes flowing along a standing wave, a river of light.
    private fun glowRibbon() {
        val op = band(d, d(0.62, 0.72, 0.94, 1.0), d(0.0, 0.9, 0.9, 0.35))
        if (op <= 0) return
        val p = path()
        val span = w + 160
        val yBase = h * 0.5 + (0.82 - d) * h * 5 * m
        for (k in 0 until 26) {
            val x = mod(k / 26.0 * span + t * 0.014, span) - 80
            val y = yBase + sin(x * 0.016 + t * 0.0009) * 34 + sin(x * 0.007 - t * 0.0006) * 18
            val r = 1 + (k % 3) * 0.7
            oval(p, x - r, y - r, r * 2, r * 2)
        }
        group(op) {
            // The halo mote by mote: blurred circles stay on the GPU's fast path, a blurred path doesn't.
            blurred(6.0) {
                for (k in 0 until 26) {
                    val x = mod(k / 26.0 * span + t * 0.014, span) - 80
                    circle(x, yBase + sin(x * 0.016 + t * 0.0009) * 34 + sin(x * 0.007 - t * 0.0006) * 18, 1 + (k % 3) * 0.7, rgba(143, 252, 224, 0.5))
                }
            }
            fill(p, rgba(214, 255, 244, 0.9))
        }
    }

    // On the exhale you sink and the filaments glide up past you; on the inhale a few drift back down, fainter.
    private fun breath() {
        val amp = Sea.breathAmp.at(now)
        if (amp <= 0) return
        val bt = Sea.breathT.at(now)
        val up = Sea.breathDir >= 0
        for (s in breathStreaks) {
            val u = ((bt - s.d) / s.dur).coerceIn(0.0, 1.0)
            val op = sin(PI * u) * amp * (if (up || s.inhale) 1 else 0) * 0.26 * (0.4 + 0.6 * m)
            if (op <= 0) continue
            val travel = (if (up) h * 0.5 else h * 0.3) * (0.5 + 0.5 * m)
            val y0 = if (up) h * (0.45 + s.sf * 0.45) else h * (0.1 + s.sf * 0.35)
            val y = if (up) y0 - u * travel else y0 + u * travel
            val sway = sin(u * PI * 2 + s.sf * 7) * 3
            val p = path().apply { M(0.0, -s.len / 2); L(0.0, s.len / 2) }
            group(op, w * s.x + sway, y, sy = 0.7 + sin(PI * u) * 0.5) { stroke(p, hexA(0xdbf3ff), s.w, round = true) }
        }
    }

    // MARK: Seabed and reef

    private fun seabed() {
        // Faded as one composite, so the sand's edge never shows through the pieces.
        val op = band(d, d(0.9, 0.96, 1.0), d(0.0, 1.0, 1.0))
        if (op <= 0) return
        if (op >= 1) seabedContent() else layered(op, 0.0, 0.0, w, h) { seabedContent() }
    }

    /** Garden eels easing in and out of their burrows, and the crab: the reef's permanent residents. */
    private fun drawResidents(top: Double) {
        val eelPath = path()
        eels.forEachIndexed { i, (fx, eh, phase) ->
            val x = w * fx
            val base = top + 26 + i * 2
            val hh = eh * (0.55 + 0.45 * sin(t * 0.00042 + phase * 2))
            eelPath.M(x, base)
            eelPath.Q(x + sin(t * 0.0016 + phase) * 5, base - hh * 0.55, x + sin(t * 0.0011 + phase * 1.7) * 8, base - hh)
        }
        stroke(eelPath, hexA(0x9fb08e), 3.0, round = true)

        val legs = path()
        for (i in -1..1) {
            val di = i.toDouble()
            val lift = sin(t * 0.004 + di * 2) * 1.5
            legs.M(-6 + di * 2, 2.0); legs.Q(-12 + di * 3, 6 + lift, -15 + di * 3, 10.0)
            legs.M(6 - di * 2, 2.0); legs.Q(12 - di * 3, 6 - lift, 15 - di * 3, 10.0)
        }
        group(1.0, w * 0.78 + sin(t * 0.0004) * 24, top + 30) {
            stroke(legs, hexA(0xb34a36), 2.0, round = true)
            circle(0.0, 0.0, 7.0, hexA(0xcf5a3f))
            circle(-8.0, -3.0, 2.6, hexA(0xcf5a3f))
            circle(8.0, -3.0, 2.6, hexA(0xcf5a3f))
            circle(-3.0, -2.0, 1.1, hexA(0x2a1208))
            circle(3.0, -2.0, 1.1, hexA(0x2a1208))
        }
    }

    private fun seabedContent() {
        // Surfaces on the final stretch and sits high, so the copy rests on sand.
        val top = sandTop(d, h)
        val sand = path()
        sand.M(0.0, top + 14)
        for (i in 0..14) {
            val fx = i / 14.0
            sand.L(fx * w, top + sin(fx * PI * 3) * 10)
        }
        sand.L(w, h); sand.L(0.0, h); sand.Z()
        fillShader(sand, LinearGradient(0f, (top - 10).f(), 0f, h.f(), hexA(0xe8c878), hexA(0xc79a4e), Shader.TileMode.CLAMP))

        // The eels and the crab live behind every piece.
        if (residents) drawResidents(top)

        // Your pieces, back row first. At the very bottom of a ride the front row washes into the sand (never vanishes:
        // nothing on your reef goes away, and it stays solid), so the questions over it stay readable.
        val wash = band(d, d(0.98, 0.995), d(0.0, 0.72))
        val spots = reefSpots(w, top)
        for (i in spots.indices) {
            if (i >= reef.size || reef[i].isEmpty()) continue
            val (sx, base, k) = spots[i]
            val id = reef[i]
            val swims = id in reefSwimmers
            val image = Reef.piece(id)?.image ?: id
            val y = base + if (swims) sin(t * 0.0012 + i) * 3 - 8 * k else 0.0
            val washed = i >= 3 && wash > 0
            if (washed) c.saveLayer((sx - 30 * k).f(), (base - 60 * k).f(), (sx + 30 * k).f(), (base + 10 * k).f(), null)
            if (!swims) fill(path().apply { oval(this, sx - 17 * k, base - 3 * k, 34 * k, 7 * k) }, rgba(36, 23, 4, 0.12))
            val rig = if (swims) SeaRigs.byName[image] else null
            if (rig != null) {
                // A placed swimmer swims in place, gently (the image's centre is 20 units above its base).
                drawRig(rig, sx, y - 20 * k, k, -1.0, 1.0, clock = t / 1000 * 0.7 + i, amp = 0.6)
            } else {
                val dr = drawables.getOrPut(image) { res.getDrawable(pieceDrawable(image), null) }
                c.save()
                c.translate(sx.f(), y.f())
                c.scale(k.f(), k.f())
                if (!swims) c.rotate(deg(sin(t * 0.0015 + i * 1.7) * 0.035))
                dr.setBounds(-24, -44, 24, 4)
                dr.alpha = a255(alpha)
                dr.draw(c)
                c.restore()
            }
            if (washed) {
                atopP.color = hexA(0xdcb469, wash)
                c.drawRect((sx - 30 * k).f(), (base - 60 * k).f(), (sx + 30 * k).f(), (base + 10 * k).f(), atopP)
                c.restore()
            }
        }
    }

    private fun speedStreaks() {
        val op = Sea.surge.at(now) * 0.35
        if (op <= 0) return
        for (s in streaks) {
            val total = h + s.len + 60
            val base = mod(t * s.speed + s.phase * 40, total)
            val y = if (Sea.direction >= 0) h + 30 - base else base - s.len - 30
            val p = path().apply { M(0.0, 0.0); L(0.0, s.len) }
            group(op, w * s.x, y) { stroke(p, hexA(0xdbf3ff), s.w, round = true) }
        }
    }

}
