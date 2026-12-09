import Foundation

// The reef you build. Every wave earns a piece; you place your favourites in slots.
// Everything is derived from your waves and a few facts Surf saw happen, never from
// what you answer about a wave (the pull, surfed or gave in), so answering honestly
// never costs you a piece. Nothing can be bought, nothing is random, nothing resets.

enum Tier: Int, CaseIterable, Comparable {
    case common, rare, legendary, mythic
    var label: String { ["Common", "Rare", "Legendary", "Mythic"][rawValue] }
    var blurb: String {
        ["Any wave you ride brings the next one you’re missing.",
         "Something you did. Earned, never luck.",
         "Dedication. Every count only goes up.",
         "A year of dedication. Very few will see these."][rawValue]
    }
    static func < (a: Tier, b: Tier) -> Bool { a.rawValue < b.rawValue }
}

struct Piece: Identifiable, Equatable {
    let id: String
    let name: String
    let called: String      // in a sentence: "planted a coral"
    let tier: Tier
    let how: String         // how to get it, on a locked piece
    let because: String     // why you got it, when it lands
    var ready = true        // false: the feature it needs isn't in Surf yet
    var image: String { "piece-\(id == "bluewhale" ? "whale" : id)" }
}

struct ReefCollection {
    var counts: [String: Int] = [:]
    var wavePiece: [String: String] = [:]   // wave id → the piece that wave brought
    var firstWave: [String: String] = [:]   // piece id → the wave that first earned it
    var lastWave: [String: String] = [:]    // piece id → the latest wave that brought it
    var days = 0                            // days at sea: days you rode at least once
    var progress: [String: (have: Int, need: Int)] = [:]

    func has(_ id: String) -> Bool { counts[id, default: 0] > 0 }
    var owned: Int { counts.count }

    /// What one wave earned, best first: its own piece plus any milestone it reached.
    func earned(by wave: String) -> [Piece] {
        var ids = firstWave.filter { $0.value == wave }.map(\.key)
        if let p = wavePiece[wave], !ids.contains(p) { ids.append(p) }
        return ids.compactMap(Reef.piece).sorted { $0.tier > $1.tier }
    }
}

enum Reef {
    static let commons = ["seagrass", "coral", "shell", "anemone", "starfish", "sponge",
                          "kelp", "seafan", "braincoral", "sanddollar", "urchin", "tubeworms"]

