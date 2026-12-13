import SwiftUI

// The Reef tab: your placed pieces on the seabed (drawn by the sea itself), your
// collection, and days at sea. Every piece is earned; Reef.swift says how.

/// The Reef rests on the Journal's sand (Seabed), so switching between them doesn't move the sea:
/// no lower than the line that keeps the front row clear of the hint and the pieces card (short
/// screens: an iPhone SE, or Surf in an iPad's iPhone window), no higher than the title and its
/// button need. Before the Journal has been measured on this screen, 0.965.
private func reefDepth(_ screen: CGSize) -> Double {
    let h = screen.height
    guard h > 0 else { return 0.965 }
    let floor = Seabed.depth(sandAt: Seabed.reefLowest(screen), h)
    let ceiling = Seabed.depth(sandAt: h * 0.3, h)
    let r = min(0.99, max(floor, min(ceiling, Seabed.journal(h) ?? 0.965)))
    return r
}

/// A piece's drawing; a locked one is a black silhouette with a pale contour.
struct PieceImage: View {
    let piece: Piece
    var locked = false
    let size: CGFloat

    var body: some View {
        Group {
            if locked {
                Image(piece.image).renderingMode(.template).resizable().scaledToFit()
                    .foregroundStyle(Color(hex: 0x0b0f12))
                    .shadow(color: Color(hex: 0xfff6dc).opacity(0.9), radius: 0.5)
                    .shadow(color: Color(hex: 0xfff6dc).opacity(0.5), radius: 1.2)
            } else {
                Image(piece.image).resizable().scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct TierChip: View {
    let tier: Tier
    var suffix = ""
    var body: some View {
        let ink: Color = switch tier {
        case .common: Ocean.sandDim
        case .rare: Ocean.sandAccentInk
        case .legendary: Color(hex: 0x6a2f90)
        case .mythic: Color(hex: 0x7a4a0a)
        }
        Text(tier.label + suffix).surf(12, .heavy).tracking(1).textCase(.uppercase).foregroundStyle(ink)
            .padding(.vertical, 4).padding(.horizontal, 12)
            .background(Capsule().fill(ink.opacity(0.12)))
    }
}

private enum ReefPage { case pieces, days }

private struct SlotPick: Identifiable { let id: Int }

struct ReefView: View {
    let store: Store
    let sea: Sea
    let onGuard: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false   // the words and the card
    @State private var settled = false // the slots, which stand on the sand once it has stopped
    @State private var page: ReefPage?
    @State private var slot: SlotPick?
    @State private var screen = CGSize.zero // the whole screen, safe areas included
    @State private var here = false

    var body: some View {
        let c = Reef.collect(store.s)
        let placed = Reef.placed(store.s, c)
        ZStack {
            slots(placed).opacity(settled ? 1 : 0)
            // Everything waits for the sea to reach the seabed (13 Dec): the words, the hint and the card.
            VStack(alignment: .leading, spacing: 0) {
                header(c)
                Spacer()
                Text("Tap a piece to change it").surf(12, .medium).foregroundStyle(Ocean.sandDim)
                    .frame(maxWidth: .infinity).padding(.bottom, 16)
                piecesCard(c)
            }
            .opacity(shown ? 1 : 0)
            .padding(.horizontal, 16)
            .padding(.top, 24)
            .padding(.bottom, 16)
            if let page {
                Group {
                    switch page {
                    case .pieces: PiecesView(store: store, onGuard: onGuard, onBack: { back() })
                    case .days: DaysAtSeaView(collection: c, onBack: { back() })
                    }
                }
                .transition(reduceMotion ? .opacity : .move(edge: .trailing))
                .zIndex(1)
            }
        }
        .sheet(item: $slot) { s in
            SlotSheet(store: store, index: s.id).presentationDetents([.medium, .large])
        }
        .onChange(of: screen) { if here { sea.depth.to(reefDepth(screen), 650, Easing.inOutCubic) } }
        .onDisappear {
            here = false
            shown = false // so they wait again next time
            settled = false
        }
        .onAppear {
            here = true
            let a = SeabedArrival(from: sea.depth.value, reduceMotion: reduceMotion)
            sea.depth.to(reefDepth(screen), a.ms, Easing.inOutCubic)
            withAnimation(.easeOut(duration: 0.5).delay(a.words)) { shown = true }
            withAnimation(.easeOut(duration: 0.4).delay(a.settled)) { settled = true }
        }
    }

    private func open(_ p: ReefPage) {
        Haptic.selection()
        withAnimation(Motion.drawer) { page = p }
    }

    private func back() { withAnimation(Motion.drawer) { page = nil } }

    // MARK: The seabed's slots (the pieces themselves are drawn by the sea)

    private func slots(_ placed: [String]) -> some View {
        GeometryReader { geo in
            let spots = DiveScene.reefSpots(w: geo.size.width, top: DiveScene.sandTop(reefDepth(geo.size), geo.size.height))
            ForEach(spots.indices, id: \.self) { i in
                let s = spots[i]
                if i < placed.count {
                    let empty = placed[i].isEmpty
                    Button {
                        Haptic.selection()
                        slot = SlotPick(id: i)
                    } label: {
                        if empty {
                            ZStack {
                                Ellipse().strokeBorder(Ocean.sandInk.opacity(0.4), style: StrokeStyle(lineWidth: 1.5, dash: [5, 5]))
                                    .frame(width: 34 * s.k, height: 8 * s.k).offset(y: 18 * s.k)
                                Image(systemName: "plus").font(.system(size: 17, weight: .bold)).foregroundStyle(Ocean.sandInk)
                                    .frame(width: 44, height: 44)
                                    .background(Circle().fill(Color.rgba(255, 248, 228, 0.7)))
                                    .overlay(Circle().strokeBorder(Ocean.sandLine, lineWidth: 1))
                            }
                            .frame(width: 44 * s.k, height: 48 * s.k)
                        } else {
                            Color.clear.frame(width: 40 * s.k, height: 44 * s.k).contentShape(Rectangle())
                        }
                    }
                    .buttonStyle(Pressable())
                    .accessibilityLabel(empty ? "Empty spot: place a piece" : (Reef.piece(placed[i])?.name ?? "") + ", change it")
                    .position(x: s.x, y: s.base - 20 * s.k)
                } else {
                    HStack(spacing: 4) {
                        Image(systemName: "lock.fill").font(.system(size: 10, weight: .bold))
                        Text("\(Reef.slotDays[i]) days").surf(12, .medium).monospacedDigit()
                    }
                    .foregroundStyle(Ocean.sandDim)
                    .padding(.vertical, 4).padding(.horizontal, 8)
                    .background(Capsule().fill(Ocean.sandLine))
                    .accessibilityLabel("A spot that opens at \(Reef.slotDays[i]) days at sea")
                    .position(x: s.x, y: s.base - 8)
                }
            }
        }
        .ignoresSafeArea()
        // The whole screen, as the sea is drawn on it. (A geometry change on this view also reported
        // the screen without its safe areas during tab switches, so the sea rested 70 pt off on an SE.)
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { screen = geo.size }
                    .onChange(of: geo.size) { _, s in screen = s }
            }
            .ignoresSafeArea()
        }
    }

    // MARK: Header and the pieces card

    private func header(_ c: ReefCollection) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your reef").surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Ocean.text).seaShadow()
            Button { open(.days) } label: {
                HStack(spacing: 8) {
                    Group {
                        if c.days == 0 {
                            Text("Ride your first wave to start")
                        } else {
                            Text("\(c.days) \(c.days == 1 ? "day" : "days") at sea").fontWeight(.heavy)
                            + Text(Reef.next(after: c.days).map { " · \($0)" } ?? "")
                        }
                    }
                    .surf(15, .medium).monospacedDigit()
                    Image(systemName: "chevron.right").font(.system(size: 12, weight: .bold)).foregroundStyle(Color(hex: 0xcfe3ee))
                }
                .foregroundStyle(Ocean.text)
                .padding(.vertical, 8).padding(.horizontal, 12)
                .background(Capsule().fill(Color.rgba(6, 22, 32, 0.45)))
                .overlay(Capsule().strokeBorder(Color.rgba(234, 244, 251, 0.14), lineWidth: 1))
            }
            .buttonStyle(Pressable())
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func piecesCard(_ c: ReefCollection) -> some View {
        let order = Dictionary(uniqueKeysWithValues: store.s.entries.map { ($0.id, $0.timestamp) })
        let newest = c.counts.keys.compactMap(Reef.piece)
            .sorted { order[c.lastWave[$0.id] ?? "", default: 0] > order[c.lastWave[$1.id] ?? "", default: 0] }
        let next = Reef.catalogue.filter { $0.ready && $0.tier != .common && !c.has($0.id) }
        let row = Array(newest.prefix(4)).map { ($0, false) } + Array(next.prefix(6 - min(4, newest.count))).map { ($0, true) }
        return Button { open(.pieces) } label: {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    (Text("Your pieces").fontWeight(.heavy)
                     + Text(" · \(c.owned) of \(Reef.catalogue.count)").foregroundStyle(Ocean.sandDim))
                        .surf(15, .medium).monospacedDigit().foregroundStyle(Ocean.sandInk)
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Ocean.sandDim)
                }
                HStack(spacing: 8) {
                    ForEach(row, id: \.0.id) { p, locked in
                        PieceImage(piece: p, locked: locked, size: 32)
                            .frame(width: 44, height: 44)
                            .background(RoundedRectangle(cornerRadius: 12).fill(Color.rgba(255, 248, 228, 0.6)))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Ocean.sandLine, lineWidth: 1))
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sandCard()
        }
        .buttonStyle(Pressable())
        .accessibilityLabel("Your pieces, \(c.owned) of \(Reef.catalogue.count)")
    }
}

