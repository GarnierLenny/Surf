import StoreKit
import SwiftUI

// The ride: 90 seconds (3 or 5 minutes with Deep) where your breath carries you from the surface to the
// seabed, then a quiet arrival, two honest ratings, naming the pull and the outcome
// on one screen, and last the reveal and the piece: the ending is what people
// remember, so nothing is asked after it. Ported from 1.0's RideFlow.tsx.

private let endDepth = 1.0
// You float up a little on the inhale and sink on the exhale; the net per cycle is
// derived from the pace so any pace lands on the seabed at exactly the dive's length.
private let lift = 0.01

private let microTexts = [
    "Where do you feel it in your body?",
    "You don’t have to push it away.",
    "Notice it. It’s already changing.",
    "You don’t have to act on it.",
    "Let it rise, and let it fall.",
    "Deeper now. It’s quieter down here.",
]

/// Milestone waves get their own headline; otherwise the ending picks it. Both are wins.
private func headline(_ n: Int, early: Bool, seconds: Int) -> String {
    switch n {
    case 1: "Your first wave.\nIt counts forever."
    case 5: "Five waves ridden.\nThis is becoming yours."
    case 10: "Ten waves.\nYou keep showing up."
    case 25: "Twenty-five waves.\nLook at your reef."
    case 50: "Fifty waves.\nYou changed the tide."
    default: early ? "The wave broke\nbefore you did." : "\(diveLabel(seconds).prefix(1).uppercased())\(diveLabel(seconds).dropFirst()).\nYou stayed."
    }
}

struct RideView: View {
    let store: Store
    let sea: Sea
    let intercepted: Bool
    let onDone: () -> Void
    /// The dive's length, fixed when it starts.
    @State private var rideSeconds = 90

    private enum Phase { case diving, arrival, strength, now, temptation, reveal, piece }

    @Environment(\.requestReview) private var requestReview
    @State private var phase: Phase = .diving
    @State private var before: Int?
    @State private var after: Int?
    @State private var urge: UrgeType?
    @State private var inhale = true
    @State private var microIdx = 0
    @State private var showIntercept = false
    @State private var elapsed = 0
    @State private var early = false
    @State private var fill = Driven(0.15) // the pacer: 1 = full lungs, 0.15 = empty
    @State private var landed: [Piece] = [] // what this wave earned, best first
    @State private var onReef = false
    @State private var owned = 0
    @State private var outcome: Outcome?
    @State private var waveNo = 1 // this wave's number, fixed before it is saved

    /// The note you left yourself, shown at the peak in place of one line; a different one each wave.
    private var peakNote: String? {
        let notes = store.s.futureNotes
        guard elapsed >= 45, elapsed < 60, !notes.isEmpty else { return nil }
        return notes[(waveNo - 1) % notes.count].text
    }

