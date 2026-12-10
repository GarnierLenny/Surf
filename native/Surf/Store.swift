import CryptoKit
import Foundation
import Observation

enum Outcome: String, Codable { case surfed, wiped }

/// When an urge tends to hit hardest (picked in onboarding).
enum TimeBucket: String, Codable, CaseIterable { case morning, midday, evening, late, allday }

struct WaveEntry: Codable, Identifiable, Equatable {
    var id: String
    var timestamp: Double // ms since 1970, as in 1.0
    var urgeType: UrgeType
    var intensityBefore: Int
    var intensityAfter: Int
    var outcome: Outcome
    var secondsRode: Int
    var note: String? // an afterthought, written from the journal
    var viaGuard: Bool? // the Guard caught it: an app was opening and you rode instead
}

/// A message the user leaves for the moment an urge peaks. `calm` notes come from
/// onboarding, `crisis` ones are captured mid-urge.
struct FutureNote: Codable, Identifiable, Equatable {
    var id: String
    var timestamp: Double
    var text: String
    var origin: String
}

/// Everything Surf keeps. 1.0's zustand state, minus the runtime flags.
struct SurfState: Equatable {
    var entries: [WaveEntry] = []
    var lastUrge: UrgeType = .scroll
    var hasOnboarded = false
    var guardIntroSeen = false
    var activeThemeId = "night-sea"
    var isSupporter = false
    var soundEnabled = true
    var breathInSec = 4
    var breathOutSec = 6
    var selectedUrges: [UrgeType] = []
    var reasons: [String] = []
    var whyText = ""
    var urgeTiming: [String: [TimeBucket]] = [:] // keyed by UrgeType.rawValue
    var feelings: [String] = [] // how you usually feel just before (first run 11.4)
    var futureNotes: [FutureNote] = []
    var reefSlots: [String]? // your arrangement ("" = empty); nil until you arrange it yourself
    var pacesTried: [String] = [] // "4-6": the breathing paces you rode with
    var scienceRead = false
    var exported = false
    var face: String? // the piece you show as yourself; nil = your first one
    var checkIns: [Int] = [] // the daily check-ins, minutes after midnight; none = off
    var name = "" // what Surf calls you (first run); empty = no name
    var diveSeconds = 90 // the dive's length; 3 and 5 minutes come with Deep
    var deepOffered = false // Deep was shown once, after your first wave
}

extension SurfState: Codable {
    /// Keys an older Surf wrote: one check-in time before there could be several.
    private enum Legacy: String, CodingKey { case checkIn }

    // Every key optional, so a file written by an older or newer Surf still loads.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = SurfState()
        entries = try c.decodeIfPresent([WaveEntry].self, forKey: .entries) ?? d.entries
        lastUrge = try c.decodeIfPresent(UrgeType.self, forKey: .lastUrge) ?? d.lastUrge
        hasOnboarded = try c.decodeIfPresent(Bool.self, forKey: .hasOnboarded) ?? d.hasOnboarded
        guardIntroSeen = try c.decodeIfPresent(Bool.self, forKey: .guardIntroSeen) ?? d.guardIntroSeen
        activeThemeId = try c.decodeIfPresent(String.self, forKey: .activeThemeId) ?? d.activeThemeId
        isSupporter = try c.decodeIfPresent(Bool.self, forKey: .isSupporter) ?? d.isSupporter
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? d.soundEnabled
        breathInSec = try c.decodeIfPresent(Int.self, forKey: .breathInSec) ?? d.breathInSec
        breathOutSec = try c.decodeIfPresent(Int.self, forKey: .breathOutSec) ?? d.breathOutSec
        selectedUrges = try c.decodeIfPresent([UrgeType].self, forKey: .selectedUrges) ?? d.selectedUrges
        reasons = try c.decodeIfPresent([String].self, forKey: .reasons) ?? d.reasons
        whyText = try c.decodeIfPresent(String.self, forKey: .whyText) ?? d.whyText
        urgeTiming = try c.decodeIfPresent([String: [TimeBucket]].self, forKey: .urgeTiming) ?? d.urgeTiming
        feelings = try c.decodeIfPresent([String].self, forKey: .feelings) ?? d.feelings
        futureNotes = try c.decodeIfPresent([FutureNote].self, forKey: .futureNotes) ?? d.futureNotes
        reefSlots = try c.decodeIfPresent([String].self, forKey: .reefSlots)
        pacesTried = try c.decodeIfPresent([String].self, forKey: .pacesTried) ?? d.pacesTried
        scienceRead = try c.decodeIfPresent(Bool.self, forKey: .scienceRead) ?? d.scienceRead
        exported = try c.decodeIfPresent(Bool.self, forKey: .exported) ?? d.exported
        face = try c.decodeIfPresent(String.self, forKey: .face)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? d.name
        diveSeconds = try c.decodeIfPresent(Int.self, forKey: .diveSeconds) ?? d.diveSeconds
        deepOffered = try c.decodeIfPresent(Bool.self, forKey: .deepOffered) ?? d.deepOffered
        checkIns = try c.decodeIfPresent([Int].self, forKey: .checkIns)
            ?? decoder.container(keyedBy: Legacy.self).decodeIfPresent(Int.self, forKey: .checkIn).map { [$0] } ?? []
    }
}