// MARK: - Your pieces

private struct PiecesView: View {
    let store: Store
    let onGuard: () -> Void
    let onBack: () -> Void
    @State private var shown: Piece?

    var body: some View {
        let c = Reef.collect(store.s)
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                BackOrb(dark: false, action: onBack)
                Text("Your pieces").surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Ocean.sandInk).padding(.top, 24)
                (Text("\(c.owned) of \(Reef.catalogue.count). ").fontWeight(.heavy).foregroundStyle(Ocean.sandInk)
                 + Text("Every wave brings one, and none can be bought. The black ones show what’s still out there and how to get it."))
                    .surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandDim).padding(.top, 8)
                ForEach(Tier.allCases, id: \.self) { tier in
                    let list = Reef.catalogue.filter { $0.tier == tier }
                    HStack(alignment: .firstTextBaseline) {
                        sectionLabel(tier.label)
                        Spacer()
                        Text("\(list.filter { c.has($0.id) }.count) of \(list.count)").surf(12, .medium).monospacedDigit()
                            .foregroundStyle(Ocean.sandDim)
                    }
                    .padding(.top, 24)
                    Text(tier.blurb).surf(12, .medium).foregroundStyle(Ocean.sandDim).padding(.top, 4).padding(.bottom, 12)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(list) { p in tile(p, c) }
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 48)
        }
        .background(Color(hex: 0xe8c878).ignoresSafeArea())
        .statusBarHidden() // no white clock on the sand, as in the journal
        .sheet(item: $shown) { p in
            PieceSheet(piece: p, collection: c, entries: store.s.entries) {
                shown = nil
                onGuard()
            }
            .presentationDetents([.medium])
        }
    }

    private func tile(_ p: Piece, _ c: ReefCollection) -> some View {
        let have = c.has(p.id)
        let count = c.counts[p.id, default: 0]
        let meta = have ? (p.tier == .common || count > 1 ? "×\(count)" : p.how) : howWithProgress(p, c)
        return Button {
            Haptic.selection()
            shown = p
        } label: {
            VStack(spacing: 4) {
                PieceImage(piece: p, locked: !have, size: 56)
                Text(p.name).surf(15, .heavy).foregroundStyle(Ocean.sandInk).lineLimit(1).minimumScaleFactor(0.75).padding(.top, 4)
                Text(meta).surf(12, .medium).monospacedDigit().foregroundStyle(Ocean.sandDim).multilineTextAlignment(.center)
                    .lineLimit(3).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.top, 16).padding(.horizontal, 8).padding(.bottom, 12)
            .frame(maxWidth: .infinity, minHeight: 150)
            .background(RoundedRectangle(cornerRadius: 20).fill(have ? Ocean.sandCard : Ocean.sandInk.opacity(0.06)))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Ocean.sandLine, style: StrokeStyle(lineWidth: 1, dash: have ? [] : [4, 3])))
        }
        .buttonStyle(Pressable())
        .accessibilityLabel("\(p.name), \(have ? "yours" : "locked"), \(meta)")
    }
}

