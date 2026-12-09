import SwiftUI

// The journal lives on the seabed, under the reef your waves grew. The sea sinks
// to the sand: your why sits in the dark water above the reef, and everything else
// is written on a sheet of sand that scrolls up over it. Values first, then your
// hardest hour, the month, your notes to your future self, every wave with its own
// little curve and what it planted, and an export.

private let journalDepth = 0.975

private func date(_ ms: Double) -> Date { Date(timeIntervalSince1970: ms / 1000) }

/// Words in English to match the copy; times in the phone's own clock (22:14 or 10:14 PM).
private func formatter(_ f: String) -> DateFormatter {
    let d = DateFormatter()
    d.locale = Locale(identifier: "en_US")
    d.dateFormat = f
    return d
}
private let dayFmt = formatter("EEEE, MMMM d")
private let monthFmt = formatter("MMMM yyyy")
private func time(_ d: Date) -> String { d.formatted(date: .omitted, time: .shortened) }

private func dayLabel(_ ms: Double) -> String {
    let cal = Calendar.current
    let diff = cal.dateComponents([.day], from: cal.startOfDay(for: date(ms)), to: cal.startOfDay(for: Date())).day ?? 0
    if diff == 0 { return "Today" }
    if diff == 1 { return "Yesterday" }
    return dayFmt.string(from: date(ms))
}

/// Onboarding's reasons, as the end of "You surf to …".
private let reasonPhrase: [String: String] = [
    "Reclaim my time": "reclaim your time", "Sleep better": "sleep better", "Save money": "save money",
    "Feel in control": "feel in control", "My health": "look after your health", "Be present": "be present",
    "Self-respect": "respect yourself", "Less anxiety": "feel less anxious",
]

struct JournalView: View {
    let store: Store
    let sea: Sea
    let onClose: () -> Void
    let onDeep: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var openId: String?
    @State private var draft = ""
    @State private var sandIn = false
    @State private var onSand = false // the sand has scrolled up under the close button
    @State private var exportURL: URL?

    private var entries: [WaveEntry] { store.s.entries }