    static let catalogue: [Piece] = {
        func c(_ id: String, _ name: String, _ called: String) -> Piece {
            Piece(id: id, name: name, called: called, tier: .common, how: "Ride any wave", because: "Every wave you ride brings one.")
        }
        return [
            c("seagrass", "Seagrass", "seagrass"), c("coral", "Coral", "a coral"), c("shell", "Shell", "a shell"),
            c("anemone", "Anemone", "an anemone"), c("starfish", "Starfish", "a starfish"), c("sponge", "Sponge", "a sponge"),
            c("kelp", "Kelp", "kelp"), c("seafan", "Sea fan", "a sea fan"), c("braincoral", "Brain coral", "a brain coral"),
            c("sanddollar", "Sand dollar", "a sand dollar"), c("urchin", "Sea urchin", "a sea urchin"), c("tubeworms", "Tube worms", "tube worms"),

            Piece(id: "seahorse", name: "Seahorse", called: "a seahorse", tier: .rare, how: "Your very first wave", because: "Your very first wave."),
            Piece(id: "clownfish", name: "Clownfish", called: "a clownfish", tier: .rare, how: "Your first wave of a new urge", because: "The first time you rode this urge."),
            Piece(id: "parrotfish", name: "Parrotfish", called: "a parrotfish", tier: .rare, how: "3 waves in one day", because: "Your third wave today. You kept coming back to it."),
            Piece(id: "turtle", name: "Sea turtle", called: "a sea turtle", tier: .rare, how: "Ride a wave the Guard caught", because: "The Guard caught you opening an app, and you rode the wave instead."),
            Piece(id: "ray", name: "Ray", called: "a ray", tier: .rare, how: "Ride at your hardest hour", because: "You rode at your hardest hour."),
            Piece(id: "puffer", name: "Pufferfish", called: "a pufferfish", tier: .rare, how: "Come back after a week away", because: "A week away, and you came back. Nothing was lost."),
            Piece(id: "moray", name: "Moray eel", called: "a moray eel", tier: .rare, how: "It came back: 2 waves within an hour", because: "It came back within the hour, and you rode it again."),
            Piece(id: "jellyfish", name: "Jellyfish", called: "a jellyfish", tier: .rare, how: "Ride a wave from the widget (coming soon)", because: "You rode it from the widget.", ready: false),
            Piece(id: "lanternfish", name: "Lanternfish", called: "a lanternfish", tier: .rare, how: "Ride a wave between midnight and 5", because: "A wave in the middle of the night."),
            Piece(id: "butterflyfish", name: "Butterflyfish", called: "a butterflyfish", tier: .rare, how: "Ride a wave before 7 am", because: "An early wave, before 7."),
            Piece(id: "hermitcrab", name: "Hermit crab", called: "a hermit crab", tier: .rare, how: "Write a note to your future self", because: "You wrote to your future self."),
            Piece(id: "nautilus", name: "Nautilus", called: "a nautilus", tier: .rare, how: "Ride with 3 different breathing paces", because: "You tried 3 ways to breathe."),
            Piece(id: "cuttlefish", name: "Cuttlefish", called: "a cuttlefish", tier: .rare, how: "Read every card on the science", because: "You read the whole science."),
            Piece(id: "nudibranch", name: "Sea slug", called: "a sea slug", tier: .rare, how: "Add a line to 10 waves", because: "Ten waves with a line of yours."),
            Piece(id: "shrimp", name: "Cleaner shrimp", called: "a cleaner shrimp", tier: .rare, how: "Export your waves for you or a coach", because: "You exported your waves."),
            Piece(id: "dolphin", name: "Dolphin", called: "a dolphin", tier: .rare, how: "Send a wave to a friend (coming soon)", because: "You sent a wave to a friend.", ready: false),

            Piece(id: "octopus", name: "Octopus", called: "an octopus", tier: .legendary, how: "30 days at sea", because: "30 days at sea."),
            Piece(id: "anchor", name: "Anchor", called: "an anchor", tier: .legendary, how: "75 days at sea", because: "75 days at sea."),
            Piece(id: "whaleshark", name: "Whale shark", called: "a whale shark", tier: .legendary, how: "100 days at sea", because: "100 days at sea."),
            Piece(id: "manta", name: "Manta ray", called: "a manta ray", tier: .legendary, how: "100 waves", because: "Your 100th wave."),
            Piece(id: "chest", name: "Treasure chest", called: "a treasure chest", tier: .legendary, how: "250 waves", because: "Your 250th wave."),
            Piece(id: "seadragon", name: "Sea dragon", called: "a sea dragon", tier: .legendary, how: "Stay the whole 90 seconds, 50 times", because: "50 times you stayed the whole 90 seconds."),
            Piece(id: "otter", name: "Sea otter", called: "a sea otter", tier: .legendary, how: "Add a line to 50 waves", because: "Fifty waves with a line of yours."),
            Piece(id: "moonjelly", name: "Moon jelly", called: "a moon jelly", tier: .legendary, how: "A wave in all 24 hours of the day", because: "You’ve ridden a wave at every hour of the day."),
            Piece(id: "lighthouse", name: "Lighthouse", called: "a lighthouse", tier: .legendary, how: "50 waves the Guard caught", because: "The Guard caught you 50 times, and you rode every one."),
            Piece(id: "giantclam", name: "Giant clam", called: "a giant clam", tier: .legendary, how: "A wave in 12 different months", because: "Twelve months with waves in them."),

            Piece(id: "bluewhale", name: "Blue whale", called: "the blue whale", tier: .mythic, how: "365 days at sea", because: "A year at sea."),
            Piece(id: "galleon", name: "Sunken galleon", called: "the sunken galleon", tier: .mythic, how: "1,000 waves", because: "A thousand waves."),
            Piece(id: "pearl", name: "Giant pearl", called: "the giant pearl", tier: .mythic, how: "Every legendary piece", because: "Every legendary piece is yours."),
            Piece(id: "goldseahorse", name: "Golden seahorse", called: "the golden seahorse", tier: .mythic, how: "Every rare piece", because: "Every rare piece is yours."),
        ]
    }()