func howWithProgress(_ p: Piece, _ c: ReefCollection) -> String {
    guard let pr = c.progress[p.id], pr.have > 0, pr.have < pr.need else { return p.how }
    return "\(p.how) · \(pr.have) of \(pr.need)"
}

/// One piece up close: how you got it, or how to get it.
private struct PieceSheet: View {
    let piece: Piece
    let collection: ReefCollection
    let entries: [WaveEntry]
    let onGuard: () -> Void
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let have = collection.has(piece.id)
        VStack(spacing: 0) {
            PieceImage(piece: piece, locked: !have, size: 128)
                .padding(.top, 32)
            Text(piece.name).surf(22, .heavy).foregroundStyle(Ocean.sandInk).padding(.top, 16)
            TierChip(tier: piece.tier, suffix: have ? "" : " · not yet").padding(.top, 8)
            VStack(alignment: .leading, spacing: 8) {
                sectionLabel(have ? "How you got it" : "How to get it")
                Text(have ? earnedLine : howWithProgress(piece, collection)).surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandInk)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .sandCard()
            .padding(.top, 24)
            Spacer()
            if !have && piece.id == "turtle" || !have && piece.id == "lighthouse" {
                CTA(title: "Set up the Guard", color: Ocean.sandAccent, radius: 16, height: 16, size: 15, action: onGuard)
            }
            Button("Close") { dismiss() }.surf(15, .medium).foregroundStyle(Ocean.sandDim).padding(12)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 16)
        .presentationBackground(Color(hex: 0xf1dca6))
    }

    private var earnedLine: String {
        let n = collection.counts[piece.id, default: 1]
        var line = piece.because
        if let id = collection.firstWave[piece.id], let e = entries.first(where: { $0.id == id }) {
            let d = Date(timeIntervalSince1970: e.timestamp / 1000).formatted(.dateTime.day().month(.wide))
            line += " First on \(d)."
        }
        if n > 1 { line += " You have \(n)." }
        return line
    }
}

