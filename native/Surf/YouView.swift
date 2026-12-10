import ManagedSettings
import SwiftUI

// The You tab (was Settings, 10 Dec): you standing on your sea, what Surf does for
// you without being opened, and how your dive feels. Light glass and dark ink over
// the shallows, as drawn on the canvas (row 8).

private let youDepth = 0.3

/// The shallows' palette: dark ink on light glass.
enum Shallows {
    static let ink = Color(hex: 0x03202d)
    static let dim = Color(hex: 0x245b6c)
    static let accent = Color(hex: 0x0a5a73)
    static let toggle = Color(hex: 0x0e7a96)
    static let card = Color.rgba(255, 255, 255, 0.55)
    static let line = Color.rgba(3, 32, 45, 0.08)
    static let foot = Color(hex: 0x04303e)
    static let bg = LinearGradient(stops: [.init(color: Color(hex: 0xa6e1ee), location: 0),
                                           .init(color: Color(hex: 0x6cc4da), location: 0.45),
                                           .init(color: Color(hex: 0x3f9fba), location: 1)],
                                   startPoint: .top, endPoint: .bottom)
}

extension View {
    func shallowCard(radius: CGFloat = 24) -> some View {
        background(RoundedRectangle(cornerRadius: radius).fill(Shallows.card))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Shallows.line, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }
}

/// The piece you show as yourself: the one you picked, else your first wave's seahorse, else any you have.
enum Face {
    static func current(_ s: SurfState, _ c: ReefCollection) -> Piece? {
        if let id = s.face, c.has(id) { return Reef.piece(id) }
        if c.has("seahorse") { return Reef.piece("seahorse") }
        return Reef.catalogue.first { c.has($0.id) }
    }
}

/// Night Sea as the You card shows it. ponytail: one sea until the seas are real (M2), then one palette per sea.
private enum CardSea {
    static let sky = [Color(hex: 0x5aa9d6), Color(hex: 0xa8d4ec)]
    static let water = [Color(hex: 0x3a9bb5), Color(hex: 0x1b5f78)]
    static let sand = Color(hex: 0xe8c878)
    static let sun = Color(hex: 0xfff6d8)
    static let name = "Night Sea"
}

struct YouView: View {
    @Bindable var store: Store
    let sea: Sea
    let guardModel: GuardModel
    let onGuard: () -> Void
    let onThemes: () -> Void
    let onReplay: () -> Void
    let onJournal: () -> Void
    let onReef: () -> Void

