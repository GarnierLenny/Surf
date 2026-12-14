package com.garnierlenny.surf

import android.text.format.DateFormat
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableDoubleStateOf
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.focus.focusRequester
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.layout.onSizeChanged
import androidx.compose.ui.platform.LocalConfiguration
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.SpanStyle
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.buildAnnotatedString
import androidx.compose.ui.text.withStyle
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import java.time.LocalDate
import java.time.ZoneId
import java.time.format.DateTimeFormatter
import java.time.temporal.ChronoUnit
import java.time.temporal.WeekFields
import java.util.Locale
import kotlin.math.exp
import kotlin.math.floor
import kotlin.math.max
import kotlin.math.min
import kotlin.math.pow
import kotlin.math.roundToInt

// The journal lives on the seabed (JournalView.swift). In the water: the last 7 days drawn as the sea's surface, each
// wave a swell that rises to its pull and settles where you ended. On the sand: your totals, this week's waves as cards
// written as a sentence, the month as one small wave per ride, and your notes to your future self. Every wave, month by
// month, is one tap further, in All your waves.

private fun fmt(p: String): DateTimeFormatter = DateTimeFormatter.ofPattern(p, Locale.US)
private val dayFmt = fmt("EEEE, MMMM d")
private val monthFmt = fmt("MMMM yyyy")
private val sinceFmt = fmt("d MMMM")
private val dayNumFmt = fmt("d")
private val letterFmt = fmt("EEEEE")
private val monthNameFmt = fmt("MMMM")
private val longDayFmt = fmt("EEEE d MMMM")
private val shortDayFmt = fmt("EEE d")

private fun day(ms: Double): LocalDate = zoned(ms).toLocalDate()

private fun dayLabel(ms: Double): String = when (ChronoUnit.DAYS.between(day(ms), LocalDate.now())) {
    0L -> "Today"
    1L -> "Yesterday"
    else -> dayFmt.format(day(ms))
}

/** Your waves from the last 7 days, today included, newest first. */
private fun thisWeek(entries: List<WaveEntry>): List<WaveEntry> {
    val start = LocalDate.now().minusDays(6)
    return entries.filter { !day(it.timestamp).isBefore(start) }.sortedByDescending { it.timestamp }
}

/** What each wave brought to your reef, in words ("a coral"), by wave id. */
private fun planted(s: SurfState) = Reef.collect(s).wavePiece.mapNotNull { (k, v) -> Reef.piece(v)?.let { k to it.called } }.toMap()

private class Group(val key: String, val label: String, val items: MutableList<WaveEntry>)

/** Newest first, one group per day (or per month), labelled. */
private fun grouped(list: List<WaveEntry>, byMonth: Boolean, label: (Double) -> String): List<Group> {
    val out = mutableListOf<Group>()
    for (e in list.sortedByDescending { it.timestamp }) {
        val d = day(e.timestamp)
        val key = if (byMonth) "${d.year}-${d.monthValue}" else d.toString()
        if (out.lastOrNull()?.key == key) out.last().items += e else out += Group(key, label(e.timestamp), mutableListOf(e))
    }
    return out
}

/** Where the sea's sand line sits under the top of the page's sand: the middle of SandSheet's wavy edge. */
private const val SAND_EDGE = 16.0

