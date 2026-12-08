import SwiftUI

// The journal: a shallow dive through your history over the living sea. The big
// numbers first, then the month of swells, then every wave grouped by day. Tap a
// wave to open it and leave a note after the fact.

private let journalDepth = 0.42

private func formatter(_ f: String) -> DateFormatter {
    let d = DateFormatter()
    d.locale = Locale(identifier: "en_US")
    d.dateFormat = f
    return d
}
private let timeFmt = formatter("h:mm a")
private let dayFmt = formatter("EEE, MMM d")
private let monthFmt = formatter("MMMM yyyy")

private func date(_ ms: Double) -> Date { Date(timeIntervalSince1970: ms / 1000) }

private func dayLabel(_ ms: Double) -> String {
    let cal = Calendar.current
    let diff = cal.dateComponents([.day], from: cal.startOfDay(for: date(ms)), to: cal.startOfDay(for: Date())).day ?? 0
    if diff == 0 { return "Today" }
    if diff == 1 { return "Yesterday" }
    return dayFmt.string(from: date(ms))
}

/// JS-style number: 2 not 2.0, 1.5 stays 1.5.
private func num(_ v: Double) -> String {
    v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
}

struct JournalView: View {
    let store: Store
    let sea: Sea
    let onClose: () -> Void

    @State private var filter: UrgeType?
    @State private var openId: String?
    @State private var draft = ""

