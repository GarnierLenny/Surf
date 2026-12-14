package com.garnierlenny.surf

import java.time.Instant
import java.time.ZoneId
import java.time.ZonedDateTime

// The reef you build (Reef.swift). Every wave earns a piece; you place your favourites in slots. Everything comes from
// your waves and a few facts Surf saw happen, never from what you answer about a wave, so answering honestly never costs
// you a piece. Nothing can be bought, nothing is random, nothing resets.

enum class Tier(val label: String, val blurb: String) {
    common("Common", "Any wave you ride brings the next one you’re missing."),
    rare("Rare", "Something you did. Earned, never luck."),
    legendary("Legendary", "Dedication. Every count only goes up."),
    mythic("Mythic", "A year of dedication. Very few will see these."),
}

data class Piece(
    val id: String,
    val name: String,
    val called: String,  // in a sentence: "a coral"
    val tier: Tier,
    val how: String,     // how to get it, on a locked piece
    val because: String, // why you got it, when it lands
    val ready: Boolean = true, // false: the feature it needs isn't in Surf for Android yet
) {
    val image get() = if (id == "bluewhale") "whale" else id
    val drawable get() = pieceDrawable(image)
}

private val pieceIds = mapOf(
    "anchor" to R.drawable.piece_anchor, "anemone" to R.drawable.piece_anemone, "braincoral" to R.drawable.piece_braincoral, "butterflyfish" to R.drawable.piece_butterflyfish,
    "chest" to R.drawable.piece_chest, "clownfish" to R.drawable.piece_clownfish, "coral" to R.drawable.piece_coral, "cuttlefish" to R.drawable.piece_cuttlefish,
    "dolphin" to R.drawable.piece_dolphin, "galleon" to R.drawable.piece_galleon, "giantclam" to R.drawable.piece_giantclam, "goldseahorse" to R.drawable.piece_goldseahorse,
    "hermitcrab" to R.drawable.piece_hermitcrab, "jellyfish" to R.drawable.piece_jellyfish, "kelp" to R.drawable.piece_kelp, "lanternfish" to R.drawable.piece_lanternfish,
    "lighthouse" to R.drawable.piece_lighthouse, "manta" to R.drawable.piece_manta, "moonjelly" to R.drawable.piece_moonjelly, "moray" to R.drawable.piece_moray,
    "nautilus" to R.drawable.piece_nautilus, "nudibranch" to R.drawable.piece_nudibranch, "octopus" to R.drawable.piece_octopus, "otter" to R.drawable.piece_otter,
    "parrotfish" to R.drawable.piece_parrotfish, "pearl" to R.drawable.piece_pearl, "puffer" to R.drawable.piece_puffer, "ray" to R.drawable.piece_ray,
    "sanddollar" to R.drawable.piece_sanddollar, "seadragon" to R.drawable.piece_seadragon, "seafan" to R.drawable.piece_seafan, "seagrass" to R.drawable.piece_seagrass,
    "seahorse" to R.drawable.piece_seahorse, "shell" to R.drawable.piece_shell, "shrimp" to R.drawable.piece_shrimp, "sponge" to R.drawable.piece_sponge,
    "starfish" to R.drawable.piece_starfish, "tubeworms" to R.drawable.piece_tubeworms, "turtle" to R.drawable.piece_turtle, "urchin" to R.drawable.piece_urchin,
    "whale" to R.drawable.piece_whale, "whaleshark" to R.drawable.piece_whaleshark,
)

fun pieceDrawable(image: String) = pieceIds.getValue(image)

class ReefCollection {
    val counts = mutableMapOf<String, Int>()
    val wavePiece = mutableMapOf<String, String>() // wave id → the piece that wave brought
    val firstWave = mutableMapOf<String, String>() // piece id → the wave that first earned it
    val lastWave = mutableMapOf<String, String>()  // piece id → the latest wave that brought it
    var days = 0                                   // days at sea: days you rode at least once
    var progress = mapOf<String, Pair<Int, Int>>()

    fun has(id: String) = (counts[id] ?: 0) > 0
    val owned get() = counts.size