@Composable
fun Journal() {
    val s = Store.s
    val entries = s.entries
    val context = LocalContext.current
    val density = LocalDensity.current.density
    var showAll by remember { mutableStateOf(false) }
    var water by remember { mutableDoubleStateOf(0.0) } // where the page's sand starts: right under the header
    val words = remember { Animatable(0f) } // the words in the water wait for the sea to reach the seabed
    val scroll = rememberScrollState()
    val planted = remember(s) { planted(s) }
    var frame by remember { mutableLongStateOf(0L) }

    BackHandler(showAll) { showAll = false }
    LaunchedEffect(Unit) {
        val (_, w, _) = Seabed.arrival()
        words.animateTo(1f, tween(500, w))
    }
    LaunchedEffect(Unit) { while (true) withFrameNanos { frame = it } } // the page's sand rides the sea's sand line
    LaunchedEffect(Unit) { snapshotFlow { scroll.value > 0 && scroll.value + 48 * density > water * density - 64 * density }.collect { Bars.sandTop = it } }
    DisposableEffect(showAll) {
        if (showAll) Bars.sandTop = true
        onDispose { Bars.sandTop = false }
    }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val full = maxHeight.value.toDouble()
        Column(Modifier.fillMaxSize().verticalScroll(scroll)) {
            Box {
                // The page runs from the top of the screen: the water is its top, drawn by a copy of the sea at the same
                // depth (no reef, no crab or eels: they'd poke out of the page's sand), and scrolls away with it.
                Box(Modifier.fillMaxWidth().height(full.dp)) { SeaView(emptyList(), residents = false) }
                Column {
                    Header(entries, Modifier.graphicsLayer { alpha = words.value }.onSizeChanged { size ->
                        val h = size.height / density.toDouble()
                        if (kotlin.math.abs(h - water) < 0.5) return@onSizeChanged
                        water = h
                        val seabed = Seabed.depth(h + SAND_EDGE, full)
                        Seabed.setJournal(context, seabed, full)
                        Sea.depth.to(seabed, Seabed.arrival().first, Easing.inOutCubic)
                    })
                    // The page's sand follows the sea's sand line while the depth moves: it rises from the bottom when you
                    // dive in from the surface, and glides from the Reef's sand when you come from there.
                    Sand(entries, planted, { showAll = true }, Modifier.graphicsLayer {
                        @Suppress("UNUSED_EXPRESSION") frame
                        translationY = if (water > 0) ((sandTop(Sea.depth.at(nowMs()), full) - SAND_EDGE - water) * density).toFloat() else 0f
                    })
                }
            }
        }
        AnimatedVisibility(showAll, enter = slideInHorizontally(tween(400)) { it } + fadeIn(), exit = slideOutHorizontally(tween(400)) { it } + fadeOut()) {
            AllWaves(entries, planted) { showAll = false }
        }
    }
}

// MARK: In the water

@Composable
private fun Header(entries: List<WaveEntry>, modifier: Modifier) {
    val today = LocalDate.now()
    val days = (0 until 7).map { today.minusDays((6 - it).toLong()) }
    val week = thisWeek(entries)
    val surfed = week.count { it.outcome == Outcome.surfed }
    val span = if (days[0].month == days[6].month) "${dayNumFmt.format(days[0])} to ${sinceFmt.format(days[6])}"
    else "${sinceFmt.format(days[0])} to ${sinceFmt.format(days[6])}"
    val headline = when {
        entries.isEmpty() -> "Your waves"
        week.isEmpty() -> "A calm week."
        week.size == 1 -> "Your wave passed."
        else -> "Every wave passed."
    }
    Column(modifier.fillMaxWidth().statusBarsPadding().padding(start = 24.dp, end = 24.dp, top = 64.dp, bottom = 8.dp)) {
        T("THIS WEEK · ${span.uppercase()}", 12, Heavy, Color(0xFF8FE6F2), tracking = 1.0, shadow = 0.45)
        T(headline, 34, Heavy, modifier = Modifier.padding(top = 8.dp).semantics { }, lh = 40, tracking = -0.5, shadow = 0.45)
        SwellWeek(week, days, Modifier.padding(top = 32.dp).fillMaxWidth().height(150.dp).semantics {
            contentDescription = if (week.isEmpty()) "A calm sea: no waves in the last 7 days"
            else "The last 7 days as swells on the water: ${week.size} ${if (week.size == 1) "wave" else "waves"}, $surfed surfed"
        })
        Row(Modifier.padding(top = 8.dp).clearAndSetSemantics { }) {
            days.forEachIndexed { i, d ->
                T(letterFmt.format(d), 12, if (i == 6) Heavy else Medium, if (i == 6) Ocean.text else Ocean.textDim,
                    Modifier.weight(1f), align = androidx.compose.ui.text.style.TextAlign.Center)
            }
        }
        if (entries.isNotEmpty()) T(if (week.isEmpty()) "No waves in the last 7 days."
        else "${week.size} ${if (week.size == 1) "wave" else "waves"} · $surfed surfed", 12, Medium, Ocean.textDim, Modifier.padding(top = 8.dp))
    }
}

/** The last 7 days drawn as the sea's surface: each wave a swell that rises to its pull and settles to where you ended,
 *  at its hour of its day. The surface is the highest swell at each point; a wave you gave in to is traced again in
 *  grey. Today's column is lit. */