    @State private var picking = false
    @State private var breathing = false

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0.0"
    }

    var body: some View {
        let c = Reef.collect(store.s)
        let first = store.s.entries.map(\.timestamp).min()
        let guarded = store.s.entries.filter { $0.viaGuard == true }
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Text("You").surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Shallows.ink)

                SeaCard(face: Face.current(store.s, c), days: c.days,
                        since: first.map { "since " + day($0) } ?? "starts with your first wave",
                        onFace: { picking = true }, onSea: onThemes)
                    .padding(.top, 24)

                HStack(spacing: 12) {
                    total(store.s.entries.count, "wave ridden", "waves ridden", action: onJournal)
                    total(c.owned, "piece earned", "pieces earned", action: onReef)
                }
                .padding(.top, 12)

                label("Surf comes to you")
                GuardCard(apps: guardModel.isOn ? guardModel.apps : [], caught: guarded.count,
                          since: guarded.map(\.timestamp).min().map(day), action: onGuard)
                CheckInRow(store: store).padding(.top, 12)

                label("Your dive")
                VStack(spacing: 0) {
                    row("Breathing", "\(store.s.breathInSec)s in · \(store.s.breathOutSec)s out") { breathing = true }
                    Shallows.line.frame(height: 1)
                    HStack {
                        Text("Ocean sound").surf(15, .semibold).foregroundStyle(Shallows.ink)
                        Spacer()
                        Toggle("Ocean sound", isOn: Binding(get: { store.s.soundEnabled }, set: { v in
                            Haptic.selection()
                            store.s.soundEnabled = v
                        }))
                        .labelsHidden()
                        .tint(Shallows.toggle)
                    }
                    .padding(.horizontal, 16).frame(minHeight: 52)
                    Shallows.line.frame(height: 1)
                    row("Replay the intro", nil, action: onReplay)
                }
                .shallowCard()

                Text("Nothing you enter ever leaves your phone.\nNo account, no cloud, no tracking. · Surf \(version)")
                    .surf(12, .semibold, lh: 16).foregroundStyle(Shallows.foot).multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity).padding(.top, 32)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
            .padding(.bottom, 48)
        }
        // The shallows: light water over the moving sea, which still shows through.
        .background(Shallows.bg.opacity(0.82).ignoresSafeArea())
        .onAppear { sea.depth.to(youDepth, 1200, Easing.inOutCubic) }
        .sheet(isPresented: $picking) { FacePicker(store: store) }
        .sheet(isPresented: $breathing) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Breathing").surf(22, .heavy).foregroundStyle(Ocean.text)
                    Text("The pace of every dive. Free, always.").surf(15, .medium).foregroundStyle(Ocean.textDim)
                        .padding(.bottom, 16)
                    BreathPicker(store: store)
                }
                .padding(24)
            }
            .presentationDetents([.height(620), .large])
            .presentationBackground(Ocean.bg)
        }
    }

    private func day(_ ts: Double) -> String {
        Date(timeIntervalSince1970: ts / 1000).formatted(.dateTime.day().month(.abbreviated))
    }

    private func label(_ t: String) -> some View {
        Text(t).surf(12, .heavy).tracking(1).textCase(.uppercase).foregroundStyle(Shallows.accent)
            .padding(.top, 40).padding(.bottom, 12)
            .accessibilityAddTraits(.isHeader)
    }

    private func total(_ n: Int, _ one: String, _ many: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptic.selection()
            action()
        } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(n)").surf(22, .heavy, lh: 28).monospacedDigit().foregroundStyle(Shallows.ink)
                    Text(n == 1 ? one : many).surf(12, .semibold).foregroundStyle(Shallows.dim)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Shallows.dim)
            }
            .padding(16)
            .frame(maxWidth: .infinity)
            .shallowCard()
        }
        .buttonStyle(Pressable())
        .accessibilityElement(children: .combine)
    }

    private func row(_ title: String, _ value: String?, action: @escaping () -> Void) -> some View {
        Button {
            Haptic.selection()
            action()
        } label: {
            HStack(spacing: 12) {
                Text(title).surf(15, .semibold).foregroundStyle(Shallows.ink)
                Spacer(minLength: 8)
                if let value { Text(value).surf(15, .semibold).monospacedDigit().foregroundStyle(Shallows.dim) }
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Shallows.dim)
            }
            .padding(.horizontal, 16).frame(minHeight: 52)
        }
        .buttonStyle(Bare())
    }
}

