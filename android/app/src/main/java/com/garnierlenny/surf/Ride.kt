package com.garnierlenny.surf

import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.Crossfade
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableIntStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.PathMeasure
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.delay
import kotlinx.coroutines.isActive
import kotlinx.coroutines.launch
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow

// The ride (RideView.swift): 90 seconds where your breath carries you from the surface to the seabed, then a quiet
// arrival, two honest ratings, naming the pull and the outcome on one screen, and last the reveal and the piece: the
// ending is what people remember, so nothing is asked after it.

private const val END_DEPTH = 1.0
// You float up a little on the inhale and sink on the exhale; the net per cycle is derived from the pace so any pace
// lands on the seabed at exactly the dive's length.
private const val LIFT = 0.01

private val microTexts = listOf(
    "Where do you feel it in your body?",
    "You don’t have to push it away.",
    "Notice it. It’s already changing.",
    "You don’t have to act on it.",
    "Let it rise, and let it fall.",
    "Deeper now. It’s quieter down here.",
)

/** Milestone waves get their own headline; otherwise the ending picks it. Both are wins. */
private fun headline(n: Int, early: Boolean, seconds: Int) = when (n) {
    1 -> "Your first wave.\nIt counts forever."
    5 -> "Five waves ridden.\nThis is becoming yours."
    10 -> "Ten waves.\nYou keep showing up."
    25 -> "Twenty-five waves.\nLook at your reef."
    50 -> "Fifty waves.\nYou changed the tide."
    else -> if (early) "The wave broke\nbefore you did." else diveLabel(seconds).replaceFirstChar { it.uppercase() } + ".\nYou stayed."
}

private enum class Phase { diving, arrival, strength, now, temptation, reveal, piece }

