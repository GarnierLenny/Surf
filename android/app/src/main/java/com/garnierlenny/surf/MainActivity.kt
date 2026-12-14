package com.garnierlenny.surf

import android.graphics.Color as AColor
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.SystemBarStyle
import androidx.activity.compose.BackHandler
import androidx.activity.compose.setContent
import androidx.activity.enableEdgeToEdge
import androidx.compose.animation.AnimatedContent
import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.tween
import androidx.compose.animation.fadeIn
import androidx.compose.animation.fadeOut
import androidx.compose.animation.togetherWith
import androidx.compose.foundation.ExperimentalFoundationApi
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.navigationBarsPadding
import androidx.compose.foundation.layout.offset
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.statusBarsPadding
import androidx.compose.foundation.layout.systemBarsPadding
import androidx.compose.foundation.pager.HorizontalPager
import androidx.compose.foundation.pager.rememberPagerState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableLongStateOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.setValue
import androidx.compose.runtime.snapshotFlow
import androidx.compose.runtime.withFrameNanos
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.composed
import androidx.compose.ui.draw.alpha
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.ColorFilter
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.platform.LocalView
import androidx.compose.ui.res.painterResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.unit.dp
import androidx.core.view.WindowCompat
import kotlin.math.sin

class MainActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        enableEdgeToEdge(SystemBarStyle.dark(AColor.TRANSPARENT), SystemBarStyle.dark(AColor.TRANSPARENT))
        Store.load(this)
        Haptic.view = window.decorView
        Sound.start(this)
        Sound.setEnabled(Store.s.soundEnabled)
        setContent { Root() }
    }

    override fun onStart() {
        super.onStart()
        Sound.setActive(true)
    }

    override fun onStop() {
        super.onStop()
        Sound.setActive(false)
    }
}

/** Where you are among the tabs, all over one sea. */
enum class Tab { surf, journal, reef, you }

/** Full-screen moments that cover the tabs: the ride and the science. `surface` means none: the tabs show. */
enum class Mode { surface, ride, about }

/** The whole experience lives over one persistent sea (SurfApp.swift): the first run, the tabs and every full-screen
 *  moment are layers that cross-fade, and switching tabs moves the sea's depth instead of a page. */
