import SwiftUI

// The journal lives on the seabed (the tide line, his pick on 13 Dec). In the water: the
// last 7 days drawn as the sea's surface, each wave a swell that rises to its pull and
// settles where you ended. On the sand: your totals, this week's waves as cards written
// as a sentence, the month as one small wave per ride, your patterns, and your notes to
// your future self. No reef here (it has its own tab). Every wave, month by month, and
// the export are one tap further, in All your waves.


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

private let sinceFmt = formatter("d MMMM")
private let dayNumFmt = formatter("d")
private let letterFmt = formatter("EEEEE")
private let monthNameFmt = formatter("MMMM")
private let longDayFmt = formatter("EEEE d MMMM")
private let shortDayFmt = formatter("EEE d")

/// Your waves from the last 7 days, today included, newest first.
func thisWeek(_ entries: [WaveEntry], now: Date = Date()) -> [WaveEntry] {
    let cal = Calendar.current
    let start = cal.date(byAdding: .day, value: -6, to: cal.startOfDay(for: now))!
    return entries.filter { date($0.timestamp) >= start }.sorted { $0.timestamp > $1.timestamp }
}

/// What each wave planted, by wave id: your nth wave ever planted the nth piece of the reef.
/// What each wave brought to your reef, in words ("a coral").
private func plantedPieces(_ state: SurfState) -> [String: String] {
    Reef.collect(state).wavePiece.compactMapValues { Reef.piece($0)?.called }
}

private struct Group { let key: String, label: String; var items: [WaveEntry] }

/// Newest first, one group per day (or per month), labelled.
private func grouped(_ list: [WaveEntry], _ parts: Set<Calendar.Component>, _ label: (Double) -> String) -> [Group] {
    var out: [Group] = []
    let cal = Calendar.current
    for e in list.sorted(by: { $0.timestamp > $1.timestamp }) {
        let c = cal.dateComponents(parts, from: date(e.timestamp))
        let key = "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
        if out.last?.key == key { out[out.count - 1].items.append(e) } else { out.append(Group(key: key, label: label(e.timestamp), items: [e])) }
    }
    return out
}

struct JournalView: View {
    let store: Store
    let sea: Sea
    let onDeep: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var onSand = false // the sand has scrolled up under the status bar
    @State private var showAll = false
    @State private var showPatterns = false
    @State private var water = 0.0    // where the page's sand starts: right under the header
    @State private var seabed = 0.975 // the sea's depth, so its own sand, crab and eels hide under the page's
    @State private var tighten = 0.0  // points taken out of the week on short screens, to meet the Reef's sand
    @State private var here = false
    @State private var wordsIn = false // the words in the water wait for the sea to reach the seabed

    private var entries: [WaveEntry] { store.s.entries }

    var body: some View {
        ZStack {
            journal
            if showAll {
                AllWavesView(store: store) { withAnimation(Motion.drawer) { showAll = false } }
                    .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                    .zIndex(1)
            }
        }
        // Reading on the sand: no white clock on the sand.
        .statusBarHidden(onSand || showAll)
        .sheet(isPresented: $showPatterns) {
            PatternsView(entries: entries)
                .presentationDetents([.large])
                .presentationBackground(Color(hex: 0xe8c878))
        }
        .onDisappear {
            here = false
            wordsIn = false
        }
        .onAppear {
            here = true
            let a = SeabedArrival(from: sea.depth.value, reduceMotion: reduceMotion)
            withAnimation(.easeOut(duration: 0.5).delay(a.words)) { wordsIn = true } // as the sand settles
            // The page's sand rides the sea's sand line (SandRides), so it rises as the sea dives.
            sea.depth.to(seabed, a.ms, Easing.inOutCubic)
        }
    }