@Composable
fun RideScreen(onSand: (Boolean) -> Unit, onDone: () -> Unit) {
    val rideSeconds = 90 // 3 and 5 minutes come with Deep, later
    var phase by remember { mutableStateOf(Phase.diving) }
    var before by remember { mutableStateOf<Int?>(null) }
    var after by remember { mutableStateOf<Int?>(null) }
    var urge by remember { mutableStateOf<UrgeType?>(null) }
    var inhale by remember { mutableStateOf(true) }
    var microIdx by remember { mutableIntStateOf(0) }
    var elapsed by remember { mutableIntStateOf(0) }
    var early by remember { mutableStateOf(false) }
    val fill = remember { Driven(0.15) } // the pacer: 1 = full lungs, 0.15 = empty
    var landed by remember { mutableStateOf(emptyList<Piece>()) }
    var onReef by remember { mutableStateOf(false) }
    var owned by remember { mutableIntStateOf(0) }
    var outcome by remember { mutableStateOf<Outcome?>(null) }
    val waveNo = remember { Store.s.entries.size + 1 } // this wave's number, fixed before it is saved
    var frame by remember { mutableLongStateOf(0L) }

    LaunchedEffect(phase) { onSand(phase != Phase.diving) }
    LaunchedEffect(phase == Phase.diving) { if (phase == Phase.diving) while (true) withFrameNanos { frame = it } }

    LaunchedEffect(phase) {
        when (phase) {
            Phase.diving -> coroutineScope {
                Haptic.success()
                val s = Store.s
                val pace = "${s.breathInSec}-${s.breathOutSec}"
                if (pace !in s.pacesTried) Store.update { it.copy(pacesTried = it.pacesTried + pace) }
                val inMs = s.breathInSec * 1000.0
                val outMs = s.breathOutSec * 1000.0
                val net = (END_DEPTH - SURFACE_DEPTH) / max(1.0, rideSeconds * 1000 / (inMs + outMs))
                Sea.depth.set(SURFACE_DEPTH)
                val breathing = launch {
                    var base = SURFACE_DEPTH
                    var breatheIn = true
                    while (isActive) {
                        inhale = breatheIn
                        if (breatheIn) {
                            Haptic.soft()
                            Sea.breathAmp.set(0.0) // still water while you float back up
                            fill.to(1.0, inMs, Easing.inOutSin)
                            Sea.depth.to(max(0.0, base - LIFT), inMs, Easing.inOutSin)
                            delay(inMs.toLong())
                        } else {
                            // Sinking: the water glides up past you, filaments with it.
                            Sea.breathDir = 1.0
                            Sea.breathAmp.set(1.0)
                            Sea.breathT.set(0.0)
                            Sea.breathT.to(1.0, outMs, Easing.linear)
                            fill.to(0.15, outMs, Easing.inOutSin)
                            base = min(END_DEPTH, base + net)
                            Sea.depth.to(base, outMs, Easing.inOutSin)
                            delay(outMs.toLong())
                        }
                        breatheIn = !breatheIn
                    }
                }
                while (isActive) {
                    delay(1000)
                    elapsed += 1
                    microIdx = (elapsed / 15) % microTexts.size
                    if (elapsed >= rideSeconds) {
                        early = false
                        breathing.cancel()
                        Sea.breathAmp.to(0.0, 400.0)
                        Sea.depth.to(END_DEPTH, 900.0, Easing.inOutCubic)
                        phase = Phase.arrival
                        break
                    }
                }
            }
            Phase.arrival -> {
                // A quiet moment on the sand before any question is asked.
                delay(700)
                Haptic.soft()
                delay(2200)
                phase = Phase.strength
            }
            Phase.reveal -> {
                // The phone applauds in three quiet taps.
                delay(350); Haptic.soft()
                delay(2430); Haptic.selection()
                delay(1570); Haptic.success()
            }
            else -> {}
        }
    }

    fun commit(o: Outcome) {
        Haptic.success()
        outcome = o
        val e = Store.addEntry(urge ?: UrgeType.custom, before ?: 0, after ?: 0, o, elapsed)
        // The piece this wave earned lands next; it takes an empty slot by itself.
        var c = Reef.collect(Store.s)
        landed = c.earned(e.id)
        val best = landed.firstOrNull()
        if (best != null && Store.s.reefSlots != null) {
            val slots = Reef.placed(Store.s, c)
            val empty = slots.indexOf("")
            if (best.id !in slots && empty >= 0) Store.place(best.id, empty)
            c = Reef.collect(Store.s)
        }
        onReef = best != null && best.id in Reef.placed(Store.s, c)
        owned = c.owned
        phase = Phase.reveal
    }

    fun endEarly() {
        early = true
        Sea.breathAmp.to(0.0, 400.0)
        Sea.depth.to(1.0, 1800.0, Easing.inOutCubic)
        phase = Phase.arrival
    }

    AnimatedContent(phase, Modifier.fillMaxSize().systemBarsPadding().padding(start = 28.dp, end = 28.dp, top = 24.dp, bottom = 28.dp),
        transitionSpec = { fadeIn(tween(400)) togetherWith fadeOut(tween(if (initialState == Phase.diving) 500 else 0)) },
        label = "ride") { p ->
        when (p) {
            Phase.diving -> Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
                Box(Modifier.fillMaxWidth(), contentAlignment = Alignment.TopEnd) {
                    Box(Modifier.alpha(0.75f)) { Orb(Glyph.close, "Close", onClick = onDone) }
                }
                Spacer(Modifier.weight(1f))
                LungBar(fill, frame)
                T(if (inhale) "Breathe in" else "Breathe out", 16, Semi, Ocean.crest, Modifier.padding(top = 20.dp), tracking = 0.5, shadow = 0.4)
                Spacer(Modifier.weight(1f))
                val notes = Store.s.futureNotes
                // The note you left yourself, shown at the peak in place of one line; a different one each wave.
                val peak = if (elapsed in 45..59 && notes.isNotEmpty()) notes[(waveNo - 1) % notes.size].text else null
                Crossfade(peak ?: microTexts[microIdx], animationSpec = tween(800), label = "micro") { line ->
                    if (line == peak) Column(horizontalAlignment = Alignment.CenterHorizontally) {
                        T("FROM YOU, EARLIER", 13, Bold, Ocean.crest, tracking = 1.2, shadow = 0.4)
                        T("“$line”", 20, Semi, Ocean.text, Modifier.padding(top = 8.dp), lh = 28, tracking = -0.2, align = TextAlign.Center,
                            shadow = 0.4, maxLines = 6)
                    } else T(line, 20, Medium, Ocean.textDim.copy(alpha = 0.9f), lh = 28, tracking = -0.2, align = TextAlign.Center, shadow = 0.4)
                }
                Spacer(Modifier.height(28.dp))
                Row(Modifier.fillMaxWidth().bare(onClick = ::endEarly).padding(vertical = 12.dp),
                    horizontalArrangement = Arrangement.Center, verticalAlignment = Alignment.CenterVertically) {
                    T("The urge passed", 17, Bold, Ocean.crest)
                    Icon(Glyph.arrowRight, 15.dp, Ocean.crest, Modifier.padding(start = 6.dp))
                }
            }
            Phase.arrival -> Box(Modifier.fillMaxSize(), contentAlignment = Alignment.Center) {
                T("You made it\nto the bottom.", 34, Heavy, Ocean.sandInk, Modifier.enter(700, 500, 25f), lh = 41, tracking = -0.7,
                    align = TextAlign.Center)
            }
            Phase.strength -> Rating("Looking back", "How strong was\nthe pull?", before, null, { before = it }) { phase = Phase.now }
            Phase.now -> Rating("Right now", "And where\nis it now?", after, before, { after = it }) {
                // One urge picked in the first run: it's already named.
                if (urge == null && Store.s.selectedUrges.size == 1) urge = Store.s.selectedUrges[0]
                phase = Phase.temptation
            }
            Phase.temptation -> Column(Modifier.fillMaxSize()) {
                // Naming the pull and the outcome share one screen, so the reveal ends the ride.
                Spacer(Modifier.weight(1f))
                Kicker("Name it", Ocean.sandAccent)
                H1("What was\npulling at you?")
                FlowRow(Modifier.padding(top = 26.dp), horizontalArrangement = Arrangement.spacedBy(10.dp),
                    verticalArrangement = Arrangement.spacedBy(10.dp)) {
                    UrgeType.entries.forEach { u ->
                        val on = urge == u
                        Box(Modifier
                            .clip(CircleShape)
                            .background(if (on) Ocean.sandAccent else Color(6, 22, 34).copy(alpha = 0.5f))
                            .border(1.5.dp, if (on) Ocean.sandAccent else Ocean.surfaceLine, CircleShape)
                            .bare { Haptic.selection(); urge = u }
                            .semantics { stateDescription = if (on) "Selected" else "" }
                            .padding(horizontal = 20.dp, vertical = 12.dp)) {
                            T(u.label, 16, Semi, if (on) Color.White else Ocean.text)
                        }
                    }
                }
                Spacer(Modifier.weight(1f))
                Column(Modifier.fillMaxWidth().alpha(if (urge == null) 0.3f else 1f), horizontalAlignment = Alignment.CenterHorizontally) {
                    T("Honestly, did you ride it out?", 15, Bold, Ocean.sandDim, Modifier.padding(bottom = 16.dp))
                    CTA("I surfed it", enabled = urge != null) { commit(Outcome.surfed) }
                    T("I gave in this time · no shame", 15, Semi, Ocean.sandDim,
                        Modifier.padding(top = 4.dp).bare(enabled = urge != null) { commit(Outcome.wiped) }.padding(12.dp), align = TextAlign.Center)
                }
            }
            Phase.reveal -> {
                val b = before ?: 0
                val a = after ?: 0
                Column(Modifier.fillMaxSize()) {
                    Spacer(Modifier.weight(1f))
                    T(headline(waveNo, early, rideSeconds), 40, Heavy, Ocean.sandInk, Modifier.enter(600, 300, 25f), lh = 46, tracking = -0.8)
                    RevealWave(b, a, Modifier.padding(top = 26.dp).enter(300, 1150))
                    T(when {
                        outcome == Outcome.wiped -> "You gave in this time, and you still came here. That counts."
                        a < b -> "The wave passed. You didn’t."
                        a == b -> "It held, and you held with it. That still counts."
                        else -> "Some waves are bigger. You still stayed with it."
                    }, 21, Semi, Ocean.sandDim, Modifier.padding(top = 24.dp).enter(500, 3250, 25f), lh = 29)
                    T("WAVE No. $waveNo · ${elapsed}S RIDDEN", 12, Heavy, Color(36, 23, 4).copy(alpha = 0.45f),
                        Modifier.padding(top = 16.dp).enter(500, 3750), tracking = 1.6)
                    Spacer(Modifier.weight(1f))
                    CTA("Continue", Modifier.enter(500, 4300, -25f)) { if (landed.isEmpty()) onDone() else phase = Phase.piece }
                }
            }
            Phase.piece -> {
                val best = landed.first()
                val count = Reef.collect(Store.s).counts[best.id] ?: 1
                Column(Modifier.fillMaxSize(), horizontalAlignment = Alignment.CenterHorizontally) {
                    Spacer(Modifier.weight(1f))
                    Image(painterResource(best.drawable), null, Modifier.size(176.dp).enter(600, 200, 24f))
                    Row(Modifier.padding(top = 16.dp).enter(400, 700), horizontalArrangement = Arrangement.spacedBy(8.dp),
                        verticalAlignment = Alignment.CenterVertically) {
                        if (best.tier != Tier.common) TierChip(best.tier)
                        if (count > 1) T("×$count", 12, Heavy, Ocean.sandDim)
                    }
                    T(best.called.replaceFirstChar { it.uppercase() } + ".", 34, Heavy, Ocean.sandInk,
                        Modifier.padding(top = 8.dp).enter(500, 800, 16f), lh = 40, tracking = -0.5, align = TextAlign.Center)
                    T(best.because, 17, Semi, Ocean.sandDim, Modifier.padding(top = 8.dp).enter(500, 1000), lh = 25, align = TextAlign.Center)
                    if (landed.size > 1) T("And " + landed.drop(1).joinToString(", ") { it.called } + ".", 15, Semi, Ocean.sandAccentInk,
                        Modifier.padding(top = 8.dp).enter(500, 1200), align = TextAlign.Center)
                    Spacer(Modifier.weight(1f))
                    T("${if (onReef) "On your reef" else "In your pieces"} · $owned of ${Reef.catalogue.size}", 15, Medium, Ocean.sandDim,
                        Modifier.padding(bottom = 16.dp).enter(400, 1300))
                    CTA("Continue", Modifier.enter(500, 1400, -16f), onClick = onDone)
                }
            }
        }
    }
}