/// The one store. Saved as JSON in Application Support on every change.
@Observable
final class Store {
    var s: SurfState {
        didSet { if s != oldValue { save() } }
    }

    @ObservationIgnored private let url: URL

    static var appSupport: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    /// `dir` is Application Support. 1.0 kept its AsyncStorage in
    /// `<dir>/<bundle id>/RCTAsyncLocalStorage_V1`; it is read once, never written or deleted.
    init(dir: URL = Store.appSupport,
         legacy: URL? = nil) {
        url = dir.appending(path: "surf.json")
        let fm = FileManager.default
        if let data = try? Data(contentsOf: url), let state = try? JSONDecoder().decode(SurfState.self, from: data) {
            s = state
            return
        }
        if fm.fileExists(atPath: url.path) {
            // Unreadable: keep it aside rather than overwrite someone's waves.
            try? fm.moveItem(at: url, to: dir.appending(path: "surf-unreadable-\(Int(Date().timeIntervalSince1970)).json"))
        }
        let legacyDir = legacy ?? dir.appending(path: Bundle.main.bundleIdentifier ?? "com.garnierlenny.surf")
            .appending(path: "RCTAsyncLocalStorage_V1")
        s = Migration.load(from: legacyDir) ?? SurfState()
        try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        save()
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(s) else { return }
        try? data.write(to: url, options: .atomic)
    }

    // MARK: Actions (1.0's zustand actions)

    private static func makeId() -> String {
        "\(Int(Date().timeIntervalSince1970 * 1000))-\(Int.random(in: 0...1_000_000))"
    }

    @discardableResult
    func addEntry(urge: UrgeType, before: Int, after: Int, outcome: Outcome, secondsRode: Int, viaGuard: Bool = false) -> WaveEntry {
        let e = WaveEntry(id: Self.makeId(), timestamp: Date().timeIntervalSince1970 * 1000, urgeType: urge,
                          intensityBefore: before, intensityAfter: after, outcome: outcome, secondsRode: secondsRode,
                          viaGuard: viaGuard ? true : nil)
        s.entries.insert(e, at: 0)
        s.lastUrge = urge
        return e
    }

    /// Puts a piece in a slot ("" empties it). A piece already elsewhere on the reef swaps places.
    func place(_ id: String, at slot: Int) {
        var slots = Reef.placed(s, Reef.collect(s))
        guard slots.indices.contains(slot) else { return }
        if !id.isEmpty, let other = slots.firstIndex(of: id) { slots[other] = slots[slot] }
        slots[slot] = id
        s.reefSlots = slots
    }

    func setEntryNote(id: String, note: String) {
        guard let i = s.entries.firstIndex(where: { $0.id == id }) else { return }
        let t = note.trimmingCharacters(in: .whitespacesAndNewlines)
        s.entries[i].note = t.isEmpty ? nil : t
    }

    func toggleUrge(_ u: UrgeType) {
        if let i = s.selectedUrges.firstIndex(of: u) { s.selectedUrges.remove(at: i) } else { s.selectedUrges.append(u) }
    }

    func toggleReason(_ r: String) {
        if let i = s.reasons.firstIndex(of: r) { s.reasons.remove(at: i) } else { s.reasons.append(r) }
    }

    /// When it hits (first run 11.4): one answer for every urge you ride, in the order you picked
    /// (the first counts as the hardest, for the check-in). With no urge picked it still counts,
    /// under "Other". "All day" stands alone.
    var times: [TimeBucket] { s.urgeTiming[(s.selectedUrges.first ?? .custom).rawValue] ?? [] }

    func toggleTime(_ b: TimeBucket) {
        var t = times
        if let i = t.firstIndex(of: b) { t.remove(at: i) } else { t = b == .allday ? [.allday] : t.filter { $0 != .allday } + [b] }
        let urges: [UrgeType] = s.selectedUrges.isEmpty ? [.custom] : s.selectedUrges
        s.urgeTiming = Dictionary(uniqueKeysWithValues: urges.map { ($0.rawValue, t) })
    }

    func toggleFeeling(_ f: String) {
        if let i = s.feelings.firstIndex(of: f) { s.feelings.remove(at: i) } else { s.feelings.append(f) }
    }

    func addFutureNote(_ text: String, origin: String) {
        let n = FutureNote(id: Self.makeId(), timestamp: Date().timeIntervalSince1970 * 1000,
                           text: text.trimmingCharacters(in: .whitespacesAndNewlines), origin: origin)
        s.futureNotes.insert(n, at: 0)
    }

    /// Edit a note in place; emptying it removes it.
    func updateFutureNote(id: String, text: String) {
        guard let i = s.futureNotes.firstIndex(where: { $0.id == id }) else { return }
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty { s.futureNotes.remove(at: i) } else { s.futureNotes[i].text = t }
    }