@Composable
private fun SwellWeek(entries: List<WaveEntry>, days: List<LocalDate>, modifier: Modifier) {
    class W(val at: Double, val b: Double, val a: Double, val gaveIn: Boolean)
    val waves = entries.map { e ->
        val z = zoned(e.timestamp)
        val d = days.indexOfLast { !it.isAfter(z.toLocalDate()) }.coerceAtLeast(0)
        W(d + (z.hour + z.minute / 60.0) / 24, e.intensityBefore.toDouble(), min(e.intensityAfter, e.intensityBefore).toDouble(), e.outcome == Outcome.wiped)
    }
    Canvas(modifier) {
        val u = density
        val w = size.width / u
        val base = size.height / u - 14
        val k = (base - 51) / 10
        val colW = w / 7
        fun swell(v: W): (Float) -> Double {
            val dayI = floor(v.at)
            val x0 = colW * dayI + 8 + (colW - 16) * (v.at - dayI)
            return { x ->
                val t = x - x0
                if (t < 0) v.b * exp(-(t / 13).pow(2)) else (v.a + (v.b - v.a) * exp(-(t / 9).pow(2))) * exp(-(max(0.0, t - 10) / 18).pow(2))
            }
        }
        val all = waves.map(::swell)
        val gaveIn = waves.filter { it.gaveIn }.map(::swell)
        fun top(x: Float) = all.maxOfOrNull { it(x) } ?: 0.0
        val xs = generateSequence(0f) { it + 2 }.takeWhile { it <= w }.toList()

        drawRoundRect(Ocean.crest.copy(alpha = 0.07f), Offset(colW * 6 * u, 0f), Size(colW * u, size.height), CornerRadius(12 * u))
        drawLine(Ocean.text.copy(alpha = 0.18f), Offset(0f, base * u), Offset(w * u, base * u), u)
        val surface = Path()
        xs.forEachIndexed { i, x ->
            val y = (base - k * top(x)).toFloat() * u
            if (i == 0) surface.moveTo(x * u, y) else surface.lineTo(x * u, y)
        }
        val area = Path().apply { addPath(surface); lineTo(w * u, base * u); lineTo(0f, base * u); close() }
        drawPath(area, Brush.verticalGradient(listOf(Ocean.crest.copy(alpha = 0.38f), Ocean.crest.copy(alpha = 0f)), 30 * u, base * u))
        drawPath(surface, Ocean.crest, style = Stroke(2 * u, cap = StrokeCap.Round, join = StrokeJoin.Round))
        for (g in gaveIn) {
            val trace = Path()
            var on = false
            for (x in xs) {
                val v = g(x)
                if (v > 0.05 && v >= top(x) - 0.01) {
                    val y = (base - k * v).toFloat() * u
                    if (on) trace.lineTo(x * u, y) else trace.moveTo(x * u, y)
                    on = true
                } else on = false
            }
            drawPath(trace, Color(169, 198, 214).copy(alpha = 0.7f), style = Stroke(2 * u, cap = StrokeCap.Round, join = StrokeJoin.Round))
        }
    }
}

// MARK: On the sand

@Composable
private fun Sand(entries: List<WaveEntry>, planted: Map<String, String>, onAll: () -> Unit, modifier: Modifier) {
    Column(modifier.fillMaxWidth().drawBehind { sandSheet() }.navigationBarsPadding()
        .padding(start = 24.dp, end = 24.dp, top = 48.dp, bottom = 48.dp + 60.dp), verticalArrangement = Arrangement.spacedBy(48.dp)) {
        if (entries.isEmpty()) T("No waves yet. The first one you ride shows up here, and plants the first piece of your reef.", 15, Medium,
            Ocean.sandInk, lh = 22)
        else {
            Values(entries)
            Week(entries, planted, onAll)
            MonthMarks(entries)
        }
        NotesCard()
    }
}