    private static let byId = Dictionary(uniqueKeysWithValues: catalogue.map { ($0.id, $0) })
    static func piece(_ id: String) -> Piece? { byId[id] }

    // MARK: Earning

    static func collect(_ s: SurfState, calendar cal: Calendar = .current) -> ReefCollection {
        var c = ReefCollection()
        let list = s.entries.sorted { $0.timestamp < $1.timestamp }
        var hours = Array(repeating: 0, count: 24)
        var urges = Set<UrgeType>()
        var perDay: [String: Int] = [:]
        var months = Set<String>()
        var commonsGiven = 0, full = 0, guarded = 0
        var lastRare: [String: Double] = [:]

        func award(_ id: String, _ wave: String) {
            guard !c.has(id) else { return }
            c.counts[id] = 1
            c.firstWave[id] = wave
            c.lastWave[id] = wave
        }

        for (i, e) in list.enumerated() {
            let d = Date(timeIntervalSince1970: e.timestamp / 1000)
            let p = cal.dateComponents([.year, .month, .day, .hour], from: d)
            let hour = p.hour ?? 0
            let day = "\(p.year ?? 0)-\(p.month ?? 0)-\(p.day ?? 0)"
            let gap = i > 0 ? e.timestamp - list[i - 1].timestamp : nil
            perDay[day, default: 0] += 1
            let peak = hours.max() ?? 0

            // A rare comes back at most once a week, so it stays rare.
            func free(_ id: String) -> Bool { lastRare[id].map { e.timestamp - $0 >= 7 * 86_400_000 } ?? true }
            let candidates: [(String, Bool)] = [
                ("seahorse", i == 0),
                ("turtle", e.viaGuard == true),
                ("clownfish", i > 0 && !urges.contains(e.urgeType)),
                ("moray", gap.map { $0 <= 3_600_000 } == true),
                ("parrotfish", perDay[day] == 3),
                ("puffer", gap.map { $0 >= 7 * 86_400_000 } == true),
                ("ray", i >= 5 && peak >= 2 && hours[hour] == peak),
                ("lanternfish", hour < 5),
                ("butterflyfish", hour >= 5 && hour < 7),
            ]
            let rare = candidates.first { $0.1 && ($0.0 == "clownfish" || free($0.0)) }?.0
            if let rare { lastRare[rare] = e.timestamp }
            let id = rare ?? commons[commonsGiven % commons.count]
            if rare == nil { commonsGiven += 1 }
            c.counts[id, default: 0] += 1
            c.wavePiece[e.id] = id
            if c.firstWave[id] == nil { c.firstWave[id] = e.id }
            c.lastWave[id] = e.id

            hours[hour] += 1
            urges.insert(e.urgeType)
            months.insert("\(p.year ?? 0)-\(p.month ?? 0)")
            if e.secondsRode >= 90 { full += 1 }
            if e.viaGuard == true { guarded += 1 }
            let n = i + 1, days = perDay.count

            for (pid, have, need) in [("octopus", days, 30), ("anchor", days, 75), ("whaleshark", days, 100), ("bluewhale", days, 365),
                                      ("manta", n, 100), ("chest", n, 250), ("galleon", n, 1000),
                                      ("seadragon", full, 50), ("lighthouse", guarded, 50),
                                      ("moonjelly", hours.filter { $0 > 0 }.count, 24), ("giantclam", months.count, 12)]
            where have >= need { award(pid, e.id) }
        }
        c.days = perDay.count

        // Things you did outside a wave.
        let lines = s.entries.filter { $0.note != nil }.count
        if !s.futureNotes.isEmpty { c.counts["hermitcrab"] = 1 }
        if s.pacesTried.count >= 3 { c.counts["nautilus"] = 1 }
        if s.scienceRead { c.counts["cuttlefish"] = 1 }
        if s.exported { c.counts["shrimp"] = 1 }
        if lines >= 10 { c.counts["nudibranch"] = 1 }
        if lines >= 50 { c.counts["otter"] = 1 }
        // The completionist mythics, last.
        if catalogue.filter({ $0.tier == .legendary }).allSatisfy({ c.has($0.id) }) { c.counts["pearl"] = 1 }
        if catalogue.filter({ $0.tier == .rare && $0.ready }).allSatisfy({ c.has($0.id) }) { c.counts["goldseahorse"] = 1 }

        let n = list.count
        c.progress = ["octopus": (c.days, 30), "anchor": (c.days, 75), "whaleshark": (c.days, 100), "bluewhale": (c.days, 365),
                      "manta": (n, 100), "chest": (n, 250), "galleon": (n, 1000),
                      "seadragon": (full, 50), "lighthouse": (guarded, 50), "otter": (lines, 50), "nudibranch": (lines, 10),
                      "moonjelly": (hours.filter { $0 > 0 }.count, 24), "giantclam": (months.count, 12),
                      "nautilus": (s.pacesTried.count, 3)]
        return c
    }

