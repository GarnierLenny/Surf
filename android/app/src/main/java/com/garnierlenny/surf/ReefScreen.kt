package com.garnierlenny.surf

import android.content.Context
import androidx.activity.compose.BackHandler
import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.slideInHorizontally
import androidx.compose.animation.slideOutHorizontally
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.Image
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
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.runtime.Composable
import androidx.compose.runtime.DisposableEffect
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawBehind
import androidx.compose.ui.geometry.CornerRadius
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.PathEffect
import androidx.compose.ui.graphics.drawscope.DrawScope
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.launch
import java.time.format.DateTimeFormatter
import java.util.Locale

// The Reef tab (ReefViews.swift): your placed pieces on the seabed (drawn by the sea itself), your collection, and days
// at sea. Every piece is earned; Reef.kt says how.

/** The seabed the Journal and the Reef share: one sand level, so switching between them doesn't move the sea. The
 *  Journal measures it; the Reef takes it whenever its pieces still fit. Kept per screen height across launches. */
object Seabed {
    /** The lowest sand line (screen y) that keeps the Reef's front row clear of its hint and card. */
    fun reefLowest(w: Double, h: Double) = h - 260 - 112 * w / 390

    /** The depth whose sand line (sandTop) sits at y on a screen h tall. */
    fun depth(sandAt: Double, h: Double) = (0.9 + 0.1 * (h + 120 - sandAt) / (0.84 * h + 120)).coerceIn(0.9, 1.0)

    private fun prefs(c: Context) = c.getSharedPreferences("seabed", Context.MODE_PRIVATE)
    fun journal(c: Context, h: Double) = prefs(c).getFloat("journal.${h.toInt()}", 0f).toDouble().takeIf { it > 0 }
    fun setJournal(c: Context, depth: Double, h: Double) = prefs(c).edit().putFloat("journal.${h.toInt()}", depth.toFloat()).apply()

    /** How a seabed tab arrives: a full dive from above, or a short glide along the bottom from the other one.
     *  (ms of the depth's move, ms before the words, ms before what stands on the sand) */
    fun arrival(): Triple<Double, Int, Int> {
        val along = Sea.depth.value >= 0.9 // the sand is already on screen
        return Triple(if (along) 650.0 else 1400.0, if (along) 150 else 1200, if (along) 550 else 1200)
    }
}

/** No lower than the line that keeps the front row clear of the hint and the card, no higher than the title needs. */
private fun reefDepth(c: Context, w: Double, h: Double): Double {
    if (h <= 0) return 0.965
    val floor = Seabed.depth(Seabed.reefLowest(w, h), h)
    val ceiling = Seabed.depth(h * 0.3, h)
    return minOf(0.99, maxOf(floor, minOf(ceiling, Seabed.journal(c, h) ?: 0.965)))
}

/** What the status bar sits on, for its icons: set by screens whose top is sand. */
object Bars { var sandTop by mutableStateOf(false) }