/** The sand the journal is written on, one even colour, its top a slow wave of seabed over the dark water. */
private fun androidx.compose.ui.graphics.drawscope.DrawScope.sandSheet() {
    val u = density
    val sx = size.width / 390
    val p = Path().apply {
        moveTo(0f, 22 * u)
        cubicTo(70 * sx, 10 * u, 130 * sx, 30 * u, 200 * sx, 20 * u)
        cubicTo(270 * sx, 10 * u, 330 * sx, 8 * u, size.width, 18 * u)
        lineTo(size.width, size.height + 2000 * u)
        lineTo(0f, size.height + 2000 * u)
        close()
    }
    drawPath(p, Ocean.sand)
}

@Composable
private fun Values(entries: List<WaveEntry>) {
    val total = entries.size
    val surfed = entries.count { it.outcome == Outcome.surfed }
    val before = (entries.sumOf { it.intensityBefore }.toDouble() / total).roundToInt()
    val after = (entries.sumOf { it.intensityAfter }.toDouble() / total).roundToInt()
    Row(horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        listOf("$total" to if (total == 1) "wave ridden" else "waves ridden", "${(surfed * 100.0 / total).roundToInt()}%" to "surfed",
            "$before → $after" to "average pull").forEach { (v, label) ->
            Column(Modifier.weight(1f).semantics(mergeDescendants = true) { }) {
                T(v, 22, Heavy, Ocean.sandInk, maxLines = 1)
                T(label, 12, Medium, Ocean.sandDim, Modifier.padding(top = 4.dp))
            }
        }
    }
}

