package com.garnierlenny.surf

import android.content.Context
import android.os.Build
import android.os.Vibrator
import android.os.VibratorManager
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInVertically
import androidx.compose.animation.slideOutVertically
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.imePadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontFamily
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import kotlinx.coroutines.Job
import kotlinx.coroutines.delay
import kotlinx.coroutines.launch
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.pow
import kotlin.math.roundToInt
import kotlin.math.sin

// The first run, short for Android's first build: the wave under your thumb, what you ride, a note for the hard moment,
// and the seabed. Each step dives deeper, as on the iPhone (the same depths and inks as its steps 1, 3, 9 and 11).

private enum class Step(val at: Int) { feel(0), urges(2), future(8), arrival(10) }

/** Each step's ink, matched to the sea behind it: dark ink on the sky, light in the water, sand ink on the seabed. */
private class Scheme(val ink: Color, val inkDim: Color, val accent: Color, val line: Color)
private val schemes = mapOf(
    Step.feel to Scheme(Color(0xFF0A2A3A), Color(0xFF35617A), Color(0xFF0E6F96), Color(0xFFA9CFE0)),
    Step.urges to Scheme(Color(0xFFF2FBFE), Color(0xFFCFEAF4), Color(0xFF7FE6F2), Color.White.copy(alpha = 0.35f)),
    Step.future to Scheme(Color(0xFFEAF4FB), Color(0xFF8FB0C6), Color(0xFF5AD1E6), Color(0xFF1B4761)),
    Step.arrival to Scheme(Color(0xFF241704), Color(0xFF5A4522), Color(0xFF0E6F57), Color(0xFFB8974E)),
)

/** From the surface (the water you touch first) down to the seabed. */
private fun depth(s: Step) = SURFACE_DEPTH + (1 - SURFACE_DEPTH) * s.at / 10.0