    /** What one wave earned, best first: its own piece plus any milestone it reached. */
    fun earned(wave: String): List<Piece> {
        val ids = firstWave.filter { it.value == wave }.keys.toMutableList()
        wavePiece[wave]?.let { if (it !in ids) ids += it }
        return ids.mapNotNull { Reef.piece(it) }.sortedByDescending { it.tier }
    }
}

fun zoned(ms: Double): ZonedDateTime = Instant.ofEpochMilli(ms.toLong()).atZone(ZoneId.systemDefault())

object Reef {
    val commons = listOf("seagrass", "coral", "shell", "anemone", "starfish", "sponge", "kelp", "seafan", "braincoral",
        "sanddollar", "urchin", "tubeworms")

    val catalogue: List<Piece> = run {
        fun c(id: String, name: String, called: String) = Piece(id, name, called, Tier.common, "Ride any wave", "Every wave you ride brings one.")
        listOf(
            c("seagrass", "Seagrass", "seagrass"), c("coral", "Coral", "a coral"), c("shell", "Shell", "a shell"),
            c("anemone", "Anemone", "an anemone"), c("starfish", "Starfish", "a starfish"), c("sponge", "Sponge", "a sponge"),
            c("kelp", "Kelp", "kelp"), c("seafan", "Sea fan", "a sea fan"), c("braincoral", "Brain coral", "a brain coral"),
            c("sanddollar", "Sand dollar", "a sand dollar"), c("urchin", "Sea urchin", "a sea urchin"), c("tubeworms", "Tube worms", "tube worms"),

            Piece("seahorse", "Seahorse", "a seahorse", Tier.rare, "Your very first wave", "Your very first wave."),
            Piece("clownfish", "Clownfish", "a clownfish", Tier.rare, "Your first wave of a new urge", "The first time you rode this urge."),
            Piece("parrotfish", "Parrotfish", "a parrotfish", Tier.rare, "3 waves in one day", "Your third wave today. You kept coming back to it."),
            // The Guard (apps that open a wave first) is iPhone only for now.
            Piece("turtle", "Sea turtle", "a sea turtle", Tier.rare, "Ride a wave the Guard caught (iPhone only for now)", "The Guard caught you opening an app, and you rode the wave instead.", ready = false),
            Piece("ray", "Ray", "a ray", Tier.rare, "Ride at your hardest hour", "You rode at your hardest hour."),
            Piece("puffer", "Pufferfish", "a pufferfish", Tier.rare, "Come back after a week away", "A week away, and you came back. Nothing was lost."),
            Piece("moray", "Moray eel", "a moray eel", Tier.rare, "It came back: 2 waves within an hour", "It came back within the hour, and you rode it again."),
            Piece("jellyfish", "Jellyfish", "a jellyfish", Tier.rare, "Ride a wave from the widget (coming soon)", "You rode it from the widget.", ready = false),
            Piece("lanternfish", "Lanternfish", "a lanternfish", Tier.rare, "Ride a wave between midnight and 5", "A wave in the middle of the night."),
            Piece("butterflyfish", "Butterflyfish", "a butterflyfish", Tier.rare, "Ride a wave before 7 am", "An early wave, before 7."),
            Piece("hermitcrab", "Hermit crab", "a hermit crab", Tier.rare, "Write a note to your future self", "You wrote to your future self."),
            Piece("nautilus", "Nautilus", "a nautilus", Tier.rare, "Ride with 3 different breathing paces (coming soon)", "You tried 3 ways to breathe.", ready = false),
            Piece("cuttlefish", "Cuttlefish", "a cuttlefish", Tier.rare, "Read every card on the science", "You read the whole science."),
            Piece("nudibranch", "Sea slug", "a sea slug", Tier.rare, "Add a line to 10 waves", "Ten waves with a line of yours."),
            Piece("shrimp", "Cleaner shrimp", "a cleaner shrimp", Tier.rare, "Export your waves for you or a coach (coming soon)", "You exported your waves.", ready = false),
            Piece("dolphin", "Dolphin", "a dolphin", Tier.rare, "Send a wave to a friend (coming soon)", "You sent a wave to a friend.", ready = false),

            Piece("octopus", "Octopus", "an octopus", Tier.legendary, "30 days at sea", "30 days at sea."),
            Piece("anchor", "Anchor", "an anchor", Tier.legendary, "75 days at sea", "75 days at sea."),
            Piece("whaleshark", "Whale shark", "a whale shark", Tier.legendary, "100 days at sea", "100 days at sea."),
            Piece("manta", "Manta ray", "a manta ray", Tier.legendary, "100 waves", "Your 100th wave."),
            Piece("chest", "Treasure chest", "a treasure chest", Tier.legendary, "250 waves", "Your 250th wave."),
            Piece("seadragon", "Sea dragon", "a sea dragon", Tier.legendary, "Stay the whole 90 seconds, 50 times", "50 times you stayed the whole 90 seconds."),
            Piece("otter", "Sea otter", "a sea otter", Tier.legendary, "Add a line to 50 waves", "Fifty waves with a line of yours."),
            Piece("moonjelly", "Moon jelly", "a moon jelly", Tier.legendary, "A wave in all 24 hours of the day", "You’ve ridden a wave at every hour of the day."),
            Piece("lighthouse", "Lighthouse", "a lighthouse", Tier.legendary, "50 waves the Guard caught (iPhone only for now)", "The Guard caught you 50 times, and you rode every one.", ready = false),
            Piece("giantclam", "Giant clam", "a giant clam", Tier.legendary, "A wave in 12 different months", "Twelve months with waves in them."),

            Piece("bluewhale", "Blue whale", "the blue whale", Tier.mythic, "365 days at sea", "A year at sea."),
            Piece("galleon", "Sunken galleon", "the sunken galleon", Tier.mythic, "1,000 waves", "A thousand waves."),
            Piece("pearl", "Giant pearl", "the giant pearl", Tier.mythic, "Every legendary piece", "Every legendary piece is yours."),
            Piece("goldseahorse", "Golden seahorse", "the golden seahorse", Tier.mythic, "Every rare piece", "Every rare piece is yours."),
        )
    }

