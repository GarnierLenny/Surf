import FamilyControls
import SwiftUI

// The first run: eleven steps that dive from the sky to the seabed, then rise to the
// surface. 1.0's copy, word for word, plus 2.0's Guard and check-in steps (canvas 1.5,
// 1.6): setting up the triggers is part of arriving.

/// Your reasons, each with its SF Symbol for the chip.
private let reasonsList: [(text: String, symbol: String)] = [
    ("Reclaim my time", "clock"), ("Sleep better", "moon"), ("Save money", "banknote"),
    ("Feel in control", "steeringwheel"), ("My health", "heart"), ("Be present", "sun.max"),
    ("Self-respect", "figure.stand"), ("Less anxiety", "wind"),
]

/// How you usually feel just before (11.4), each with its SF Symbol.
private let feelingsList: [(text: String, symbol: String)] = [
    ("Bored", "hourglass"), ("Stressed", "bolt"), ("Lonely", "person"), ("Tired", "battery.25"),
    ("Anxious", "waveform.path.ecg"), ("Restless", "arrow.triangle.2.circlepath"), ("Celebrating", "party.popper"),
    ("Not sure", "questionmark"),
]

/// 11.4's title says your answer back to you.
private let hardestTitle: [TimeBucket: String] = [
    .morning: "In the morning.", .midday: "Around midday.", .evening: "In the evening.",
    .late: "Late at night.", .allday: "All day long.",
]

private let timePhrase: [TimeBucket: String] = [
    .morning: "in the morning", .midday: "around midday", .evening: "in the evening",
    .late: "late at night", .allday: "all day long",
]

private enum Step: CaseIterable { case feel, urges, timing, guardApps, checkIns, why, vision, future, mirror, privacy, arrival }

/// Each step's ink, matched to the sea behind it: dark ink on the sky, light in the
/// water, sand ink on the seabed.
private struct Scheme { let ink, inkDim, accent, line, inputBg: Color }
private let schemes: [Scheme] = [
    Scheme(ink: Color(hex: 0x0a2a3a), inkDim: Color(hex: 0x35617a), accent: Color(hex: 0x0e6f96), line: Color(hex: 0xa9cfe0), inputBg: Color(hex: 0xeef6fa)),
    Scheme(ink: Color(hex: 0xf2fbfe), inkDim: Color(hex: 0xcfeaf4), accent: Color(hex: 0x7fe6f2), line: .rgba(255, 255, 255, 0.35), inputBg: .rgba(4, 24, 36, 0.45)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xb9d6e4), accent: Color(hex: 0x6fddee), line: .rgba(255, 255, 255, 0.3), inputBg: .rgba(4, 22, 32, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xb0cddc), accent: Color(hex: 0x62d7ea), line: .rgba(255, 255, 255, 0.28), inputBg: .rgba(4, 21, 31, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xadcad9), accent: Color(hex: 0x5ed4e8), line: .rgba(255, 255, 255, 0.27), inputBg: .rgba(4, 20, 30, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xa9c6d6), accent: Color(hex: 0x5ad1e6), line: .rgba(255, 255, 255, 0.26), inputBg: .rgba(4, 20, 30, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0x9fbccc), accent: Color(hex: 0x5ad1e6), line: .rgba(255, 255, 255, 0.22), inputBg: .rgba(5, 18, 28, 0.55)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0x8fb0c6), accent: Color(hex: 0x5ad1e6), line: Color(hex: 0x1b4761), inputBg: Color(hex: 0x0f2c40)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0x8fb0c6), accent: Color(hex: 0x5ad1e6), line: Color(hex: 0x163a50), inputBg: Color(hex: 0x0d2636)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0x8fb0c6), accent: Color(hex: 0x5ad1e6), line: Color(hex: 0x12303f), inputBg: Color(hex: 0x0b2230)),
    Scheme(ink: Color(hex: 0x241704), inkDim: Color(hex: 0x5a4522), accent: Color(hex: 0x0e6f57), line: Color(hex: 0xb8974e), inputBg: Color(hex: 0xf0e2b0)),
]