@Composable
fun Onboarding(onSurface: (ride: Boolean) -> Unit) {
    val steps = Step.entries
    var index by remember { mutableIntStateOf(0) }
    var shown by remember { mutableStateOf<Int?>(null) } // the step on screen; null mid-dive
    var dir by remember { mutableIntStateOf(1) }
    var diving by remember { mutableStateOf(false) }
    var surfacing by remember { mutableStateOf(false) }
    var felt by remember { mutableStateOf(false) } // the first wave under your thumb has passed
    var stage by remember { mutableStateOf<String?>(null) } // what that wave is doing, while you hold it
    var note by remember { mutableStateOf("") }
    var frame by remember { mutableLongStateOf(0L) }
    val scope = rememberCoroutineScope()
    val sc = schemes.getValue(steps[index])

    LaunchedEffect(Unit) {
        // Start the journey at the surface, from wherever the sea is.
        Sea.surge.set(0.0)
        Sea.direction = -1.0
        dir = -1
        Sea.depth.to(depth(Step.feel), 1500.0, Easing.inOutCubic)
        shown = 0
        while (true) withFrameNanos { frame = it }
    }

    fun go(delta: Int) {
        val target = index + delta
        if (diving || target !in steps.indices) return
        Sea.direction = delta.toDouble()
        dir = delta
        if (delta > 0) Haptic.medium() else Haptic.soft()
        diving = true
        shown = null
        Sea.surge.run(listOf(Driven.Seg(1.0, 320.0, Easing.inCubic), Driven.Seg(0.0, 360.0, Easing.outCubic)))
        Sea.depth.to(depth(steps[target]), 680.0, Easing.inOutCubic)
        scope.launch {
            delay(560)
            index = target
            shown = target
            diving = false
        }
    }

    fun surface(ms: Long, ride: Boolean) {
        if (surfacing) return
        surfacing = true
        Sea.direction = -1.0
        Sea.depth.to(SURFACE_DEPTH, ms.toDouble(), Easing.inOutCubic)
        scope.launch {
            delay(ms)
            onSurface(ride)
        }
    }

    fun seal() {
        if (note.isNotBlank()) {
            Haptic.soft()
            Store.addFutureNote(note, "calm")
        }
        go(1)
    }

    BackHandler(index > 0 && !surfacing) { go(-1) }

    val chrome by animateFloatAsState(if (surfacing) 0f else 1f, tween(250), label = "chrome")
    val px = androidx.compose.ui.platform.LocalDensity.current.density
    Column(Modifier.fillMaxSize().systemBarsPadding().imePadding().padding(start = 28.dp, end = 28.dp, top = 16.dp, bottom = 24.dp)
        .graphicsLayer { alpha = chrome }) {
        // The progress and Skip fade out during each plunge.
        Row(Modifier.graphicsLayer {
            @Suppress("UNUSED_EXPRESSION") frame
            alpha = (1 - Sea.surge.at(nowMs())).toFloat()
        }, verticalAlignment = Alignment.CenterVertically) {
            Row(Modifier.weight(1f).semantics { contentDescription = "Step ${index + 1} of ${steps.size}" },
                horizontalArrangement = Arrangement.spacedBy(5.dp)) {
                steps.indices.forEach { i -> Box(Modifier.weight(1f).height(3.dp).clip(CircleShape).background(if (i <= index) sc.accent else sc.line)) }
            }
            T("Skip", 15, Semi, sc.inkDim, Modifier.padding(start = 4.dp).bare { surface(1100, false) }.padding(12.dp))
        }
        AnimatedContent(shown, Modifier.weight(1f).fillMaxWidth(), label = "step", transitionSpec = {
            val d = dir
            (slideInVertically(tween(340, easing = CubicBezierEasing(0.215f, 0.61f, 0.355f, 1f))) { (d * 34 * px).roundToInt() } + fadeIn(tween(340))) togetherWith
                (slideOutVertically(tween(240, easing = CubicBezierEasing(0.55f, 0.055f, 0.675f, 0.19f))) { (-d * 34 * px).roundToInt() } + fadeOut(tween(240)))
        }) { s ->
            if (s == null) Box(Modifier.fillMaxSize()) else {
                val step = steps[s]
                val k = schemes.getValue(step)
                Column(Modifier.fillMaxSize()) {
                    Column(Modifier.weight(1f).fillMaxWidth().verticalScroll(rememberScrollState()).padding(vertical = 24.dp),
                        verticalArrangement = Arrangement.Center) {
                        when (step) {
                            Step.feel -> {
                                // Once your thumb is down, the wave's stages take the title's place: up here, not under it.
                                Box {
                                    Column(Modifier.graphicsLayer { alpha = if (stage == null) 1f else 0f }) {
                                        H1(if (felt) "It passed." else "An urge\nis a wave.", k.ink)
                                        Lede(if (felt) "Every wave goes down, and you just rode your first. This ocean is yours now. Every wave you ride brings it to life."
                                        else "Put your thumb on the water and feel one rise. Don’t do anything. Just watch.", k)
                                    }
                                    Crossfade(stage, animationSpec = tween(400), label = "stage") { st ->
                                        if (st != null) T(st, 32, Heavy, k.ink, lh = 36, tracking = -0.4)
                                    }
                                }
                                FeelWave({ stage = it }) { felt = true }
                            }
                            Step.urges -> {
                                Kicker("What you ride", k.accent)
                                H1("What do you\nwant to surf?", k.ink)
                                Hint("Pick any. You can change this later.", k)
                                FlowRow(Modifier.padding(top = 22.dp), horizontalArrangement = Arrangement.spacedBy(10.dp),
                                    verticalArrangement = Arrangement.spacedBy(10.dp)) {
                                    UrgeType.entries.forEach { u -> Chip(u.label, u in Store.s.selectedUrges, k) { Store.toggleUrge(u) } }
                                }
                                Hint("Only this phone will ever know what you pick.", k, Modifier.padding(top = 8.dp))
                            }
                            Step.future -> {
                                Kicker("A note for the hard moment", k.accent)
                                H1("Write to your\nfuture self.", k.ink)
                                Lede("Seal it, and it waits for you at the peak of every wave.", k)
                                Box(Modifier.padding(top = 20.dp).rotate(-1.5f).shadow(12.dp, RoundedCornerShape(18.dp))
                                    .background(Color(0xFFFFF3D6), RoundedCornerShape(18.dp)).fillMaxWidth().heightIn(min = 120.dp).padding(18.dp)) {
                                    val ink = Color(0xFF43321A)
                                    val style = TextStyle(fontFamily = FontFamily.Serif, fontWeight = Semi, fontSize = 18.sp, color = ink)
                                    if (note.isEmpty()) androidx.compose.material3.Text("You’ve got this. Remember why you started…",
                                        style = style.copy(color = ink.copy(alpha = 0.45f)))
                                    BasicTextField(note, { note = it }, Modifier.fillMaxWidth(), textStyle = style, cursorBrush = SolidColor(Color(0xFF8A5A1E)))
                                }
                            }
                            Step.arrival -> {
                                Kicker("You’ve seen the deep", k.accent)
                                H1("Your sea\nis ready.", k.ink)
                                Lede("When the next urge rises, open Surf and ride it: 90 seconds, breathing with the sea.", k)
                            }
                        }
                    }
                    if (step != Step.feel || felt) Row(verticalAlignment = Alignment.CenterVertically) {
                        if (s > 0) T("Back", 16, Bold, k.inkDim, Modifier.bare { go(-1) }.padding(horizontal = 14.dp, vertical = 20.dp))
                        CTA(when (step) {
                            Step.feel -> "Make it mine"
                            Step.future -> if (note.isBlank()) "Skip this" else "Seal it"
                            Step.arrival -> "Rise to the surface"
                            else -> "Continue"
                        }, Modifier.weight(1f), color = if (step == Step.feel) Ocean.crest else k.accent) {
                            when (step) {
                                Step.arrival -> { Haptic.success(); surface(2600, false) }
                                Step.future -> seal()
                                else -> go(1)
                            }
                        }
                    }
                    // People often install mid-craving: help first, setup later.
                    if (step == Step.feel) T("An urge right now? Ride a wave first", 15, Semi, Color.White.copy(alpha = 0.8f),
                        Modifier.fillMaxWidth().padding(top = 4.dp).bare { surface(1100, true) }.padding(vertical = 12.dp), align = TextAlign.Center)
                }
            }
        }
    }
}