/// Choose what stands in one spot of your reef.
private struct SlotSheet: View {
    let store: Store
    let index: Int
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let c = Reef.collect(store.s)
        let placed = Reef.placed(store.s, c)
        let current = placed.indices.contains(index) ? Reef.piece(placed[index]) : nil
        let mine = Reef.catalogue.filter { c.has($0.id) }.sorted { $0.tier > $1.tier }
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                if let current {
                    HStack(spacing: 16) {
                        PieceImage(piece: current, size: 72)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(current.name).surf(22, .heavy).foregroundStyle(Ocean.sandInk)
                            Text(current.because).surf(15, .medium, lh: 22).foregroundStyle(Ocean.sandDim)
                        }
                    }
                    Button {
                        store.place("", at: index)
                        dismiss()
                    } label: {
                        Text("Leave this spot empty").surf(15, .medium).foregroundStyle(Ocean.sandAccentInk).padding(.vertical, 12)
                    }
                    .buttonStyle(Bare())
                }
                sectionLabel(current == nil ? "Place a piece here" : "Or put another piece here").padding(.top, 16).padding(.bottom, 12)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                    ForEach(mine) { p in
                        Button {
                            Haptic.selection()
                            store.place(p.id, at: index)
                            dismiss()
                        } label: {
                            VStack(spacing: 4) {
                                PieceImage(piece: p, size: 44)
                                Text(p.name).surf(12, .medium).foregroundStyle(Ocean.sandInk).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity)
                            .background(RoundedRectangle(cornerRadius: 16).fill(placed.contains(p.id) ? Ocean.sandAccent.opacity(0.12) : Ocean.sandCard))
                        }
                        .buttonStyle(Pressable())
                        .accessibilityLabel(p.name + (placed.contains(p.id) ? ", already on your reef" : ""))
                    }
                }
            }
            .padding(24)
        }
        .presentationBackground(Color(hex: 0xf1dca6))
    }
}

// MARK: - Days at sea

private struct DaysAtSeaView: View {
    let collection: ReefCollection
    let onBack: () -> Void