/** The last 7 days only (six waves at most), so the journal stays short; the rest is one tap away. */
@Composable
private fun Week(entries: List<WaveEntry>, planted: Map<String, String>, onAll: () -> Unit) {
    val shown = thisWeek(entries).take(6)
    val since = entries.minOfOrNull { it.timestamp }?.let { sinceFmt.format(day(it)) } ?: ""
    Column {
        grouped(shown, false, ::dayLabel).forEachIndexed { i, g ->
            SectionLabel(g.label, Modifier.padding(top = if (i == 0) 0.dp else 32.dp))
            Column(Modifier.padding(top = 16.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
                g.items.forEach { WaveCard(it, planted[it.id]) }
            }
        }
        Row(Modifier.padding(top = if (shown.isEmpty()) 0.dp else 16.dp).fillMaxWidth().press { Haptic.selection(); onAll() }.sandCard()
            .padding(vertical = 16.dp, horizontal = 24.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                T("All ${entries.size} ${if (entries.size == 1) "wave" else "waves"}", 15, Heavy, Ocean.sandInk)
                T("Every wave since $since, month by month.", 12, Medium, Ocean.sandDim, Modifier.padding(top = 4.dp), lh = 16)
            }
            Icon(Glyph.chevron, 15.dp, Ocean.sandInk, Modifier.padding(start = 8.dp))
        }
    }
}

/** Times in the phone's own clock (22:14 or 10:14 PM), words in English to match the copy. */
@Composable
private fun time(ms: Double): String {
    val h24 = DateFormat.is24HourFormat(LocalContext.current)
    return zoned(ms).format(fmt(if (h24) "HH:mm" else "h:mm a"))
}

/** A wave's own little curve: where the pull started (the urge's red), a crest one step above the higher end, and where
 *  it settled (green). */
@Composable
private fun WaveCurve(before: Int, after: Int) {
    Canvas(Modifier.size(56.dp, 28.dp).clearAndSetSemantics { }) {
        val u = density
        fun y(v: Int) = (4 + (1 - v / 10f) * 20) * u
        val c = y(min(10, max(before, after) + 1))
        val p = Path().apply {
            moveTo(1.5f * u, y(before))
            cubicTo(10 * u, c, 16 * u, c, 22 * u, c)
            cubicTo(28 * u, c, 44 * u, y(after), 54.5f * u, y(after))
        }
        drawPath(p, Ocean.sandInk.copy(alpha = 0.75f), style = Stroke(2 * u, cap = StrokeCap.Round))
        drawCircle(Ocean.urge, 2.5f * u, Offset(1.5f * u, y(before)))
        drawCircle(Ocean.sandAccent, 2.5f * u, Offset(54.5f * u, y(after)))
    }
}

/** A line about one wave, written straight into it. */
@Composable
private fun NoteField(value: String, placeholder: String, onChange: (String) -> Unit, modifier: Modifier = Modifier, focus: FocusRequester? = null) {
    val style = TextStyle(fontSize = 15.sp, fontWeight = Medium, lineHeight = 22.sp, color = Ocean.sandInk)
    Box(modifier.fillMaxWidth().heightIn(min = 64.dp).clip(RoundedCornerShape(16.dp)).background(Color(255, 248, 228).copy(alpha = 0.6f))
        .border(1.dp, Color(36, 23, 4).copy(alpha = 0.28f), RoundedCornerShape(16.dp)).padding(12.dp)) {
        if (value.isEmpty()) Text(placeholder, style = style.copy(color = Ocean.sandDim))
        BasicTextField(value, onChange, Modifier.fillMaxWidth().then(if (focus != null) Modifier.focusRequester(focus) else Modifier),
            textStyle = style, cursorBrush = SolidColor(Ocean.sandAccent))
    }
}

/** One wave of this week as a card: when, its curve, the wave in a sentence, your note. Tap it to write the note.
 *  Giving in reads plainly, "this time", never as a failure. */
@Composable
private fun WaveCard(e: WaveEntry, planted: String?) {
    var open by remember { mutableStateOf(false) }
    var draft by remember { mutableStateOf("") }
    val t = time(e.timestamp)
    val b = e.intensityBefore
    val a = e.intensityAfter
    val urge = if (e.urgeType == UrgeType.custom) "" else e.urgeType.label.lowercase()
    val sentence = buildAnnotatedString {
        if (urge.isEmpty()) append("A") else {
            append(if (urge.first() in "aeiou") "An " else "A ")
            withStyle(SpanStyle(fontWeight = Heavy)) { append(urge) }
        }
        append(if (e.outcome == Outcome.wiped) " wave. You gave in this time." else if (a < b) " wave, ridden from $b down to $a." else " wave, ridden from $b to $a.")
    }
    val footer = listOfNotNull(if (e.outcome == Outcome.wiped) "Pull $b → $a" else null, planted?.let { "Planted $it" })
    Column(Modifier.fillMaxWidth().sandCard()) {
        Column(Modifier.fillMaxWidth().bare("${e.urgeType.label}, $t, pull $b to $a, ${if (e.outcome == Outcome.surfed) "surfed" else "gave in"}" +
                (e.note?.let { ", note: $it" } ?: "")) {
            Haptic.selection()
            if (!open) draft = e.note ?: ""
            open = !open
        }.padding(24.dp)) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                T(t, 12, Medium, Ocean.sandDim)
                Spacer(Modifier.weight(1f))
                WaveCurve(b, a)
            }
            Text(sentence, Modifier.padding(top = 8.dp), style = TextStyle(fontSize = 22.sp, fontWeight = Medium, lineHeight = 28.sp, color = Ocean.sandInk))
            if (!open && !e.note.isNullOrEmpty()) T("“${e.note}”", 15, Medium, Ocean.sandDim, Modifier.padding(top = 8.dp), lh = 22)
            if (footer.isNotEmpty()) T(footer.joinToString(" · "), 12, Medium, Ocean.sandDim, Modifier.padding(top = 8.dp))
        }
        if (open) NoteField(draft, "A line about this wave", { draft = it; Store.setEntryNote(e.id, it) },
            Modifier.padding(start = 24.dp, end = 24.dp, bottom = 24.dp))
    }
}

/** One wave in All your waves: its curve, what it planted, the pull before and after. Tap it to leave a note. */
@Composable
private fun WaveRow(e: WaveEntry, planted: String?) {
    var open by remember { mutableStateOf(false) }
    var draft by remember { mutableStateOf("") }
    val t = time(e.timestamp)
    val whenText = "${shortDayFmt.format(day(e.timestamp))} · $t"
    val outcome = listOfNotNull(if (e.outcome == Outcome.wiped) "gave in this time" else null, planted?.let { "planted $it" }).joinToString(" · ")
    Column {
        Row(Modifier.fillMaxWidth().bare("${e.urgeType.label}, $whenText, pull ${e.intensityBefore} to ${e.intensityAfter}, " +
                if (e.outcome == Outcome.surfed) "surfed" else "gave in") {
            Haptic.selection()
            if (!open) draft = e.note ?: ""
            open = !open
        }.padding(16.dp), verticalAlignment = Alignment.CenterVertically) {
            WaveCurve(e.intensityBefore, e.intensityAfter)
            Column(Modifier.weight(1f).padding(horizontal = 16.dp)) {
                T(e.urgeType.label, 15, Heavy, Ocean.sandInk)
                T(whenText, 12, Medium, Ocean.sandDim, Modifier.padding(top = 4.dp))
                if (outcome.isNotEmpty()) T(outcome, 12, Medium, Ocean.sandDim, Modifier.padding(top = 4.dp))
                if (!open && e.note != null) T(e.note, 12, Medium, Ocean.sandDim, Modifier.padding(top = 4.dp), maxLines = 1, italic = true)
            }
            T("${e.intensityBefore} → ${e.intensityAfter}", 15, Heavy, Ocean.sandInk)
        }
        if (open) NoteField(draft, "A line about this wave", { draft = it; Store.setEntryNote(e.id, it) },
            Modifier.padding(start = 16.dp, end = 16.dp, bottom = 16.dp))
    }
}

