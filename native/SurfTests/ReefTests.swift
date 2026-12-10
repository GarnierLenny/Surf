import Foundation
import Testing
@testable import Surf

// The reef's rules: earned, never random, never tied to what you answer.
@MainActor
struct ReefTests {
    private var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = TimeZone(identifier: "UTC")!; return c }
    /// 2026-11-02 10:00 UTC, a Monday.
    private let t0 = 1_793_613_600_000.0
    private let hour = 3_600_000.0, day = 86_400_000.0

    private func wave(_ ts: Double, _ urge: UrgeType = .vape, before: Int = 6, after: Int = 3,
                      outcome: Outcome = .surfed, seconds: Int = 90, guardCaught: Bool = false) -> WaveEntry {
        WaveEntry(id: "w\(Int(ts))", timestamp: ts, urgeType: urge, intensityBefore: before, intensityAfter: after,
                  outcome: outcome, secondsRode: seconds, viaGuard: guardCaught ? true : nil)
    }

    private func state(_ waves: [WaveEntry]) -> SurfState {
        var s = SurfState()
        s.entries = waves.reversed() // the store keeps newest first
        return s
    }

    @Test func firstWaveIsASeahorseThenCommonsInOrder() {
        let c = Reef.collect(state((0..<3).map { wave(t0 + Double($0) * 2 * day) }), calendar: cal)
        #expect(c.wavePiece["w\(Int(t0))"] == "seahorse")
        #expect(c.wavePiece["w\(Int(t0 + 2 * day))"] == "seagrass")
        #expect(c.wavePiece["w\(Int(t0 + 4 * day))"] == "coral")
    }

    @Test func yourFaceIsYourPickOnlyWhileYouHaveIt() {
        var s = state([wave(t0), wave(t0 + 2 * day)])
        let c = Reef.collect(s, calendar: cal)
        #expect(Face.current(s, c)?.id == "seahorse") // the first wave's piece until you pick
        s.face = "seagrass"
        #expect(Face.current(s, c)?.id == "seagrass")
        s.face = "bluewhale" // not earned: never shown
        #expect(Face.current(s, c)?.id == "seahorse")
        #expect(Face.current(SurfState(), Reef.collect(SurfState(), calendar: cal)) == nil)
    }

    @Test func theCheckInComesAtTheTimeMostUrgesHitHardest() {
        var s = SurfState()
        #expect(CheckIns.minutes(for: CheckIns.hardest(s)) == 19 * 60) // nothing said: the evening
        s.urgeTiming = ["scroll": [.late], "vape": [.morning, .late], "drink": [.evening]]
        #expect(CheckIns.hardest(s) == .late)
        #expect(CheckIns.minutes(for: CheckIns.hardest(s)) == 22 * 60)
    }

    @Test func theCheckInSpeaksToHowYouFeelEveryOtherDay() {
        var s = SurfState()
        #expect(!CheckIns.line(for: s, 0).contains("?")) // no feelings said: the usual words
        s.feelings = ["Tired", "Not sure"]
        #expect(CheckIns.line(for: s, 0).hasPrefix("Tired?"))
        #expect(!CheckIns.line(for: s, 1).hasPrefix("Tired?"))
    }

    @Test func yourNameOnlyComesWithWhatYouSaid() {
        var s = SurfState()
        s.name = " Lenny "
        #expect(!CheckIns.line(for: s, 0).contains("Lenny")) // nothing said yet: no bare name
        s.feelings = ["Tired"]
        #expect(CheckIns.line(for: s, 0).hasPrefix("Lenny, tired?"))
        #expect(!CheckIns.line(for: s, 1).contains("Lenny"))
    }

    @Test func theGuardBringsATurtleAndAComebackAPufferfish() {
        let c = Reef.collect(state([wave(t0), wave(t0 + 2 * day, guardCaught: true), wave(t0 + 12 * day)]), calendar: cal)
        #expect(c.wavePiece["w\(Int(t0 + 2 * day))"] == "turtle")
        #expect(c.wavePiece["w\(Int(t0 + 12 * day))"] == "puffer")
    }

    @Test func whatYouAnswerNeverChangesWhatYouEarn() {
        let times = (0..<40).map { t0 + Double($0) * 7 * hour }
        let honest = Reef.collect(state(times.map { wave($0, before: 4, after: 3, outcome: .wiped) }), calendar: cal)
        let inflated = Reef.collect(state(times.map { wave($0, before: 10, after: 1, outcome: .surfed) }), calendar: cal)
        #expect(honest.counts == inflated.counts)
        #expect(honest.wavePiece.values.sorted() == inflated.wavePiece.values.sorted())
    }

    @Test func daysAtSeaCountDaysNotWavesAndOpenSlots() {
        let sameDay = Reef.collect(state((0..<10).map { wave(t0 + Double($0) * 1000) }), calendar: cal)
        #expect(sameDay.days == 1)
        #expect(Reef.slotCount(days: 0) == 3)
        #expect(Reef.slotCount(days: 14) == 5)
        #expect(Reef.slotCount(days: 100) == 7)
    }

    @Test func thirtyDaysAtSeaBringTheOctopusOnce() {
        let s = state((0..<31).map { wave(t0 + Double($0) * 3 * day) })
        let c = Reef.collect(s, calendar: cal)
        #expect(c.counts["octopus"] == 1)
        #expect(c.firstWave["octopus"] == "w\(Int(t0 + 29 * 3 * day))")
        #expect(c.earned(by: "w\(Int(t0 + 29 * 3 * day))").first?.id == "octopus")
    }

    @Test func untilYouArrangeIt_yourBestPiecesAreShown() {
        let s = state([wave(t0), wave(t0 + 2 * day), wave(t0 + 4 * day, guardCaught: true)])
        let placed = Reef.placed(s, Reef.collect(s, calendar: cal))
        #expect(placed.count == 4) // three days at sea open a 4th slot
        #expect(placed.first == "turtle") // the latest wave's piece first
        #expect(Set(placed) == ["turtle", "seahorse", "seagrass", ""])
    }

    @Test func placingAPieceAlreadyOnTheReefSwapsIt() {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        let store = Store(dir: dir, legacy: dir.appending(path: "none"))
        store.s = state([wave(t0), wave(t0 + 2 * day), wave(t0 + 4 * day)])
        let before = Reef.placed(store.s, Reef.collect(store.s))
        store.place(before[2], at: 0)
        let after = Reef.placed(store.s, Reef.collect(store.s))
        #expect(after[0] == before[2])
        #expect(after[2] == before[0])
    }
}
