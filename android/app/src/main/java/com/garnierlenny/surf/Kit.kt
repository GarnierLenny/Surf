package com.garnierlenny.surf

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.CubicBezierEasing
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.tween
import androidx.compose.foundation.Canvas
import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.clickable
import androidx.compose.foundation.interaction.MutableInteractionSource
import androidx.compose.foundation.interaction.collectIsPressedAsState
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.clip
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.Path
import androidx.compose.ui.graphics.Shadow
import androidx.compose.ui.graphics.StrokeCap
import androidx.compose.ui.graphics.StrokeJoin
import androidx.compose.ui.graphics.drawscope.Stroke
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.LineHeightStyle
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.Dp
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.material3.Text

// Shared pieces every layer uses (Kit.swift): the palette, type, buttons, entrances.

/** Surf's identity: a calm night sea. Warm coral only ever marks "the urge". */
object Ocean {
    val bg = Color(0xFF061620)
    val bgDeep = Color(0xFF03101A)
    val surfaceLine = Color(0xFF1B4761)
    val text = Color(0xFFEAF4FB)
    val textDim = Color(0xFF8FB0C6)
    val crest = Color(0xFF5AD1E6)
    val urge = Color(0xFFE8615A)
    // The seabed screens: dark ink on sand (every text colour passes 4.5:1 on the whole sand gradient).
    val sandInk = Color(0xFF241704)
    val sandDim = Color(0xFF43321A)
    val sandAccent = Color(0xFF0E6F57)    // fills: buttons, bars, the surfed days
    val sandAccentInk = Color(0xFF08453A) // accent-coloured words
    val sandCard = Color(255, 248, 228).copy(alpha = 0.45f)
    val sandLine = Color(36, 23, 4).copy(alpha = 0.12f)
    val sand = Color(0xFFE8C878)
    val sheet = Color(0xFFF1DCA6)
    val mist = Color(0xFFCFE3EE)
}

val Heavy = FontWeight.ExtraBold
val Bold = FontWeight.Bold
val Semi = FontWeight.SemiBold
val Medium = FontWeight.Medium

/** The system font at the iPhone's sizes (sp: it scales with the phone's font size), `lh` its line height. */
@Composable
fun T(
    text: String, size: Int, weight: FontWeight = FontWeight.Normal, color: Color = Ocean.text, modifier: Modifier = Modifier,
    lh: Int? = null, tracking: Double = 0.0, align: TextAlign? = null, shadow: Double = 0.0, maxLines: Int = Int.MAX_VALUE,
    italic: Boolean = false,
) {
    Text(
        text, modifier, color = color, maxLines = maxLines, textAlign = align,
        style = TextStyle(
            fontSize = size.sp, fontWeight = weight, letterSpacing = tracking.sp,
            lineHeight = lh?.sp ?: androidx.compose.ui.unit.TextUnit.Unspecified,
            lineHeightStyle = LineHeightStyle(LineHeightStyle.Alignment.Center, LineHeightStyle.Trim.None),
            fontStyle = if (italic) androidx.compose.ui.text.font.FontStyle.Italic else null,
            // 1.0's text shadow, so copy stays readable over the sun and the bright sky.
            shadow = if (shadow > 0) Shadow(Color.Black.copy(alpha = shadow.toFloat()), Offset(0f, 1f), 12f) else null,
        ),
    )
}

/** Anything pressable shrinks a little at once (press 160 ms, the design system's curve). */
fun Modifier.press(label: String? = null, enabled: Boolean = true, onClick: () -> Unit): Modifier = composed {
    val source = remember { MutableInteractionSource() }
    val pressed by source.collectIsPressedAsState()
    val scale by animateFloatAsState(if (pressed) 0.97f else 1f, tween(160, easing = CubicBezierEasing(0.23f, 1f, 0.32f, 1f)), label = "press")
    graphicsLayer { scaleX = scale; scaleY = scale }
        .clickable(source, null, enabled = enabled, role = Role.Button, onClick = onClick)
        .then(if (label != null) Modifier.semantics { contentDescription = label } else Modifier)
}