/// You, standing on your sea: the swell drifts, light glints under the sun, your piece bobs.
/// Slow on purpose (a slow sea); Reduce Motion holds one frame.
private struct SeaCard: View {
    let face: Piece?
    let days: Int
    let since: String
    let onFace: () -> Void
    let onSea: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let k = geo.size.width / 342
            TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { tl in
                let t = reduceMotion ? 0 : tl.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    Canvas { ctx, size in draw(ctx, size, k, t) }
                    if let face {
                        PieceImage(piece: face, size: 112 * k)
                            .offset(x: 16 * k, y: 58 * k - 3 * wave(t, 9.6))
                        Button(action: onFace) {
                            Image(systemName: "pencil").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Circle().fill(Shallows.ink))
                                .overlay(Circle().strokeBorder(.white, lineWidth: 2))
                                .frame(width: 44, height: 44)
                        }
                        .buttonStyle(Pressable())
                        .offset(x: 94 * k, y: 122 * k)
                        .accessibilityLabel("Your face: \(face.name). Change it")
                    }
                }
            }
            VStack(alignment: .leading, spacing: 0) {
                Text("\(days)").surf(34, .heavy, lh: 40).monospacedDigit()
                Text(days == 1 ? "day at sea" : "days at sea").surf(15, .heavy)
                Text(since).surf(12, .semibold).opacity(0.85)
            }
            .foregroundStyle(.white)
            .shadow(color: Color.rgba(3, 32, 45, 0.35), radius: 4, y: 1)
            .offset(x: 192 * k, y: 92 * k)
            .accessibilityElement(children: .combine)
            Button(action: onSea) {
                HStack(spacing: 6) {
                    swatch
                    Text(CardSea.name).surf(12, .heavy)
                    Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                }
                .foregroundStyle(.white)
                .padding(.leading, 6).padding(.trailing, 12)
                .frame(height: 36)
                .background(Capsule().fill(Color.rgba(3, 32, 45, 0.38)))
            }
            .buttonStyle(Pressable())
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(12)
            .accessibilityLabel("Your sea: \(CardSea.name). Change it")
        }
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 28))
        .shadow(color: Color.rgba(3, 32, 45, 0.25), radius: 16, y: 12)
    }

    /// 0…1…0, smooth, over `period` seconds.
    private func wave(_ t: Double, _ period: Double, delay: Double = 0) -> Double {
        0.5 - 0.5 * cos(2 * .pi * (t - delay) / period)
    }

    private var swatch: some View {
        ZStack {
            LinearGradient(stops: [.init(color: CardSea.sky[0], location: 0), .init(color: CardSea.sky[0], location: 0.5),
                                   .init(color: CardSea.water[1], location: 0.5), .init(color: CardSea.water[1], location: 1)],
                           startPoint: .top, endPoint: .bottom)
            Circle().fill(CardSea.sun).frame(width: 6, height: 6).offset(x: 4, y: -5)
        }
        .frame(width: 24, height: 24)
        .clipShape(Circle())
    }

    private func draw(_ ctx: GraphicsContext, _ size: CGSize, _ k: Double, _ t: Double) {
        let w = size.width, sea = 84 * k
        func lin(_ c: [Color], _ y0: Double, _ y1: Double) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors: c), startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: y1))
        }
        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: sea)), with: lin(CardSea.sky, 0, sea))
        // The sun, its glow breathing over 12 seconds.
        let sun = CGPoint(x: 150 * k, y: 38 * k)
        var glow = ctx
        glow.opacity = reduceMotion ? 0.8 : 0.55 + 0.45 * wave(t, 12)
        glow.fill(Path(ellipseIn: CGRect(x: sun.x - 40 * k, y: sun.y - 40 * k, width: 80 * k, height: 80 * k)),
                  with: .radialGradient(Gradient(colors: [CardSea.sun.opacity(0.8), CardSea.sun.opacity(0)]),
                                        center: sun, startRadius: 0, endRadius: 40 * k))
        ctx.fill(Path(ellipseIn: CGRect(x: sun.x - 13 * k, y: sun.y - 13 * k, width: 26 * k, height: 26 * k)), with: .color(CardSea.sun))
        ctx.fill(Path(CGRect(x: 0, y: sea, width: w, height: size.height - sea)), with: lin(CardSea.water, sea, size.height))
        // The swell: crests 38 apart, drifting one full wave every 9 seconds.
        let step = 38 * k
        var swell = Path()
        var x = -(t / 9 * 2 * step).truncatingRemainder(dividingBy: 2 * step)
        swell.move(to: CGPoint(x: x, y: sea))
        var up = true
        while x < w {
            swell.addQuadCurve(to: CGPoint(x: x + step, y: sea), control: CGPoint(x: x + step / 2, y: sea + (up ? -6 : 6) * k))
            x += step
            up.toggle()
        }
        ctx.stroke(swell, with: .color(.white.opacity(0.85)), lineWidth: 3 * k)
        // Light on the water under the sun, one glint after another.
        for (i, g) in [(150.0, 96.0, 9.0, 1.6), (157, 106, 6, 1.3), (146, 116, 4, 1.1)].enumerated() {
            var gc = ctx
            gc.opacity = reduceMotion ? 0.5 : 0.9 * wave(t, 3.2, delay: Double(i) * 1.1)
            gc.fill(Path(ellipseIn: CGRect(x: (g.0 - g.2) * k, y: (g.1 - g.3) * k, width: g.2 * 2 * k, height: g.3 * 2 * k)), with: .color(.white))
        }
        var ripples = Path()
        ripples.move(to: CGPoint(x: 140 * k, y: 136 * k)); ripples.addQuadCurve(to: CGPoint(x: 168 * k, y: 136 * k), control: CGPoint(x: 154 * k, y: 132 * k))
        ripples.move(to: CGPoint(x: 262 * k, y: 178 * k)); ripples.addQuadCurve(to: CGPoint(x: 294 * k, y: 178 * k), control: CGPoint(x: 278 * k, y: 173 * k))
        ctx.stroke(ripples, with: .color(.white.opacity(0.3)), style: StrokeStyle(lineWidth: 2 * k, lineCap: .round))
        var sand = Path()
        sand.move(to: CGPoint(x: 0, y: 160 * k))
        sand.addQuadCurve(to: CGPoint(x: 130 * k, y: 146 * k), control: CGPoint(x: 60 * k, y: 134 * k))
        sand.addQuadCurve(to: CGPoint(x: 226 * k, y: size.height), control: CGPoint(x: 180 * k, y: 156 * k))
        sand.addLine(to: CGPoint(x: 0, y: size.height))
        sand.closeSubpath()
        ctx.fill(sand, with: .color(CardSea.sand))
    }
}