    var body: some View {
        GeometryReader { geo in
            // The sheet of sand starts where the scene draws its sand line.
            let safeTop = geo.safeAreaInsets.top
            let full = geo.size.height + safeTop + geo.safeAreaInsets.bottom
            let water = DiveScene.sandTop(journalDepth, full) - safeTop
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    header.frame(minHeight: water, alignment: .top)
                    sand
                        .opacity(sandIn ? 1 : 0)
                        .offset(y: sandIn || reduceMotion ? 0 : 120)
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).minY + 48 < safeTop + 64 } action: { v in
                            withAnimation(Motion.out) { onSand = v }
                        }
                }
            }
            // Once you're reading on the sand, the top becomes sand too: no clock, no cards under the button.
            .overlay(alignment: .top) {
                LinearGradient(stops: [.init(color: Color(hex: 0xe8c878), location: 0), .init(color: Color(hex: 0xe8c878), location: 0.7),
                                       .init(color: Color(hex: 0xe8c878).opacity(0), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: safeTop + 80)
                    .offset(y: -safeTop)
                    .opacity(onSand ? 1 : 0)
                    .allowsHitTesting(false)
            }
        }
        .statusBarHidden(onSand)
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) {
                Image(systemName: "xmark").font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(onSand ? Ocean.sandInk : Ocean.text)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(onSand ? Color.rgba(255, 248, 228, 0.7) : Color.rgba(6, 22, 32, 0.45)))
                    .overlay(Circle().strokeBorder(onSand ? Ocean.sandLine : Color.rgba(234, 244, 251, 0.14), lineWidth: 1))
                    .padding(10)
            }
            .buttonStyle(Pressable())
            .padding(-10)
            .accessibilityLabel("Close")
            .padding(.trailing, 24).padding(.top, 12)
        }
        .onAppear {
            sea.depth.to(journalDepth, 1400, Easing.inOutCubic)
            // The sand rises into place as the sea reaches the bottom.
            withAnimation(reduceMotion ? .easeOut(duration: 0.3).delay(0.8)
                                       : .timingCurve(0.23, 1, 0.32, 1, duration: 0.6).delay(0.8)) { sandIn = true }
        }
        .onChange(of: draft) { _, v in if let id = openId { store.setEntryNote(id: id, note: v) } }
    }

    // MARK: In the water

    private var whyLine: String? {
        let t = store.s.whyText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return "“\(t)”" }
        let parts = store.s.reasons.compactMap { reasonPhrase[$0] }.prefix(2)
        return parts.isEmpty ? nil : "You surf to " + parts.joined(separator: " and ") + "."
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Your waves").surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Ocean.text)
            if let why = whyLine {
                Text(why).surf(15, .medium, lh: 22).foregroundStyle(Color(hex: 0xcfe3ee))
            }
            #if DEBUG
            HStack(spacing: 16) {
                Button("seed") { store.seedDemo() }
                Button("clear") { store.clear() }
            }
            .font(.system(size: 12, weight: .bold)).foregroundStyle(Ocean.urge)
            #endif
        }
        .seaShadow()
        .padding(.horizontal, 24)
        .padding(.top, 64)
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: On the sand

    private var sand: some View {
        VStack(alignment: .leading, spacing: 32) {
            if entries.isEmpty {
                Text("No waves yet. The first one you ride shows up here, and plants the first piece of your reef.")
                    .surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
            } else {
                values
                PatternsCard(entries: entries, onDeep: onDeep)
                SeabedMonth(entries: entries)
            }
            NotesCard(store: store)
            if !entries.isEmpty {
                waves
                export
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 56)
        .padding(.bottom, 48)
        .background(alignment: .top) { SandSheet().padding(.bottom, -1000) }
    }

    private var values: some View {
        let total = entries.count
        let surfed = entries.filter { $0.outcome == .surfed }.count
        let before = Int((Double(entries.reduce(0) { $0 + $1.intensityBefore }) / Double(total)).rounded())
        let after = Int((Double(entries.reduce(0) { $0 + $1.intensityAfter }) / Double(total)).rounded())
        return HStack(alignment: .top, spacing: 16) {
            value("\(total)", total == 1 ? "wave ridden" : "waves ridden")
            value("\(Int((Double(surfed) / Double(total) * 100).rounded()))%", "surfed")
            value("\(before) → \(after)", "average pull")
        }
    }

    private func value(_ v: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(v).surf(22, .heavy).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
                .foregroundStyle(Ocean.sandInk)
            Text(label).surf(12, .medium).foregroundStyle(Ocean.sandDim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    // MARK: Every wave

    private struct DayGroup { let key: String, label: String; var items: [WaveEntry] }

    private var waves: some View {
        // Wave n planted the nth piece of the reef, counting from your first ever.
        let order = Dictionary(entries.sorted { $0.timestamp < $1.timestamp }.enumerated().map { ($1.id, $0) },
                               uniquingKeysWith: { a, _ in a })
        return VStack(alignment: .leading, spacing: 24) {
            ForEach(groups(entries), id: \.key) { g in
                VStack(alignment: .leading, spacing: 8) {
                    sectionLabel(g.label)
                    LazyVStack(spacing: 0) {
                        ForEach(Array(g.items.enumerated()), id: \.element.id) { i, e in
                            row(e, planted: order[e.id].flatMap(reefPiece), divider: i > 0)
                        }
                    }
                    .sandCard()
                }
            }
        }
    }

    private func groups(_ list: [WaveEntry]) -> [DayGroup] {
        var out: [DayGroup] = []
        let cal = Calendar.current
        for e in list.sorted(by: { $0.timestamp > $1.timestamp }) {
            let c = cal.dateComponents([.year, .month, .day], from: date(e.timestamp))
            let key = "\(c.year!)-\(c.month!)-\(c.day!)"
            if out.last?.key == key { out[out.count - 1].items.append(e) } else { out.append(DayGroup(key: key, label: dayLabel(e.timestamp), items: [e])) }
        }
        return out
    }

    @ViewBuilder private func row(_ e: WaveEntry, planted: String?, divider: Bool) -> some View {
        let open = openId == e.id
        let t = time(date(e.timestamp))
        let meta = e.outcome == .wiped ? "\(t) · gave in this time" : planted.map { "\(t) · planted \($0)" } ?? t
        VStack(spacing: 0) {
            if divider { Ocean.sandLine.frame(height: 1) }
            Button {
                Haptic.selection()
                withAnimation(Motion.out) {
                    if open { openId = nil } else { draft = e.note ?? ""; openId = e.id }
                }
            } label: {
                HStack(spacing: 16) {
                    WaveCurve(before: e.intensityBefore, after: e.intensityAfter).frame(width: 56, height: 28)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(e.urgeType.label).surf(15, .heavy).foregroundStyle(Ocean.sandInk)
                        Text(meta).surf(12, .medium).foregroundStyle(Ocean.sandDim)
                        if !open, let note = e.note {
                            Text(note).surf(12, .medium).italic().lineLimit(1).foregroundStyle(Ocean.sandDim)
                        }
                    }
                    Spacer(minLength: 8)
                    Text("\(e.intensityBefore) → \(e.intensityAfter)").surf(15, .heavy).monospacedDigit()
                        .foregroundStyle(Ocean.sandInk)
                }
                .padding(16)
            }
            .buttonStyle(RowPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(e.urgeType.label), \(t), pull \(e.intensityBefore) to \(e.intensityAfter), \(e.outcome == .surfed ? "surfed" : "gave in")")
            .accessibilityHint(open ? "Closes the note" : "Opens a note about this wave")

            if open {
                TextField("", text: $draft,
                          prompt: Text("A line about this wave").foregroundStyle(Ocean.sandDim),
                          axis: .vertical)
                    .surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk).tint(Ocean.sandAccent)
                    .lineLimit(2...8)
                    .padding(12)
                    .frame(minHeight: 64, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Color.rgba(255, 248, 228, 0.6)))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.rgba(36, 23, 4, 0.28), lineWidth: 1))
                    .padding(.horizontal, 16).padding(.bottom, 16)
                    .transition(.opacity)
            }
        }
    }

    // MARK: Export

    private var export: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let url = exportURL {
                ShareLink(item: url) {
                    Text("Export your waves").surf(15, .heavy).foregroundStyle(Ocean.sandAccentInk)
                }
                .buttonStyle(Pressable())
            }
            Text("A file for you or your coach. It stays on your phone until you share it.")
                .surf(12, .medium, lh: 16).foregroundStyle(Ocean.sandDim)
        }
        // A temporary file, rewritten whenever a wave or a note changes.
        .task(id: entries) {
            let url = FileManager.default.temporaryDirectory.appending(path: "Surf waves.csv")
            exportURL = (try? Data(csv(entries).utf8).write(to: url, options: .atomic)).map { url }
        }
    }
}