    private var entries: [WaveEntry] { store.s.entries }
    private var filtered: [WaveEntry] { filter.map { f in entries.filter { $0.urgeType == f } } ?? entries }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Your waves").surf(36, .heavy).tracking(-0.5).foregroundStyle(Ocean.text).seaShadow()
                    #if DEBUG
                    HStack(spacing: 16) {
                        Button("seed") { store.seedDemo() }
                        Button("clear") { store.clear() }
                    }
                    .font(.system(size: 12, weight: .bold)).foregroundStyle(Ocean.urge).padding(.top, 10)
                    #endif
                    if entries.isEmpty {
                        Text("No waves yet. The first one you ride shows up here.")
                            .surf(18, lh: 26).foregroundStyle(Color(hex: 0xcfe3ee)).seaShadow().padding(.top, 28)
                    } else {
                        content
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 64)
                .padding(.bottom, 48)
            }
            CloseOrb(action: onClose).padding(.trailing, 24).padding(.top, 12)
        }
        .onAppear { sea.depth.to(journalDepth, 1400, Easing.inOutCubic) }
        .onChange(of: draft) { _, v in if let id = openId { store.setEntryNote(id: id, note: v) } }
    }

    @ViewBuilder private var content: some View {
        let list = filtered
        let total = list.count
        let surfed = list.filter { $0.outcome == .surfed }.count
        let avgDrop = total == 0 ? 0 : (Double(list.reduce(0) { $0 + $1.intensityBefore - $1.intensityAfter }) / Double(total) * 10).rounded() / 10
        HStack(alignment: .top, spacing: 12) {
            hero("\(total)", total == 1 ? "wave" : "waves")
            hero("\(total == 0 ? 0 : Int((Double(surfed) / Double(total) * 100).rounded()))%", "surfed")
            hero(avgDrop > 0 ? "−\(num(avgDrop))" : num(avgDrop), "avg. intensity")
        }
        .padding(.top, 24)

        // Filter chips, only when there is something to filter.
        let present = UrgeType.allCases.filter { u in entries.contains { $0.urgeType == u } }
        if present.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    chip("All", on: filter == nil) { pick(nil) }
                    ForEach(present) { u in chip(u.label, on: filter == u) { pick(u) } }
                }
                .padding(.horizontal, 24)
            }
            .padding(.horizontal, -24)
            .padding(.top, 24)
        }

        SwellHeatmap(entries: list).padding(.top, 18)

        // Every wave, day by day.
        ForEach(groups(list), id: \.key) { g in
            VStack(alignment: .leading, spacing: 10) {
                Text(g.label).surf(13, .heavy).tracking(0.6).textCase(.uppercase).foregroundStyle(Ocean.label).seaShadow()
                VStack(spacing: 0) {
                    ForEach(Array(g.items.enumerated()), id: \.element.id) { i, e in
                        row(e, divider: i > 0)
                    }
                }
                .glassCard()
            }
            .padding(.top, 26)
        }
    }

    private struct DayGroup { let key: String, label: String; var items: [WaveEntry] }

    private func groups(_ list: [WaveEntry]) -> [DayGroup] {
        var out: [DayGroup] = []
        let cal = Calendar.current
        for e in list {
            let c = cal.dateComponents([.year, .month, .day], from: date(e.timestamp))
            let key = "\(c.year!)-\(c.month!)-\(c.day!)"
            if out.last?.key == key { out[out.count - 1].items.append(e) } else { out.append(DayGroup(key: key, label: dayLabel(e.timestamp), items: [e])) }
        }
        return out
    }

    private func pick(_ f: UrgeType?) {
        Haptic.selection()
        filter = f
        openId = nil
    }

    private func hero(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            // One line always: "100%" or a 3-digit count shrinks instead of wrapping.
            // The hidden digit keeps the row height when the value shrinks, so labels line up.
            ZStack(alignment: .leading) {
                Text("0").surf(40, .heavy).hidden()
                Text(value).surf(40, .heavy).tracking(-1).monospacedDigit().lineLimit(1).minimumScaleFactor(0.4)
                    .foregroundStyle(Ocean.text)
            }
            Text(label).surf(13, .bold).foregroundStyle(Ocean.label)
        }
        .seaShadow()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func chip(_ label: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label).surf(14, .bold).foregroundStyle(on ? Ocean.crest : Ocean.textDim)
                .padding(.horizontal, 14).frame(height: 36)
                .background(Capsule().fill(on ? Color.rgba(90, 209, 230, 0.18) : Ocean.glass))
                .overlay(Capsule().strokeBorder(on ? Ocean.crest : Ocean.glassLine, lineWidth: 1))
        }
        .buttonStyle(Bare())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder private func row(_ e: WaveEntry, divider: Bool) -> some View {
        let open = openId == e.id
        let dropped = e.intensityBefore - e.intensityAfter
        VStack(spacing: 0) {
            if divider { Ocean.divider.frame(height: 1) }
            Button {
                Haptic.selection()
                if open { openId = nil } else { draft = e.note ?? ""; openId = e.id }
            } label: {
                HStack(spacing: 14) {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(e.outcome == .surfed ? Ocean.crest : Color.rgba(143, 176, 198, 0.35))
                        .frame(width: 5, height: 38)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(e.urgeType.label).surf(17, .bold).foregroundStyle(Ocean.text)
                        Text(timeFmt.string(from: date(e.timestamp))).surf(13, .semibold).foregroundStyle(Ocean.textFaint)
                    }
                    Spacer()
                    Text("\(e.intensityBefore) → \(e.intensityAfter)\(dropped > 0 ? "  (−\(dropped))" : "")")
                        .surf(15, .bold).monospacedDigit().foregroundStyle(Ocean.textDim)
                }
                .padding(.vertical, 15).padding(.horizontal, 16)
            }
            .buttonStyle(Bare())
            .accessibilityHint(open ? "Closes the details" : "Opens the details and a note")

            if open {
                VStack(spacing: 12) {
                    HStack(alignment: .top, spacing: 10) {
                        detail("Rode", "\(e.secondsRode)s")
                        detail("Came in at", "\(e.intensityBefore)")
                        detail("Left at", "\(e.intensityAfter)")
                        detail("Outcome", e.outcome == .surfed ? "Surfed" : "Wiped",
                               tint: e.outcome == .surfed ? Ocean.crest : Ocean.textDim)
                    }
                    TextField("", text: $draft,
                              prompt: Text("Leave yourself a note about this one…").foregroundStyle(Ocean.textFaint),
                              axis: .vertical)
                        .surf(15, lh: 21).foregroundStyle(Ocean.text).tint(Ocean.crest)
                        .lineLimit(2...8)
                        .padding(12)
                        .frame(minHeight: 64, alignment: .topLeading)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.rgba(6, 22, 32, 0.5)))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Ocean.glassLine, lineWidth: 1))
                }
                .padding(.horizontal, 16).padding(.bottom, 16)
            }
        }
    }

    private func detail(_ label: String, _ value: String, tint: Color = Ocean.text) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(label).surf(11, .bold).tracking(0.4).textCase(.uppercase).foregroundStyle(Ocean.textFaint)
            Text(value).surf(16, .bold).foregroundStyle(tint)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// A month calendar where each day is your sea that day: teal for waves you surfed
