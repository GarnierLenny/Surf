package com.garnierlenny.surf

import android.text.format.DateFormat
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.selection.toggleable
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.material3.ModalBottomSheet
import androidx.compose.material3.Switch
import androidx.compose.material3.SwitchDefaults
import androidx.compose.material3.rememberModalBottomSheetState
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.shadow
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.geometry.Size
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.max

// The You tab (YouView.swift): you standing on your sea and how your dive feels. Dark ink on light glass over the
// shallows' colours. You is a page above the ocean, not a place in it: it doesn't move the sea, it hides it.
// ponytail: no Guard, check-ins, Surf Deep, seas or face picker yet; each comes back here when it ships on Android.

/** The shallows' palette: dark ink on light glass. */
object Shallows {
    val ink = Color(0xFF03202D)
    val dim = Color(0xFF245B6C)
    val accent = Color(0xFF0A5A73)
    val toggle = Color(0xFF0E7A96)
    val card = Color.White.copy(alpha = 0.55f)
    val line = Color(3, 32, 45).copy(alpha = 0.08f)
    val foot = Color(0xFF04303E)
    val bg = Brush.verticalGradient(0f to Color(0xFFA6E1EE), 0.45f to Color(0xFF6CC4DA), 1f to Color(0xFF3F9FBA))
}

private fun Modifier.shallowCard(radius: Dp = 24.dp) = this
    .clip(RoundedCornerShape(radius))
    .background(Shallows.card)
    .border(1.dp, Shallows.line, RoundedCornerShape(radius))

/** The piece you show as yourself: your first wave's seahorse, else any piece you have. */
fun face(c: ReefCollection): Piece? =
    if (c.has("seahorse")) Reef.piece("seahorse") else Reef.catalogue.firstOrNull { c.has(it.id) }

/** Your sea, painted small: the Sunlit sea until the other seas ship. */
private object CardSea {
    val sky = listOf(Color(0xFF5AA9D6), Color(0xFFA8D4EC))
    val water = listOf(Color(0xFF3A9BB5), Color(0xFF1B5F78))
    val sun = Color(0xFFFFF6D8)
    val sand = Color(0xFFE8C878)
    const val NAME = "Sunlit"
}

/** 0…1…0, smooth, over `period` seconds. */
private fun wave(t: Double, period: Double, delay: Double = 0.0) = 0.5 - 0.5 * cos(2 * PI * (t - delay) / period)

@OptIn(ExperimentalMaterial3Api::class)
@Composable
fun YouScreen(onJournal: () -> Unit, onReef: () -> Unit, onReplay: () -> Unit) {
    val s = Store.s
    val c = remember(s) { Reef.collect(s) }
    val first = s.entries.minOfOrNull { it.timestamp }
    var breathing by remember { mutableStateOf(false) }
    val context = LocalContext.current
    val version = remember { runCatching { context.packageManager.getPackageInfo(context.packageName, 0).versionName }.getOrNull() ?: "1.0" }

    Column(
        Modifier.fillMaxSize().background(Shallows.bg).verticalScroll(rememberScrollState()).statusBarsPadding()
            .padding(start = 24.dp, end = 24.dp, top = 24.dp).navigationBarsPadding().padding(bottom = 48.dp + 60.dp),
    ) {
        T("You", 34, Heavy, Shallows.ink, Modifier.semantics { heading() }, lh = 40, tracking = -0.5)

        SeaCard(face(c), c.days, first?.let { "since " + day(it) } ?: "starts with your first wave", Modifier.padding(top = 24.dp))

        Row(Modifier.padding(top = 12.dp), horizontalArrangement = Arrangement.spacedBy(12.dp)) {
            Total(s.entries.size, "wave ridden", "waves ridden", Modifier.weight(1f), onJournal)
            Total(c.owned, "piece earned", "pieces earned", Modifier.weight(1f), onReef)
        }

        Label("Your dive")
        Column(Modifier.shallowCard()) {
            Row(Modifier.fillMaxWidth().heightIn(min = 52.dp).padding(horizontal = 16.dp), verticalAlignment = Alignment.CenterVertically) {
                T("Length", 15, Semi, Shallows.ink, Modifier.weight(1f))
                T(diveLabel(s.diveSeconds), 15, Semi, Shallows.dim)
            }
            Line()
            Link("Breathing", "${s.breathInSec}s in · ${s.breathOutSec}s out") { breathing = true }
            Line()
            Row(
                Modifier.fillMaxWidth().heightIn(min = 52.dp)
                    .toggleable(s.soundEnabled, role = Role.Switch) { v ->
                        Haptic.selection()
                        Store.update { it.copy(soundEnabled = v) }
                        Sound.setEnabled(v)
                    }
                    .padding(horizontal = 16.dp),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                T("Ocean sound", 15, Semi, Shallows.ink, Modifier.weight(1f))
                Switch(s.soundEnabled, null, colors = SwitchDefaults.colors(checkedTrackColor = Shallows.toggle))
            }
            Line()
            Link("Replay the intro", null, onReplay)
        }

        T("Nothing you enter ever leaves your phone.\nNo account, no cloud, no tracking. · Surf $version",
            12, Semi, Shallows.foot, Modifier.fillMaxWidth().padding(top = 32.dp), lh = 16, align = TextAlign.Center)
    }

    if (breathing) ModalBottomSheet({ breathing = false }, sheetState = rememberModalBottomSheetState(skipPartiallyExpanded = true),
        containerColor = Ocean.bg) {
        Column(Modifier.verticalScroll(rememberScrollState()).padding(start = 24.dp, end = 24.dp, bottom = 24.dp)) {
            T("Breathing", 22, Heavy)
            T("The pace of every dive. Free, always.", 15, Medium, Ocean.textDim, Modifier.padding(top = 8.dp, bottom = 24.dp))
            BreathPicker()
        }
    }
}