/** Pressable without any pressed look. */
fun Modifier.bare(label: String? = null, enabled: Boolean = true, onClick: () -> Unit): Modifier = composed {
    clickable(remember { MutableInteractionSource() }, null, enabled = enabled, role = Role.Button, onClick = onClick)
        .then(if (label != null) Modifier.semantics { contentDescription = label } else Modifier)
}

/** An entrance like Reanimated's FadeIn / FadeInDown: fade (and slide dy) in after delay ms. */
fun Modifier.enter(ms: Int, delay: Int = 0, dy: Float = 0f): Modifier = composed {
    val p = remember { Animatable(0f) }
    LaunchedEffect(Unit) { p.animateTo(1f, tween(ms, delay, CubicBezierEasing(0.455f, 0.03f, 0.515f, 0.955f))) }
    graphicsLayer {
        alpha = p.value
        translationY = (1 - p.value) * dy * density
    }
}

fun Modifier.sandCard(radius: Dp = 24.dp) = this
    .clip(RoundedCornerShape(radius))
    .background(Ocean.sandCard)
    .border(1.dp, Ocean.sandLine, RoundedCornerShape(radius))

/** The big filled call to action used across layers. */
@Composable
fun CTA(title: String, modifier: Modifier = Modifier, color: Color = Ocean.crest, radius: Dp = 18.dp, height: Dp = 20.dp,
        size: Int = 18, enabled: Boolean = true, onClick: () -> Unit) {
    Box(
        modifier
            .fillMaxWidth()
            .graphicsLayer { alpha = if (enabled) 1f else 0.3f }
            .press(enabled = enabled, onClick = onClick)
            .clip(RoundedCornerShape(radius))
            .background(color)
            .padding(vertical = height),
        contentAlignment = Alignment.Center,
    ) { T(title, size, Heavy, Ocean.bgDeep) }
}

/** A small all-caps kicker above a headline. */
@Composable
fun Kicker(text: String, color: Color = Ocean.crest, shadow: Double = 0.0) =
    T(text.uppercase(), 15, Bold, color, Modifier.padding(bottom = 14.dp), tracking = 0.5, shadow = shadow)

@Composable
fun SectionLabel(text: String, modifier: Modifier = Modifier) =
    T(text.uppercase(), 12, Heavy, Ocean.sandDim, modifier, tracking = 1.0)

/** The floating round button every layer shares: a small dark glass orb, readable over the sun and the deep alike. */
@Composable
fun Orb(icon: Glyph, label: String, dark: Boolean = true, onClick: () -> Unit) {
    Box(
        Modifier
            .size(40.dp)
            .press(label, onClick = onClick)
            .clip(CircleShape)
            .background(if (dark) Color(6, 22, 32).copy(alpha = 0.45f) else Color(255, 248, 228).copy(alpha = 0.7f))
            .border(1.dp, if (dark) Color(234, 244, 251).copy(alpha = 0.14f) else Ocean.sandLine, CircleShape),
        contentAlignment = Alignment.Center,
    ) { Icon(icon, 17.dp, if (dark) Ocean.text else Ocean.sandInk) }
}

/** The few symbols Surf uses, drawn as strokes (SF Symbols on the iPhone). */
enum class Glyph { close, back, forward, chevron, arrowRight, arrowDown, plus, lock, check, soundOn, soundOff, waves }

