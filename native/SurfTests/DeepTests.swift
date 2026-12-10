import Foundation
import Testing
@testable import Surf

// Surf Deep: what it unlocks. Buying is checked with a sandbox purchase on the phone
// (StoreKit's local test store hung on the purchase in the Simulator).
@MainActor
struct DeepTests {
    @Test func onlyDeepGetsTheLongerDives() {
        var s = SurfState()
        s.diveSeconds = 300
        #expect(s.diveLength == 90)
        s.isSupporter = true
        #expect(s.diveLength == 300)
        s.diveSeconds = 45 // not a length Surf offers
        #expect(s.diveLength == 90)
    }

    @Test func nightSeasComeWithDeep() {
        var s = SurfState()
        s.activeThemeId = "aurora"
        #expect(SeaTheme.active(s) == .sunlit) // picked, then Deep lapsed: back to Sunlit, the pick kept
        s.isSupporter = true
        #expect(SeaTheme.active(s) == .aurora)
        s.activeThemeId = "dawn" // an earned day sea: not live yet
        #expect(SeaTheme.active(s) == .sunlit)
    }

    @Test func patternsCountTheWeekAndEachUrge() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        cal.firstWeekday = 2 // weeks start on Monday
        let mon = 1_793_613_600_000.0 // 2026-11-02 10:00 UTC, a Monday
        let day = 86_400_000.0, hour = 3_600_000.0
        func wave(_ ts: Double, _ u: UrgeType, _ before: Int, _ after: Int) -> WaveEntry {
            WaveEntry(id: "w\(Int(ts))", timestamp: ts, urgeType: u, intensityBefore: before, intensityAfter: after,
                      outcome: .surfed, secondsRode: 90)
        }
        let entries = [
            wave(mon - 7 * day, .scroll, 8, 4),             // last week
            wave(mon + 12 * hour, .vape, 7, 3),             // 22:00 this week
            wave(mon + day + 12 * hour, .vape, 9, 5),       // 22:00
            wave(mon + 2 * day + 2 * hour, .vape, 5, 1),    // 12:00
        ]
        let p = Patterns(entries, now: Date(timeIntervalSince1970: (mon + 3 * day) / 1000), calendar: cal)
        #expect(p.thisWeek == 3)
        #expect(p.lastWeek == 1)
        #expect(p.urges.first == .init(urge: .vape, waves: 3, hour: 22, before: 7, after: 3))
        #expect(p.urges.last?.urge == .scroll)
        #expect(p.hardestDay == 2) // Monday: two of the four waves
    }
}