// MARK: - Patterns

private struct PatternsCard: View {
    let entries: [WaveEntry]
    let onDeep: () -> Void

    var body: some View {
        var counts = Array(repeating: 0, count: 24)
        for e in entries { counts[Calendar.current.component(.hour, from: date(e.timestamp))] += 1 }
        let peak = max(1, counts.max() ?? 1)
        let hardest = counts.firstIndex(of: peak) ?? 0
        return VStack(alignment: .leading, spacing: 16) {
            sectionLabel("Your patterns")
            if entries.count >= 3 {
                HStack(alignment: .bottom, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(hourLabel(hardest)).surf(22, .heavy).monospacedDigit().foregroundStyle(Ocean.sandInk)
                        Text("your hardest hour").surf(12, .medium).foregroundStyle(Ocean.sandDim)
                    }
                    .fixedSize()
                    .accessibilityElement(children: .combine)
                    Spacer(minLength: 8)
                    HStack(alignment: .bottom, spacing: 3) {
                        ForEach(0..<24, id: \.self) { h in
                            RoundedRectangle(cornerRadius: 2)
                                .fill(h == hardest ? Ocean.sandAccent : Ocean.sandInk.opacity(0.22))
                                .frame(width: 3, height: max(2, 40 * CGFloat(counts[h]) / CGFloat(peak)))
                        }
                    }
                    .frame(height: 40, alignment: .bottom)
                    .accessibilityHidden(true)
                }
                if let line = dropLine {
                    Text(line).surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
                }
            } else {
                Text("Your hardest hour shows up after a few waves.")
                    .surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
            }
            Button(action: onDeep) {
                HStack(spacing: 8) {
                    Text("See all your patterns").surf(15, .heavy).foregroundStyle(Ocean.sandAccentInk)
                    DeepTag()
                }
            }
            .buttonStyle(Pressable())
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sandCard()
    }

