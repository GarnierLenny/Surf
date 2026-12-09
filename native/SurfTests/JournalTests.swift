import Foundation
import Testing
@testable import Surf

// The journal's export and note editing: a coach's spreadsheet must open the file
// whatever the notes say, and emptying a note lets it go.
@MainActor
struct JournalTests {
    private func entry(_ ts: Double, _ note: String?) -> WaveEntry {
        WaveEntry(id: "\(ts)", timestamp: ts, urgeType: .vape, intensityBefore: 8, intensityAfter: 3,
                  outcome: .surfed, secondsRode: 90, note: note)
    }

    @Test func csvIsOldestFirstAndQuotesNotes() {
        let text = csv([entry(2_000_000_000_000, "tight chest, \"again\""), entry(1_000_000_000_000, nil)])
        let lines = text.split(separator: "\n").map(String.init)
        #expect(lines.count == 3)
        #expect(lines[0] == "date,time,urge,pull before,pull after,outcome,seconds,note")
        #expect(lines[1].hasPrefix("2001-09-"))
        #expect(lines[1].hasSuffix(",Vape,8,3,surfed,90,"))
        #expect(lines[2].hasSuffix(",Vape,8,3,surfed,90,\"tight chest, \"\"again\"\"\""))
    }

    @Test func emptyingANoteRemovesIt() {
        let dir = FileManager.default.temporaryDirectory.appending(path: "surf-\(UUID().uuidString)")
        let store = Store(dir: dir, legacy: dir.appending(path: "none"))
        store.addFutureNote("You've got this.", origin: "journal")
        let id = store.s.futureNotes[0].id
        store.updateFutureNote(id: id, text: "  Breathe first.  ")
        #expect(store.s.futureNotes[0].text == "Breathe first.")
        store.updateFutureNote(id: id, text: "   ")
        #expect(store.s.futureNotes.isEmpty)
    }

    @Test func everyWaveNamesWhatItPlanted() {
        #expect(reefPiece(0) == "seagrass")
        #expect(reefPiece(4) == "a seahorse")
        #expect(reefPiece(DiveScene.reefCap) == nil)
    }
}
