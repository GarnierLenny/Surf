package com.garnierlenny.surf

import android.content.Context
import android.util.AtomicFile
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import kotlin.random.Random

// Everything Surf keeps, on this phone only: surf.json in the app's files, the same keys as the iPhone's surf.json.

enum class Outcome { surfed, wiped }

enum class UrgeType(val label: String, val doing: String) {
    scroll("Scroll", "scrolling"), smoke("Smoke", "smoking"), vape("Vape", "vaping"), drink("Drink", "drinking"),
    snack("Snack", "snacking"), shop("Shop", "shopping"), porn("Porn", "porn"), weed("Weed", "weed"),
    gamble("Bet", "betting"), custom("Other", "something else");

    companion object {
        fun of(s: String?) = entries.firstOrNull { it.name == s }
    }
}

data class WaveEntry(
    val id: String,
    val timestamp: Double, // ms since 1970, as on iOS
    val urgeType: UrgeType,
    val intensityBefore: Int,
    val intensityAfter: Int,
    val outcome: Outcome,
    val secondsRode: Int,
    val note: String? = null, // an afterthought, written from the journal
)

/** A message you leave for the moment an urge peaks: "calm" from the first run, "journal" from the journal. */
data class FutureNote(val id: String, val timestamp: Double, val text: String, val origin: String)

data class SurfState(
    val entries: List<WaveEntry> = emptyList(), // newest first
    val lastUrge: UrgeType = UrgeType.scroll,
    val hasOnboarded: Boolean = false,
    val soundEnabled: Boolean = true,
    val breathInSec: Int = 4,
    val breathOutSec: Int = 6,
    val selectedUrges: List<UrgeType> = emptyList(),
    val futureNotes: List<FutureNote> = emptyList(),
    val reefSlots: List<String>? = null, // your arrangement ("" = empty); null until you arrange it yourself
    val pacesTried: List<String> = emptyList(), // "4-6": the breathing paces you rode with
    val scienceRead: Boolean = false,
    val diveSeconds: Int = 90,
)

object Store {
    var s by mutableStateOf(SurfState())
        private set
    private var file: AtomicFile? = null

    fun load(context: Context) {
        val f = AtomicFile(File(context.filesDir, "surf.json"))
        file = f
        if (!f.baseFile.exists()) return
        try {
            s = decode(JSONObject(String(f.readFully())))
        } catch (e: Exception) {
            // Unreadable: keep it aside rather than overwrite someone's waves.
            f.baseFile.renameTo(File(context.filesDir, "surf-unreadable-${System.currentTimeMillis() / 1000}.json"))
        }
    }

    fun update(change: (SurfState) -> SurfState) {
        val next = change(s)
        if (next == s) return
        s = next
        val f = file ?: return
        val out = f.startWrite()
        try {
            out.write(encode(next).toString().toByteArray())
            f.finishWrite(out)
        } catch (e: Exception) {
            f.failWrite(out)
        }
    }

    private fun makeId() = "${System.currentTimeMillis()}-${Random.nextInt(0, 1_000_001)}"

    fun addEntry(urge: UrgeType, before: Int, after: Int, outcome: Outcome, secondsRode: Int): WaveEntry {
        val e = WaveEntry(makeId(), System.currentTimeMillis().toDouble(), urge, before, after, outcome, secondsRode)
        update { it.copy(entries = listOf(e) + it.entries, lastUrge = urge) }
        return e
    }

    /** Puts a piece in a slot ("" empties it). A piece already elsewhere on the reef swaps places. */
    fun place(id: String, slot: Int) {
        val slots = Reef.placed(s, Reef.collect(s)).toMutableList()
        if (slot !in slots.indices) return
        val other = slots.indexOf(id)
        if (id.isNotEmpty() && other >= 0) slots[other] = slots[slot]
        slots[slot] = id
        update { it.copy(reefSlots = slots) }
    }

    fun setEntryNote(id: String, note: String) {
        val t = note.trim()
        update { st -> st.copy(entries = st.entries.map { if (it.id == id) it.copy(note = t.ifEmpty { null }) else it }) }
    }

    fun toggleUrge(u: UrgeType) = update {
        it.copy(selectedUrges = if (u in it.selectedUrges) it.selectedUrges - u else it.selectedUrges + u)
    }