    var body: some View {
        ZStack {
            switch phase {
            case .diving:
                diving.transition(.asymmetric(insertion: .identity, removal: .opacity.animation(.easeInOut(duration: 0.5))))
            case .arrival:
                VStack {
                    Spacer()
                    Text("You made it\nto the bottom.")
                        .surf(34, .heavy, lh: 41).tracking(-0.7).multilineTextAlignment(.center)
                        .foregroundStyle(Ocean.sandInk)
                        .frame(maxWidth: .infinity)
                        .enter(700, delay: 500, dy: 25)
                    Spacer()
                }
                .transition(.asymmetric(insertion: .opacity.animation(.easeInOut(duration: 0.4)),
                                        removal: .opacity.animation(.easeInOut(duration: 0.35))))
            case .strength:
                rating(kicker: "Looking back", title: "How strong was\nthe pull?", value: $before, reference: nil,
                       cta: "Continue") { to(.now) }
                    .transition(fadeIn(0.5))
            case .now:
                rating(kicker: "Right now", title: "And where\nis it now?", value: $after, reference: before,
                       cta: "Continue") {
                    // One urge picked in the first run: it's already named.
                    if urge == nil, store.s.selectedUrges.count == 1 { urge = store.s.selectedUrges[0] }
                    to(.temptation)
                }
                .transition(fadeIn(0.4))
            case .temptation:
                // Naming the pull and the outcome share one screen, so the reveal ends the ride.
                VStack(alignment: .leading, spacing: 0) {
                    Spacer()
                    Kicker(text: "Name it", color: Ocean.sandAccent)
                    h1("What was\npulling at you?")
                    Flow(spacing: 10) {
                        ForEach(UrgeType.allCases) { u in
                            let on = urge == u
                            Button {
                                Haptic.selection()
                                urge = u
                            } label: {
                                Text(u.label).surf(16, .semibold).foregroundStyle(on ? .white : Ocean.text)
                                    .padding(.horizontal, 20).padding(.vertical, 12)
                                    .background(Capsule().fill(on ? Ocean.sandAccent : Color.rgba(6, 22, 34, 0.5)))
                                    .overlay(Capsule().strokeBorder(on ? Ocean.sandAccent : Ocean.surfaceLine, lineWidth: 1.5))
                            }
                            .buttonStyle(Bare())
                            .accessibilityAddTraits(on ? .isSelected : [])
                        }
                    }
                    .padding(.top, 26)
                    Spacer()
                    VStack(spacing: 0) {
                        Text("Honestly, did you ride it out?").surf(15, .bold).foregroundStyle(Ocean.sandDim)
                            .padding(.bottom, 16)
                        CTA(title: "I surfed it") { commit(.surfed) }
                        Button { commit(.wiped) } label: {
                            Text("I gave in this time · no shame").surf(15, .semibold).foregroundStyle(Ocean.sandDim)
                                .multilineTextAlignment(.center).padding(12)
                        }
                        .buttonStyle(Bare())
                        .padding(.top, 4)
                    }
                    .frame(maxWidth: .infinity)
                    .disabled(urge == nil)
                    .opacity(urge == nil ? 0.3 : 1)
                }
                .transition(fadeIn(0.4))
            case .reveal:
                reveal.transition(fadeIn(0.4))
            case .piece:
                piece.transition(fadeIn(0.4))
            }
        }
        .padding(.horizontal, 28)
        .padding(.top, 24)
        .padding(.bottom, 28)
        .task(id: phase) { await run(phase) }
        .onAppear {
            waveNo = store.s.entries.count + 1
            // The greeting shows for a few breaths, then fades so the ride is just the ride.
            guard intercepted else { return }
            withAnimation(.easeInOut(duration: 0.6)) { showIntercept = true }
            Task {
                try? await Task.sleep(for: .milliseconds(5400))
                withAnimation(.easeInOut(duration: 0.7)) { showIntercept = false }
            }
        }
    }

    private func fadeIn(_ s: Double) -> AnyTransition {
        .asymmetric(insertion: .opacity.animation(.easeInOut(duration: s)), removal: .identity)
    }

    private func to(_ p: Phase) {
        withAnimation(.easeInOut(duration: 0.4)) { phase = p }
    }

    private func h1(_ t: String) -> some View {
        Text(t).surf(40, .heavy, lh: 44).tracking(-0.5).foregroundStyle(Ocean.sandInk)
    }

    // MARK: The dive