    private var journal: some View {
        GeometryReader { geo in
            // The page runs from the top of the screen: the water is its top, drawn by a copy
            // of the sea at the same depth (without the reef), and scrolls away with it like a page.
            let safeTop = geo.safeAreaInsets.top
            let full = geo.size.height + safeTop + geo.safeAreaInsets.bottom
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.top, safeTop)
                        .opacity(wordsIn ? 1 : 0)
                        .onGeometryChange(for: Double.self) { $0.size.height } action: { h in
                            // Short screens: the Reef can't rest as low as the week reaches, so the week
                            // gives up some top space, then some chart, until its sand meets the Reef's.
                            let natural = h + min(118, tighten)
                            let needed = max(0, natural + sandEdge - Seabed.reefLowest(CGSize(width: geo.size.width, height: full)))
                            if abs(needed - tighten) > 0.5 { tighten = needed }
                            water = h
                            // The sea's sand line in the middle of the page sand's wavy edge, so the page's
                            // sand and the sea's are one sand when you switch to or from the Reef (13 Dec).
                            seabed = Seabed.depth(sandAt: h + sandEdge, full)
                            Seabed.setJournal(seabed, full)
                            if here { sea.depth.to(seabed, SeabedArrival(from: sea.depth.value, reduceMotion: reduceMotion).ms, Easing.inOutCubic) }
                        }
                    sand
                        .modifier(SandRides(sea: sea, water: water, full: full))
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).minY + 48 < safeTop + 64 } action: { v in
                            withAnimation(Motion.out) { onSand = v }
                        }
                }
                .background(alignment: .top) {
                    ZStack {
                        Ocean.bg
                        // No crab or eels: they'd poke out of the page's sand, which lies on this sand line.
                        DiveScene(sea: sea, reef: [], motion: reduceMotion ? 0.15 : 1, residents: false)
                    }
                    .frame(height: full)
                }
            }
            .ignoresSafeArea(edges: .top)
        }
    }

    // MARK: In the water

    private var whyLine: String? {
        let t = store.s.whyText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return "“\(t)”" }
        let parts = store.s.reasons.compactMap { reasonPhrase[$0] }.prefix(2)
        return parts.isEmpty ? nil : "You surf to " + parts.joined(separator: " and ") + "."
    }

    private var header: some View {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let days = (0..<7).map { cal.date(byAdding: .day, value: $0 - 6, to: today)! }
        let week = thisWeek(entries)
        let surfed = week.filter { $0.outcome == .surfed }.count
        let span = cal.isDate(days[0], equalTo: days[6], toGranularity: .month)
            ? "\(dayNumFmt.string(from: days[0])) to \(sinceFmt.string(from: days[6]))"
            : "\(sinceFmt.string(from: days[0])) to \(sinceFmt.string(from: days[6]))"
        let headline = entries.isEmpty ? "Your waves" : week.isEmpty ? "A calm week." : week.count == 1 ? "Your wave passed." : "Every wave passed."
        return VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text("This week · \(span)").surf(12, .heavy).tracking(1).textCase(.uppercase)
                    .foregroundStyle(Color(hex: 0x8fe6f2))
                Text(headline).surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Ocean.text)
                    .accessibilityAddTraits(.isHeader)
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
            SwellWeek(entries: week, days: days)
                .frame(height: 150 - min(86, max(0, tighten - 32)))
                .padding(.top, 32)
                .accessibilityElement()
                .accessibilityLabel(week.isEmpty ? "A calm sea: no waves in the last 7 days"
                                                 : "The last 7 days as swells on the water: \(week.count) \(week.count == 1 ? "wave" : "waves"), \(surfed) surfed")
            HStack(spacing: 0) {
                ForEach(Array(days.enumerated()), id: \.offset) { i, d in
                    Text(letterFmt.string(from: d)).surf(12, i == 6 ? .heavy : .medium)
                        .foregroundStyle(i == 6 ? Ocean.text : Color(hex: 0x8fb0c6))
                        .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 8)
            .accessibilityHidden(true)
            if !entries.isEmpty {
                Text(week.isEmpty ? "No waves in the last 7 days." : "\(week.count) \(week.count == 1 ? "wave" : "waves") · \(surfed) surfed")
                    .surf(12, .medium).foregroundStyle(Color(hex: 0x8fb0c6))
                    .padding(.top, 8)
            }
        }
        .padding(.horizontal, 24)
        .padding(.top, 64 - min(32, tighten))
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: On the sand

    private var sand: some View {
        VStack(alignment: .leading, spacing: 48) {
            if entries.isEmpty {
                Text("No waves yet. The first one you ride shows up here, and plants the first piece of your reef.")
                    .surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
            } else {
                values
                week
                MonthMarks(entries: entries)
                PatternsRow(entries: entries, deep: store.s.isSupporter) {
                    if store.s.isSupporter { showPatterns = true } else { onDeep() }
                }
            }
            NotesCard(store: store)
        }
        .padding(.horizontal, 24)
        .padding(.top, 48)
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

    // MARK: This week, then everything

    /// The last 7 days only (six waves at most), so the journal stays short; the rest is one tap away.
    private var week: some View {
        let shown = Array(thisWeek(entries).prefix(6))
        let planted = plantedPieces(store.s)
        let since = entries.map(\.timestamp).min().map { sinceFmt.string(from: date($0)) } ?? ""
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(grouped(shown, [.year, .month, .day], dayLabel).enumerated()), id: \.element.key) { i, g in
                sectionLabel(g.label).padding(.top, i == 0 ? 0 : 32)
                VStack(spacing: 16) {
                    ForEach(g.items) { WaveCard(store: store, entry: $0, planted: planted[$0.id]) }
                }
                .padding(.top, 16)
            }
            Button {
                Haptic.selection()
                withAnimation(Motion.drawer) { showAll = true }
            } label: {
                HStack(spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("All \(entries.count) \(entries.count == 1 ? "wave" : "waves")").surf(15, .heavy)
                            .foregroundStyle(Ocean.sandInk)
                        Text("Every wave since \(since), month by month. Export from there.")
                            .surf(12, .medium, lh: 16).foregroundStyle(Ocean.sandDim)
                    }
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right").font(.system(size: 15, weight: .bold)).foregroundStyle(Ocean.sandInk)
                }
                .padding(.vertical, 16).padding(.horizontal, 24)
                .frame(maxWidth: .infinity, alignment: .leading)
                .sandCard()
            }
            .buttonStyle(Pressable())
            .padding(.top, shown.isEmpty ? 0 : 16)
        }
    }
}