    #if DEBUG
    /// Dev only: fill the journal with plausible waves so it can be judged full.
    func seedDemo() {
        let urges: [UrgeType] = [.scroll, .smoke, .vape, .drink, .snack, .shop, .porn, .weed, .gamble]
        let now = Date().timeIntervalSince1970 * 1000
        var gen: [WaveEntry] = []
        for i in 0..<48 {
            let ts = now - Double(Int.random(in: 0..<35)) * 86_400_000 - Double(Int.random(in: 0..<20)) * 3_600_000
            let before = 5 + Int.random(in: 0..<6)
            let after = max(0, before - Int.random(in: 0..<6) + (Double.random(in: 0..<1) < 0.18 ? 2 : 0))
            gen.append(WaveEntry(id: "seed-\(i)-\(Int.random(in: 0...1_000_000))", timestamp: ts,
                                 urgeType: urges.randomElement()!, intensityBefore: before, intensityAfter: after,
                                 outcome: after <= before ? .surfed : .wiped, secondsRode: 60 + Int.random(in: 0..<40)))
        }
        s.entries = (gen + s.entries).sorted { $0.timestamp > $1.timestamp }
    }
    #endif

    func clear() { s.entries = [] }
}

/// Reads 1.0's React Native AsyncStorage once: key `surf-store-v1`, value
/// `{"state": {...}, "version": 0}` (zustand persist). Small values sit inline in
/// `manifest.json`; values over 1,024 characters live in a file named by the MD5
/// of the key, with `null` in the manifest. Tolerant: a bad field falls back to
/// its default instead of losing the rest.
enum Migration {
    static let key = "surf-store-v1"

    static func load(from dir: URL) -> SurfState? {
        let manifest = (try? Data(contentsOf: dir.appending(path: "manifest.json")))
            .flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }
        let file = dir.appending(path: md5(key))
        guard let raw = manifest?[key] as? String ?? (try? String(contentsOf: file, encoding: .utf8)),
              let root = try? JSONSerialization.jsonObject(with: Data(raw.utf8)) as? [String: Any],
              let st = root["state"] as? [String: Any]
        else { return nil }
        return map(st)
    }

    static func md5(_ s: String) -> String {
        Insecure.MD5.hash(data: Data(s.utf8)).map { String(format: "%02x", $0) }.joined()
    }

    private static func int(_ v: Any?) -> Int? { (v as? NSNumber)?.intValue }

    private static func map(_ st: [String: Any]) -> SurfState {
        var s = SurfState()
        s.entries = (st["entries"] as? [[String: Any]] ?? []).compactMap { e in
            guard let ts = (e["timestamp"] as? NSNumber)?.doubleValue else { return nil }
            let before = int(e["intensityBefore"]) ?? 0
            let after = int(e["intensityAfter"]) ?? 0
            let note = (e["note"] as? String).flatMap { $0.isEmpty ? nil : $0 }
            return WaveEntry(id: e["id"] as? String ?? "\(Int(ts))-1.0", timestamp: ts,
                             urgeType: UrgeType(rawValue: e["urgeType"] as? String ?? "") ?? .custom,
                             intensityBefore: before, intensityAfter: after,
                             outcome: Outcome(rawValue: e["outcome"] as? String ?? "") ?? (after <= before ? .surfed : .wiped),
                             secondsRode: int(e["secondsRode"]) ?? 0, note: note)
        }
        s.lastUrge = UrgeType(rawValue: st["lastUrge"] as? String ?? "") ?? s.lastUrge
        s.hasOnboarded = st["hasOnboarded"] as? Bool ?? s.hasOnboarded
        s.guardIntroSeen = st["guardIntroSeen"] as? Bool ?? s.guardIntroSeen
        s.activeThemeId = st["activeThemeId"] as? String ?? s.activeThemeId
        s.isSupporter = st["isSupporter"] as? Bool ?? s.isSupporter
        s.soundEnabled = st["soundEnabled"] as? Bool ?? s.soundEnabled
        s.breathInSec = int(st["breathInSec"]).map { max(1, $0) } ?? s.breathInSec
        s.breathOutSec = int(st["breathOutSec"]).map { max(1, $0) } ?? s.breathOutSec
        s.selectedUrges = (st["selectedUrges"] as? [String] ?? []).compactMap(UrgeType.init(rawValue:))
        s.reasons = st["reasons"] as? [String] ?? []
        s.whyText = st["whyText"] as? String ?? ""
        for (k, v) in st["urgeTiming"] as? [String: Any] ?? [:] {
            // A list since early 1.0 builds; a single string before that.
            let list = v as? [String] ?? (v as? String).map { [$0] } ?? []
            s.urgeTiming[k] = list.compactMap(TimeBucket.init(rawValue:))
        }
        s.futureNotes = (st["futureNotes"] as? [[String: Any]] ?? []).compactMap { n in
            guard let text = n["text"] as? String else { return nil }
            let ts = (n["timestamp"] as? NSNumber)?.doubleValue ?? 0
            return FutureNote(id: n["id"] as? String ?? "\(Int(ts))-note", timestamp: ts, text: text,
                              origin: n["origin"] as? String ?? "calm")
        }
        return s
    }
}