    private func hourLabel(_ h: Int) -> String {
        Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: Date()).map(time) ?? "\(h):00"
    }

    /// The urge whose waves drop the most, counting urges with at least two waves.
    private var dropLine: String? {
        let byUrge = Dictionary(grouping: entries, by: \.urgeType).filter { $0.value.count >= 2 }
        let avg = byUrge.mapValues { list -> (Int, Int) in
            let n = Double(list.count)
            return (Int((Double(list.reduce(0) { $0 + $1.intensityBefore }) / n).rounded()),
                    Int((Double(list.reduce(0) { $0 + $1.intensityAfter }) / n).rounded()))
        }
        guard let best = avg.max(by: { $0.value.0 - $0.value.1 < $1.value.0 - $1.value.1 }),
              best.value.0 > best.value.1 else { return nil }
        let (b, a) = best.value
        return avg.count > 1 ? "\(best.key.label) waves drop the most: \(b) → \(a)."
                             : "Your \(best.key.label.lowercased()) waves drop from \(b) to \(a)."
    }
}

// MARK: - The month

/// A month on the sand: green for days you surfed (deeper the more you rode),
/// a soft shadow for a day you gave in but showed up, plain sand otherwise.
/// A blank day is never a mark of shame.
private struct SeabedMonth: View {
    let entries: [WaveEntry]
    @State private var offset = 0 // months back from the current one