// MARK: - The week as swells

/// The last 7 days drawn as the sea's surface: each wave a swell that rises to its pull and
/// settles to where you ended, at its hour of its day. The surface is the highest swell at each
/// point; a wave you gave in to is traced again in grey. Today's column is lit.
private struct SwellWeek: View {
    let entries: [WaveEntry]
    let days: [Date] // the 7 day starts, oldest first

    var body: some View {
        // Each wave as (its spot in the week from 0 to 7, pull before, pull after, gave in).
        let cal = Calendar.current
        let waves = entries.map { e -> (at: Double, b: Double, a: Double, gaveIn: Bool) in
            let d = date(e.timestamp)
            let day = days.lastIndex { $0 <= d } ?? 0
            let c = cal.dateComponents([.hour, .minute], from: d)
            return (Double(day) + (Double(c.hour ?? 0) + Double(c.minute ?? 0) / 60) / 24,
                    Double(e.intensityBefore), Double(min(e.intensityAfter, e.intensityBefore)), e.outcome == .wiped)
        }
        return Canvas { ctx, size in
            let w = size.width, base = size.height - 14, k = (base - 51) / 10, colW = w / 7
            func swell(_ v: (at: Double, b: Double, a: Double, gaveIn: Bool)) -> (Double) -> Double {
                let day = v.at.rounded(.down)
                let x0 = colW * day + 8 + (colW - 16) * (v.at - day)
                let b = v.b, a = v.a
                return { x in
                    let t = x - x0
                    if t < 0 { return b * exp(-pow(t / 13, 2)) }
                    return (a + (b - a) * exp(-pow(t / 9, 2))) * exp(-pow(max(0, t - 10) / 18, 2))
                }
            }
            let all = waves.map(swell)
            let gaveIn = waves.filter(\.gaveIn).map(swell)
            let top = { (x: Double) in all.map { $0(x) }.max() ?? 0 }
            let xs = Array(stride(from: 0.0, through: w, by: 2))

            ctx.fill(Path(roundedRect: CGRect(x: colW * 6, y: 0, width: colW, height: size.height), cornerRadius: 12),
                     with: .color(Ocean.crest.opacity(0.07)))
            var calm = Path()
            calm.move(to: CGPoint(x: 0, y: base)); calm.addLine(to: CGPoint(x: w, y: base))
            ctx.stroke(calm, with: .color(Ocean.text.opacity(0.18)), lineWidth: 1)

            var surface = Path()
            for x in xs {
                let p = CGPoint(x: x, y: base - k * top(x))
                if x == 0 { surface.move(to: p) } else { surface.addLine(to: p) }
            }
            var area = surface
            area.addLine(to: CGPoint(x: w, y: base)); area.addLine(to: CGPoint(x: 0, y: base)); area.closeSubpath()
            ctx.fill(area, with: .linearGradient(Gradient(colors: [Ocean.crest.opacity(0.38), Ocean.crest.opacity(0)]),
                                                 startPoint: CGPoint(x: 0, y: 30), endPoint: CGPoint(x: 0, y: base)))
            ctx.stroke(surface, with: .color(Ocean.crest), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))

            for g in gaveIn {
                var trace = Path(), on = false
                for x in xs {
                    let v = g(x)
                    if v > 0.05 && v >= top(x) - 0.01 {
                        let p = CGPoint(x: x, y: base - k * v)
                        if on { trace.addLine(to: p) } else { trace.move(to: p) }
                        on = true
                    } else { on = false }
                }
                ctx.stroke(trace, with: .color(Color.rgba(169, 198, 214, 0.7)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
    }
}

// MARK: - All your waves

/// Every wave, month by month, on the sand. Each month's heading stays pinned while
/// you scroll through it and says how that month went. Export lives here.
private struct AllWavesView: View {
    let store: Store
    let onBack: () -> Void
    @State private var exportURL: URL?

    var body: some View {
        let entries = store.s.entries
        let planted = plantedPieces(store.s)
        let since = entries.map(\.timestamp).min().map { longDayFmt.string(from: date($0)) } ?? ""
        VStack(spacing: 0) {
            HStack {
                Button(action: onBack) {
                    Image(systemName: "chevron.left").font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Ocean.sandInk)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Color.rgba(255, 248, 228, 0.7)))
                        .overlay(Circle().strokeBorder(Ocean.sandLine, lineWidth: 1))
                        .padding(10)
                }
                .buttonStyle(Pressable())
                .padding(-10)
                .accessibilityLabel("Back to your waves")
                Spacer()
                if let url = exportURL {
                    ShareLink(item: url) {
                        Label("Export", systemImage: "square.and.arrow.up").surf(15, .heavy)
                            .foregroundStyle(Ocean.sandAccentInk)
                            .frame(minHeight: 44)
                    }
                    .buttonStyle(Pressable())
                    .simultaneousGesture(TapGesture().onEnded { store.s.exported = true })
                    .accessibilityHint("Shares every wave as a file")
                }
            }
            .padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 4)

            ScrollView(showsIndicators: false) {
                LazyVStack(alignment: .leading, spacing: 0, pinnedViews: [.sectionHeaders]) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("All your waves").surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Ocean.sandInk)
                        Text("\(entries.count) \(entries.count == 1 ? "wave" : "waves") since \(since).")
                            .surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandDim)
                    }
                    .padding(.top, 16).padding(.bottom, 8)
                    ForEach(grouped(entries, [.year, .month], { monthFmt.string(from: date($0)) }), id: \.key) { m in
                        Section {
                            WaveList(store: store, entries: m.items, planted: planted, showDay: true).padding(.bottom, 16)
                        } header: {
                            monthHeader(m)
                        }
                    }
                }
                .padding(.horizontal, 24).padding(.bottom, 48)
            }
        }
        .background(Color(hex: 0xe8c878).ignoresSafeArea())
        // A temporary file, rewritten whenever a wave or a note changes.
        .task(id: entries) {
            let url = FileManager.default.temporaryDirectory.appending(path: "Surf waves.csv")
            exportURL = (try? Data(csv(entries).utf8).write(to: url, options: .atomic)).map { url }
        }
    }

    private func monthHeader(_ m: Group) -> some View {
        let surfed = m.items.filter { $0.outcome == .surfed }.count
        return HStack(alignment: .firstTextBaseline) {
            sectionLabel(m.label)
            Spacer(minLength: 8)
            Text("\(m.items.count) \(m.items.count == 1 ? "wave" : "waves") · \(Int((Double(surfed) / Double(m.items.count) * 100).rounded()))% surfed")
                .surf(12, .medium).monospacedDigit().foregroundStyle(Ocean.sandDim)
        }
        .padding(.vertical, 12)
        .background(Color(hex: 0xe8c878))
    }
}