/// A shield with a wave across it: the Guard.
private struct ShieldGlyph: Shape {
    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height) / 24
        var p = Path()
        p.move(to: CGPoint(x: 12 * s, y: 3 * s))
        p.addLine(to: CGPoint(x: 19 * s, y: 6 * s))
        p.addLine(to: CGPoint(x: 19 * s, y: 11 * s))
        p.addCurve(to: CGPoint(x: 12 * s, y: 20.6 * s), control1: CGPoint(x: 19 * s, y: 15.5 * s), control2: CGPoint(x: 16 * s, y: 19.2 * s))
        p.addCurve(to: CGPoint(x: 5 * s, y: 11 * s), control1: CGPoint(x: 8 * s, y: 19.2 * s), control2: CGPoint(x: 5 * s, y: 15.5 * s))
        p.addLine(to: CGPoint(x: 5 * s, y: 6 * s))
        p.closeSubpath()
        p.move(to: CGPoint(x: 8.6 * s, y: 12.6 * s))
        p.addQuadCurve(to: CGPoint(x: 12 * s, y: 12.6 * s), control: CGPoint(x: 10.3 * s, y: 11.1 * s))
        p.addQuadCurve(to: CGPoint(x: 15.4 * s, y: 12.6 * s), control: CGPoint(x: 13.7 * s, y: 14.1 * s))
        return p.offsetBy(dx: r.minX, dy: r.minY)
    }
}

/// The Guard as a living card: it pulses while it watches, shows the app it guards and counts
/// the waves ridden from it, up and never down. Never how often you continued: that would be a score of slips.
private struct GuardCard: View {
    let apps: [ApplicationToken]
    let caught: Int
    let since: String?
    let action: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if apps.isEmpty { off } else { on }
    }

    private var on: some View {
        Button {
            Haptic.selection()
            action()
        } label: {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    ZStack {
                        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion)) { tl in
                            let p = reduceMotion ? 0.3 : (tl.date.timeIntervalSinceReferenceDate / 2.4).truncatingRemainder(dividingBy: 1)
                            let e = 1 - pow(1 - p, 3)
                            Circle().strokeBorder(Shallows.toggle.opacity(0.55), lineWidth: 2)
                                .scaleEffect(0.92 + 0.48 * e)
                                .opacity(reduceMotion ? 0.4 : 0.9 * (1 - e))
                        }
                        .frame(width: 52, height: 52)
                        Circle().fill(Shallows.ink).frame(width: 44, height: 44)
                        ShieldGlyph().stroke(Ocean.crest, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                            .frame(width: 22, height: 22)
                    }
                    .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 0) {
                        Text("The Guard is on").surf(15, .heavy).foregroundStyle(Shallows.ink)
                        Text(apps.count > 1 ? "When either app opens, a wave rises first." : "When this app opens, a wave rises first.")
                            .surf(12, .semibold).foregroundStyle(Shallows.dim)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Shallows.dim)
                }
                HStack {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(apps, id: \.self) { app in
                            Label(app).labelStyle(.titleAndIcon).font(.system(size: 15, weight: .semibold)).foregroundStyle(Shallows.ink)
                        }
                    }
                    Spacer(minLength: 8)
                    Text("Change").surf(12, .heavy).foregroundStyle(Shallows.accent)
                        .padding(.horizontal, 12).frame(height: 32)
                        .background(Capsule().fill(Shallows.accent.opacity(0.1)))
                }
                .padding(.leading, 12).padding(.trailing, 8).padding(.vertical, 8)
                .background(RoundedRectangle(cornerRadius: 16).fill(.white.opacity(0.6)))
                HStack(spacing: 8) {
                    Image(systemName: "water.waves").font(.system(size: 12, weight: .bold)).foregroundStyle(Shallows.accent)
                    Group {
                        if caught > 0 {
                            Text("\(caught) \(caught == 1 ? "wave" : "waves")").fontWeight(.heavy).foregroundStyle(Shallows.ink)
                                + Text(" ridden from the Guard" + (since.map { " since \($0)" } ?? ""))
                        } else {
                            Text("Every wave you ride from it counts here.")
                        }
                    }
                    .surf(12, .semibold).foregroundStyle(Shallows.dim)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .shallowCard()
        }
        .buttonStyle(Pressable())
        .accessibilityElement(children: .combine)
    }

    private var off: some View {
        VStack(alignment: .leading, spacing: 20) {
            HStack(spacing: 12) {
                ShieldGlyph().stroke(Shallows.ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    .frame(width: 22, height: 22)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Shallows.line))
                VStack(alignment: .leading, spacing: 0) {
                    Text("Let Surf come to you").surf(15, .heavy).foregroundStyle(Shallows.ink)
                    Text("Pick up to two apps that pull you, free. When one opens, a wave rises first. You can always continue.")
                        .surf(12, .semibold).foregroundStyle(Shallows.dim).fixedSize(horizontal: false, vertical: true)
                }
            }
            .accessibilityElement(children: .combine)
            Button {
                Haptic.selection()
                action()
            } label: {
                Text("Guard an app").surf(15, .heavy).foregroundStyle(.white)
                    .frame(maxWidth: .infinity).frame(height: 48)
                    .background(RoundedRectangle(cornerRadius: 16).fill(Shallows.ink))
            }
            .buttonStyle(Pressable())
        }
        .padding(20)
        .shallowCard()
    }
}