    private var diving: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                CloseOrb(action: onDone).opacity(0.75)
            }
            if showIntercept {
                // It sits on the bright sky at the start of the dive: sky ink, as in the first run.
                VStack(spacing: 4) {
                    Text("An urge sent you here.").surf(20, .bold).tracking(-0.2).foregroundStyle(Color(hex: 0x0a2a3a))
                    Text("Ride it out first.").surf(16, .semibold).foregroundStyle(Color(hex: 0x0e6f96))
                }
                .multilineTextAlignment(.center)
                .padding(.top, 10)
                .padding(.horizontal, 8)
                .transition(.opacity)
            }
            Spacer()
            VStack(spacing: 20) {
                LungBar(fill: fill)
                Text(inhale ? "Breathe in" : "Breathe out")
                    .surf(16, .semibold).tracking(0.5).foregroundStyle(Ocean.crest).seaShadow(0.4)
            }
            Spacer()
            ZStack {
                if let note = peakNote {
                    VStack(spacing: 8) {
                        Text("From you, earlier").surf(13, .bold).tracking(1.2).textCase(.uppercase)
                            .foregroundStyle(Ocean.crest)
                        Text("“\(note)”").surf(20, .semibold, lh: 28).tracking(-0.2).foregroundStyle(Ocean.text)
                            .lineLimit(6).minimumScaleFactor(0.8)
                    }
                    .transition(.opacity)
                } else {
                    Text(microTexts[microIdx])
                        .surf(20, .medium, lh: 28).tracking(-0.2)
                        .foregroundStyle(Ocean.textDim).opacity(0.9)
                        .id(microIdx)
                        .transition(.opacity)
                }
            }
            .multilineTextAlignment(.center)
            .seaShadow(0.4)
            .animation(.easeInOut(duration: 0.8), value: peakNote == nil ? microIdx : -1)
            Spacer().frame(height: 28)
            Button(action: endEarly) {
                HStack(spacing: 6) {
                    Text("The urge passed").surf(17, .bold)
                    Image(systemName: "arrow.right").font(.system(size: 15, weight: .bold))
                }
                .foregroundStyle(Ocean.crest)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(Bare())
        }
    }

    private func run(_ p: Phase) async {
        switch p {
        case .diving: await dive()
        case .arrival:
            // A quiet moment on the sand before any question is asked.
            try? await Task.sleep(for: .milliseconds(700))
            guard !Task.isCancelled else { return }
            Haptic.impact(.soft)
            try? await Task.sleep(for: .milliseconds(2200))
            guard !Task.isCancelled else { return }
            to(.strength)
        case .reveal:
            // The phone applauds in three quiet taps.
            for (wait, tap) in [(350, 0), (2430, 1), (1570, 2)] {
                try? await Task.sleep(for: .milliseconds(wait))
                guard !Task.isCancelled else { return }
                switch tap {
                case 0: Haptic.impact(.soft)
                case 1: Haptic.selection()
                default: Haptic.success()
                }
            }
        default: break
        }
    }

    private func dive() async {
        Haptic.success()
        rideSeconds = store.s.diveLength
        let pace = "\(store.s.breathInSec)-\(store.s.breathOutSec)"
        if !store.s.pacesTried.contains(pace) { store.s.pacesTried.append(pace) }
        let inMs = Double(store.s.breathInSec * 1000)
        let outMs = Double(store.s.breathOutSec * 1000)
        let net = (endDepth - DiveScene.surfaceDepth) / max(1, Double(rideSeconds * 1000) / (inMs + outMs))
        sea.depth.set(DiveScene.surfaceDepth)

        let breathing = Task {
            var base = DiveScene.surfaceDepth
            var breatheIn = true
            while !Task.isCancelled && phase == .diving {
                inhale = breatheIn
                if breatheIn {
                    Haptic.impact(.soft)
                    sea.breathAmp.set(0) // still water while you float back up
                    fill.to(1, inMs, Easing.inOutSin)
                    sea.depth.to(max(0, base - lift), inMs, Easing.inOutSin)
                    try? await Task.sleep(for: .milliseconds(inMs))
                } else {
                    // Sinking: the water glides up past you, filaments with it.
                    sea.breathDir = 1
                    sea.breathAmp.set(1)
                    sea.breathT.set(0)
                    sea.breathT.to(1, outMs, Easing.linear)
                    fill.to(0.15, outMs, Easing.inOutSin)
                    base = min(endDepth, base + net)
                    sea.depth.to(base, outMs, Easing.inOutSin)
                    try? await Task.sleep(for: .milliseconds(outMs))
                }
                breatheIn.toggle()
            }
        }
        defer { breathing.cancel() }

        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled, phase == .diving else { return }
            elapsed += 1
            microIdx = (elapsed / 15) % microTexts.count
            if elapsed >= rideSeconds {
                early = false
                breathing.cancel()
                sea.breathAmp.to(0, 400)
                sea.depth.to(endDepth, 900, Easing.inOutCubic)
                to(.arrival)
                return
            }
        }
    }

    private func endEarly() {
        early = true
        sea.breathAmp.to(0, 400)
        sea.depth.to(1, 1800, Easing.inOutCubic)
        to(.arrival)
    }

    // MARK: Rating, reveal, outcome

    private func rating(kicker: String, title: String, value: Binding<Int?>, reference: Int?, cta: String,
                        next: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer()
            Kicker(text: kicker, color: Ocean.sandAccent)
            h1(title)
            Spacer().frame(height: 40)
            IntensityScale(value: value, reference: reference)
            Spacer()
            CTA(title: cta, action: next)
                .disabled(value.wrappedValue == nil)
                .opacity(value.wrappedValue == nil ? 0.3 : 1)
        }
    }

    @ViewBuilder private var reveal: some View {
        if let before, let after {
            VStack(alignment: .leading, spacing: 0) {
                Spacer()
                Text(headline(waveNo, early: early, seconds: rideSeconds))
                    .surf(40, .heavy, lh: 46).tracking(-0.8).foregroundStyle(Ocean.sandInk)
                    .enter(600, delay: 300, dy: 25)
                RevealWave(before: before, after: after)
                    .padding(.top, 26)
                    .enter(300, delay: 1150)
                Text(outcome == .wiped ? "You gave in this time, and you still came here. That counts."
                     : after < before ? "The wave passed. You didn’t."
                     : after == before ? "It held, and you held with it. That still counts."
                     : "Some waves are bigger. You still stayed with it.")
                    .surf(21, .semibold, lh: 29).foregroundStyle(Ocean.sandDim)
                    .padding(.top, 24)
                    .enter(500, delay: 3250, dy: 25)
                Text("WAVE No. \(waveNo) · \(elapsed)S RIDDEN")
                    .surf(12, .heavy).tracking(1.6).foregroundStyle(Color.rgba(36, 23, 4, 0.45))
                    .padding(.top, 16)
                    .enter(500, delay: 3750)
                Spacer()
                CTA(title: "Continue") { landed.isEmpty ? finish() : to(.piece) }
                    .enter(500, delay: 4300, dy: -25)
            }
        }
    }

    // MARK: The piece

    /// The end of the dive: what this wave earned lands on the sand, with why.
    @ViewBuilder private var piece: some View {
        if let best = landed.first {
            let count = Reef.collect(store.s).counts[best.id, default: 1]
            VStack(spacing: 0) {
                Spacer()
                Image(best.image).resizable().scaledToFit().frame(width: 176, height: 176)
                    .accessibilityHidden(true)
                    .enter(600, delay: 200, dy: 24)
                HStack(spacing: 8) {
                    if best.tier != .common { TierChip(tier: best.tier) }
                    if count > 1 {
                        Text("×\(count)").surf(12, .heavy).monospacedDigit().foregroundStyle(Ocean.sandDim)
                    }
                }
                .padding(.top, 16)
                .enter(400, delay: 700)
                Text(best.called.prefix(1).uppercased() + best.called.dropFirst() + ".")
                    .surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Ocean.sandInk)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                    .enter(500, delay: 800, dy: 16)
                Text(best.because).surf(17, .semibold, lh: 25).foregroundStyle(Ocean.sandDim)
                    .multilineTextAlignment(.center)
                    .padding(.top, 8)
                    .enter(500, delay: 1000)
                if landed.count > 1 {
                    Text("And " + landed.dropFirst().map(\.called).joined(separator: ", ") + ".")
                        .surf(15, .semibold).foregroundStyle(Ocean.sandAccentInk)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                        .enter(500, delay: 1200)
                }
                Spacer()
                Text("\(onReef ? "On your reef" : "In your pieces") · \(owned) of \(Reef.catalogue.count)")
                    .surf(15, .medium).monospacedDigit().foregroundStyle(Ocean.sandDim)
                    .padding(.bottom, 16)
                    .enter(400, delay: 1300)
                CTA(title: "Continue") { finish() }
                    .enter(500, delay: 1400, dy: -16)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .contain)
        }
    }

    private func commit(_ outcome: Outcome) {
        Haptic.success()
        self.outcome = outcome
        let e = store.addEntry(urge: urge ?? .custom, before: before ?? 0, after: after ?? 0, outcome: outcome,
                               secondsRode: elapsed, viaGuard: intercepted)
        // The piece this wave earned lands next; it takes an empty slot by itself.
        var c = Reef.collect(store.s)
        landed = c.earned(by: e.id)
        if let best = landed.first, store.s.reefSlots != nil {
            let slots = Reef.placed(store.s, c)
            if !slots.contains(best.id), let empty = slots.firstIndex(of: "") { store.place(best.id, at: empty) }
            c = Reef.collect(store.s)
        }
        onReef = landed.first.map { Reef.placed(store.s, c).contains($0.id) } ?? false
        owned = c.owned
        to(.reveal)
    }

    private func finish() {
        onDone()
        // Ask for a rating after the 3rd and 10th surfed wave, once home has settled
        // (1.0.1). iOS shows it at most 3 times a year.
        let surfed = store.s.entries.filter { $0.outcome == .surfed }.count
        if store.s.entries.first?.outcome == .surfed && (surfed == 3 || surfed == 10) {
            let ask = requestReview
            Task {
                try? await Task.sleep(for: .seconds(2))
                ask()
            }
        }
    }
}