    // MARK: Slots

    /// Slots open with days at sea: 3 from the start, 7 at 100 days.
    static let slotDays = [0, 0, 0, 3, 14, 50, 100]

    static func slotCount(days: Int) -> Int { slotDays.filter { days >= $0 }.count }

    /// Your reef, slot by slot ("" = an empty slot). Until you arrange it yourself,
    /// it shows what your latest waves brought, so it changes as you ride.
    static func placed(_ s: SurfState, _ c: ReefCollection) -> [String] {
        let n = slotCount(days: c.days)
        if let mine = s.reefSlots {
            let kept = mine.prefix(n).map { c.has($0) ? $0 : "" }
            return kept + Array(repeating: "", count: n - kept.count)
        }
        let order = Dictionary(uniqueKeysWithValues: s.entries.sorted { $0.timestamp < $1.timestamp }.enumerated().map { ($1.id, $0) })
        let best = c.counts.keys.compactMap(piece).sorted {
            let a = order[c.lastWave[$0.id] ?? "", default: -1], b = order[c.lastWave[$1.id] ?? "", default: -1]
            return a != b ? a > b : $0.tier > $1.tier
        }
        let ids = best.prefix(n).map(\.id)
        return ids + Array(repeating: "", count: n - ids.count)
    }

    // MARK: Days at sea

    struct Milestone { let day: Int; let title: String; let piece: String? }

    static let milestones: [Milestone] = [
        .init(day: 1, title: "Your first 3 slots", piece: nil),
        .init(day: 3, title: "A 4th slot", piece: nil),
        .init(day: 14, title: "A 5th slot", piece: nil),
        .init(day: 30, title: "The octopus", piece: "octopus"),
        .init(day: 50, title: "A 6th slot", piece: nil),
        .init(day: 75, title: "The anchor", piece: "anchor"),
        .init(day: 100, title: "The whale shark, and a 7th slot", piece: "whaleshark"),
        .init(day: 365, title: "A year at sea: the blue whale", piece: "bluewhale"),
    ]

    /// "the octopus in 7", for the reef's header.
    static func next(after days: Int) -> String? {
        guard let m = milestones.dropFirst().first(where: { $0.day > days }) else { return nil }
        let what = m.piece.flatMap(piece).map { "the " + $0.name.lowercased() }
            ?? m.title.replacingOccurrences(of: "A ", with: "a ")
        return "\(what) in \(m.day - days)"
    }
}