@Composable
fun Root() {
    val s = Store.s
    var mode by rememberSaveable { mutableStateOf(Mode.surface) }
    var tab by rememberSaveable { mutableStateOf(Tab.surf) }
    var rideOnSand by remember { mutableStateOf(false) }
    val collection = remember(s) { Reef.collect(s) }
    val reef = remember(s) { Reef.placed(s, collection) }
    val onHome = s.hasOnboarded && mode == Mode.surface && tab == Tab.surf

    // Back at rest on the surface: rise gently. SURF surfaces letter by letter once the sea is up.
    LaunchedEffect(onHome) {
        if (onHome) {
            val letters = if (Sea.depth.value > 0.25) 1.3 else 0.4
            Sea.surge.set(0.0)
            Sea.breathAmp.set(0.0)
            Sea.depth.to(SURFACE_DEPTH, 1600.0, Easing.inOutCubic)
            Sea.wordmark.to(1.0, 1800.0, Easing.linear, delay = letters * 1000)
        } else Sea.wordmark.to(0.0, 250.0)
    }
    // The piano: clear on the home, muffled on the other tabs (you're under water there), silent in a dive.
    LaunchedEffect(s.hasOnboarded, mode, tab) {
        Sound.setPlace(if (!s.hasOnboarded || mode != Mode.surface) Sound.Place.none else if (tab == Tab.surf) Sound.Place.home else Sound.Place.below)
        if (mode == Mode.ride) Sound.beginRide() else Sound.endRide()
        if (mode != Mode.ride) rideOnSand = false
    }
    LaunchedEffect(tab) { if (s.hasOnboarded) Haptic.selection() }

    // Dark clock and buttons on the sand, light ones on the water.
    val onTabs = s.hasOnboarded && mode == Mode.surface
    val sandTop = onTabs && (Bars.sandTop || tab == Tab.you) // the ride's seabed has dark water at the top
    val sandBottom = (onTabs && tab != Tab.surf) || (mode == Mode.ride && rideOnSand)
    val view = LocalView.current
    LaunchedEffect(sandTop, sandBottom) {
        val window = (view.context as? ComponentActivity)?.window ?: return@LaunchedEffect
        WindowCompat.getInsetsController(window, view).apply {
            isAppearanceLightStatusBars = sandTop
            isAppearanceLightNavigationBars = sandBottom
        }
    }

    BackHandler(s.hasOnboarded && (mode != Mode.surface || tab != Tab.surf)) {
        if (mode != Mode.surface) mode = Mode.surface else tab = Tab.surf
    }

    Box(Modifier.fillMaxSize().background(Ocean.bg).quake(!s.hasOnboarded)) {
        // The Journal draws its own copy of the sea, which scrolls with its page, and You hides it: this one rests meanwhile.
        SeaView(reef, paused = onTabs && (tab == Tab.journal || tab == Tab.you))
        val layer = if (!s.hasOnboarded) "onboarding" else if (mode == Mode.surface) "tabs" else mode.name
        AnimatedContent(layer, transitionSpec = { fadeIn(tween(500)) togetherWith fadeOut(tween(400)) }, label = "layer") { l ->
            when (l) {
                "onboarding" -> Onboarding { ride ->
                    if (ride) mode = Mode.ride
                    Store.update { it.copy(hasOnboarded = true) }
                }
                "ride" -> RideScreen(onSand = { rideOnSand = it }) { mode = Mode.surface }
                "about" -> About { mode = Mode.surface }
                else -> Box(Modifier.fillMaxSize()) {
                    AnimatedContent(tab, transitionSpec = { fadeIn(tween(350)) togetherWith fadeOut(tween(250)) }, label = "tab") { t ->
                        when (t) {
                            Tab.surf -> Home(
                                ridden = s.entries.size, soundOn = s.soundEnabled,
                                onRide = { Haptic.medium(); mode = Mode.ride },
                                onAbout = { Haptic.selection(); mode = Mode.about },
                                onReef = { tab = Tab.reef },
                                onSound = { Haptic.selection(); Store.update { it.copy(soundEnabled = !it.soundEnabled) }; Sound.setEnabled(Store.s.soundEnabled) },
                            )
                            Tab.journal -> Journal()
                            Tab.reef -> ReefScreen()
                            Tab.you -> YouScreen(onJournal = { tab = Tab.journal }, onReef = { tab = Tab.reef }, onReplay = {
                                tab = Tab.surf
                                Store.update { it.copy(hasOnboarded = false) }
                            })
                        }
                    }
                    TabBar(tab, face(collection), Modifier.align(Alignment.BottomCenter)) { tab = it }
                }
            }
        }
    }
}

/** Surf's tab bar: cyan on the water, dark ink on the sand and in the shallows. You's icon is your face on your sea. */
@Composable
private fun TabBar(tab: Tab, face: Piece?, modifier: Modifier, select: (Tab) -> Unit) {
    val (bg, ink, on) = when (tab) {
        Tab.surf -> Triple(Color(6, 22, 32).copy(alpha = 0.35f), Ocean.text, Ocean.crest)
        Tab.you -> Triple(Color.White.copy(alpha = 0.6f), Shallows.ink, Shallows.accent)
        else -> Triple(Color(0xFFF1DCA6).copy(alpha = 0.94f), Ocean.sandInk, Ocean.sandAccent)
    }
    Row(
        modifier.fillMaxWidth().background(bg).navigationBarsPadding().height(60.dp),
        horizontalArrangement = Arrangement.SpaceEvenly, verticalAlignment = Alignment.CenterVertically,
    ) {
        listOf(Tab.surf to R.drawable.tab_surf, Tab.journal to R.drawable.tab_journal, Tab.reef to R.drawable.tab_reef, Tab.you to 0).forEach { (t, icon) ->
            val c = if (t == tab) on else ink.copy(alpha = 0.7f)
            Column(Modifier.weight(1f).bare(t.name.replaceFirstChar { it.uppercase() }) { select(t) }.padding(vertical = 6.dp),
                horizontalAlignment = Alignment.CenterHorizontally) {
                if (t == Tab.you) SeaFace(face, 25.dp, c)
                else androidx.compose.foundation.Image(painterResource(icon), null, Modifier.size(25.dp), colorFilter = ColorFilter.tint(c))
                T(t.name.replaceFirstChar { it.uppercase() }, 11, Semi, c, Modifier.padding(top = 2.dp).clearAndSetSemantics { })
            }
        }
    }
}