// MARK: - The intensity scale

/// The pull as a swell: eleven bars rising from calm to storm. Tap or slide; the
/// crest you stop on is your intensity. Lives on the seabed, so the ink is sand ink.
struct IntensityScale: View {
    @Binding var value: Int?
    var reference: Int?
    @State private var width: CGFloat = 0

    private static let ink = Color(hex: 0x241704)
    private static let words = ["barely there", "a whisper", "faint", "mild", "pulling", "nagging",
                                "insistent", "strong", "gripping", "roaring", "overwhelming"]
    private static let colors: [Color] = (0..<11).map { i in
        let t = Double(i) / 10
        let c = zip([42.0, 157, 143], [232.0, 97, 90]).map { ($0 + ($1 - $0) * t).rounded() }
        return Color.rgba(c[0], c[1], c[2], 1)
    }
    private static let heights: [CGFloat] = (0..<11).map { 20 + 46 * pow(Double($0) / 10, 1.2) }

    private func sand(_ a: Double) -> Color { Color.rgba(36, 23, 4, a) }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 4) {
                Text(value.map(String.init) ?? " ")
                    .surf(58, .heavy).tracking(-1.5).monospacedDigit()
                    .foregroundStyle(value.map { Self.colors[$0] } ?? Self.ink)
                Text(value.map { Self.words[$0] } ?? "tap or slide the swell")
                    .surf(13, .heavy).tracking(1.6).textCase(.uppercase)
                    .foregroundStyle(sand(value == nil ? 0.35 : 0.55))
                if let v = value, let r = reference {
                    Text(v < r ? "down \(r - v) from the start"
                         : v == r ? "right where you started" : "up \(v - r), and you stayed with it")
                        .surf(13, .bold).tracking(0.2)
                        .foregroundStyle(v < r ? Ocean.sandAccent : sand(0.5))
                        .padding(.top, 2)
                }
            }
            .frame(minHeight: 88, alignment: .top)
            .frame(maxWidth: .infinity)

            HStack(alignment: .bottom, spacing: 5) {
                ForEach(0..<11, id: \.self) { i in
                    let active = value.map { i <= $0 } ?? false
                    let crest = value == i
                    let ghost = reference == i && !crest
                    VStack(spacing: 6) {
                        Circle().fill(crest ? Self.colors[i] : ghost ? sand(0.45) : .clear).frame(width: 5, height: 5)
                        RoundedRectangle(cornerRadius: 7)
                            .fill(active ? Self.colors[i].opacity(crest ? 1 : 0.55) : sand(0.12))
                            .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(ghost && !active ? sand(0.45) : .clear, lineWidth: 1.5))
                            .frame(height: Self.heights[i])
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .frame(height: 82, alignment: .bottom)
            .contentShape(Rectangle())
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
            .gesture(DragGesture(minimumDistance: 0).onChanged { pick($0.location.x) })
            .accessibilityElement()
            .accessibilityLabel("Strength of the pull, 0 to 10")
            .accessibilityValue(value.map { "\($0), \(Self.words[$0])" } ?? "Not set")
            .accessibilityAdjustableAction { dir in
                let v = value ?? -1
                set(dir == .increment ? min(10, v + 1) : max(0, v - 1))
            }

            HStack {
                Text("calm")
                Spacer()
                Text("storm")
            }
            .surf(12, .bold).tracking(1).textCase(.uppercase).foregroundStyle(sand(0.35))
            .padding(.horizontal, 2)
            .accessibilityHidden(true)
        }
    }

    private func pick(_ x: CGFloat) {
        guard width > 0 else { return }
        set(max(0, min(10, Int((x / width * 11).rounded(.down)))))
    }

    private func set(_ v: Int) {
        guard v != value else { return }
        Haptic.selection()
        value = v
    }
}