// MARK: - Waves

/// A card of waves, a hairline between them.
private struct WaveList: View {
    let store: Store
    let entries: [WaveEntry]
    let planted: [String: String]
    var showDay = false

    var body: some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(entries.enumerated()), id: \.element.id) { i, e in
                if i > 0 { Ocean.sandLine.frame(height: 1) }
                WaveRow(store: store, entry: e, planted: planted[e.id], showDay: showDay)
            }
        }
        .sandCard()
    }
}

/// One wave: its curve, what it planted, the pull before and after. Tap it to leave a note.
private struct WaveRow: View {
    let store: Store
    let entry: WaveEntry
    let planted: String?
    let showDay: Bool
    @State private var open = false
    @State private var draft = ""

    var body: some View {
        let e = entry
        let t = time(date(e.timestamp))
        let when = showDay ? "\(shortDayFmt.string(from: date(e.timestamp))) · \(t)" : t
        let outcome = [e.outcome == .wiped ? "gave in this time" : nil, planted.map { "planted \($0)" }].compactMap { $0 }.joined(separator: " · ").nilIfEmpty
        // With the day, two even lines (day and time, then the outcome) instead of one that sometimes wraps.
        let meta = showDay ? [when] + [outcome].compactMap { $0 } : [outcome.map { "\(when) · \($0)" } ?? when]
        VStack(spacing: 0) {
            Button {
                Haptic.selection()
                withAnimation(Motion.out) {
                    if !open { draft = e.note ?? "" }
                    open.toggle()
                }
            } label: {
                HStack(spacing: 16) {
                    WaveCurve(before: e.intensityBefore, after: e.intensityAfter).frame(width: 56, height: 28)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(e.urgeType.label).surf(15, .heavy).foregroundStyle(Ocean.sandInk)
                        ForEach(meta, id: \.self) { Text($0).surf(12, .medium).foregroundStyle(Ocean.sandDim) }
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
            .accessibilityLabel("\(e.urgeType.label), \(when), pull \(e.intensityBefore) to \(e.intensityAfter), \(e.outcome == .surfed ? "surfed" : "gave in")")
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
        .onChange(of: draft) { _, v in if open { store.setEntryNote(id: e.id, note: v) } }
    }
}

/// One wave of this week as a card: when, its curve, the wave in a sentence, your note.
/// Tap it to write the note. Giving in reads plainly, "this time", never as a failure.
private struct WaveCard: View {
    let store: Store
    let entry: WaveEntry
    let planted: String?
    @State private var open = false
    @State private var draft = ""

    private var sentence: Text {
        let e = entry
        let b = e.intensityBefore, a = e.intensityAfter
        let urge = e.urgeType == .custom ? "" : e.urgeType.label.lowercased()
        let lead = urge.isEmpty ? Text("A") : Text("\("aeiou".contains(urge.first!) ? "An" : "A") ") + Text(urge).fontWeight(.heavy)
        let rest = e.outcome == .wiped ? " wave. You gave in this time."
            : a < b ? " wave, ridden from \(b) down to \(a)." : " wave, ridden from \(b) to \(a)."
        return lead + Text(rest)
    }

    var body: some View {
        let e = entry
        let t = time(date(e.timestamp))
        let footer = ([e.outcome == .wiped ? "Pull \(e.intensityBefore) → \(e.intensityAfter)" : nil,
                       planted.map { "Planted \($0)" },
                       e.viaGuard == true ? "The Guard caught it" : nil] as [String?]).compactMap { $0 }
        VStack(alignment: .leading, spacing: 0) {
            Button {
                Haptic.selection()
                withAnimation(Motion.out) {
                    if !open { draft = e.note ?? "" }
                    open.toggle()
                }
            } label: {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(t).surf(12, .medium).monospacedDigit().foregroundStyle(Ocean.sandDim)
                        Spacer(minLength: 16)
                        WaveCurve(before: e.intensityBefore, after: e.intensityAfter).frame(width: 56, height: 28)
                    }
                    sentence.surf(22, .medium, lh: 28).foregroundStyle(Ocean.sandInk)
                        .multilineTextAlignment(.leading)
                    if !open, let note = e.note, !note.isEmpty {
                        Text("“\(note)”").surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandDim)
                            .multilineTextAlignment(.leading)
                    }
                    if !footer.isEmpty {
                        Text(footer.joined(separator: " · ")).surf(12, .medium).foregroundStyle(Ocean.sandDim)
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(RowPress())
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(e.urgeType.label), \(t), pull \(e.intensityBefore) to \(e.intensityAfter), \(e.outcome == .surfed ? "surfed" : "gave in")\(e.note.map { ", note: \($0)" } ?? "")")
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
                    .padding(.horizontal, 24).padding(.bottom, 24)
                    .transition(.opacity)
            }
        }
        .sandCard()
        .onChange(of: draft) { _, v in if open { store.setEntryNote(id: e.id, note: v) } }
    }
}

// MARK: - Patterns

/// The door to Deep's patterns: one row with your hardest hour, the Deep tag at its right.
private struct PatternsRow: View {
    let entries: [WaveEntry]
    let deep: Bool
    let onOpen: () -> Void // Deep's full patterns, or the paywall

    var body: some View {
        var counts = Array(repeating: 0, count: 24)
        for e in entries { counts[Calendar.current.component(.hour, from: date(e.timestamp))] += 1 }
        let hardest = counts.firstIndex(of: counts.max() ?? 0) ?? 0
        let hour = Calendar.current.date(bySettingHour: hardest, minute: 0, second: 0, of: Date()).map(time) ?? "\(hardest):00"
        return Button(action: onOpen) {
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("See all your patterns").surf(15, .heavy).foregroundStyle(Ocean.sandAccentInk)
                    Text(entries.count >= 3 ? "Your hardest hour is \(hour)." : "Your hardest hour shows up after a few waves.")
                        .surf(12, .medium, lh: 16).foregroundStyle(Ocean.sandDim)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 8)
                if deep {
                    Image(systemName: "chevron.right").font(.system(size: 15, weight: .bold)).foregroundStyle(Ocean.sandInk)
                } else {
                    DeepTag()
                }
            }
            .padding(.vertical, 16).padding(.horizontal, 24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sandCard()
        }
        .buttonStyle(Pressable())
    }
}

// MARK: - Deep's patterns

/// What your waves say: this week against the last, and for each urge its hardest hour and
/// how far its waves drop. Facts Surf can see on the phone, never a score.
struct Patterns {
    struct Urge: Equatable {
        let urge: UrgeType
        let waves: Int
        let hour: Int // 0…23, the hour its waves come most
        let before: Int, after: Int // the average pull, before and after
    }