    private val byId = catalogue.associateBy { it.id }
    fun piece(id: String) = byId[id]

    // MARK: Earning

    fun collect(s: SurfState): ReefCollection {
        val c = ReefCollection()
        val list = s.entries.sortedBy { it.timestamp }
        val hours = IntArray(24)
        val urges = mutableSetOf<UrgeType>()
        val perDay = mutableMapOf<String, Int>()
        val months = mutableSetOf<String>()
        var commonsGiven = 0
        var full = 0
        val lastRare = mutableMapOf<String, Double>()

        fun award(id: String, wave: String) {
            if (c.has(id)) return
            c.counts[id] = 1
            c.firstWave[id] = wave
            c.lastWave[id] = wave
        }

        for ((i, e) in list.withIndex()) {
            val d = zoned(e.timestamp)
            val hour = d.hour
            val day = "${d.year}-${d.monthValue}-${d.dayOfMonth}"
            val gap = if (i > 0) e.timestamp - list[i - 1].timestamp else null
            perDay[day] = (perDay[day] ?: 0) + 1
            val peak = hours.max()

            // A rare comes back at most once a week, so it stays rare.
            fun free(id: String) = lastRare[id]?.let { e.timestamp - it >= 7 * 86_400_000.0 } ?: true
            val candidates = listOf(
                "seahorse" to (i == 0),
                "clownfish" to (i > 0 && e.urgeType !in urges),
                "moray" to (gap != null && gap <= 3_600_000),
                "parrotfish" to (perDay[day] == 3),
                "puffer" to (gap != null && gap >= 7 * 86_400_000.0),
                "ray" to (i >= 5 && peak >= 2 && hours[hour] == peak),
                "lanternfish" to (hour < 5),
                "butterflyfish" to (hour in 5..6),
            )
            val rare = candidates.firstOrNull { it.second && (it.first == "clownfish" || free(it.first)) }?.first
            if (rare != null) lastRare[rare] = e.timestamp
            val id = rare ?: commons[commonsGiven % commons.size]
            if (rare == null) commonsGiven += 1
            c.counts[id] = (c.counts[id] ?: 0) + 1
            c.wavePiece[e.id] = id
            if (c.firstWave[id] == null) c.firstWave[id] = e.id
            c.lastWave[id] = e.id

            hours[hour] += 1
            urges += e.urgeType
            months += "${d.year}-${d.monthValue}"
            if (e.secondsRode >= 90) full += 1
            val n = i + 1
            val days = perDay.size
            for ((pid, have, need) in listOf(
                Triple("octopus", days, 30), Triple("anchor", days, 75), Triple("whaleshark", days, 100), Triple("bluewhale", days, 365),
                Triple("manta", n, 100), Triple("chest", n, 250), Triple("galleon", n, 1000), Triple("seadragon", full, 50),
                Triple("moonjelly", hours.count { it > 0 }, 24), Triple("giantclam", months.size, 12),
            )) if (have >= need) award(pid, e.id)
        }
        c.days = perDay.size

        // Things you did outside a wave.
        val lines = s.entries.count { it.note != null }
        if (s.futureNotes.isNotEmpty()) c.counts["hermitcrab"] = 1
        if (s.pacesTried.size >= 3) c.counts["nautilus"] = 1
        if (s.scienceRead) c.counts["cuttlefish"] = 1
        if (lines >= 10) c.counts["nudibranch"] = 1
        if (lines >= 50) c.counts["otter"] = 1
        // The completionist mythics, last: what this phone can earn.
        if (catalogue.filter { it.tier == Tier.legendary && it.ready }.all { c.has(it.id) }) c.counts["pearl"] = 1
        if (catalogue.filter { it.tier == Tier.rare && it.ready }.all { c.has(it.id) }) c.counts["goldseahorse"] = 1

        val n = list.size
        c.progress = mapOf(
            "octopus" to (c.days to 30), "anchor" to (c.days to 75), "whaleshark" to (c.days to 100), "bluewhale" to (c.days to 365),
            "manta" to (n to 100), "chest" to (n to 250), "galleon" to (n to 1000), "seadragon" to (full to 50),
            "otter" to (lines to 50), "nudibranch" to (lines to 10), "moonjelly" to (hours.count { it > 0 } to 24),
            "giantclam" to (months.size to 12),
        )
        return c
    }

