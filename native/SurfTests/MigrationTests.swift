import Foundation
import Testing
@testable import Surf

// Feeds the store two AsyncStorage folders as Surf 1.0 leaves them on a phone
// (Fixtures/make.js writes them): one with the value inline in manifest.json, one
// with it in the md5-named file. The 1.0 user's waves must all come across, the old
// folder must stay untouched, and later changes must persist.
@MainActor
struct MigrationTests {
    private let fixtures = URL(filePath: #filePath).deletingLastPathComponent().appending(path: "Fixtures")

    /// A fresh Application Support holding a copy of one fixture where 1.0 kept it.
    private func appSupport(with fixture: String) throws -> (dir: URL, legacy: URL) {
        let dir = FileManager.default.temporaryDirectory.appending(path: "surf-\(UUID().uuidString)")
        let legacy = dir.appending(path: "com.garnierlenny.surf/RCTAsyncLocalStorage_V1")
        try FileManager.default.createDirectory(at: legacy.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: fixtures.appending(path: "\(fixture)/RCTAsyncLocalStorage_V1"), to: legacy)
        return (dir, legacy)
    }

    @Test func md5FileNameMatchesAsyncStorage() {
        #expect(Migration.md5("surf-store-v1") == "a3f94c880272f1f38e50e7076c7b7dff")
    }

    @Test func migratesInlineValue() throws {
        let (dir, legacy) = try appSupport(with: "inline")
        let s = Store(dir: dir, legacy: legacy).s
        #expect(s.hasOnboarded)
        #expect(s.entries.count == 1)
        let e = try #require(s.entries.first)
        #expect(e.id == "1755430000000-4242")
        #expect(e.timestamp == 1_755_430_000_000)
        #expect(e.urgeType == .vape && e.intensityBefore == 7 && e.intensityAfter == 3)
        #expect(e.outcome == .surfed && e.secondsRode == 90 && e.note == nil)
        #expect(s.selectedUrges == [.vape])
        #expect(s.urgeTiming["vape"] == [.evening])
        #expect(s.soundEnabled && s.breathInSec == 4 && s.breathOutSec == 6)
    }

    @Test func migratesFileValueAndKeepsOldStorage() throws {
        let (dir, legacy) = try appSupport(with: "file")
        let before = try FileManager.default.contentsOfDirectory(atPath: legacy.path()).sorted()
        let store = Store(dir: dir, legacy: legacy)
        let s = store.s

        #expect(s.entries.count == 30)
        #expect(s.entries.map(\.timestamp) == s.entries.map(\.timestamp).sorted(by: >)) // newest first, as 1.0
        #expect(s.entries[2].note == "Café, après le déjeuner. Ça passe 🌊")
        #expect(s.entries[9].urgeType == .custom)
        #expect(s.entries.filter { $0.outcome == .wiped }.count == 3)
        #expect(s.lastUrge == .scroll)
        #expect(s.hasOnboarded && s.guardIntroSeen)
        #expect(!s.soundEnabled)
        #expect(s.breathInSec == 5 && s.breathOutSec == 7)
        #expect(s.selectedUrges == [.scroll, .vape, .custom])
        #expect(s.reasons == ["Sleep better", "Be present"])
        #expect(s.whyText == "To be “here” for the people I love")
        #expect(s.urgeTiming["scroll"] == [.late, .evening])
        #expect(s.urgeTiming["vape"] == [.allday])
        #expect(s.futureNotes.first?.text == "You’ve got this. Remember why you started.")
        #expect(s.futureNotes.first?.origin == "calm")

        // The new store is written, and 1.0's folder is left exactly as it was.
        #expect(FileManager.default.fileExists(atPath: dir.appending(path: "surf.json").path()))
        #expect(try FileManager.default.contentsOfDirectory(atPath: legacy.path()).sorted() == before)

        // Later changes persist, and the old storage is never read again.
        store.addEntry(urge: .snack, before: 6, after: 2, outcome: .surfed, secondsRode: 90)
        try FileManager.default.removeItem(at: legacy)
        let reopened = Store(dir: dir, legacy: legacy).s
        #expect(reopened.entries.count == 31)
        #expect(reopened.entries.first?.urgeType == .snack)
        #expect(reopened.breathInSec == 5)
    }

    @Test func freshInstallStartsEmpty() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "surf-\(UUID().uuidString)")
        let s = Store(dir: dir, legacy: dir.appending(path: "nothing-here")).s
        #expect(s == SurfState())
    }

    @Test func oneAnswerForEveryUrgeAndTheFirstPickIsTheHardest() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "surf-\(UUID().uuidString)")
        let store = Store(dir: dir, legacy: dir.appending(path: "none"))
        store.toggleTime(.evening) // nothing picked yet: it still counts
        #expect(CheckIns.hardest(store.s) == .evening)
        store.toggleUrge(.scroll)
        store.toggleUrge(.vape)
        store.toggleTime(.late)
        store.toggleTime(.morning)
        #expect(store.s.urgeTiming["scroll"] == [.late, .morning] && store.s.urgeTiming["vape"] == [.late, .morning])
        #expect(CheckIns.hardest(store.s) == .late) // the first pick, not the day's order
        store.toggleTime(.allday) // "All day" stands alone
        #expect(store.times == [.allday])
        store.toggleTime(.midday)
        #expect(store.times == [.midday])
    }

    @Test func anOldSingleCheckInBecomesTheFirstOfMany() throws {
        let s = try JSONDecoder().decode(SurfState.self, from: Data(#"{"checkIn": 1320}"#.utf8))
        #expect(s.checkIns == [1320])
    }
}