    var body: some View {
        let days = collection.days
        let reached = Reef.milestones.filter { $0.day <= days }
        let ahead = Reef.milestones.filter { $0.day > days }
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                BackOrb(dark: true, action: onBack)
                Text("Days at sea").surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Ocean.text).padding(.top, 24)
                Text("Every day you ride counts, whatever happened on the wave. It only goes up: miss a week and nothing is lost.")
                    .surf(15, .medium, lh: 22).foregroundStyle(Color(hex: 0xcfe3ee)).padding(.top, 8).padding(.bottom, 24)
                ForEach(reached, id: \.day) { row($0, done: true) }
                you(days)
                ForEach(ahead, id: \.day) { row($0, done: false, toGo: $0.day - days) }
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 48)
        }
        .background(LinearGradient(colors: [Color(hex: 0x0e4a5e), Color(hex: 0x0a3344), Color(hex: 0x061620)],
                                   startPoint: .top, endPoint: .bottom).ignoresSafeArea())
    }

    private func row(_ m: Reef.Milestone, done: Bool, toGo: Int = 0) -> some View {
        HStack(spacing: 16) {
            Text("\(m.day)").surf(12, .heavy).monospacedDigit()
                .foregroundStyle(done ? Ocean.bgDeep : Color(hex: 0xcfe3ee))
                .frame(width: 32, height: 32)
                .background(Circle().fill(done ? Ocean.crest : Color(hex: 0x0a2a38)))
                .overlay(Circle().strokeBorder(done ? .clear : Color.rgba(234, 244, 251, 0.4), lineWidth: 1.5))
                .frame(width: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text(m.title).surf(15, .heavy).foregroundStyle(done ? Ocean.text : Color(hex: 0xcfe3ee))
                Text(done ? "Yours" : "\(toGo) \(toGo == 1 ? "day" : "days") to go").surf(12, .medium).monospacedDigit()
                    .foregroundStyle(done ? Color(hex: 0x8fe6f2) : Color(hex: 0xb9d6e4))
            }
            Spacer(minLength: 8)
            if let p = m.piece.flatMap(Reef.piece) {
                PieceImage(piece: p, locked: !done, size: 44)
            } else {
                Image(systemName: "plus.circle").font(.system(size: 22, weight: .medium))
                    .foregroundStyle(done ? Ocean.crest : Color.rgba(234, 244, 251, 0.5))
                    .frame(width: 44, height: 44)
            }
        }
        .frame(minHeight: 72)
        .background(alignment: .leading) { line(done) }
        .accessibilityElement(children: .combine)
    }

    private func you(_ days: Int) -> some View {
        HStack(spacing: 16) {
            Circle().fill(Ocean.crest).frame(width: 20, height: 20)
                .background(Circle().fill(Ocean.crest.opacity(0.25)).frame(width: 32, height: 32))
                .frame(width: 48)
            VStack(alignment: .leading, spacing: 2) {
                Text("You · \(days) \(days == 1 ? "day" : "days") at sea").surf(15, .heavy).monospacedDigit().foregroundStyle(Ocean.text)
                Text("any day you ride counts").surf(12, .medium).foregroundStyle(Color(hex: 0xb9d6e4))
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 16).fill(Ocean.crest.opacity(0.14)))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(Ocean.crest.opacity(0.4), lineWidth: 1))
        }
        .padding(.vertical, 8)
        .background(alignment: .leading) { line(true) }
    }

    private func line(_ done: Bool) -> some View {
        Rectangle().fill(done ? Ocean.crest : Color.rgba(234, 244, 251, 0.25)).frame(width: 2)
            .padding(.leading, 23).zIndex(-1)
    }
}

/// The round back button on pushed reef pages.
private struct BackOrb: View {
    let dark: Bool
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold))
                .foregroundStyle(dark ? Ocean.text : Ocean.sandInk)
                .frame(width: 40, height: 40)
                .background(Circle().fill(dark ? Color.rgba(6, 22, 32, 0.45) : Color.rgba(255, 248, 228, 0.7)))
                .overlay(Circle().strokeBorder(dark ? Color.rgba(234, 244, 251, 0.14) : Ocean.sandLine, lineWidth: 1))
        }
        .buttonStyle(Pressable())
        .accessibilityLabel("Back")
    }
}