    var body: some View {
        let cal = Calendar.current
        let now = Date()
        let first = cal.date(byAdding: .month, value: offset, to: cal.date(from: cal.dateComponents([.year, .month], from: now))!)!
        let days = cal.range(of: .day, in: .month, for: first)!.count
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        let ym = cal.dateComponents([.year, .month], from: first)
        let byDay = Dictionary(grouping: entries.filter {
            let c = cal.dateComponents([.year, .month], from: date($0.timestamp))
            return c.year == ym.year && c.month == ym.month
        }) { cal.component(.day, from: date($0.timestamp)) }
        let today = offset == 0 ? cal.component(.day, from: now) : -1
        let letters = (0..<7).map { ["S", "M", "T", "W", "T", "F", "S"][(cal.firstWeekday - 1 + $0) % 7] }

        return VStack(spacing: 16) {
            HStack {
                arrow("chevron.left", "Previous month", enabled: true) { step(-1) }
                Spacer()
                Text(monthFmt.string(from: first)).surf(15, .heavy).foregroundStyle(Ocean.sandInk)
                Spacer()
                arrow("chevron.right", "Next month", enabled: offset < 0) { step(1) }
            }
            VStack(spacing: 4) {
                HStack(spacing: 4) {
                    ForEach(Array(letters.enumerated()), id: \.offset) { _, d in
                        Text(d).surf(12, .medium).foregroundStyle(Ocean.sandDim).frame(maxWidth: .infinity)
                    }
                }
                .accessibilityHidden(true)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                    ForEach(0..<(lead + days), id: \.self) { i in
                        let day = i - lead + 1
                        if day < 1 { Color.clear.frame(height: 36) } else { tile(day, byDay[day] ?? [], today: day == today) }
                    }
                }
            }
        }
        .padding(24)
        .sandCard()
    }

    private func step(_ delta: Int) {
        Haptic.selection()
        offset = min(0, offset + delta)
    }

    private func arrow(_ icon: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 15, weight: .bold))
                .foregroundStyle(enabled ? Ocean.sandInk : Ocean.sandInk.opacity(0.25))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(Pressable())
        .padding(-12)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func tile(_ day: Int, _ list: [WaveEntry], today: Bool) -> some View {
        let surfed = list.filter { $0.outcome == .surfed }.count
        let fill: Color = list.isEmpty ? .clear
            : surfed > 0 ? Color.rgba(14, 111, 87, min(1, 0.45 + Double(surfed) * 0.18))
            : Color.rgba(36, 23, 4, 0.12)
        let ink: Color = surfed > 0 ? Color(hex: 0xfbf3dc) : Ocean.sandDim
        let edge: Color = today ? Ocean.sandInk : list.isEmpty ? Color.rgba(36, 23, 4, 0.18) : .clear
        return RoundedRectangle(cornerRadius: 8)
            .fill(fill)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(edge, lineWidth: today ? 2 : 1))
            .overlay(Text("\(day)").font(.system(size: 12, weight: .heavy)).monospacedDigit().foregroundStyle(ink))
            .frame(height: 36)
            .accessibilityElement()
            .accessibilityLabel(list.isEmpty ? "Day \(day), calm" : "Day \(day), \(list.count) \(list.count == 1 ? "wave" : "waves"), \(surfed) surfed")
    }
}

// MARK: - Notes to your future self

private struct NotesCard: View {
    let store: Store
    @State private var editing: String? // a note's id, or "new"
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        let notes = store.s.futureNotes
        VStack(alignment: .leading, spacing: 16) {
            sectionLabel("Notes to your future self")
            if notes.isEmpty && editing == nil {
                Text("Write a line to read when a wave is big.").surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
            }
            ForEach(notes) { n in
                if editing == n.id {
                    editor
                } else {
                    Button { start(n.id, n.text) } label: {
                        Text("“\(n.text)”").surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .buttonStyle(Pressable())
                    .accessibilityHint("Edits this note")
                }
            }
            if editing == "new" { editor }
            if !notes.isEmpty || editing != nil {
                Text("For the hard moments. Tap one to change it; empty it to let it go.")
                    .surf(12, .medium, lh: 16).foregroundStyle(Ocean.sandDim)
            }
            Button(editing == nil ? (notes.isEmpty ? "Write one" : "Write another") : "Done") {
                if editing == nil { start("new", "") } else { commit() }
            }
            .surf(15, .heavy).foregroundStyle(Ocean.sandAccentInk)
            .buttonStyle(Pressable())
        }
        .padding(24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .sandCard()
        .onChange(of: focused) { _, f in if !f && editing != nil { commit() } }
    }

    private var editor: some View {
        TextField("", text: $text, prompt: Text("A line for the hard moment").foregroundStyle(Ocean.sandDim), axis: .vertical)
            .surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk).tint(Ocean.sandAccent)
            .lineLimit(1...6)
            .focused($focused)
            .padding(12)
            .background(RoundedRectangle(cornerRadius: 16).fill(Color.rgba(255, 248, 228, 0.6)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Color.rgba(36, 23, 4, 0.28), lineWidth: 1))
    }

    private func start(_ id: String, _ t: String) {
        if editing != nil { commit() }
        editing = id
        text = t
        focused = true
    }

    private func commit() {
        guard let id = editing else { return }
        if id == "new" {
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { store.addFutureNote(text, origin: "journal") }
        } else {
            store.updateFutureNote(id: id, text: text)
        }
        editing = nil
        focused = false
    }
}

// MARK: - Pieces