struct OnboardingView: View {
    @Bindable var store: Store
    let sea: Sea
    let guardModel: GuardModel
    /// Back at the surface; `ride` = go straight into a wave.
    let onSurface: (_ ride: Bool) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index = 0
    @State private var shown: Int? // the step on screen; nil mid-dive
    @State private var dir: Double = 1
    @State private var diving = false
    @State private var surfacing = false
    @State private var noteText = ""
    @State private var felt = false // the first wave under your thumb has passed
    @State private var waveStage: String? // what that wave is doing, while you hold it
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var guardProblem: String?
    @State private var checkInProblem: String?

    private let steps = Step.allCases
    private var sc: Scheme { schemes[min(index, schemes.count - 1)] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !surfacing {
                // The chrome fades out during each plunge.
                TimelineView(.animation) { tl in
                    HStack(spacing: 16) {
                        HStack(spacing: 5) {
                            ForEach(steps.indices, id: \.self) { i in
                                Capsule().fill(i <= index ? sc.accent : sc.line).frame(height: 3)
                            }
                        }
                        .accessibilityElement()
                        .accessibilityLabel("Step \(index + 1) of \(steps.count)")
                        Button(action: skip) {
                            Text("Skip").surf(15, .semibold).foregroundStyle(sc.inkDim).padding(12)
                        }
                        .buttonStyle(Bare())
                        .padding(-12)
                    }
                    .opacity(1 - sea.surge.at(tl.date.ms))
                }
            }
            ZStack {
                if let s = shown, !surfacing {
                    stepView(steps[s])
                        .id(s)
                        .transition(.asymmetric(
                            insertion: AnyTransition.offset(y: dir * 34).combined(with: .opacity)
                                .animation(.timingCurve(0.215, 0.61, 0.355, 1, duration: 0.34)),
                            removal: AnyTransition.offset(y: -dir * 34).combined(with: .opacity)
                                .animation(.timingCurve(0.55, 0.055, 0.675, 0.19, duration: 0.24))))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(.horizontal, 28)
        .padding(.top, 16)
        .padding(.bottom, 24)
        .onAppear {
            // Start the journey at the sky: rise to it from wherever the sea is.
            sea.surge.set(0)
            sea.direction = -1
            dir = -1
            sea.depth.to(depth(0), 1500, Easing.inOutCubic)
            withAnimation { shown = 0 }
        }
        .familyActivityPicker(headerText: "Pick the app that pulls you.",
                              footerText: freeGuardedApps == 1 ? "Surf guards one app." : nil,
                              isPresented: $picking, selection: $draft)
        .onChange(of: picking) { _, open in
            guard !open, draft != guardModel.selection else { return }
            if guardModel.guardApps(draft) {
                guardProblem = nil
                Haptic.success()
            } else {
                guardProblem = "One app for now. Pick the one that pulls you most."
                draft = guardModel.selection
            }
        }
    }

    // MARK: Moving between steps

    /// From the surface (the water you touch first) down to the seabed.
    private func depth(_ i: Int) -> Double {
        DiveScene.surfaceDepth + (1 - DiveScene.surfaceDepth) * Double(i) / Double(steps.count - 1)
    }

    private func go(_ delta: Int) {
        guard !diving else { return }
        let target = index + delta
        guard steps.indices.contains(target) else { return }
        sea.direction = Double(delta)
        dir = Double(delta)
        Haptic.impact(delta > 0 ? .medium : .light)
        let d = depth(target)
        if reduceMotion {
            sea.depth.to(d, 420, Easing.inOutCubic)
            DispatchQueue.main.async { withAnimation { index = target; shown = target } }
            if steps[target] == .guardApps { store.s.guardIntroSeen = true }
            return
        }
        diving = true
        // Let the new direction reach the transition before the step leaves.
        DispatchQueue.main.async { withAnimation { shown = nil } }
        sea.surge.run([.init(to: 1, ms: 320, ease: Easing.inCubic), .init(to: 0, ms: 360, ease: Easing.outCubic)])
        sea.depth.to(d, 680, Easing.inOutCubic)
        Task {
            try? await Task.sleep(for: .milliseconds(560))
            index = target
            withAnimation { shown = target }
            diving = false
            // Seen here, the Guard doesn't need its own introduction after the first run.
            if steps[target] == .guardApps { store.s.guardIntroSeen = true }
        }
    }

    /// Rise from the seabed back to the surface, then into your first wave (or home).
    private func rise(ride: Bool) {
        Haptic.success()
        if !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { store.addFutureNote(noteText, origin: "calm") }
        surface(after: 2600, ride: ride)
    }

    private func skip() { surface(after: 1100, ride: false) }

    private func turnOnCheckIns() {
        Haptic.selection()
        Task {
            if await CheckIns.enable(store) {
                checkInProblem = nil
                Haptic.success()
                go(1)
            } else {
                checkInProblem = "Notifications are off for Surf. You can allow them later in the Settings app."
            }
        }
    }

    /// Apple's Screen Time permission, then Apple's app picker.
    private func chooseApp() {
        Haptic.selection()
        Task {
            guard await guardModel.authorize() else {
                guardProblem = "Surf needs Screen Time permission for this. You can set it up later from You."
                return
            }
            draft = guardModel.selection
            picking = true
        }
    }

    private func surface(after ms: Double, ride: Bool) {
        withAnimation(.easeInOut(duration: 0.25)) { surfacing = true }
        sea.direction = -1
        sea.depth.to(DiveScene.surfaceDepth, ms, Easing.inOutCubic)
        Task {
            try? await Task.sleep(for: .milliseconds(ms))
            onSurface(ride)
        }
    }

    // MARK: Copy helpers

    private var urgesSentence: String {
        let l = store.s.selectedUrges.map(\.doing)
        switch l.count {
        case 0: return "the pulls that catch you"
        case 1: return l[0]
        case 2: return "\(l[0]) and \(l[1])"
        default: return l.dropLast().joined(separator: ", ") + ", and " + l[l.count - 1]
        }
    }

    private var hardest: String? { CheckIns.hardest(store.s).flatMap { timePhrase[$0] } }

    /// From 11.4's two answers: " It’s hardest late at night, often when you’re tired or lonely."
    private var whenLine: String {
        let felt = store.s.feelings.filter { $0 != "Not sure" }.map { $0.lowercased() }
        let often = felt.count < 2 ? felt.first : felt.dropLast().joined(separator: ", ") + " or " + felt[felt.count - 1]
        let also = CheckIns.times(store.s).dropFirst().compactMap { timePhrase[$0] }
        let too = also.isEmpty ? "" : ", and \(also.joined(separator: " and ")) too"
        switch (hardest, often) {
        case let (h?, f?): return " It’s hardest \(h)\(too), often when you’re \(f)."
        case let (h?, nil): return " It’s hardest \(h)\(too)."
        case let (nil, f?): return " It often comes when you’re \(f)."
        default: return ""
        }
    }

    private var whyLine: String {
        let t = store.s.whyText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return "You said: “\(t)”." }
        if let r = store.s.reasons.first { return "You want to \(r.lowercased())." }
        return ""
    }

    // MARK: Steps

    @ViewBuilder private func stepView(_ step: Step) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 24)
            switch step {
            case .feel:
                // Once your thumb is down, the wave's stages take the title's place: up here,
                // not under your thumb. The title keeps its room, so the ring never moves.
                ZStack(alignment: .topLeading) {
                    VStack(alignment: .leading, spacing: 0) {
                        h1(felt ? "It passed." : "An urge\nis a wave.")
                        lede(felt ? "Every wave goes down, and you just rode your first. This ocean is yours now. Every wave you ride brings it to life."
                                  : "Put your thumb on the water and feel one rise. Don’t do anything. Just watch.")
                    }
                    .opacity(waveStage == nil ? 1 : 0)
                    if let waveStage {
                        Text(waveStage).surf(32, .heavy, lh: 36).tracking(-0.4).foregroundStyle(sc.ink)
                            .id(waveStage)
                            .transition(.opacity)
                    }
                }
                .animation(.easeInOut(duration: 0.4), value: waveStage)
                FeelWave(sea: sea, stage: $waveStage) { withAnimation(.easeInOut(duration: 0.5)) { felt = true } }
                    .frame(maxWidth: .infinity, minHeight: 320)
            case .urges:
                kicker("What you ride")
                h1("What do you\nwant to surf?")
                hint("Pick any. You can change this later.")
                Flow(spacing: 10) {
                    ForEach(UrgeType.allCases) { u in
                        chip(u.label, icon: u.symbol, on: store.s.selectedUrges.contains(u)) { store.toggleUrge(u) }
                    }
                }
                .padding(.top, 22)
            case .timing:
                // 11.4: one answer for every urge. Drag the sun to your hardest time; past
                // evening it sets and the moon takes over. Then the human question.
                SunArc(times: CheckIns.times(store.s)) { store.setTimes($0) }
                kicker("When it hits").padding(.top, 24)
                h1(CheckIns.hardest(store.s).flatMap { hardestTitle[$0] } ?? "When is it hardest?")
                    .lineLimit(1).minimumScaleFactor(0.6)
                hint("Drag the sun to your hardest time. Tap any other time it hits.")
                Text("How do you usually feel just before?").surf(17, .bold).foregroundStyle(sc.ink).padding(.top, 24)
                Flow(spacing: 10) {
                    ForEach(feelingsList, id: \.text) { f in
                        chip(f.text, icon: f.symbol, on: store.s.feelings.contains(f.text)) { store.toggleFeeling(f.text) }
                    }
                }
                .padding(.top, 12)
            case .guardApps:
                kicker("Guard your apps")
                h1("Meet the urge\nwhere it starts.")
                lede("Pick the app that pulls you. When you open it, Surf steps in first, and you choose: ride the wave, or carry on.")
                if let app = guardModel.app {
                    HStack(spacing: 12) {
                        Label(app).labelStyle(.titleAndIcon).font(.system(size: 17, weight: .bold)).foregroundStyle(sc.ink)
                        Spacer(minLength: 8)
                        Text("Guarded").surf(13, .heavy).foregroundStyle(sc.accent)
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 16).fill(sc.inputBg))
                    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(sc.line, lineWidth: 1))
                    .padding(.top, 22)
                }
                if let guardProblem { hint(guardProblem) }
                hint("Apple shows the picker. Surf never learns which app you chose, and nothing leaves your phone.")
            case .checkIns:
                kicker("A gentle check-in")
                h1("Once a day,\nat your hardest time.")
                lede("Around \(CheckIns.label(store.s.checkIn ?? CheckIns.minutes(for: CheckIns.hardest(store.s)))), Surf checks in once. One tap opens a wave. It skips days you’ve already ridden, and goes quiet if you’re away.")
                if store.s.checkIn != nil { hint("On. You can change the time from You.") }
                if let checkInProblem { hint(checkInProblem) }
            case .why:
                kicker("Your why")
                h1("What’s this for?")
                Flow(spacing: 10) {
                    ForEach(reasonsList, id: \.text) { r in
                        chip(r.text, icon: r.symbol, on: store.s.reasons.contains(r.text)) { store.toggleReason(r.text) }
                    }
                }
                .padding(.top, 22)
                input("In your words (optional)", text: $store.s.whyText, tall: false)
            case .vision:
                kicker("What you get back")
                h1("Picture what\ncomes back.")
                lede("The hours you don’t lose. The clearer mornings. The money you don’t spend without thinking. The version of you that feels a little more free.")
            case .future:
                kicker("A note for the hard moment")
                h1("Write to your\nfuture self.")
                lede("When an urge is at its peak, we’ll show you this. From the calm you, to the you in the middle of one.")
                input("You’ve got this. Remember why you started…", text: $noteText, tall: true)
            case .mirror:
                kicker("Here’s what we heard")
                h1("This is you,\nright now.")
                lede("You’re here to ride \(urgesSentence).\(whenLine) \(whyLine)")
                lede("We’ll be here for those moments. No fixing, no judging. Just the wave, and you, riding it.").padding(.top, -2)
            case .privacy:
                kicker("Yours alone")
                h1("Nothing ever\nleaves your phone.")
                lede("No account, no cloud, no tracking. Your waves, your notes, your why: stored only here.")
            case .arrival:
                kicker("You’ve seen the deep")
                h1("Now ride your\nfirst wave.")
                lede("Rise to the surface, then 90 seconds of breathing with the sea. If an urge is here right now, ride that one.")
            }
            Spacer(minLength: 24)
            if step != .feel || felt { footer(for: step) }
            // People often install mid-craving: help first, setup later.
            if step == .feel || step == .arrival || (step == .guardApps && guardModel.app == nil)
                || (step == .checkIns && store.s.checkIn == nil) {
                Button {
                    switch step {
                    case .feel: surface(after: 1100, ride: true)
                    case .guardApps, .checkIns: go(1)
                    default: rise(ride: false)
                    }
                } label: {
                    Text(step == .feel ? "An urge right now? Ride a wave first"
                         : step == .guardApps || step == .checkIns ? "Not now" : "Not now, take me to the surface")
                        .surf(15, .semibold).foregroundStyle(step == .feel ? Color.white.opacity(0.8) : sc.inkDim)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                }
                .buttonStyle(Bare())
                .padding(.top, 4).padding(.bottom, -12)
            }
        }
    }

    @ViewBuilder private func footer(for step: Step) -> some View {
        let label: String = switch step {
        case .feel: "Make it mine"
        case .future: noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Skip this" : "Save it"
        case .arrival: "Ride my first wave"
        case .guardApps: guardModel.app == nil ? "Choose an app" : "Continue"
        case .checkIns: store.s.checkIn == nil ? "Turn on check-ins" : "Continue"
        default: "Continue"
        }
        HStack(spacing: 12) {
            if index > 0 {
                Button { go(-1) } label: {
                    Text("Back").surf(16, .bold).foregroundStyle(sc.inkDim).padding(.horizontal, 14).frame(maxHeight: .infinity)
                }
                .buttonStyle(Bare())
            }
            CTA(title: label, color: step == .feel ? Ocean.crest : sc.accent) { // the first step's button sits on the water
                if step == .arrival { rise(ride: true) }
                else if step == .guardApps && guardModel.app == nil { chooseApp() }
                else if step == .checkIns && store.s.checkIn == nil { turnOnCheckIns() }
                else { go(1) }
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func kicker(_ t: String) -> some View { Kicker(text: t, color: sc.accent) }

    private func h1(_ t: String) -> some View {
        Text(t).surf(40, .heavy, lh: 44).tracking(-0.5).foregroundStyle(sc.ink)
    }

    private func lede(_ t: String) -> some View {
        Text(t).surf(18, lh: 27).foregroundStyle(sc.inkDim).padding(.top, 16)
    }

    private func hint(_ t: String) -> some View {
        Text(t).surf(14, .semibold).foregroundStyle(sc.inkDim).padding(.top, 12)
    }

    private func chip(_ label: String, icon: String? = nil, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button {
            Haptic.selection()
            action()
        } label: {
            HStack(spacing: 7) {
                if let icon { Image(systemName: icon).font(.system(size: 15, weight: .semibold)).accessibilityHidden(true) }
                Text(label).surf(16, .semibold)
            }
                .foregroundStyle(on ? Ocean.bgDeep : sc.ink)
                .padding(.horizontal, 18).padding(.vertical, 11)
                .background(Capsule().fill(on ? sc.accent : .clear))
                .overlay(Capsule().strokeBorder(on ? sc.accent : sc.line, lineWidth: 1.5))
        }
        .buttonStyle(Bare())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func input(_ placeholder: String, text: Binding<String>, tall: Bool) -> some View {
        TextField("", text: text, prompt: Text(placeholder).foregroundStyle(sc.inkDim), axis: .vertical)
            .surf(17)
            .foregroundStyle(sc.ink)
            .tint(sc.accent)
            .lineLimit(tall ? 4...8 : 1...4)
            .padding(16)
            .frame(minHeight: tall ? 120 : 52, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 16).fill(sc.inputBg))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(sc.line, lineWidth: 1))
            .padding(.top, 20)
    }
}

// MARK: - 11.4 The sun's arc

/// Drag the sun along its arc to your hardest time; past evening it sets and the moon takes
/// over. Each time stop ticks under your finger, and the sky follows the hour.
private struct SunArc: View {
    /// When it hits, the hardest first: the sun sits there, the others are lit.
    let times: [TimeBucket]
    let onChange: ([TimeBucket]) -> Void
    @State private var drag: Double? // where your finger holds the sun, 0…1 along the arc

    static let stops: [(bucket: TimeBucket, label: String, t: Double)] = [
        (.morning, "Morning", 0.15), (.midday, "Midday", 0.5), (.evening, "Evening", 0.83), (.late, "Late night", 0.96),
    ]
    static let pad = 28.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let at = { (x: Double) in min(max((x - Self.pad) / (w - 2 * Self.pad), 0), 1) }
            SkyArc(t: drag ?? Self.stops.first { $0.bucket == times.first }?.t ?? 0.03, lit: Set(times.dropFirst()))
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        guard drag != nil || abs(g.translation.width) > 6 else { return } // a tap, so far
                        drag = at(g.location.x)
                        let near = Self.stops.min { abs($0.t - drag!) < abs($1.t - drag!) }!.bucket
                        if near != times.first {
                            Haptic.selection()
                            onChange([near] + times.dropFirst().filter { $0 != near })
                        }
                    }
                    .onEnded { g in
                        if drag == nil { tap(at(g.location.x)) }
                        withAnimation(.spring(duration: 0.4, bounce: 0.15)) { drag = nil }
                    })
        }
        .frame(height: 200)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .accessibilityElement()
        .accessibilityLabel("Your hardest time")
        .accessibilityValue(Self.stops.first { $0.bucket == times.first }?.label ?? "Not set")
        .accessibilityAdjustableAction { dir in
            let i = Self.stops.firstIndex { $0.bucket == times.first } ?? -1
            let b = Self.stops[dir == .increment ? min(i + 1, 3) : max(i - 1, 0)].bucket
            onChange([b] + times.dropFirst().filter { $0 != b })
        }
        .accessibilityActions {
            ForEach(Self.stops.filter { $0.bucket != times.first }, id: \.label) { s in
                Button(times.contains(s.bucket) ? "Not \(s.label.lowercased()) too" : "\(s.label) too") { toggle(s.bucket) }
            }
        }
    }

    /// A tap on a time: the first one sets the sun; after that it lights up, or goes out.
    private func tap(_ t: Double) {
        guard let s = Self.stops.min(by: { abs($0.t - t) < abs($1.t - t) }), abs(s.t - t) < 0.1,
              s.bucket != times.first else { return }
        Haptic.selection()
        times.isEmpty ? onChange([s.bucket]) : toggle(s.bucket)
    }

    private func toggle(_ b: TimeBucket) {
        onChange(times.contains(b) ? times.filter { $0 != b } : times + [b])
    }
}