/** The calm surface: the whole sea is the button. */
@Composable
private fun Home(ridden: Int, soundOn: Boolean, onRide: () -> Unit, onAbout: () -> Unit, onReef: () -> Unit, onSound: () -> Unit) {
    // The words fade in after the wordmark has started to surface: later when the sea still has to rise.
    val delay = remember { if (Sea.depth.value > 0.25) 2200 else 1300 }
    val shown = remember { Animatable(0f) }
    LaunchedEffect(Unit) { shown.animateTo(1f, tween(800, delay)) }
    BoxWithConstraints(Modifier.fillMaxSize().bare("Ride a wave", onClick = onRide)) {
        val full = maxHeight
        Column(
            Modifier.fillMaxSize().statusBarsPadding().padding(start = 28.dp, end = 28.dp, top = 16.dp, bottom = 18.dp + 60.dp)
                .navigationBarsPadding()
                .graphicsLayer { alpha = shown.value; translationY = (1 - shown.value) * 6 * density },
        ) {
            // Pushed below the wordmark's submerged letters.
            Column(Modifier.fillMaxWidth().weight(1f).offset(y = full * 0.1f).clearAndSetSemantics { },
                horizontalAlignment = Alignment.CenterHorizontally, verticalArrangement = Arrangement.Center) {
                T("Ride a wave", 36, Heavy, tracking = -0.5, shadow = 0.5)
                T("tap anywhere · ${diveLabel(90)}", 15, Semi, Ocean.text.copy(alpha = 0.85f), Modifier.padding(top = 8.dp), shadow = 0.5)
            }
            Row(Modifier.align(Alignment.CenterHorizontally).bare(onClick = onAbout).padding(10.dp),
                verticalAlignment = Alignment.CenterVertically) {
                T("Why 90 seconds works", 15, Semi, Ocean.text.copy(alpha = 0.85f), shadow = 0.5)
                Icon(Glyph.arrowDown, 13.dp, Ocean.text, Modifier.padding(start = 6.dp))
            }
        }
        // Top right, out of the way: the waves you've ridden (a total that only counts up, never a streak) and the sound.
        Row(Modifier.align(Alignment.TopEnd).statusBarsPadding().padding(top = 12.dp, end = 28.dp)
            .graphicsLayer { alpha = shown.value }, horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            if (ridden > 0) Row(
                Modifier.height(44.dp).bare("$ridden ${if (ridden == 1) "wave" else "waves"} ridden. Opens your reef", onClick = onReef),
                verticalAlignment = Alignment.CenterVertically,
            ) {
                Row(Modifier.height(36.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.22f)).padding(horizontal = 14.dp),
                    verticalAlignment = Alignment.CenterVertically) {
                    Icon(Glyph.waves, 15.dp, Ocean.text)
                    T("$ridden", 15, Bold, modifier = Modifier.padding(start = 6.dp))
                }
            }
            Box(Modifier.size(44.dp).bare(if (soundOn) "Sound on" else "Sound off", onClick = onSound), contentAlignment = Alignment.Center) {
                Box(Modifier.size(36.dp).clip(CircleShape).background(Color.Black.copy(alpha = 0.22f)), contentAlignment = Alignment.Center) {
                    Icon(if (soundOn) Glyph.soundOn else Glyph.soundOff, 17.dp, Ocean.text)
                }
            }
        }
    }
}