/// The daily check-in: its time, and a sheet to turn it on or off and move it.
private struct CheckInRow: View {
    @Bindable var store: Store
    @State private var open = false

    var body: some View {
        let times = store.s.checkIns.sorted()
        let hard = CheckIns.hardest(store.s).map { ["morning": "mornings", "midday": "middays", "evening": "evenings",
                                                     "late": "late nights", "allday": "all day"][$0.rawValue] ?? "" }
        Button {
            Haptic.selection()
            open = true
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "bell").font(.system(size: 17, weight: .semibold)).foregroundStyle(Shallows.ink)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Shallows.line))
                VStack(alignment: .leading, spacing: 0) {
                    Text(times.isEmpty ? "Daily check-in" : "Check-in at " + times.map(CheckIns.label).joined(separator: " · "))
                        .surf(15, .heavy).foregroundStyle(Shallows.ink)
                    Text(times.isEmpty ? "Off · a nudge at your hardest time" : hard.map { "Your hardest time: \($0)" } ?? "Once a day")
                        .surf(12, .semibold).foregroundStyle(Shallows.dim)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 13, weight: .bold)).foregroundStyle(Shallows.dim)
            }
            .padding(16)
            .frame(minHeight: 76)
            .shallowCard()
        }
        .buttonStyle(Pressable())
        .accessibilityElement(children: .combine)
        .sheet(isPresented: $open) { CheckInSheet(store: store) }
    }
}

private struct CheckInSheet: View {
    @Bindable var store: Store
    @State private var refused = false