@Composable
fun H1(text: String, color: Color = Ocean.sandInk) = T(text, 40, Heavy, color, lh = 44, tracking = -0.5)

@Composable
private fun Rating(kicker: String, title: String, value: Int?, reference: Int?, set: (Int) -> Unit, next: () -> Unit) {
    Column(Modifier.fillMaxSize()) {
        Spacer(Modifier.weight(1f))
        Kicker(kicker, Ocean.sandAccent)
        H1(title)
        Spacer(Modifier.height(40.dp))
        IntensityScale(value, reference, set)
        Spacer(Modifier.weight(1f))
        CTA("Continue", enabled = value != null, onClick = next)
    }
}

private val words = listOf("barely there", "a whisper", "faint", "mild", "pulling", "nagging", "insistent", "strong", "gripping",
    "roaring", "overwhelming")
private val scaleColors = (0 until 11).map { i ->
    val t = i / 10.0
    val c = listOf(42.0 to 232.0, 157.0 to 97.0, 143.0 to 90.0).map { (a, b) -> (a + (b - a) * t).toInt() }
    Color(c[0], c[1], c[2])
}
private val barHeights = (0 until 11).map { 20 + 46 * (it / 10.0).pow(1.2) }
private fun sand(a: Double) = Color(36, 23, 4).copy(alpha = a.toFloat())