    fun addFutureNote(text: String, origin: String) {
        val n = FutureNote(makeId(), System.currentTimeMillis().toDouble(), text.trim(), origin)
        update { it.copy(futureNotes = listOf(n) + it.futureNotes) }
    }

    /** Edit a note in place; emptying it removes it. */
    fun updateFutureNote(id: String, text: String) {
        val t = text.trim()
        update { st ->
            st.copy(futureNotes = if (t.isEmpty()) st.futureNotes.filter { it.id != id }
            else st.futureNotes.map { if (it.id == id) it.copy(text = t) else it })
        }
    }

    // MARK: JSON (every key optional, so a file from an older or newer Surf still loads)

    private fun encode(s: SurfState) = JSONObject().apply {
        put("entries", JSONArray(s.entries.map { e ->
            JSONObject().put("id", e.id).put("timestamp", e.timestamp).put("urgeType", e.urgeType.name)
                .put("intensityBefore", e.intensityBefore).put("intensityAfter", e.intensityAfter)
                .put("outcome", e.outcome.name).put("secondsRode", e.secondsRode).apply { e.note?.let { put("note", it) } }
        }))
        put("lastUrge", s.lastUrge.name)
        put("hasOnboarded", s.hasOnboarded)
        put("soundEnabled", s.soundEnabled)
        put("breathInSec", s.breathInSec)
        put("breathOutSec", s.breathOutSec)
        put("selectedUrges", JSONArray(s.selectedUrges.map { it.name }))
        put("futureNotes", JSONArray(s.futureNotes.map {
            JSONObject().put("id", it.id).put("timestamp", it.timestamp).put("text", it.text).put("origin", it.origin)
        }))
        s.reefSlots?.let { put("reefSlots", JSONArray(it)) }
        put("pacesTried", JSONArray(s.pacesTried))
        put("scienceRead", s.scienceRead)
        put("diveSeconds", s.diveSeconds)
    }

    private fun JSONObject.strings(key: String) = optJSONArray(key)?.let { a -> (0 until a.length()).map { a.optString(it) } }

    private fun decode(o: JSONObject): SurfState {
        val d = SurfState()
        val entries = o.optJSONArray("entries")?.let { a ->
            (0 until a.length()).mapNotNull { i ->
                val e = a.optJSONObject(i) ?: return@mapNotNull null
                val before = e.optInt("intensityBefore")
                val after = e.optInt("intensityAfter")
                WaveEntry(
                    id = e.optString("id", "${i}-wave"), timestamp = e.optDouble("timestamp", 0.0),
                    urgeType = UrgeType.of(e.optString("urgeType")) ?: UrgeType.custom,
                    intensityBefore = before, intensityAfter = after,
                    outcome = Outcome.entries.firstOrNull { it.name == e.optString("outcome") }
                        ?: if (after <= before) Outcome.surfed else Outcome.wiped,
                    secondsRode = e.optInt("secondsRode"),
                    note = e.optString("note").ifEmpty { null },
                )
            }
        } ?: d.entries
        val notes = o.optJSONArray("futureNotes")?.let { a ->
            (0 until a.length()).mapNotNull { i ->
                val n = a.optJSONObject(i) ?: return@mapNotNull null
                FutureNote(n.optString("id", "$i-note"), n.optDouble("timestamp", 0.0), n.optString("text"), n.optString("origin", "calm"))
            }
        } ?: d.futureNotes
        return SurfState(
            entries = entries,
            lastUrge = UrgeType.of(o.optString("lastUrge")) ?: d.lastUrge,
            hasOnboarded = o.optBoolean("hasOnboarded", d.hasOnboarded),
            soundEnabled = o.optBoolean("soundEnabled", d.soundEnabled),
            breathInSec = o.optInt("breathInSec", d.breathInSec).coerceAtLeast(1),
            breathOutSec = o.optInt("breathOutSec", d.breathOutSec).coerceAtLeast(1),
            selectedUrges = o.strings("selectedUrges")?.mapNotNull { UrgeType.of(it) } ?: d.selectedUrges,
            futureNotes = notes,
            reefSlots = o.strings("reefSlots"),
            pacesTried = o.strings("pacesTried") ?: d.pacesTried,
            scienceRead = o.optBoolean("scienceRead", d.scienceRead),
            diveSeconds = o.optInt("diveSeconds", d.diveSeconds),
        )
    }
}