/** Every wave, month by month, on the sand. Each month's heading stays pinned while you scroll through it. */
@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun AllWaves(entries: List<WaveEntry>, planted: Map<String, String>, onBack: () -> Unit) {
    val since = entries.minOfOrNull { it.timestamp }?.let { longDayFmt.format(day(it)) } ?: ""
    Column(Modifier.fillMaxSize().background(Ocean.sand).systemBarsPadding()) {
        Box(Modifier.padding(start = 24.dp, top = 12.dp, bottom = 4.dp)) { Orb(Glyph.back, "Back to your waves", dark = false, onClick = onBack) }
        LazyColumn(Modifier.fillMaxSize().padding(horizontal = 24.dp)) {
            item {
                Column(Modifier.padding(top = 16.dp, bottom = 8.dp)) {
                    T("All your waves", 34, Heavy, Ocean.sandInk, lh = 40, tracking = -0.5)
                    T("${entries.size} ${if (entries.size == 1) "wave" else "waves"} since $since.", 15, Medium, Ocean.sandDim,
                        Modifier.padding(top = 8.dp), lh = 22)
                }
            }
            grouped(entries, true) { monthFmt.format(day(it)) }.forEach { m ->
                stickyHeader(m.key) {
                    val surfed = m.items.count { it.outcome == Outcome.surfed }
                    Row(Modifier.fillMaxWidth().background(Ocean.sand).padding(vertical = 12.dp), verticalAlignment = Alignment.CenterVertically) {
                        SectionLabel(m.label)
                        Spacer(Modifier.weight(1f))
                        T("${m.items.size} ${if (m.items.size == 1) "wave" else "waves"} · ${(surfed * 100.0 / m.items.size).roundToInt()}% surfed",
                            12, Medium, Ocean.sandDim)
                    }
                }
                item(m.key + "-list") {
                    Column(Modifier.padding(bottom = 16.dp).sandCard()) {
                        m.items.forEachIndexed { i, e ->
                            if (i > 0) Box(Modifier.fillMaxWidth().height(1.dp).background(Ocean.sandLine))
                            WaveRow(e, planted[e.id])
                        }
                    }
                }
            }
            item { Spacer(Modifier.height(48.dp)) }
        }
    }
}

/** This month on the sand: a small wave under each day for each wave you rode (three at most), green when you surfed it,
 *  faint when you gave in. Today is ringed, days to come are pale. A blank day is never a mark of shame. */