@Composable
fun Icon(g: Glyph, size: Dp, color: Color, modifier: Modifier = Modifier) {
    Canvas(modifier.size(size)) {
        val u = this.size.width / 24f
        val st = Stroke(2.2f * u, cap = StrokeCap.Round, join = StrokeJoin.Round)
        fun line(vararg p: Float) = drawPath(Path().apply {
            moveTo(p[0] * u, p[1] * u)
            var i = 2
            while (i < p.size) { lineTo(p[i] * u, p[i + 1] * u); i += 2 }
        }, color, style = st)
        when (g) {
            Glyph.close -> { line(5f, 5f, 19f, 19f); line(19f, 5f, 5f, 19f) }
            Glyph.back -> line(15f, 4f, 7f, 12f, 15f, 20f)
            Glyph.chevron -> line(9f, 4f, 17f, 12f, 9f, 20f)
            Glyph.forward, Glyph.arrowRight -> { line(4f, 12f, 20f, 12f); line(13f, 5f, 20f, 12f, 13f, 19f) }
            Glyph.arrowDown -> { line(12f, 4f, 12f, 20f); line(5f, 13f, 12f, 20f, 19f, 13f) }
            Glyph.plus -> { line(12f, 4f, 12f, 20f); line(4f, 12f, 20f, 12f) }
            Glyph.check -> line(4f, 12.5f, 9.5f, 18f, 20f, 6f)
            Glyph.lock -> {
                drawRoundRect(color, Offset(5f * u, 11f * u), androidx.compose.ui.geometry.Size(14f * u, 10f * u),
                    androidx.compose.ui.geometry.CornerRadius(2f * u))
                drawArc(color, 180f, 180f, false, Offset(8f * u, 4f * u), androidx.compose.ui.geometry.Size(8f * u, 10f * u), style = st)
                line(8f, 9f, 8f, 11f); line(16f, 9f, 16f, 11f)
            }
            Glyph.soundOn, Glyph.soundOff -> {
                drawPath(Path().apply {
                    moveTo(3f * u, 9f * u); lineTo(7f * u, 9f * u); lineTo(12f * u, 4.5f * u); lineTo(12f * u, 19.5f * u)
                    lineTo(7f * u, 15f * u); lineTo(3f * u, 15f * u); close()
                }, color)
                if (g == Glyph.soundOn) {
                    drawArc(color, -45f, 90f, false, Offset(9f * u, 8f * u), androidx.compose.ui.geometry.Size(8f * u, 8f * u), style = st)
                    drawArc(color, -50f, 100f, false, Offset(7f * u, 4f * u), androidx.compose.ui.geometry.Size(15f * u, 16f * u), style = st)
                } else { line(15.5f, 9f, 21.5f, 15f); line(21.5f, 9f, 15.5f, 15f) }
            }
            Glyph.waves -> for (y in listOf(9f, 15f)) drawPath(Path().apply {
                moveTo(2f * u, y * u)
                quadraticTo(5.3f * u, (y - 4f) * u, 8.6f * u, y * u)
                quadraticTo(11.9f * u, (y + 4f) * u, 15.2f * u, y * u)
                quadraticTo(18.5f * u, (y - 4f) * u, 21.8f * u, y * u)
            }, color, style = st)
        }
    }
}

/** The breath pacer: a rounded pill whose fill rises on the inhale and drains on the exhale. */
@Composable
fun LungBar(fill: Driven, frame: Long) {
    Canvas(Modifier.size(52.dp, 182.dp)) {
        @Suppress("UNUSED_EXPRESSION") frame
        val f = fill.at(nowMs()).toFloat()
        val r = 26.dp.toPx()
        drawRoundRect(Ocean.crest, cornerRadius = androidx.compose.ui.geometry.CornerRadius(r), style = Stroke(2.dp.toPx()),
            topLeft = Offset(1.dp.toPx(), 1.dp.toPx()), size = androidx.compose.ui.geometry.Size(size.width - 2.dp.toPx(), size.height - 2.dp.toPx()))
        val fh = (f * 166).coerceAtLeast(0f).dp.toPx()
        drawRoundRect(Ocean.crest.copy(alpha = 0.8f + f * 0.2f), topLeft = Offset(8.dp.toPx(), size.height - 8.dp.toPx() - fh),
            size = androidx.compose.ui.geometry.Size(36.dp.toPx(), fh), cornerRadius = androidx.compose.ui.geometry.CornerRadius(20.dp.toPx()))
    }
}

fun diveLabel(seconds: Int) = if (seconds < 120) "$seconds seconds" else "${seconds / 60} minutes"
