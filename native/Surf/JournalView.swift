import SwiftUI

// The journal lives on the seabed, under the reef your waves grew. The sea sinks
// to the sand: your why sits in the water above the reef, and the page continues
// on the sand: values first, then your hardest hour, the month, your notes to your
// future self, and this week's waves. Every wave, month by month, and the export
// are one tap further, in All your waves.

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

private let sinceFmt = formatter("d MMMM")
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
    @State private var sandIn = false
    @State private var onSand = false // the sand has scrolled up under the status bar
    @State private var showAll = false
    @State private var showPatterns = false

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
        .onAppear {
            sea.depth.to(journalDepth, 1400, Easing.inOutCubic)
            // The sand rises into place as the sea reaches the bottom.
            withAnimation(reduceMotion ? .easeOut(duration: 0.3).delay(0.8)
                                       : .timingCurve(0.23, 1, 0.32, 1, duration: 0.6).delay(0.8)) { sandIn = true }
        }
    }

    private var journal: some View {
        GeometryReader { geo in
            // The page runs from the top of the screen: the water and the reef are its top,
            // drawn by a copy of the sea at the same depth, and scroll away with it like a page.
            let safeTop = geo.safeAreaInsets.top
            let full = geo.size.height + safeTop + geo.safeAreaInsets.bottom
            let water = DiveScene.sandTop(journalDepth, full)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    header.padding(.top, safeTop).frame(minHeight: water, alignment: .top)
                    sand
                        .opacity(sandIn ? 1 : 0)
                        .offset(y: sandIn || reduceMotion ? 0 : 120)
                        .onGeometryChange(for: Bool.self) { $0.frame(in: .global).minY + 48 < safeTop + 64 } action: { v in
                            withAnimation(Motion.out) { onSand = v }
                        }
                }
                .background(alignment: .top) {
                    ZStack {
                        Ocean.bg
                        DiveScene(sea: sea, reef: Reef.placed(store.s, Reef.collect(store.s)), motion: reduceMotion ? 0.15 : 1)
                    }
                    .frame(height: full)
                    .frame(height: water + 120, alignment: .top)
                    .clipped()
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
                PatternsCard(entries: entries, deep: store.s.isSupporter) {
                    if store.s.isSupporter { showPatterns = true } else { onDeep() }
                }
                SeabedMonth(entries: entries)
            }
            NotesCard(store: store)
            if !entries.isEmpty { week }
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

    // MARK: This week, then everything

    /// The last 7 days only (six waves at most), so the journal stays short; the rest is one tap away.
    private var week: some View {
        let shown = Array(thisWeek(entries).prefix(6))
        let planted = plantedPieces(store.s)
        let since = entries.map(\.timestamp).min().map { sinceFmt.string(from: date($0)) } ?? ""
        return VStack(alignment: .leading, spacing: 8) {
            sectionLabel("This week")
            if shown.isEmpty {
                Text("No waves this week.").surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
            }
            ForEach(grouped(shown, [.year, .month, .day], dayLabel), id: \.key) { g in
                Text(g.label).surf(12, .medium).foregroundStyle(Ocean.sandDim).padding(.top, 8)
                WaveList(store: store, entries: g.items, planted: planted)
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
            .padding(.top, 16)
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

// MARK: - Patterns

private struct PatternsCard: View {
    let entries: [WaveEntry]
    let deep: Bool
    let onOpen: () -> Void // Deep's full patterns, or the paywall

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
            Button(action: onOpen) {
                HStack(spacing: 8) {
                    Text("See all your patterns").surf(15, .heavy).foregroundStyle(Ocean.sandAccentInk)
                    if !deep { DeepTag() }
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