@Composable
private fun MonthMarks(entries: List<WaveEntry>) {
    val now = LocalDate.now()
    val first = now.withDayOfMonth(1)
    val firstDow = WeekFields.of(LocalConfiguration.current.locales[0]).firstDayOfWeek
    val lead = (first.dayOfWeek.value - firstDow.value + 7) % 7
    val byDay = entries.filter { day(it.timestamp).let { d -> d.year == now.year && d.month == now.month } }.groupBy { day(it.timestamp).dayOfMonth }
    val total = byDay.values.sumOf { it.size }
    val letters = (0 until 7).map { listOf("M", "T", "W", "T", "F", "S", "S")[(firstDow.value - 1 + it) % 7] }
    val cells = List(lead) { 0 } + (1..now.lengthOfMonth()).toList()
    Column {
        Row(verticalAlignment = Alignment.CenterVertically) {
            SectionLabel(monthNameFmt.format(first))
            Spacer(Modifier.weight(1f))
            T("$total ${if (total == 1) "wave" else "waves"} this month", 12, Medium, Ocean.sandDim)
        }
        Row(Modifier.padding(top = 16.dp).clearAndSetSemantics { }, horizontalArrangement = Arrangement.spacedBy(4.dp)) {
            letters.forEach { T(it, 12, Medium, Ocean.sandDim, Modifier.weight(1f), align = androidx.compose.ui.text.style.TextAlign.Center) }
        }
        cells.chunked(7).forEach { week ->
            Row(Modifier.padding(top = 4.dp), horizontalArrangement = Arrangement.spacedBy(4.dp)) {
                week.forEach { d -> Box(Modifier.weight(1f).height(44.dp)) { if (d > 0) DayCell(d, byDay[d] ?: emptyList(), now.dayOfMonth) } }
                repeat(7 - week.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

@Composable
private fun DayCell(d: Int, list: List<WaveEntry>, today: Int) {
    val surfedAll = list.count { it.outcome == Outcome.surfed }
    val surfed = min(3, surfedAll)
    val gaveIn = min(3 - surfed, list.size - surfedAll)
    Column(Modifier.fillMaxSize().then(if (d == today) Modifier.border(1.5.dp, Ocean.sandInk, RoundedCornerShape(12.dp)) else Modifier)
        .semantics(mergeDescendants = true) {
            contentDescription = if (list.isEmpty()) "Day $d, calm" else "Day $d, ${list.size} ${if (list.size == 1) "wave" else "waves"}, $surfedAll surfed"
        }, horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
        T("$d", 12, Medium, if (d > today) Ocean.sandInk.copy(alpha = 0.35f) else if (d == today) Ocean.sandInk else Ocean.sandDim)
        Canvas(Modifier.padding(top = 4.dp).size(32.dp, 10.dp)) {
            val u = density
            val n = surfed + gaveIn
            val start = (size.width / u - (n * 10 - 2)) / 2
            for (j in 0 until n) {
                val x = start + j * 10
                val arc = Path().apply { moveTo(x * u, 8.5f * u); quadraticTo((x + 4) * u, -2.5f * u, (x + 8) * u, 8.5f * u) }
                drawPath(arc, if (j < surfed) Ocean.sandAccent else Color(36, 23, 4).copy(alpha = 0.4f), style = Stroke(2.4f * u, cap = StrokeCap.Round))
            }
        }
    }
}

// MARK: - Notes to your future self

@Composable
private fun NotesCard() {
    val notes = Store.s.futureNotes
    var editing by remember { mutableStateOf<String?>(null) } // a note's id, or "new"
    var text by remember { mutableStateOf("") }
    val focus = remember { FocusRequester() }

    fun commit() {
        val id = editing ?: return
        if (id == "new") { if (text.isNotBlank()) Store.addFutureNote(text, "journal") } else Store.updateFutureNote(id, text)
        editing = null
    }

    fun start(id: String, t: String) {
        if (editing != null) commit()
        editing = id
        text = t
    }

    LaunchedEffect(editing) { if (editing != null) runCatching { focus.requestFocus() } }

    Column(Modifier.fillMaxWidth().sandCard().padding(24.dp), verticalArrangement = Arrangement.spacedBy(16.dp)) {
        SectionLabel("Notes to your future self")
        if (notes.isEmpty() && editing == null) T("Write a line to read when a wave is big.", 15, Medium, Ocean.sandInk, lh = 22)
        notes.forEach { n ->
            if (editing == n.id) NoteField(text, "A line for the hard moment", { text = it }, focus = focus)
            else T("“${n.text}”", 22, Medium, Ocean.sandInk, Modifier.fillMaxWidth().press("Edits this note") { start(n.id, n.text) }, lh = 28)
        }
        if (editing == "new") NoteField(text, "A line for the hard moment", { text = it }, focus = focus)
        if (notes.isNotEmpty() || editing != null) T("For the hard moments. Tap one to change it; empty it to let it go.", 12, Medium,
            Ocean.sandDim, lh = 16)
        T(if (editing == null) (if (notes.isEmpty()) "Write one" else "Write another") else "Done", 15, Heavy, Ocean.sandAccentInk,
            Modifier.press { if (editing == null) start("new", "") else commit() })
    }
}