    let thisWeek: Int, lastWeek: Int
    let urges: [Urge] // most waves first
    let hardestDay: Int? // Calendar weekday, 1 = Sunday

    init(_ entries: [WaveEntry], now: Date = Date(), calendar cal: Calendar = .current) {
        let start = cal.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        let prev = cal.date(byAdding: .weekOfYear, value: -1, to: start) ?? start
        let dates = entries.map { date($0.timestamp) }
        thisWeek = dates.filter { $0 >= start }.count
        lastWeek = dates.filter { $0 >= prev && $0 < start }.count
        urges = Dictionary(grouping: entries, by: \.urgeType).map { u, list in
            var hours = [Int](repeating: 0, count: 24)
            for e in list { hours[cal.component(.hour, from: date(e.timestamp))] += 1 }
            let n = Double(list.count)
            return Urge(urge: u, waves: list.count, hour: hours.firstIndex(of: hours.max() ?? 0) ?? 0,
                        before: Int((Double(list.reduce(0) { $0 + $1.intensityBefore }) / n).rounded()),
                        after: Int((Double(list.reduce(0) { $0 + $1.intensityAfter }) / n).rounded()))
        }
        .sorted { $0.waves != $1.waves ? $0.waves > $1.waves : $0.urge.rawValue < $1.urge.rawValue }
        var days = [Int](repeating: 0, count: 8)
        for d in dates { days[cal.component(.weekday, from: d)] += 1 }
        hardestDay = entries.isEmpty ? nil : days.firstIndex(of: days.max() ?? 0)
    }
}

/// Deep's patterns, on the sand.
private struct PatternsView: View {
    let entries: [WaveEntry]