/// The window of sky: dawn, noon, sunset or night, with the sun (or moon) at `t`.
private struct SkyArc: View, Animatable {
    var t: Double
    let lit: Set<TimeBucket> // the other times it hits
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    // The sky's top and horizon colours through the day.
    private static let skies: [(t: Double, top: SIMD3<Double>, low: SIMD3<Double>)] = [
        (0, [0.36, 0.55, 0.78], [0.98, 0.80, 0.66]), (0.5, [0.29, 0.62, 0.87], [0.74, 0.89, 0.96]),
        (0.83, [0.33, 0.33, 0.58], [0.96, 0.62, 0.44]), (0.94, [0.04, 0.08, 0.18], [0.13, 0.21, 0.35]),
        (1, [0.04, 0.08, 0.18], [0.13, 0.21, 0.35]),
    ]
    private static let stars: [(x: Double, y: Double, r: Double)] = [
        (0.08, 0.2, 1.2), (0.17, 0.55, 0.9), (0.26, 0.12, 1), (0.34, 0.4, 1.3), (0.43, 0.22, 0.8), (0.55, 0.5, 1),
        (0.62, 0.15, 1.2), (0.71, 0.35, 0.9), (0.8, 0.1, 1.1), (0.88, 0.45, 0.8), (0.94, 0.25, 1.2), (0.48, 0.65, 0.9),
    ]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, pad = SunArc.pad, horizon = h - 30
            let night = min(max((t - 0.86) / 0.08, 0), 1) // the sun has set, the moon is up
            let control = CGPoint(x: w / 2, y: 2 * 26 - horizon) // the arc tops out 26pt from the top
            func point(_ u: Double) -> CGPoint {
                let a = (1 - u) * (1 - u), b = 2 * u * (1 - u), c = u * u
                return CGPoint(x: a * pad + b * control.x + c * (w - pad), y: (a + c) * horizon + b * control.y)
            }
            let i = max(Self.skies.firstIndex { $0.t > t } ?? Self.skies.count - 1, 1)
            let (s0, s1) = (Self.skies[i - 1], Self.skies[i])
            let f = min(max((t - s0.t) / (s1.t - s0.t), 0), 1)
            let topV = s0.top + (s1.top - s0.top) * f, lowV = s0.low + (s1.low - s0.low) * f
            let top = color(topV), low = color(lowV)

            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [top, low]), startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
            for s in Self.stars where night > 0 {
                ctx.fill(Path(ellipseIn: CGRect(x: s.x * w - s.r, y: s.y * horizon - s.r, width: 2 * s.r, height: 2 * s.r)),
                         with: .color(.white.opacity(0.85 * night)))
            }
            let arc = Path { p in
                p.move(to: point(0))
                p.addQuadCurve(to: point(1), control: control)
            }
            ctx.stroke(arc, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 7]))
            // Each stop's name sits inside the arc; the one under the sun steps aside (the title says it).
            var labels = ctx
            labels.addFilter(.shadow(color: .black.opacity(0.35), radius: 2, y: 1))
            for s in SunArc.stops {
                let q = point(s.t), clear = min(abs(s.t - t) * 9, 1), on = lit.contains(s.bucket)
                let glow = s.bucket == .late ? Color(red: 0.9, green: 0.93, blue: 0.96) : Color(red: 1, green: 0.9, blue: 0.63)
                if on {
                    ctx.fill(Path(ellipseIn: CGRect(x: q.x - 15, y: q.y - 15, width: 30, height: 30)), with: .color(glow.opacity(0.3)))
                    ctx.fill(Path(ellipseIn: CGRect(x: q.x - 8, y: q.y - 8, width: 16, height: 16)), with: .color(glow))
                } else {
                    ctx.fill(Path(ellipseIn: CGRect(x: q.x - 4, y: q.y - 4, width: 8, height: 8)), with: .color(.white.opacity(0.6)))
                }
                let gap = on ? 18.0 : 12.0
                let (at, anchor): (CGPoint, UnitPoint) = s.t < 0.4 ? (CGPoint(x: q.x + gap, y: q.y), .leading)
                    : s.t > 0.6 ? (CGPoint(x: q.x - gap, y: q.y), .trailing) : (CGPoint(x: q.x, y: q.y + gap), .top)
                labels.draw(Text(s.label).font(.system(size: 12, weight: on ? .heavy : .bold)).foregroundColor(.white.opacity((on ? 1 : 0.8) * clear)),
                            at: at, anchor: anchor)
            }
            // The water below the horizon darkens with the night.
            let sea = Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon))
            ctx.fill(sea, with: .color(color(SIMD3(0.18, 0.56, 0.66) + (SIMD3(0.08, 0.19, 0.29) - SIMD3(0.18, 0.56, 0.66)) * night)))
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: 0, y: horizon))
                p.addLine(to: CGPoint(x: w, y: horizon))
            }, with: .color(.white.opacity(0.75)), lineWidth: 2.5)

            // The sun, or past evening the moon, with a ring that says "drag me".
            let c = point(t)
            let disc = { (r: Double) in CGRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r) }
            ctx.fill(Path(ellipseIn: disc(32)), with: .color(Color(red: 1, green: 0.91, blue: 0.66).opacity(0.3 * (1 - night))))
            ctx.fill(Path(ellipseIn: disc(16)), with: .color(Color(red: 1, green: 0.9, blue: 0.63).opacity(1 - night)))
            ctx.fill(Path(ellipseIn: disc(28)), with: .color(Color(red: 0.9, green: 0.93, blue: 0.96).opacity(0.15 * night)))
            ctx.fill(Path(ellipseIn: disc(14)), with: .color(Color(red: 0.9, green: 0.93, blue: 0.96).opacity(night)))
            let behind = color(topV + (lowV - topV) * min(max(c.y / horizon, 0), 1)) // the sky right there cuts the crescent
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 6, y: c.y - 19, width: 26, height: 26)), with: .color(behind.opacity(night)))
            ctx.stroke(Path(ellipseIn: disc(23)), with: .color(.white.opacity(0.9)), lineWidth: 2)
        }
    }

    private func color(_ v: SIMD3<Double>) -> Color { Color(red: v.x, green: v.y, blue: v.z) }
}