private fun day(ts: Double): String =
    SimpleDateFormat(DateFormat.getBestDateTimePattern(Locale.getDefault(), "dMMM"), Locale.getDefault()).format(Date(ts.toLong()))

@Composable
private fun Label(text: String) =
    T(text.uppercase(), 12, Heavy, Shallows.accent, Modifier.padding(top = 40.dp, bottom = 12.dp).semantics { heading() }, tracking = 1.0)

@Composable
private fun Line() = Box(Modifier.fillMaxWidth().height(1.dp).background(Shallows.line))

@Composable
private fun Total(n: Int, one: String, many: String, modifier: Modifier, onClick: () -> Unit) {
    val word = if (n == 1) one else many
    Row(
        modifier.press("$n $word") { Haptic.selection(); onClick() }.shallowCard().padding(16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Column(Modifier.weight(1f)) {
            T("$n", 22, Heavy, Shallows.ink, lh = 28)
            T(word, 12, Semi, Shallows.dim)
        }
        Icon(Glyph.chevron, 13.dp, Shallows.dim)
    }
}

@Composable
private fun Link(title: String, value: String?, onClick: () -> Unit) {
    Row(
        Modifier.fillMaxWidth().heightIn(min = 52.dp).bare(listOfNotNull(title, value).joinToString(", ")) { Haptic.selection(); onClick() }
            .padding(horizontal = 16.dp),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        T(title, 15, Semi, Shallows.ink, Modifier.weight(1f))
        if (value != null) T(value, 15, Semi, Shallows.dim, Modifier.padding(start = 8.dp))
        Icon(Glyph.chevron, 13.dp, Shallows.dim, Modifier.padding(start = 12.dp))
    }
}

/** You, standing on your sea: the swell drifts, light glints under the sun, your piece bobs. Slow on purpose. */
@Composable
private fun SeaCard(face: Piece?, days: Int, since: String, modifier: Modifier) {
    var frame by remember { mutableLongStateOf(0L) }
    LaunchedEffect(Unit) { while (true) withFrameNanos { frame = it } }
    val shape = RoundedCornerShape(28.dp)
    BoxWithConstraints(
        modifier.fillMaxWidth().height(200.dp)
            .shadow(16.dp, shape, ambientColor = Color(3, 32, 45), spotColor = Color(3, 32, 45)).clip(shape),
    ) {
        val kd = maxWidth / 342
        Canvas(Modifier.fillMaxSize()) {
            @Suppress("UNUSED_EXPRESSION") frame
            drawSea(nowMs() / 1000, size.width / 342)
        }
        if (face != null) Box(Modifier.offset(x = kd * 16, y = kd * 58).graphicsLayer {
            @Suppress("UNUSED_EXPRESSION") frame
            translationY = (-3 * wave(nowMs() / 1000, 9.6) * density).toFloat()
        }) {
            PieceImage(face, size = kd * 112)
        }
        Column(Modifier.offset(x = kd * 192, y = kd * 92).semantics(mergeDescendants = true) { }) {
            T("$days", 34, Heavy, Color.White, lh = 40, shadow = 0.35)
            T(if (days == 1) "day at sea" else "days at sea", 15, Heavy, Color.White, shadow = 0.35)
            T(since, 12, Semi, Color.White.copy(alpha = 0.85f), shadow = 0.35)
        }
        // The sea's name: nothing to change until the other seas ship.
        Row(
            Modifier.align(Alignment.TopEnd).padding(12.dp).height(36.dp).clip(CircleShape)
                .background(Color(3, 32, 45).copy(alpha = 0.38f)).padding(start = 6.dp, end = 12.dp)
                .clearAndSetSemantics { contentDescription = "Your sea: ${CardSea.NAME}" },
            verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(6.dp),
        ) {
            Canvas(Modifier.size(24.dp).clip(CircleShape)) {
                drawRect(CardSea.sky[0], size = Size(size.width, size.height / 2))
                drawRect(CardSea.water[1], Offset(0f, size.height / 2), Size(size.width, size.height / 2))
                drawCircle(CardSea.sun, 3.dp.toPx(), center + Offset(4.dp.toPx(), -5.dp.toPx()))
            }
            T(CardSea.NAME, 12, Heavy, Color.White)
        }
    }
}

/** The card's sea in iPhone points times k (YouView.swift's draw). */
private fun androidx.compose.ui.graphics.drawscope.DrawScope.drawSea(t: Double, k: Float) {
    val w = size.width
    val h = size.height
    val sea = 84 * k
    drawRect(Brush.verticalGradient(CardSea.sky, 0f, sea), size = Size(w, sea))
    // The sun, its glow breathing over 12 seconds.
    val sun = Offset(150 * k, 38 * k)
    drawCircle(Brush.radialGradient(listOf(CardSea.sun.copy(alpha = 0.8f), CardSea.sun.copy(alpha = 0f)), sun, 40 * k), 40 * k, sun,
        alpha = (0.55 + 0.45 * wave(t, 12.0)).toFloat())
    drawCircle(CardSea.sun, 13 * k, sun)
    drawRect(Brush.verticalGradient(CardSea.water, sea, h), Offset(0f, sea), Size(w, h - sea))
    // The swell: crests 38 apart, drifting one full wave every 9 seconds.
    val step = 38 * k
    var x = -((t / 9 * 2 * step) % (2 * step)).toFloat()
    val swell = Path().apply { moveTo(x, sea) }
    var up = true
    while (x < w) {
        swell.quadraticTo(x + step / 2, sea + (if (up) -6 else 6) * k, x + step, sea)
        x += step
        up = !up
    }
    drawPath(swell, Color.White.copy(alpha = 0.85f), style = Stroke(3 * k))
    // Light on the water under the sun, one glint after another.
    listOf(floatArrayOf(150f, 96f, 9f, 1.6f), floatArrayOf(157f, 106f, 6f, 1.3f), floatArrayOf(146f, 116f, 4f, 1.1f)).forEachIndexed { i, g ->
        drawOval(Color.White, Offset((g[0] - g[2]) * k, (g[1] - g[3]) * k), Size(g[2] * 2 * k, g[3] * 2 * k),
            alpha = (0.9 * wave(t, 3.2, i * 1.1)).toFloat())
    }
    val ripples = Path().apply {
        moveTo(140 * k, 136 * k); quadraticTo(154 * k, 132 * k, 168 * k, 136 * k)
        moveTo(262 * k, 178 * k); quadraticTo(278 * k, 173 * k, 294 * k, 178 * k)
    }
    drawPath(ripples, Color.White.copy(alpha = 0.3f), style = Stroke(2 * k, cap = StrokeCap.Round))
    val sand = Path().apply {
        moveTo(0f, 160 * k)
        quadraticTo(60 * k, 134 * k, 130 * k, 146 * k)
        quadraticTo(180 * k, 156 * k, 226 * k, h)
        lineTo(0f, h)
        close()
    }
    drawPath(sand, CardSea.sand)
}

/** Your face on your sea, as a small round picture: the You tab's icon. */
@Composable
fun SeaFace(piece: Piece?, size: Dp, ring: Color) {
    Box(Modifier.size(size).clip(CircleShape).border(max(1.5f, size.value / 30).dp, ring, CircleShape).clearAndSetSemantics { },
        contentAlignment = Alignment.Center) {
        Canvas(Modifier.fillMaxSize()) {
            val d = this.size.width
            drawRect(Brush.verticalGradient(0f to CardSea.sky[0], 0.44f to CardSea.sky[1], 0.45f to CardSea.water[0], 1f to CardSea.water[1]))
            drawCircle(CardSea.sun, d * 0.065f, center + Offset(d * 0.22f, -d * 0.25f))
            drawOval(CardSea.sand, Offset(center.x - d * 0.65f, center.y + d * 0.42f - d * 0.25f), Size(d * 1.3f, d * 0.5f))
        }
        if (piece != null) Box(Modifier.offset(y = size * 0.05f)) { PieceImage(piece, size = size * 0.62f) }
    }
}

/** The breathing pace: a pacer that breathes at the pace you pick, exactly like the ride. */
@Composable
private fun BreathPicker() {
    val s = Store.s
    val fill = remember { Driven(0.15) }
    var frame by remember { mutableLongStateOf(0L) }
    LaunchedEffect(Unit) { while (true) withFrameNanos { frame = it } }
    LaunchedEffect(s.breathInSec, s.breathOutSec) {
        fill.set(0.15)
        fill.run(listOf(Driven.Seg(1.0, s.breathInSec * 1000.0, Easing.inOutSin), Driven.Seg(0.15, s.breathOutSec * 1000.0, Easing.inOutSin)), loop = true)
    }
    Column(
        Modifier.fillMaxWidth().clip(RoundedCornerShape(24.dp)).background(Color.White.copy(alpha = 0.05f))
            .border(1.dp, Ocean.surfaceLine, RoundedCornerShape(24.dp)).padding(18.dp),
        horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.spacedBy(14.dp),
    ) {
        Column(Modifier.padding(vertical = 4.dp).clearAndSetSemantics { }, horizontalAlignment = Alignment.CenterHorizontally) {
            LungBar(fill, frame)
            T("${s.breathInSec}s in · ${s.breathOutSec}s out", 13, Semi, Ocean.textDim, Modifier.padding(top = 10.dp))
        }
        Pace("Breathe in", s.breathInSec) { v -> Store.update { it.copy(breathInSec = v) } }
        Pace("Breathe out", s.breathOutSec) { v -> Store.update { it.copy(breathOutSec = v) } }
        // Only when the pace differs from Surf's default.
        if (s.breathInSec != 4 || s.breathOutSec != 6)
            T("Reset to default (4s in · 6s out)", 13, Semi, Ocean.textDim.copy(alpha = 0.75f),
                Modifier.bare { Haptic.selection(); Store.update { it.copy(breathInSec = 4, breathOutSec = 6) } }.padding(8.dp))
    }
}

@Composable
private fun Pace(label: String, value: Int, pick: (Int) -> Unit) {
    Column(Modifier.fillMaxWidth()) {
        T(label, 13, Bold, Ocean.textDim, Modifier.padding(bottom = 8.dp))
        Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            for (v in 3..8) {
                val on = v == value
                Box(
                    Modifier.weight(1f).height(40.dp)
                        .bare("$label, $v seconds${if (on) ", selected" else ""}") { Haptic.selection(); pick(v) }
                        .clip(RoundedCornerShape(12.dp))
                        .background(if (on) Ocean.crest.copy(alpha = 0.14f) else Color.Transparent)
                        .border(1.5.dp, if (on) Ocean.crest else Ocean.surfaceLine, RoundedCornerShape(12.dp)),
                    contentAlignment = Alignment.Center,
                ) { T("$v", 16, Bold, if (on) Ocean.crest else Ocean.textDim) }
            }
        }
    }
}