// MARK: - The reveal wave

/// The wave you just rode, traced in the sand: rises from "before", crests, and
/// settles on "after". Coral dot where you started, green where you landed. If the
/// pull did not drop, the curve honestly rises and holds.
struct RevealWave: View {
    let before: Int
    let after: Int
    @State private var start = Date().ms

    private let chartH = 150.0, padX = 14.0, padTop = 30.0, padBot = 34.0

    private static func smooth(_ u: Double) -> Double { u * u * (3 - 2 * u) }

    private func y(_ v: Double) -> Double { padTop + (1 - v / 10) * (chartH - padTop - padBot) }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let x0 = padX, x1 = w - padX
            ZStack(alignment: .topLeading) {
                TimelineView(.animation) { tl in
                    let el = tl.date.ms - start
                    let p = { (delay: Double, dur: Double) in min(1, max(0, (el - delay) / dur)) }
                    Canvas { ctx, _ in
                        let b = Double(before), a = Double(after)
                        let crest = min(10, max(b, a) + 1)
                        var path = Path()
                        path.move(to: CGPoint(x: x0, y: y(b)))
                        for i in 1...40 {
                            let t = Double(i) / 40
                            let v = t <= 0.3 ? b + (crest - b) * Self.smooth(t / 0.3) : crest + (a - crest) * Self.smooth((t - 0.3) / 0.7)
                            path.addLine(to: CGPoint(x: x0 + (x1 - x0) * t, y: y(v)))
                        }
                        ctx.stroke(path.trimmedPath(from: 0, to: Easing.inOutCubic(p(1300, 1500))),
                                   with: .color(.rgba(36, 23, 4, 0.8)),
                                   style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                        var s = ctx
                        s.opacity = Easing.inOutQuad(p(1300, 300))
                        s.fill(Path(ellipseIn: CGRect(x: x0 - 6, y: y(b) - 6, width: 12, height: 12)), with: .color(Color(hex: 0xe8615a)))
                        let r = 6 * Easing.out(Easing.back(3))(p(2750, 380))
                        if r > 0 {
                            ctx.fill(Path(ellipseIn: CGRect(x: x1 - r, y: y(a) - r, width: r * 2, height: r * 2)), with: .color(Ocean.sandAccent))
                        }
                    }
                }
                label(before).offset(x: x0 - 10, y: y(Double(before)) - 30).enter(300, delay: 1450)
                label(after).offset(x: x1 - 10, y: y(Double(after)) + 12).enter(300, delay: 2900)
            }
        }
        .frame(height: chartH)
        .accessibilityElement()
        .accessibilityLabel("Your wave went from \(before) to \(after)")
    }

    private func label(_ v: Int) -> some View {
        Text("\(v)").font(.system(size: 15, weight: .heavy)).foregroundStyle(Ocean.sandInk)
            .frame(width: 20).fixedSize()
    }
}