@Composable
private fun Lede(text: String, k: Scheme) = T(text, 18, color = k.inkDim, modifier = Modifier.padding(top = 16.dp), lh = 27)

@Composable
private fun Hint(text: String, k: Scheme, modifier: Modifier = Modifier.padding(top = 12.dp)) = T(text, 14, Semi, k.inkDim, modifier)

@Composable
private fun Chip(label: String, on: Boolean, k: Scheme, toggle: () -> Unit) {
    Box(Modifier.clip(CircleShape).background(if (on) k.accent else Color.Transparent)
        .border(1.5.dp, if (on) k.accent else k.line, CircleShape)
        .bare { Haptic.selection(); toggle() }
        .semantics { contentDescription = label + if (on) ", selected" else "" }
        .padding(horizontal = 18.dp, vertical = 11.dp)) {
        T(label, 16, Semi, if (on) Ocean.bgDeep else k.ink)
    }
}

// MARK: - The wave under your thumb (FeelWave.swift): an urge rises under it, crests, and falls away. It always goes down.

private const val FEEL_SECONDS = 12.0
private const val CREST_AT = 5.5

/** 0 → 1 at the crest → 0, smooth. */
private fun pull(t: Double): Double = when {
    t <= 0 || t >= FEEL_SECONDS -> 0.0
    t < CREST_AT -> sin(PI / 2 * t / CREST_AT).pow(2)
    else -> cos(PI / 2 * (t - CREST_AT) / (FEEL_SECONDS - CREST_AT)).pow(2)
}

private val captions = listOf(
    2.0 to "An urge is coming.",
    4.5 to "It gets louder.\n“Just once. Right now.”",
    7.0 to "The peak.\nIt feels like it will never stop.",
    10.0 to "It’s falling.\nYou didn’t do a thing.",
    FEEL_SECONDS to "Almost gone.",
)

private fun vibrator(context: Context): Vibrator? =
    if (Build.VERSION.SDK_INT >= 31) context.getSystemService(VibratorManager::class.java)?.defaultVibrator
    else @Suppress("DEPRECATION") context.getSystemService(Vibrator::class.java)