    var body: some View {
        let p = Patterns(entries)
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                Text("Your patterns").surf(28, .heavy).tracking(-0.4).foregroundStyle(Ocean.sandInk)
                    .padding(.bottom, 4)

                VStack(alignment: .leading, spacing: 14) {
                    sectionLabel("Your week")
                    HStack(alignment: .firstTextBaseline, spacing: 28) {
                        stat(p.thisWeek, "waves this week")
                        stat(p.lastWeek, "waves last week")
                    }
                    if let d = p.hardestDay {
                        Text("Waves come most on \(Calendar.current.weekdaySymbols[d - 1])s.")
                            .surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
                    }
                }
                .padding(24).frame(maxWidth: .infinity, alignment: .leading).sandCard()

                VStack(alignment: .leading, spacing: 18) {
                    sectionLabel("Each urge")
                    ForEach(p.urges, id: \.urge) { u in
                        HStack(spacing: 14) {
                            Image(systemName: u.urge.symbol).font(.system(size: 17, weight: .semibold))
                                .foregroundStyle(Ocean.sandAccent).frame(width: 26).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(u.urge.label).surf(16, .bold).foregroundStyle(Ocean.sandInk)
                                Text("\(u.waves) \(u.waves == 1 ? "wave" : "waves") · hardest around \(hourLabel(u.hour))")
                                    .surf(13, .medium).foregroundStyle(Ocean.sandDim)
                            }
                            Spacer(minLength: 8)
                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(u.before) → \(u.after)").surf(17, .heavy).monospacedDigit().foregroundStyle(Ocean.sandInk)
                                Text("the pull").surf(11, .semibold).foregroundStyle(Ocean.sandDim)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(24).frame(maxWidth: .infinity, alignment: .leading).sandCard()

                Text("Counted on your phone from the waves you rode. Nothing leaves it.")
                    .surf(12, .semibold, lh: 17).foregroundStyle(Ocean.sandDim)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.top, 4)
            }
            .padding(24)
            .padding(.top, 12)
        }
    }