/// (brighter the more you rode), soft grey for a day you gave in but showed up,
/// calm empty water otherwise. A blank day is never a red mark of shame.
struct SwellHeatmap: View {
    let entries: [WaveEntry]
    @State private var offset = 0 // months back from the current one

    var body: some View {
        let cal = Calendar.current
        let now = Date()
        let first = cal.date(byAdding: .month, value: offset, to: cal.date(from: cal.dateComponents([.year, .month], from: now))!)!
        let days = cal.range(of: .day, in: .month, for: first)!.count
        let lead = cal.component(.weekday, from: first) - 1 // Sunday first, as in 1.0
        let ym = cal.dateComponents([.year, .month], from: first)
        let byDay = Dictionary(grouping: entries.filter {
            let c = cal.dateComponents([.year, .month], from: date($0.timestamp))
            return c.year == ym.year && c.month == ym.month
        }) { cal.component(.day, from: date($0.timestamp)) }
        let today = offset == 0 ? cal.component(.day, from: now) : -1

        VStack(spacing: 0) {
            HStack {
                arrow("chevron.left", "Previous month", enabled: true) { step(-1) }
                Spacer()
                Text(monthFmt.string(from: first)).surf(17, .heavy).tracking(-0.3).foregroundStyle(Ocean.text)
                Spacer()
                arrow("chevron.right", "Next month", enabled: offset < 0) { step(1) }
            }
            .padding(.bottom, 14)

            HStack(spacing: 0) {
                ForEach(Array(["S", "M", "T", "W", "T", "F", "S"].enumerated()), id: \.offset) { _, d in
                    Text(d).surf(12, .bold).foregroundStyle(Ocean.textFaint).frame(maxWidth: .infinity)
                }
            }
            .padding(.bottom, 6)
            .accessibilityHidden(true)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 7), spacing: 0) {
                ForEach(0..<(lead + days), id: \.self) { i in
                    let day = i - lead + 1
                    if day < 1 {
                        Color.clear.aspectRatio(1, contentMode: .fit)
                    } else {
                        tile(day, byDay[day] ?? [], today: day == today)
                    }
                }
            }

            HStack(spacing: 16) {
                legend(Color.rgba(90, 209, 230, 0.85), "surfed")
                legend(Color.rgba(143, 176, 198, 0.22), "gave in")
                legend(.clear, "calm", bordered: true)
            }
            .padding(.top, 14)
            .accessibilityHidden(true)
        }
        .padding(16)
        .glassCard()
    }

    private func step(_ delta: Int) {
        Haptic.selection()
        offset = min(0, offset + delta)
    }

    private func arrow(_ icon: String, _ label: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon).font(.system(size: 16, weight: .bold))
                .foregroundStyle(enabled ? Ocean.textDim : Ocean.textFaint)
                .padding(10)
        }
        .buttonStyle(Bare())
        .padding(-10)
        .disabled(!enabled)
        .accessibilityLabel(label)
    }

    private func tile(_ day: Int, _ list: [WaveEntry], today: Bool) -> some View {
        let surfed = list.filter { $0.outcome == .surfed }.count
        let fill: Color = list.isEmpty ? .clear
            : surfed > 0 ? Color.rgba(90, 209, 230, min(1, 0.4 + Double(surfed) * 0.25))
            : Color.rgba(143, 176, 198, 0.22)
        let text: Color = list.isEmpty ? Ocean.textFaint : surfed > 0 ? Ocean.bgDeep : Ocean.textDim
        return RoundedRectangle(cornerRadius: 8)
            .fill(fill)
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(today ? Ocean.crest : list.isEmpty ? Ocean.surface : .clear,
                                                                    lineWidth: today ? 2 : 1))
            .overlay(Text("\(day)").font(.system(size: 12, weight: .bold)).monospacedDigit().foregroundStyle(text))
            .aspectRatio(1, contentMode: .fit)
            .padding(3)
            .accessibilityElement()
            .accessibilityLabel(list.isEmpty ? "Day \(day), calm" : "Day \(day), \(list.count) \(list.count == 1 ? "wave" : "waves"), \(surfed) surfed")
    }

    private func legend(_ color: Color, _ label: String, bordered: Bool = false) -> some View {
        HStack(spacing: 6) {
            RoundedRectangle(cornerRadius: 4).fill(color)
                .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(bordered ? Ocean.surfaceLine : .clear, lineWidth: 1))
                .frame(width: 12, height: 12)
            Text(label).surf(12, .semibold).foregroundStyle(Ocean.textFaint)
        }
    }
}