    // MARK: Slots

    /** Slots open with days at sea: 3 from the start, 7 at 100 days. */
    val slotDays = listOf(0, 0, 0, 3, 14, 50, 100)

    fun slotCount(days: Int) = slotDays.count { days >= it }

    /** Your reef, slot by slot ("" = an empty slot). Until you arrange it yourself, it shows what your latest waves
     *  brought, so it changes as you ride. */
    fun placed(s: SurfState, c: ReefCollection): List<String> {
        val n = slotCount(c.days)
        s.reefSlots?.let { mine ->
            val kept = mine.take(n).map { if (c.has(it)) it else "" }
            return kept + List(n - kept.size) { "" }
        }
        val order = s.entries.sortedBy { it.timestamp }.withIndex().associate { (i, e) -> e.id to i }
        val best = c.counts.keys.mapNotNull { piece(it) }.sortedWith { a, b ->
            val oa = order[c.lastWave[a.id]] ?: -1
            val ob = order[c.lastWave[b.id]] ?: -1
            if (oa != ob) ob.compareTo(oa) else b.tier.compareTo(a.tier)
        }
        val ids = best.take(n).map { it.id }
        return ids + List(n - ids.size) { "" }
    }

    // MARK: Days at sea

    class Milestone(val day: Int, val title: String, val piece: String?)

    val milestones = listOf(
        Milestone(1, "Your first 3 slots", null),
        Milestone(3, "A 4th slot", null),
        Milestone(14, "A 5th slot", null),
        Milestone(30, "The octopus", "octopus"),
        Milestone(50, "A 6th slot", null),
        Milestone(75, "The anchor", "anchor"),
        Milestone(100, "The whale shark, and a 7th slot", "whaleshark"),
        Milestone(365, "A year at sea: the blue whale", "bluewhale"),
    )

    /** "the octopus in 7", for the reef's header. */
    fun next(days: Int): String? {
        val m = milestones.drop(1).firstOrNull { it.day > days } ?: return null
        val what = m.piece?.let { piece(it) }?.let { "the " + it.name.lowercase() } ?: m.title.replace("A ", "a ")
        return "$what in ${m.day - days}"
    }
}