/// A wave's own little curve: where the pull started (the urge's red), a crest one
/// step above the higher end, and where it settled (green).
private struct WaveCurve: View {
    let before: Int, after: Int
    var body: some View {
        Canvas { ctx, size in
            let sx = size.width / 56, sy = size.height / 28
            func y(_ v: Int) -> Double { (4 + (1 - Double(v) / 10) * 20) * sy }
            let c = y(min(10, max(before, after) + 1))
            var p = Path()
            p.move(to: CGPoint(x: 1.5 * sx, y: y(before)))
            p.addCurve(to: CGPoint(x: 22 * sx, y: c), control1: CGPoint(x: 10 * sx, y: c), control2: CGPoint(x: 16 * sx, y: c))
            p.addCurve(to: CGPoint(x: 54.5 * sx, y: y(after)), control1: CGPoint(x: 28 * sx, y: c), control2: CGPoint(x: 44 * sx, y: y(after)))
            ctx.stroke(p, with: .color(Ocean.sandInk.opacity(0.75)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            ctx.fill(Path(ellipseIn: CGRect(x: 1.5 * sx - 2.5, y: y(before) - 2.5, width: 5, height: 5)), with: .color(Ocean.urge))
            ctx.fill(Path(ellipseIn: CGRect(x: 54.5 * sx - 2.5, y: y(after) - 2.5, width: 5, height: 5)), with: .color(Ocean.sandAccent))
        }
        .accessibilityHidden(true)
    }
}

/// The sand the journal is written on, one even colour so the band at the top always
/// matches it. Its top fades in over the scene's own sand line, so the two read as one seabed.
private struct SandSheet: View {
    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(colors: [Color(hex: 0xe8c878).opacity(0), Color(hex: 0xe8c878)], startPoint: .top, endPoint: .bottom)
                .frame(height: 48)
            Color(hex: 0xe8c878)
        }
    }
}

/// The small dark pill that marks part of Surf Deep.
private struct DeepTag: View {
    var body: some View {
        Text("DEEP").surf(12, .heavy).tracking(0.5).foregroundStyle(Ocean.crest)
            .padding(.horizontal, 8).frame(height: 20)
            .background(Capsule().fill(Ocean.deepGround))
            .overlay(Capsule().strokeBorder(Color.rgba(90, 209, 230, 0.5), lineWidth: 1))
            .accessibilityLabel("Surf Deep")
    }
}

/// A row darkens a little while pressed (rows don't shrink inside a card).
private struct RowPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .background(configuration.isPressed ? Ocean.sandLine : .clear)
            .animation(Motion.out, value: configuration.isPressed)
    }
}

private func sectionLabel(_ t: String) -> some View {
    Text(t).surf(12, .heavy).tracking(1).textCase(.uppercase).foregroundStyle(Ocean.sandDim)
        .accessibilityAddTraits(.isHeader)
}

private extension View {
    func sandCard() -> some View {
        background(RoundedRectangle(cornerRadius: 24).fill(Ocean.sandCard))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Ocean.sandLine, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 24))
    }
}

// MARK: - Export

private let csvDate: DateFormatter = {
    let d = DateFormatter()
    d.locale = Locale(identifier: "en_US_POSIX")
    d.dateFormat = "yyyy-MM-dd,HH:mm"
    return d
}()

func csv(_ entries: [WaveEntry]) -> String {
    func field(_ s: String) -> String {
        s.contains(where: { $0 == "," || $0 == "\"" || $0 == "\n" }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
    }
    let rows = entries.sorted { $0.timestamp < $1.timestamp }.map { e in
        [csvDate.string(from: date(e.timestamp)), e.urgeType.label, "\(e.intensityBefore)", "\(e.intensityAfter)",
         e.outcome == .surfed ? "surfed" : "gave in", "\(e.secondsRode)", field(e.note ?? "")].joined(separator: ",")
    }
    return (["date,time,urge,pull before,pull after,outcome,seconds,note"] + rows).joined(separator: "\n") + "\n"
}