    private func time(_ i: Int) -> Binding<Date> {
        Binding(get: {
            let m = store.s.checkIns.indices.contains(i) ? store.s.checkIns[i] : CheckIns.minutes(for: CheckIns.hardest(store.s))
            return Calendar.current.date(bySettingHour: m / 60, minute: m % 60, second: 0, of: Date()) ?? Date()
        }, set: { d in
            guard store.s.checkIns.indices.contains(i) else { return }
            let p = Calendar.current.dateComponents([.hour, .minute], from: d)
            store.s.checkIns[i] = (p.hour ?? 19) * 60 + (p.minute ?? 0)
        })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Daily check-in").surf(22, .heavy).foregroundStyle(Shallows.ink)
            Toggle(isOn: Binding(get: { !store.s.checkIns.isEmpty }, set: { on in
                Haptic.selection()
                if on {
                    Task { refused = !(await CheckIns.enable(store)) }
                } else {
                    store.s.checkIns = []
                }
            })) {
                Text("Check in at your hardest time").surf(15, .semibold).foregroundStyle(Shallows.ink)
            }
            .tint(Shallows.toggle)
            .padding(.top, 24)
            if store.s.checkIns.count == 1 {
                DatePicker("Time", selection: time(0), displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel).labelsHidden()
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            } else {
                ForEach(store.s.checkIns.indices, id: \.self) { i in
                    DatePicker(selection: time(i), displayedComponents: .hourAndMinute) {
                        Text("Check-in \(i + 1)").surf(15, .semibold).foregroundStyle(Shallows.ink)
                    }
                    .padding(.top, 12)
                }
            }
            if refused {
                Text("Notifications are off for Surf. You can allow them in the Settings app.")
                    .surf(12, .semibold).foregroundStyle(Shallows.ink).padding(.top, 12)
            }
            VStack(alignment: .leading, spacing: 8) {
                Text("· Skipped on days you’ve already ridden.")
                Text("· If you’re away a week, one last word, then quiet.")
                Text("· It never says what you ride: your lock screen is public.")
            }
            .surf(12, .semibold).foregroundStyle(Shallows.dim)
            .padding(.top, 16)
            Spacer(minLength: 0)
        }
        .padding(24)
        .environment(\.colorScheme, .light) // dark ink, the time wheel included
        .presentationDetents([.medium, .large])
        .presentationBackground(Shallows.bg)
    }
}

/// Your face, round, on your sea. Also the You tab's icon.
struct SeaFace: View {
    let piece: Piece?
    let size: CGFloat
    var ring: Color = .white

    var body: some View {
        ZStack {
            LinearGradient(stops: [.init(color: CardSea.sky[0], location: 0), .init(color: CardSea.sky[1], location: 0.44),
                                   .init(color: CardSea.water[0], location: 0.45), .init(color: CardSea.water[1], location: 1)],
                           startPoint: .top, endPoint: .bottom)
            Circle().fill(CardSea.sun).frame(width: size * 0.13).offset(x: size * 0.22, y: -size * 0.25)
            Ellipse().fill(CardSea.sand).frame(width: size * 1.3, height: size * 0.5).offset(y: size * 0.42)
            if let piece { PieceImage(piece: piece, size: size * 0.62).offset(y: size * 0.05) }
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .overlay(Circle().strokeBorder(ring, lineWidth: max(1.5, size / 30)))
        .accessibilityHidden(true)
    }

    /// The tab bar takes an image, not a view: render the face once per piece.
    @MainActor static func tabIcon(_ piece: Piece?) -> UIImage {
        let key = piece?.id ?? ""
        if let hit = cache[key] { return hit }
        let r = ImageRenderer(content: SeaFace(piece: piece, size: 26))
        r.scale = 3
        let img = (r.uiImage ?? UIImage()).withRenderingMode(.alwaysOriginal)
        cache[key] = img
        return img
    }
    @MainActor private static var cache: [String: UIImage] = [:]

    /// The shield shows your face too: saved where its extension can read it (none yet: it shows Surf's icon).
    @MainActor static func publish(_ piece: Piece?) {
        guard let url = GuardShared.faceURL else { return }
        guard let piece else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        let r = ImageRenderer(content: SeaFace(piece: piece, size: 84))
        r.scale = 3
        try? r.uiImage?.pngData()?.write(to: url, options: .atomic)
    }
}

/// Pick your face from the pieces you've earned. Locked ones show as silhouettes; none can be bought.
private struct FacePicker: View {
    @Bindable var store: Store
    @Environment(\.dismiss) private var dismiss
    @State private var pick: String?