private enum class ReefPage { pieces, days }

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun ReefScreen() {
    val s = Store.s
    val context = LocalContext.current
    val c = remember(s) { Reef.collect(s) }
    val placed = remember(s) { Reef.placed(s, c) }
    var page by remember { mutableStateOf<ReefPage?>(null) }
    var slot by remember { mutableStateOf<Int?>(null) }
    val shown = remember { Animatable(0f) }   // the words and the card
    val settled = remember { Animatable(0f) } // the slots, which stand on the sand once it has stopped

    BackHandler(page != null) { page = null }
    DisposableEffect(page) {
        Bars.sandTop = page == ReefPage.pieces
        onDispose { Bars.sandTop = false }
    }

    BoxWithConstraints(Modifier.fillMaxSize()) {
        val w = maxWidth.value.toDouble()
        val h = maxHeight.value.toDouble()
        val depth = reefDepth(context, w, h)
        LaunchedEffect(depth) {
            val (ms, words, slots) = Seabed.arrival()
            Sea.depth.to(depth, ms, Easing.inOutCubic)
            coroutineScope {
                launch { shown.animateTo(1f, tween(500, words)) }
                launch { settled.animateTo(1f, tween(400, slots)) }
            }
        }

        // The seabed's slots (the pieces themselves are drawn by the sea).
        val spots = reefSpots(w, sandTop(depth, h))
        Box(Modifier.fillMaxSize().graphicsLayer { alpha = settled.value }) {
            spots.forEachIndexed { i, (sx, base, k) ->
                if (i < placed.size) {
                    val empty = placed[i].isEmpty()
                    val bw = if (empty) 44 * k else 40 * k
                    val bh = if (empty) 48 * k else 44 * k
                    Box(Modifier.offset((sx - bw / 2).dp, (base - 20 * k - bh / 2).dp).size(bw.dp, bh.dp)
                        .press(if (empty) "Empty spot: place a piece" else (Reef.piece(placed[i])?.name ?: "") + ", change it") {
                            Haptic.selection(); slot = i
                        }, contentAlignment = Alignment.Center) {
                        if (empty) {
                            Canvas(Modifier.size((34 * k).dp, (8 * k).dp).offset(y = (18 * k).dp)) {
                                drawOval(Ocean.sandInk.copy(alpha = 0.4f), style = Stroke(1.5f * density,
                                    pathEffect = PathEffect.dashPathEffect(floatArrayOf(5 * density, 5 * density))))
                            }
                            Box(Modifier.size(44.dp).clip(CircleShape).background(Color(255, 248, 228).copy(alpha = 0.7f))
                                .border(1.dp, Ocean.sandLine, CircleShape), contentAlignment = Alignment.Center) { Icon(Glyph.plus, 17.dp, Ocean.sandInk) }
                        }
                    }
                } else {
                    Row(Modifier.offset((sx - 40).dp, (base - 20).dp).width(80.dp).semantics(mergeDescendants = true) {
                        contentDescription = "A spot that opens at ${Reef.slotDays[i]} days at sea"
                    }, horizontalArrangement = Arrangement.Center) {
                        Row(Modifier.clip(CircleShape).background(Ocean.sandLine).padding(vertical = 4.dp, horizontal = 8.dp),
                            verticalAlignment = Alignment.CenterVertically) {
                            Icon(Glyph.lock, 10.dp, Ocean.sandDim)
                            T("${Reef.slotDays[i]} days", 12, Medium, Ocean.sandDim, Modifier.padding(start = 4.dp))
                        }
                    }
                }
            }
        }

        // Everything waits for the sea to reach the seabed: the words, the hint and the card.
        Column(Modifier.fillMaxSize().statusBarsPadding().navigationBarsPadding()
            .padding(start = 16.dp, end = 16.dp, top = 24.dp, bottom = 16.dp + 60.dp).graphicsLayer { alpha = shown.value }) {
            Column(Modifier.padding(horizontal = 8.dp)) {
                T("Your reef", 34, Heavy, lh = 40, tracking = -0.5, shadow = 0.45)
                Row(Modifier.padding(top = 12.dp).press { Haptic.selection(); page = ReefPage.days }
                    .clip(CircleShape).background(Color(6, 22, 32).copy(alpha = 0.45f))
                    .border(1.dp, Color(234, 244, 251).copy(alpha = 0.14f), CircleShape).padding(vertical = 8.dp, horizontal = 12.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    if (c.days == 0) T("Ride your first wave to start", 15, Medium)
                    else {
                        T("${c.days} ${if (c.days == 1) "day" else "days"} at sea", 15, Heavy)
                        Reef.next(c.days)?.let { T(" · $it", 15, Medium) }
                    }
                    Icon(Glyph.chevron, 12.dp, Ocean.mist, Modifier.padding(start = 8.dp))
                }
            }
            Spacer(Modifier.weight(1f))
            T("Tap a piece to change it", 12, Medium, Ocean.sandDim, Modifier.fillMaxWidth().padding(bottom = 16.dp), align = TextAlign.Center)
            PiecesCard(c) { Haptic.selection(); page = ReefPage.pieces }
        }

        AnimatedVisibility(page != null, enter = slideInHorizontally(tween(400)) { it } + fadeIn(),
            exit = slideOutHorizontally(tween(400)) { it } + fadeOut()) {
            var last by remember { mutableStateOf(ReefPage.pieces) }
            page?.let { last = it }
            if (last == ReefPage.days) DaysAtSea(c) { page = null } else Pieces(c) { page = null }
        }
    }

    slot?.let { i -> ModalBottomSheet({ slot = null }, containerColor = Ocean.sheet) { SlotSheet(i) { slot = null } } }
}

@Composable
private fun PiecesCard(c: ReefCollection, onOpen: () -> Unit) {
    val order = Store.s.entries.associate { it.id to it.timestamp }
    val newest = c.counts.keys.mapNotNull { Reef.piece(it) }.sortedByDescending { order[c.lastWave[it.id]] ?: 0.0 }
    val next = Reef.catalogue.filter { it.ready && it.tier != Tier.common && !c.has(it.id) }
    val row = newest.take(4).map { it to false } + next.take(6 - minOf(4, newest.size)).map { it to true }
    Column(Modifier.fillMaxWidth().press("Your pieces, ${c.owned} of ${Reef.catalogue.size}", onClick = onOpen).sandCard().padding(16.dp)) {
        Row(verticalAlignment = Alignment.CenterVertically) {
            T("Your pieces", 15, Heavy, Ocean.sandInk)
            T(" · ${c.owned} of ${Reef.catalogue.size}", 15, Medium, Ocean.sandDim)
            Spacer(Modifier.weight(1f))
            Icon(Glyph.chevron, 13.dp, Ocean.sandDim)
        }
        Row(Modifier.padding(top = 12.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            row.forEach { (p, locked) ->
                Box(Modifier.size(44.dp).clip(RoundedCornerShape(12.dp)).background(Color(255, 248, 228).copy(alpha = 0.6f))
                    .border(1.dp, Ocean.sandLine, RoundedCornerShape(12.dp)), contentAlignment = Alignment.Center) { PieceImage(p, locked, 32.dp) }
            }
        }
    }
}

/** A piece's drawing; a locked one is a black silhouette with a pale contour. */
@Composable
fun PieceImage(piece: Piece, locked: Boolean = false, size: Dp) {
    val painter = painterResource(piece.drawable)
    Box(Modifier.size(size).clearAndSetSemantics { }) {
        if (locked) {
            val pale = ColorFilter.tint(Color(0xFFFFF6DC).copy(alpha = 0.9f))
            for ((dx, dy) in listOf(-0.7f to 0f, 0.7f to 0f, 0f to -0.7f, 0f to 0.7f))
                Image(painter, null, Modifier.size(size).offset(dx.dp, dy.dp), colorFilter = pale)
            Image(painter, null, Modifier.size(size), colorFilter = ColorFilter.tint(Color(0xFF0B0F12)))
        } else Image(painter, null, Modifier.size(size))
    }
}

fun howWithProgress(p: Piece, c: ReefCollection): String {
    val pr = c.progress[p.id] ?: return p.how
    return if (pr.first > 0 && pr.first < pr.second) "${p.how} · ${pr.first} of ${pr.second}" else p.how
}

@OptIn(ExperimentalMaterial3Api::class)
@Composable
private fun Pieces(c: ReefCollection, onBack: () -> Unit) {
    var shown by remember { mutableStateOf<Piece?>(null) }
    Column(Modifier.fillMaxSize().background(Ocean.sand).verticalScroll(rememberScrollState()).systemBarsPadding()
        .padding(start = 24.dp, end = 24.dp, top = 16.dp, bottom = 48.dp)) {
        Orb(Glyph.back, "Back", dark = false, onClick = onBack)
        T("Your pieces", 34, Heavy, Ocean.sandInk, Modifier.padding(top = 24.dp), lh = 40, tracking = -0.5)
        T("${c.owned} of ${Reef.catalogue.size}. Every wave brings one, and none can be bought. The black ones show what’s still out there and how to get it.",
            15, Medium, Ocean.sandDim, Modifier.padding(top = 8.dp), lh = 22)
        Tier.entries.forEach { tier ->
            val list = Reef.catalogue.filter { it.tier == tier }
            Row(Modifier.padding(top = 24.dp), verticalAlignment = Alignment.CenterVertically) {
                SectionLabel(tier.label)
                Spacer(Modifier.weight(1f))
                T("${list.count { c.has(it.id) }} of ${list.size}", 12, Medium, Ocean.sandDim)
            }
            T(tier.blurb, 12, Medium, Ocean.sandDim, Modifier.padding(top = 4.dp, bottom = 12.dp))
            list.chunked(3).forEach { r ->
                Row(Modifier.padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                    r.forEach { p -> Box(Modifier.weight(1f)) { Tile(p, c) { Haptic.selection(); shown = p } } }
                    repeat(3 - r.size) { Spacer(Modifier.weight(1f)) }
                }
            }
        }
    }
    shown?.let { p -> ModalBottomSheet({ shown = null }, containerColor = Ocean.sheet) { PieceSheet(p, c) { shown = null } } }
}

@Composable
private fun Tile(p: Piece, c: ReefCollection, onClick: () -> Unit) {
    val have = c.has(p.id)
    val count = c.counts[p.id] ?: 0
    val meta = if (have) (if (p.tier == Tier.common || count > 1) "×$count" else p.how) else howWithProgress(p, c)
    Column(Modifier.fillMaxWidth().heightIn(min = 150.dp).press("${p.name}, ${if (have) "yours" else "locked"}, $meta", onClick = onClick)
        .clip(RoundedCornerShape(20.dp)).background(if (have) Ocean.sandCard else Ocean.sandInk.copy(alpha = 0.06f))
        .drawBehind {
            drawRoundRect(Ocean.sandLine, cornerRadius = CornerRadius(20.dp.toPx()), style = Stroke(1.dp.toPx(),
                pathEffect = if (have) null else PathEffect.dashPathEffect(floatArrayOf(4.dp.toPx(), 3.dp.toPx()))))
        }
        .padding(top = 16.dp, start = 8.dp, end = 8.dp, bottom = 12.dp), horizontalAlignment = Alignment.CenterHorizontally) {
        PieceImage(p, !have, 56.dp)
        T(p.name, 15, Heavy, Ocean.sandInk, Modifier.padding(top = 8.dp), maxLines = 1)
        T(meta, 12, Medium, Ocean.sandDim, Modifier.padding(top = 4.dp), align = TextAlign.Center, maxLines = 3)
    }
}

/** One piece up close: how you got it, or how to get it. */
@Composable
private fun PieceSheet(piece: Piece, c: ReefCollection, onClose: () -> Unit) {
    val have = c.has(piece.id)
    val earned = run {
        val n = c.counts[piece.id] ?: 1
        var line = piece.because
        c.firstWave[piece.id]?.let { id -> Store.s.entries.firstOrNull { it.id == id } }?.let {
            line += " First on ${zoned(it.timestamp).format(DateTimeFormatter.ofPattern("d MMMM", Locale.US))}."
        }
        if (n > 1) line += " You have $n."
        line
    }
    Column(Modifier.fillMaxWidth().padding(start = 24.dp, end = 24.dp, bottom = 16.dp).navigationBarsPadding(),
        horizontalAlignment = Alignment.CenterHorizontally) {
        PieceImage(piece, !have, 128.dp)
        T(piece.name, 22, Heavy, Ocean.sandInk, Modifier.padding(top = 16.dp))
        Box(Modifier.padding(top = 8.dp)) { TierChip(piece.tier, if (have) "" else " · not yet") }
        Column(Modifier.padding(top = 24.dp).fillMaxWidth().sandCard().padding(16.dp)) {
            SectionLabel(if (have) "How you got it" else "How to get it")
            T(if (have) earned else howWithProgress(piece, c), 15, Medium, Ocean.sandInk, Modifier.padding(top = 8.dp), lh = 22)
        }
        T("Close", 15, Medium, Ocean.sandDim, Modifier.padding(top = 16.dp).bare(onClick = onClose).padding(12.dp))
    }
}

/** Choose what stands in one spot of your reef. */
@Composable
private fun SlotSheet(index: Int, onClose: () -> Unit) {
    val c = Reef.collect(Store.s)
    val placed = Reef.placed(Store.s, c)
    val current = placed.getOrNull(index)?.let { Reef.piece(it) }
    val mine = Reef.catalogue.filter { c.has(it.id) }.sortedByDescending { it.tier }
    Column(Modifier.fillMaxWidth().verticalScroll(rememberScrollState()).padding(start = 24.dp, end = 24.dp, bottom = 24.dp).navigationBarsPadding()) {
        if (current != null) {
            Row(verticalAlignment = Alignment.CenterVertically) {
                PieceImage(current, size = 72.dp)
                Column(Modifier.padding(start = 16.dp)) {
                    T(current.name, 22, Heavy, Ocean.sandInk)
                    T(current.because, 15, Medium, Ocean.sandDim, Modifier.padding(top = 4.dp), lh = 22)
                }
            }
            T("Leave this spot empty", 15, Medium, Ocean.sandAccentInk, Modifier.bare { Store.place("", index); onClose() }.padding(vertical = 12.dp))
        }
        SectionLabel(if (current == null) "Place a piece here" else "Or put another piece here", Modifier.padding(top = 16.dp, bottom = 12.dp))
        if (mine.isEmpty()) T("Ride a wave and its piece lands here.", 15, Medium, Ocean.sandDim)
        mine.chunked(4).forEach { r ->
            Row(Modifier.padding(bottom = 8.dp), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                r.forEach { p ->
                    Column(Modifier.weight(1f).press(p.name + if (p.id in placed) ", already on your reef" else "") {
                        Haptic.selection(); Store.place(p.id, index); onClose()
                    }.clip(RoundedCornerShape(16.dp)).background(if (p.id in placed) Ocean.sandAccent.copy(alpha = 0.12f) else Ocean.sandCard).padding(8.dp),
                        horizontalAlignment = Alignment.CenterHorizontally) {
                        PieceImage(p, size = 44.dp)
                        T(p.name, 12, Medium, Ocean.sandInk, Modifier.padding(top = 4.dp), maxLines = 1)
                    }
                }
                repeat(4 - r.size) { Spacer(Modifier.weight(1f)) }
            }
        }
    }
}

// MARK: - Days at sea

@Composable
private fun DaysAtSea(c: ReefCollection, onBack: () -> Unit) {
    val days = c.days
    Column(Modifier.fillMaxSize()
        .background(Brush.verticalGradient(listOf(Color(0xFF0E4A5E), Color(0xFF0A3344), Color(0xFF061620))))
        .verticalScroll(rememberScrollState()).systemBarsPadding().padding(start = 24.dp, end = 24.dp, top = 16.dp, bottom = 48.dp)) {
        Orb(Glyph.back, "Back", onClick = onBack)
        T("Days at sea", 34, Heavy, modifier = Modifier.padding(top = 24.dp), lh = 40, tracking = -0.5)
        T("Every day you ride counts, whatever happened on the wave. It only goes up: miss a week and nothing is lost.",
            15, Medium, Ocean.mist, Modifier.padding(top = 8.dp, bottom = 24.dp), lh = 22)
        Reef.milestones.filter { it.day <= days }.forEach { Milestone(it, true) }
        Row(Modifier.drawBehind { timeline(true) }.padding(vertical = 8.dp), verticalAlignment = Alignment.CenterVertically) {
            Box(Modifier.width(48.dp), contentAlignment = Alignment.Center) {
                Box(Modifier.size(32.dp).clip(CircleShape).background(Ocean.crest.copy(alpha = 0.25f)), contentAlignment = Alignment.Center) {
                    Box(Modifier.size(20.dp).clip(CircleShape).background(Ocean.crest))
                }
            }
            Column(Modifier.padding(start = 16.dp).weight(1f).clip(RoundedCornerShape(16.dp)).background(Ocean.crest.copy(alpha = 0.14f))
                .border(1.dp, Ocean.crest.copy(alpha = 0.4f), RoundedCornerShape(16.dp)).padding(12.dp)) {
                T("You · $days ${if (days == 1) "day" else "days"} at sea", 15, Heavy)
                T("any day you ride counts", 12, Medium, Color(0xFFB9D6E4), Modifier.padding(top = 2.dp))
            }
        }
        Reef.milestones.filter { it.day > days }.forEach { Milestone(it, false, it.day - days) }
    }
}

private fun DrawScope.timeline(done: Boolean) =
    drawRect(if (done) Ocean.crest else Color(234, 244, 251).copy(alpha = 0.25f), Offset(23.dp.toPx(), 0f), Size(2.dp.toPx(), size.height))

@Composable
private fun Milestone(m: Reef.Milestone, done: Boolean, toGo: Int = 0) {
    Row(Modifier.heightIn(min = 72.dp).drawBehind { timeline(done) }.semantics(mergeDescendants = true) { },
        verticalAlignment = Alignment.CenterVertically) {
        Box(Modifier.width(48.dp), contentAlignment = Alignment.Center) {
            Box(Modifier.size(32.dp).clip(CircleShape).background(if (done) Ocean.crest else Color(0xFF0A2A38))
                .border(1.5.dp, if (done) Color.Transparent else Color(234, 244, 251).copy(alpha = 0.4f), CircleShape),
                contentAlignment = Alignment.Center) {
                T("${m.day}", 12, Heavy, if (done) Ocean.bgDeep else Ocean.mist)
            }
        }
        Column(Modifier.padding(start = 16.dp).weight(1f)) {
            T(m.title, 15, Heavy, if (done) Ocean.text else Ocean.mist)
            T(if (done) "Yours" else "$toGo ${if (toGo == 1) "day" else "days"} to go", 12, Medium,
                if (done) Color(0xFF8FE6F2) else Color(0xFFB9D6E4), Modifier.padding(top = 2.dp))
        }
        val p = m.piece?.let { Reef.piece(it) }
        if (p != null) PieceImage(p, !done, 44.dp)
        else Box(Modifier.size(44.dp), contentAlignment = Alignment.Center) {
            val tint = if (done) Ocean.crest else Color(234, 244, 251).copy(alpha = 0.5f)
            Box(Modifier.size(22.dp).border(1.6.dp, tint, CircleShape), contentAlignment = Alignment.Center) { Icon(Glyph.plus, 12.dp, tint) }
        }
    }
}