@Composable
private fun FeelWave(setStage: (String?) -> Unit, onPassed: () -> Unit) {
    val context = LocalContext.current
    val vib = remember { vibrator(context) }
    val scope = rememberCoroutineScope()
    var holding by remember { mutableStateOf(false) }
    var elapsed by remember { mutableDoubleStateOf(0.0) } // seconds ridden, frozen while the thumb is off
    var since by remember { mutableDoubleStateOf(0.0) }
    var passed by remember { mutableStateOf(false) }
    var ending by remember { mutableStateOf<Job?>(null) }
    var frame by remember { mutableLongStateOf(0L) }

    fun now(): Double = if (passed) FEEL_SECONDS else if (holding) minOf(elapsed + (nowMs() - since) / 1000, FEEL_SECONDS) else elapsed
    fun calm() { Sea.urge = 0.0; Sea.quake = 0.0 }

    fun finish() {
        if (passed) return
        passed = true
        holding = false
        elapsed = FEEL_SECONDS
        vib?.cancel()
        calm()
        setStage(null)
        Haptic.soft()
        onPassed()
    }

    LaunchedEffect(holding) {
        while (holding) withFrameNanos {
            frame = it
            val t = now()
            val f = pull(t)
            Sea.urge = f
            Sea.urgeX = 1 - t / FEEL_SECONDS
            Sea.quake = f
            setStage(captions.firstOrNull { (until, _) -> t < until }?.second)
        }
        if (!passed && elapsed > 0) setStage("It’s still here.\nDon’t look away.")
    }
    DisposableEffect(Unit) { onDispose { vib?.cancel(); calm() } }

    fun press() {
        if (holding || passed) return
        holding = true
        since = nowMs()
        Haptic.urge(vib, elapsed, ::pull, FEEL_SECONDS)
        val left = FEEL_SECONDS - elapsed
        ending = scope.launch {
            delay((left * 1000).toLong())
            finish()
        }
    }

    fun release() {
        if (!holding || passed) return
        elapsed += (nowMs() - since) / 1000
        holding = false
        ending?.cancel()
        vib?.cancel()
        Sea.quake = 0.0 // the wave hangs where it is; only the shaking stops
    }

    val scale by animateFloatAsState(if (holding) 1.06f else 1f, tween(200, easing = CubicBezierEasing(0.23f, 1f, 0.32f, 1f)), label = "ring")
    val hint by animateFloatAsState(if (!holding && elapsed == 0.0 && !passed) 1f else 0f, tween(300), label = "hint")
    Box(Modifier.fillMaxWidth().heightIn(min = 320.dp)
        .semantics { contentDescription = if (passed) "The wave passed" else "Hold your thumb on the water" }, contentAlignment = Alignment.Center) {
        Box(Modifier.size(124.dp).pointerInput(Unit) {
            awaitEachGesture {
                awaitFirstDown()
                press()
                do { val e = awaitPointerEvent() } while (e.changes.any { it.pressed })
                release()
            }
        }, contentAlignment = Alignment.Center) {
            Canvas(Modifier.size(92.dp).graphicsLayer { scaleX = scale; scaleY = scale }) {
                @Suppress("UNUSED_EXPRESSION") frame
                val u = density
                val r = 38 * u
                val c = center
                drawCircle(Color.White.copy(alpha = if (holding) 0.28f else 0.18f), r, c)
                drawCircle(Color.White, r - 1 * u, c, style = Stroke(2 * u))
                drawCircle(Color.White.copy(alpha = 0.2f), r + 8 * u, c, style = Stroke(4 * u))
                val p = (now() / FEEL_SECONDS).toFloat()
                if (p > 0) drawArc(Ocean.crest, -90f, 360f * p, false, Offset(c.x - r - 8 * u, c.y - r - 8 * u),
                    Size((r + 8 * u) * 2, (r + 8 * u) * 2), style = Stroke(4 * u, cap = StrokeCap.Round))
            }
            if (passed) Icon(Glyph.check, 30.dp, Ocean.crest)
        }
        T("Hold here", 15, Semi, Color.White, Modifier.offset(y = 84.dp).graphicsLayer { alpha = hint }, shadow = 0.35)
    }
}