    var body: some View {
        let c = Reef.collect(store.s)
        let current = Face.current(store.s, c)
        let chosen = pick.flatMap(Reef.piece) ?? current
        let owned = Reef.catalogue.filter { c.has($0.id) }.sorted { $0.tier > $1.tier } // creatures before seagrass
        let locked = Reef.catalogue.filter { !c.has($0.id) }
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Your face").surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Shallows.ink)
                    Text("Any piece you’ve earned, on your sea.").surf(15, .medium).foregroundStyle(Shallows.dim).padding(.top, 8)
                    SeaFace(piece: chosen, size: 120)
                        .shadow(color: Color.rgba(3, 32, 45, 0.25), radius: 10, y: 8)
                        .frame(maxWidth: .infinity).padding(.top, 24)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 4), spacing: 8) {
                        ForEach(owned) { p in tile(p, selected: p.id == chosen?.id) }
                        ForEach(locked) { p in
                            PieceImage(piece: p, locked: true, size: 40)
                                .frame(maxWidth: .infinity).frame(height: 68)
                                .background(RoundedRectangle(cornerRadius: 20).fill(.white.opacity(0.25)))
                                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(Shallows.ink.opacity(0.25), style: StrokeStyle(lineWidth: 1, dash: [4, 3])))
                                .accessibilityElement().accessibilityLabel("\(p.name), locked. \(p.how)")
                        }
                    }
                    .padding(.top, 24)
                    Text("\(owned.count) of \(Reef.catalogue.count) earned · the rest open as you ride")
                        .surf(12, .medium).monospacedDigit().foregroundStyle(Shallows.dim)
                        .frame(maxWidth: .infinity).padding(.top, 16)
                }
                .padding(24)
            }
            if let chosen {
                Button {
                    Haptic.success()
                    store.s.face = chosen.id
                    dismiss()
                } label: {
                    Text("Use the \(chosen.name.lowercased())").surf(15, .heavy).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 56)
                        .background(RoundedRectangle(cornerRadius: 16).fill(Shallows.ink))
                }
                .buttonStyle(Pressable())
                .padding(.horizontal, 24).padding(.bottom, 16)
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Shallows.bg)
    }

    private func tile(_ p: Piece, selected: Bool) -> some View {
        Button {
            Haptic.selection()
            pick = p.id
        } label: {
            PieceImage(piece: p, size: 44)
                .frame(maxWidth: .infinity).frame(height: 68)
                .background(RoundedRectangle(cornerRadius: 20).fill(.white.opacity(selected ? 0.85 : 0.55)))
                .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(selected ? Shallows.toggle : Shallows.line, lineWidth: selected ? 3 : 1))
        }
        .buttonStyle(Pressable())
        .accessibilityLabel(p.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// The breathing pace picker. The preview is the ride's own pacer, breathing live
/// at the chosen rhythm. Free for everyone: pacing your breath is part of the help.
struct BreathPicker: View {
    @Bindable var store: Store
    @State private var fill = Driven(0.15)

    private let choices = [3, 4, 5, 6, 7, 8]
    private var isDefault: Bool { store.s.breathInSec == 4 && store.s.breathOutSec == 6 }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 10) {
                LungBar(fill: fill)
                Text("\(store.s.breathInSec)s in · \(store.s.breathOutSec)s out").surf(13, .semibold).foregroundStyle(Ocean.textDim)
            }
            .padding(.vertical, 4)
            row("Breathe in", store.s.breathInSec) { store.s.breathInSec = $0 }
            row("Breathe out", store.s.breathOutSec) { store.s.breathOutSec = $0 }
            // Only when the pace differs from Surf's default.
            if !isDefault {
                Button {
                    Haptic.selection()
                    store.s.breathInSec = 4
                    store.s.breathOutSec = 6
                } label: {
                    Text("Reset to default (4s in · 6s out)").surf(13, .semibold).foregroundStyle(Ocean.textFaint).padding(8)
                }
                .buttonStyle(Bare())
                .padding(-6)
            }
        }
        .padding(18)
        .glassCard()
        .onAppear(perform: breathe)
        .onChange(of: store.s.breathInSec) { breathe() }
        .onChange(of: store.s.breathOutSec) { breathe() }
    }

    /// Fill over the inhale, drain over the exhale, exactly like the ride.
    private func breathe() {
        fill.set(0.15)
        fill.run([.init(to: 1, ms: Double(store.s.breathInSec * 1000), ease: Easing.inOutSin),
                  .init(to: 0.15, ms: Double(store.s.breathOutSec * 1000), ease: Easing.inOutSin)], loop: true)
    }

    private func row(_ label: String, _ value: Int, _ pick: @escaping (Int) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(label).surf(13, .bold).foregroundStyle(Ocean.textDim)
            HStack(spacing: 8) {
                ForEach(choices, id: \.self) { v in
                    let on = v == value
                    Button {
                        Haptic.selection()
                        pick(v)
                    } label: {
                        Text("\(v)").surf(16, .bold).foregroundStyle(on ? Ocean.crest : Ocean.textDim)
                            .frame(maxWidth: .infinity).frame(height: 40)
                            .background(RoundedRectangle(cornerRadius: 12).fill(on ? Color.rgba(90, 209, 230, 0.14) : .clear))
                            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(on ? Ocean.crest : Ocean.surfaceLine, lineWidth: 1.5))
                    }
                    .buttonStyle(Bare())
                    .accessibilityLabel("\(label), \(v) seconds")
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Surf Deep, as 1.0 shows it. Purchases come back with StoreKit 2 in M2; until
/// then the unlock shows as unavailable, which is what 1.0 shows without an offering.
struct DeepView: View {
    let store: Store
    let onBack: () -> Void
    @State private var message: String?

    // What unlocking Deep gives. All cosmetic or convenience: never the help itself.
    private let perks = [
        "Weather for your sea: rain, night, and more",
        "Every wave theme",
        "Extra ambient soundscapes",
        "Deeper journal insights",
    ]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 0) {
                Button(action: onBack) {
                    HStack(spacing: 2) {
                        Image(systemName: "chevron.left").font(.system(size: 16, weight: .semibold))
                        Text("Back").surf(16, .semibold)
                    }
                    .foregroundStyle(Ocean.textDim)
                    .padding(12)
                }
                .buttonStyle(Bare())
                .padding(-12)
                .padding(.bottom, 20)

                if store.s.isSupporter {
                    HStack(spacing: 7) {
                        Image(systemName: "heart.fill").font(.system(size: 13, weight: .bold))
                        Text("You have Surf Deep").surf(13, .bold)
                    }
                    .foregroundStyle(Ocean.crest)
                    .padding(.vertical, 7).padding(.horizontal, 12)
                    .background(Capsule().fill(Ocean.surface))
                    .overlay(Capsule().strokeBorder(Ocean.surfaceLine, lineWidth: 1))
                    .padding(.bottom, 18)
                    title("Thank you.")
                    lede("You helped keep Surf free for everyone. Every extra is unlocked, just for the joy of it.")
                    CTA(title: "Back to the sea", radius: 16, height: 18, size: 17, action: onBack).padding(.top, 34)
                } else {
                    title("Surf Deep")
                    lede("The whole app, and all the help, is free forever. Deep is a one-time, optional unlock for the extras, just if you love Surf and want to support it.")
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(perks, id: \.self) { p in
                            HStack(spacing: 12) {
                                Image(systemName: "checkmark").font(.system(size: 15, weight: .bold)).foregroundStyle(Ocean.crest)
                                Text(p).surf(17, .semibold).foregroundStyle(Ocean.text)
                            }
                        }
                    }
                    .padding(.top, 30)
                    // ponytail: no store until M2's StoreKit 2; 1.0's "unavailable" state stands in.
                    Text("Deep is not available right now. Please check back soon.")
                        .surf(15, .semibold, lh: 22).foregroundStyle(Ocean.textFaint).padding(.top, 32)
                    if let message {
                        Text(message).surf(14, .semibold).foregroundStyle(Ocean.textDim)
                            .frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.top, 20)
                    }
                    Button { message = "Nothing to restore yet." } label: {
                        Text("Restore purchase").surf(14, .semibold).foregroundStyle(Ocean.textFaint).padding(10)
                    }
                    .buttonStyle(Bare())
                    .frame(maxWidth: .infinity)
                    .padding(.top, 14)
                    Text("One-time purchase. No subscription. Surf works the same without it.")
                        .surf(12, .medium, lh: 18).foregroundStyle(Ocean.textFaint)
                        .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 12)
                }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 40)
        }
        .background(Ocean.bg.ignoresSafeArea())
    }

    private func title(_ t: String) -> some View {
        Text(t).surf(36, .heavy).tracking(-0.5).foregroundStyle(Ocean.text)
    }

    private func lede(_ t: String) -> some View {
        Text(t).surf(18, lh: 27).foregroundStyle(Ocean.textDim).padding(.top, 14)
    }
}