/** The pull as a swell: eleven bars rising from calm to storm. Tap or slide; the crest you stop on is your intensity. */
@Composable
private fun IntensityScale(value: Int?, reference: Int?, set: (Int) -> Unit) {
    fun pick(v: Int) {
        if (v == value) return
        Haptic.selection()
        set(v)
    }
    Column(verticalArrangement = Arrangement.spacedBy(16.dp)) {
        Column(Modifier.fillMaxWidth().heightIn(min = 88.dp), horizontalAlignment = Alignment.CenterHorizontally) {
            T(value?.toString() ?: " ", 58, Heavy, value?.let { scaleColors[it] } ?: Ocean.sandInk, tracking = -1.5)
            T((value?.let { words[it] } ?: "tap or slide the swell").uppercase(), 13, Heavy, sand(if (value == null) 0.35 else 0.55),
                Modifier.padding(top = 4.dp), tracking = 1.6)
            if (value != null && reference != null) T(
                when {
                    value < reference -> "down ${reference - value} from the start"
                    value == reference -> "right where you started"
                    else -> "up ${value - reference}, and you stayed with it"
                }, 13, Bold, if (value < reference) Ocean.sandAccent else sand(0.5), Modifier.padding(top = 6.dp), tracking = 0.2)
        }
        BoxWithConstraints(Modifier.fillMaxWidth().height(82.dp)) {
            val wPx = constraints.maxWidth.toFloat()
            Row(
                Modifier.fillMaxSize()
                    .semantics { contentDescription = "Strength of the pull, 0 to 10"; stateDescription = value?.let { "$it, ${words[it]}" } ?: "Not set" }
                    .pointerInput(wPx) {
                        awaitEachGesture {
                            val down = awaitFirstDown()
                            fun at(x: Float) = pick((x / wPx * 11).toInt().coerceIn(0, 10))
                            at(down.position.x)
                            while (true) {
                                val e = awaitPointerEvent()
                                val ch = e.changes.firstOrNull() ?: break
                                if (!ch.pressed) break
                                at(ch.position.x)
                                ch.consume()
                            }
                        }
                    },
                horizontalArrangement = Arrangement.spacedBy(5.dp), verticalAlignment = Alignment.Bottom,
            ) {
                for (i in 0 until 11) {
                    val active = value != null && i <= value
                    val crest = value == i
                    val ghost = reference == i && !crest
                    Column(Modifier.weight(1f), horizontalAlignment = Alignment.CenterHorizontally) {
                        Box(Modifier.size(5.dp).clip(CircleShape).background(if (crest) scaleColors[i] else if (ghost) sand(0.45) else Color.Transparent))
                        Box(Modifier.padding(top = 6.dp).fillMaxWidth().height(barHeights[i].dp).clip(RoundedCornerShape(7.dp))
                            .background(if (active) scaleColors[i].copy(alpha = if (crest) 1f else 0.55f) else sand(0.12))
                            .border(1.5.dp, if (ghost && !active) sand(0.45) else Color.Transparent, RoundedCornerShape(7.dp)))
                    }
                }
            }
        }
        Row(Modifier.fillMaxWidth().padding(horizontal = 2.dp)) {
            T("CALM", 12, Bold, sand(0.35), tracking = 1.0)
            Spacer(Modifier.weight(1f))
            T("STORM", 12, Bold, sand(0.35), tracking = 1.0)
        }
    }
}