    private func stat(_ n: Int, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(n)").surf(28, .heavy).monospacedDigit().foregroundStyle(Ocean.sandInk)
            Text(n == 1 ? label.replacingOccurrences(of: "waves", with: "wave") : label)
                .surf(12, .semibold).foregroundStyle(Ocean.sandDim)
        }
        .accessibilityElement(children: .combine)
    }

    private func hourLabel(_ h: Int) -> String {
        Calendar.current.date(bySettingHour: h, minute: 0, second: 0, of: Date()).map(time) ?? "\(h):00"
    }
}

// MARK: - The month

/// This month on the sand: a small wave under each day for each wave you rode (three at most),
/// green when you surfed it, faint when you gave in. Today is ringed, days to come are pale.
/// A blank day is never a mark of shame.
private struct MonthMarks: View {
    let entries: [WaveEntry]

    var body: some View {
        let cal = Calendar.current
        let now = Date()
        let first = cal.date(from: cal.dateComponents([.year, .month], from: now))!
        let days = cal.range(of: .day, in: .month, for: first)!.count
        let lead = (cal.component(.weekday, from: first) - cal.firstWeekday + 7) % 7
        let byDay = Dictionary(grouping: entries.filter { cal.isDate(date($0.timestamp), equalTo: now, toGranularity: .month) }) {
            cal.component(.day, from: date($0.timestamp))
        }
        let total = byDay.values.reduce(0) { $0 + $1.count }
        let today = cal.component(.day, from: now)
        let letters = (0..<7).map { ["S", "M", "T", "W", "T", "F", "S"][(cal.firstWeekday - 1 + $0) % 7] }

        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 16) {
                sectionLabel(monthNameFmt.string(from: first))
                Spacer(minLength: 0)
                Text("\(total) \(total == 1 ? "wave" : "waves") this month").surf(12, .medium).foregroundStyle(Ocean.sandDim)
            }
            HStack(spacing: 4) {
                ForEach(Array(letters.enumerated()), id: \.offset) { _, d in
                    Text(d).surf(12, .medium).foregroundStyle(Ocean.sandDim).frame(maxWidth: .infinity)
                }
            }
            .padding(.top, 16)
            .accessibilityHidden(true)
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 4), count: 7), spacing: 4) {
                ForEach(0..<(lead + days), id: \.self) { i in
                    let day = i - lead + 1
                    if day < 1 { Color.clear.frame(height: 44) } else { cell(day, byDay[day] ?? [], today: today) }
                }
            }
            .padding(.top, 8)
        }
    }

    private func cell(_ day: Int, _ list: [WaveEntry], today: Int) -> some View {
        let surfed = min(3, list.filter { $0.outcome == .surfed }.count)
        let gaveIn = min(3 - surfed, list.count - list.filter { $0.outcome == .surfed }.count)
        return VStack(spacing: 4) {
            Text("\(day)").surf(12, .medium).monospacedDigit()
                .foregroundStyle(day > today ? Ocean.sandInk.opacity(0.35) : day == today ? Ocean.sandInk : Ocean.sandDim)
            Canvas { ctx, size in
                let n = surfed + gaveIn
                let start = (size.width - Double(n * 10 - 2)) / 2
                for j in 0..<n {
                    let x = start + Double(j * 10)
                    var arc = Path()
                    arc.move(to: CGPoint(x: x, y: 8.5))
                    arc.addQuadCurve(to: CGPoint(x: x + 8, y: 8.5), control: CGPoint(x: x + 4, y: -2.5))
                    ctx.stroke(arc, with: .color(j < surfed ? Ocean.sandAccent : Color.rgba(36, 23, 4, 0.4)),
                               style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
                }
            }
            .frame(width: 32, height: 10)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 44)
        .overlay {
            if day == today { RoundedRectangle(cornerRadius: 12).strokeBorder(Ocean.sandInk, lineWidth: 1.5) }
        }
        .accessibilityElement()
        .accessibilityLabel(list.isEmpty ? "Day \(day), calm" : "Day \(day), \(list.count) \(list.count == 1 ? "wave" : "waves"), \(list.filter { $0.outcome == .surfed }.count) surfed")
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
                        Text("“\(n.text)”").surf(22, .medium, lh: 28).foregroundStyle(Ocean.sandInk)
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

/// The sand the journal is written on, one even colour, its top a slow wave of seabed
/// over the dark water (the scene's own sand line hides under it).
/// Where the sea's sand line sits under the top of the page's sand: the middle of SandSheet's wavy edge.
private let sandEdge = 16.0

/// The page's sand follows the sea's sand line while the depth moves: it rises from the bottom
/// when you dive in from the surface, and glides from the Reef's sand when you come from there.
private struct SandRides: ViewModifier {
    let sea: Sea
    let water: Double
    let full: Double

    func body(content: Content) -> some View {
        // Never paused: a paused clock would show the sand at rest for a frame when you come back.
        TimelineView(.animation) { tl in
            content.offset(y: water > 0 ? DiveScene.sandTop(sea.depth.at(tl.date.ms), full) - sandEdge - water : 0)
        }
    }
}

private struct SandSheet: View {
    var body: some View {
        Canvas { ctx, size in
            let sx = size.width / 390
            var p = Path()
            p.move(to: CGPoint(x: 0, y: 22))
            p.addCurve(to: CGPoint(x: 200 * sx, y: 20), control1: CGPoint(x: 70 * sx, y: 10), control2: CGPoint(x: 130 * sx, y: 30))
            p.addCurve(to: CGPoint(x: size.width, y: 18), control1: CGPoint(x: 270 * sx, y: 10), control2: CGPoint(x: 330 * sx, y: 8))
            p.addLine(to: CGPoint(x: size.width, y: size.height))
            p.addLine(to: CGPoint(x: 0, y: size.height))
            p.closeSubpath()
            ctx.fill(p, with: .color(Color(hex: 0xe8c878)))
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

func sectionLabel(_ t: String) -> some View {
    Text(t).surf(12, .heavy).tracking(1).textCase(.uppercase).foregroundStyle(Ocean.sandDim)
        .accessibilityAddTraits(.isHeader)
}

extension View {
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

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