// "Why 90 seconds works": the science as a horizontal dive. Each swipe takes you one card further and deeper.
private val cards = listOf(
    Triple("Why 90 seconds", "An urge is a wave,\nnot a command.",
        "Urge surfing comes from Mindfulness-Based Relapse Prevention (Bowen, Marlatt). Cravings rise, crest, and fall on their own, usually within minutes, if you watch them instead of fighting or feeding them."),
    Triple("The pause", "A short pause changes\nwhat you do next.",
        "In a field study of the one sec app (PNAS, 2023), adding a brief pause before opening an app led people to abandon about 36% of those impulsive opens. The wave loses most of its pull while you wait."),
    Triple("Naming it", "Naming the feeling\nturns the volume down.",
        "Putting feelings into words, what researchers call affect labelling, lowers activity in the brain’s threat centre (Lieberman et al.). Rating your urge from 0 to 10 is a small version of exactly that."),
    Triple("Honest limits", "A tool for the moment,\nnot a cure.",
        "These studies are about attention and craving in general, not proof that Surf specifically will change your habits. Surf never blocks anything, tracks nothing, and nothing you enter ever leaves your phone."),
)

@OptIn(ExperimentalFoundationApi::class)
@Composable
private fun About(onClose: () -> Unit) {
    val pager = rememberPagerState { cards.size }
    LaunchedEffect(Unit) {
        Sea.depth.to(0.5, 1400.0, Easing.inOutCubic)
        // The swipe drives the descent: the further you go, the deeper you are.
        snapshotFlow { pager.currentPage + pager.currentPageOffsetFraction }.collect { x ->
            if (pager.isScrollInProgress) Sea.depth.set(0.5 + x / (cards.size - 1) * (0.88 - 0.5))
        }
    }
    LaunchedEffect(pager.currentPage) {
        if (pager.currentPage > 0) Haptic.selection()
        if (pager.currentPage == cards.size - 1) Store.update { it.copy(scienceRead = true) }
    }
    BackHandler(onBack = onClose)
    Box(Modifier.fillMaxSize()) {
        HorizontalPager(pager, Modifier.fillMaxSize()) { i ->
            val (kicker, title, body) = cards[i]
            Column(Modifier.fillMaxSize().systemBarsPadding().padding(start = 32.dp, end = 32.dp, top = 76.dp, bottom = 90.dp)) {
                Spacer(Modifier.weight(1f))
                Kicker(kicker, shadow = 0.45)
                T(title, 34, Heavy, lh = 40, tracking = -0.5, shadow = 0.45)
                T(body, 17, color = Ocean.mist, modifier = Modifier.padding(top = 18.dp), lh = 26, shadow = 0.45)
                Spacer(Modifier.weight(1f))
                if (i == 0) T("swipe to go deeper", 13, Semi, Ocean.text.copy(alpha = 0.6f),
                    Modifier.align(Alignment.CenterHorizontally).padding(bottom = 6.dp), shadow = 0.45)
            }
        }
        Box(Modifier.align(Alignment.TopEnd).systemBarsPadding().padding(end = 24.dp, top = 12.dp)) { Orb(Glyph.close, "Close", onClick = onClose) }
        Row(Modifier.align(Alignment.BottomCenter).systemBarsPadding().padding(bottom = 28.dp)
            .semantics { contentDescription = "Card ${pager.currentPage + 1} of ${cards.size}" },
            horizontalArrangement = Arrangement.spacedBy(8.dp)) {
            repeat(cards.size) { i ->
                Box(Modifier.size(7.dp).clip(CircleShape).background(if (i == pager.currentPage) Ocean.crest else Color.White.copy(alpha = 0.3f)))
            }
        }
    }
}

/** The first run's wave shakes everything, sea and words alike, zoomed in a touch so the edges never show. */
fun Modifier.quake(on: Boolean): Modifier = composed {
    var frame by remember { mutableLongStateOf(0L) }
    LaunchedEffect(on) { if (on) while (true) withFrameNanos { frame = it } }
    if (!on) this else graphicsLayer {
        @Suppress("UNUSED_EXPRESSION") frame
        val s = nowMs() / 1000
        val u = Sea.urge
        val q = Sea.quake * Sea.quake // only strong near the crest
        scaleX = (1 + 0.035 * u).toFloat()
        scaleY = scaleX
        translationX = ((sin(s * 41) + sin(s * 67) * 0.5) * 4 * q * density).toFloat()
        translationY = ((sin(s * 53) + sin(s * 29) * 0.5) * 3.4 * q * density).toFloat()
    }
}