/** The wave you just rode, traced in the sand: rises from "before", crests, and settles on "after". Coral dot where you
 *  started, green where you landed. If the pull did not drop, the curve honestly rises and holds. */
@Composable
private fun RevealWave(before: Int, after: Int, modifier: Modifier = Modifier) {
    val start = remember { nowMs() }
    var frame by remember { mutableLongStateOf(0L) }
    LaunchedEffect(Unit) { while (nowMs() - start < 3500) withFrameNanos { frame = it } }
    val chartH = 150f
    val padX = 14f
    val padTop = 30f
    val padBot = 34f
    fun y(v: Double) = (padTop + (1 - v / 10) * (chartH - padTop - padBot)).toFloat()
    fun smooth(u: Double) = u * u * (3 - 2 * u)
    BoxWithConstraints(modifier.fillMaxWidth().height(chartH.dp).semantics { contentDescription = "Your wave went from $before to $after" }) {
        val w = maxWidth.value
        val x0 = padX
        val x1 = w - padX
        Canvas(Modifier.fillMaxSize()) {
            @Suppress("UNUSED_EXPRESSION") frame
            val el = nowMs() - start
            fun p(delay: Double, dur: Double) = ((el - delay) / dur).coerceIn(0.0, 1.0)
            val u = density
            val b = before.toDouble()
            val a = after.toDouble()
            val crest = min(10.0, max(b, a) + 1)
            val path = Path().apply {
                moveTo(x0 * u, y(b) * u)
                for (i in 1..40) {
                    val t = i / 40.0
                    val v = if (t <= 0.3) b + (crest - b) * smooth(t / 0.3) else crest + (a - crest) * smooth((t - 0.3) / 0.7)
                    lineTo((x0 + (x1 - x0) * t).toFloat() * u, y(v) * u)
                }
            }
            val measure = PathMeasure().apply { setPath(path, false) }
            val traced = Path()
            measure.getSegment(0f, measure.length * Easing.inOutCubic(p(1300.0, 1500.0)).toFloat(), traced, true)
            drawPath(traced, Color(36, 23, 4).copy(alpha = 0.8f), style = Stroke(3.5f * u, cap = StrokeCap.Round, join = StrokeJoin.Round))
            drawCircle(Ocean.urge.copy(alpha = Easing.inOutQuad(p(1300.0, 300.0)).toFloat()), 6 * u, Offset(x0 * u, y(b) * u))
            val r = 6 * Easing.out(Easing.back(3.0))(p(2750.0, 380.0))
            if (r > 0) drawCircle(Ocean.sandAccent, (r * u).toFloat(), Offset(x1 * u, y(a) * u))
        }
        T("$before", 15, Heavy, Ocean.sandInk, Modifier.width(20.dp).offset((x0 - 10).dp, (y(before.toDouble()) - 30).dp).enter(300, 1450),
            align = TextAlign.Center)
        T("$after", 15, Heavy, Ocean.sandInk, Modifier.width(20.dp).offset((x1 - 10).dp, (y(after.toDouble()) + 12).dp).enter(300, 2900),
            align = TextAlign.Center)
    }
}

/** The tier of a piece, as a small tinted capsule. */
@Composable
fun TierChip(tier: Tier, suffix: String = "") {
    val ink = when (tier) {
        Tier.common -> Ocean.sandDim
        Tier.rare -> Ocean.sandAccentInk
        Tier.legendary -> Color(0xFF6A2F90)
        Tier.mythic -> Color(0xFF7A4A0A)
    }
    T((tier.label + suffix).uppercase(), 12, Heavy, ink,
        Modifier.clip(CircleShape).background(ink.copy(alpha = 0.12f)).padding(vertical = 4.dp, horizontal = 12.dp), tracking = 1.0)
}

