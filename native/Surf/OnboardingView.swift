import FamilyControls
import ManagedSettings
import SwiftUI

// The first run: ten steps that dive from the sky to the seabed, then rise to the
// surface. 1.0's copy, word for word, plus 2.0's Guard and check-in steps (canvas 1.5,
// 1.6): setting up the triggers is part of arriving.

/// Your reasons: the chip, its SF Symbol, and how it reads after "You want to".
private let reasonsList: [(text: String, symbol: String, wish: String)] = [
    ("Reclaim my time", "clock", "reclaim your time"), ("Sleep better", "moon", "sleep better"),
    ("Save money", "banknote", "save money"), ("Feel in control", "steeringwheel", "feel in control"),
    ("My health", "heart", "look after your health"), ("Be present", "sun.max", "be present"),
    ("Self-respect", "figure.stand", "respect yourself"), ("Less anxiety", "wind", "feel less anxious"),
]

/// How you usually feel just before (11.4), each with its SF Symbol.
private let feelingsList: [(text: String, symbol: String)] = [
    ("Bored", "hourglass"), ("Stressed", "bolt"), ("Lonely", "person"), ("Tired", "battery.25"),
    ("Anxious", "waveform.path.ecg"), ("Restless", "arrow.triangle.2.circlepath"), ("Celebrating", "party.popper"),
    ("Not sure", "questionmark"),
]

/// When it hits (11.4), each with its SF Symbol.
private let timesList: [(bucket: TimeBucket, text: String, symbol: String)] = [
    (.morning, "Morning", "sunrise"), (.midday, "Midday", "sun.max"), (.evening, "Evening", "sunset"),
    (.late, "Late night", "moon.stars"), (.allday, "All day", "clock"),
]

private let timePhrase: [TimeBucket: String] = [
    .morning: "in the morning", .midday: "around midday", .evening: "in the evening",
    .late: "late at night", .allday: "all day long",
]

private enum Step: CaseIterable { case feel, urges, timing, before, guardApps, checkIns, why, future, mirror, arrival }

/// Each step's ink, matched to the sea behind it: dark ink on the sky, light in the
/// water, sand ink on the seabed.
private struct Scheme { let ink, inkDim, accent, line, inputBg: Color }
private let schemes: [Scheme] = [
    Scheme(ink: Color(hex: 0x0a2a3a), inkDim: Color(hex: 0x35617a), accent: Color(hex: 0x0e6f96), line: Color(hex: 0xa9cfe0), inputBg: Color(hex: 0xeef6fa)),
    Scheme(ink: Color(hex: 0xf2fbfe), inkDim: Color(hex: 0xcfeaf4), accent: Color(hex: 0x7fe6f2), line: .rgba(255, 255, 255, 0.35), inputBg: .rgba(4, 24, 36, 0.45)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xb9d6e4), accent: Color(hex: 0x6fddee), line: .rgba(255, 255, 255, 0.3), inputBg: .rgba(4, 22, 32, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xb4d2e0), accent: Color(hex: 0x68daec), line: .rgba(255, 255, 255, 0.29), inputBg: .rgba(4, 22, 32, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xb0cddc), accent: Color(hex: 0x62d7ea), line: .rgba(255, 255, 255, 0.28), inputBg: .rgba(4, 21, 31, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xadcad9), accent: Color(hex: 0x5ed4e8), line: .rgba(255, 255, 255, 0.27), inputBg: .rgba(4, 20, 30, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0xa9c6d6), accent: Color(hex: 0x5ad1e6), line: .rgba(255, 255, 255, 0.26), inputBg: .rgba(4, 20, 30, 0.5)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0x8fb0c6), accent: Color(hex: 0x5ad1e6), line: Color(hex: 0x1b4761), inputBg: Color(hex: 0x0f2c40)),
    Scheme(ink: Color(hex: 0xeaf4fb), inkDim: Color(hex: 0x8fb0c6), accent: Color(hex: 0x5ad1e6), line: Color(hex: 0x163a50), inputBg: Color(hex: 0x0d2636)),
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
    @FocusState private var noteFocused: Bool
    @State private var sealing = false // 11.6: the note rolls into its bottle…
    @State private var sunk = false    // …which sinks to the peak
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

    /// From 11.4 and 11.5: " It hits in the evening and late at night, often when you’re lonely or tired."
    private var whenLine: String {
        let when = TimeBucket.allCases.filter(store.times.contains).compactMap { timePhrase[$0] }
        let felt = store.s.feelings.filter { $0 != "Not sure" }.map { $0.lowercased() }
        switch (joined(when, "and"), joined(felt, "or")) {
        case let (w?, f?): return " It hits \(w), often when you’re \(f)."
        case let (w?, nil): return " It hits \(w)."
        case let (nil, f?): return " It often comes when you’re \(f)."
        default: return ""
        }
    }

    /// 11.5's lanterns: your reasons in the order you picked them, then "" for your own words.
    private var lanterns: [String] {
        store.s.reasons + (store.s.whyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? [] : [""])
    }

    /// "a", "a and b", "a, b and c"; nil when there is nothing to say.
    private func joined(_ items: [String], _ word: String) -> String? {
        items.count < 2 ? items.first : items.dropLast().joined(separator: ", ") + " \(word) " + items[items.count - 1]
    }

    private var whyLine: String {
        let t = store.s.whyText.trimmingCharacters(in: .whitespacesAndNewlines)
        if !t.isEmpty { return "You said: “\(t)”." }
        if let w = firstWish { return "You want to \(w)." }
        return ""
    }

    /// Your first reason, as it reads after "You want to".
    private var firstWish: String? {
        store.s.reasons.first.map { r in reasonsList.first { $0.text == r }?.wish ?? r.lowercased() }
    }

    /// 11.6's paper speaks in your words before you write any.
    private var notePlaceholder: String {
        firstWish.map { "You want to \($0). Remember that, right now." } ?? "You’ve got this. Remember why you started…"
    }

    private var noteEmpty: Bool { noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    /// 11.6: the note rolls into a bottle that sinks to the peak, then the dive goes on.
    private func seal() {
        noteFocused = false
        guard !reduceMotion else { return go(1) }
        Haptic.impact(.soft)
        withAnimation(.easeIn(duration: 0.3)) { sealing = true }
        withAnimation(.easeInOut(duration: 0.9).delay(0.25)) { sunk = true }
        Task {
            try? await Task.sleep(for: .milliseconds(1250))
            Haptic.impact(.soft)
            try? await Task.sleep(for: .milliseconds(450))
            go(1)
            try? await Task.sleep(for: .milliseconds(900))
            sealing = false // ready again if you come back to it
            sunk = false
        }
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
                hint("Only this phone will ever know what you pick.").padding(.top, 8)
            case .timing:
                // 11.4: one answer for every urge; the sky shows what you pick.
                SkyArc(times: store.times)
                    .animation(.easeInOut(duration: 0.6), value: store.times)
                    .padding(.bottom, 24)
                kicker("When it hits")
                h1("When does it\nhit hardest?")
                hint("Pick any.")
                Flow(spacing: 10) {
                    ForEach(timesList, id: \.text) { x in
                        chip(x.text, icon: x.symbol, on: store.times.contains(x.bucket)) { store.toggleTime(x.bucket) }
                    }
                }
                .padding(.top, 22)
            case .before:
                kicker("Just before")
                h1("How do you\nusually feel?")
                hint("Just before it hits. Pick any.")
                Flow(spacing: 10) {
                    ForEach(feelingsList, id: \.text) { f in
                        chip(f.text, icon: f.symbol, on: store.s.feelings.contains(f.text)) { store.toggleFeeling(f.text) }
                    }
                }
                .padding(.top, 22)
            case .guardApps:
                // One app, on purpose: blocking everything at once rarely lasts.
                AppSlot(app: guardModel.app, sc: sc, action: chooseApp)
                    .frame(maxWidth: .infinity)
                    .padding(.bottom, 28)
                kicker("Guard one app")
                h1("Start with\none app.")
                lede("Blocking everything at once rarely lasts. One is enough to begin.")
                if let guardProblem { hint(guardProblem) }
                hint("Only this phone knows which one.")
            case .checkIns:
                kicker("A gentle check-in")
                h1("Once a day,\nat your hardest time.")
                lede("Around \(CheckIns.label(store.s.checkIn ?? CheckIns.minutes(for: CheckIns.hardest(store.s)))), Surf checks in once. One tap opens a wave. It skips days you’ve already ridden, and goes quiet if you’re away.")
                if store.s.checkIn != nil { hint("On. You can change the time from You.") }
                if let checkInProblem { hint(checkInProblem) }
            case .why:
                // 11.5: each reason lights a lantern over your sea.
                LanternSky(lit: lanterns)
                    .animation(.spring(duration: 0.9, bounce: 0.2), value: lanterns)
                    .padding(.bottom, 24)
                kicker("Your why")
                h1("What’s this for?")
                hint("Each one you pick lights a lantern over your sea.")
                Flow(spacing: 10) {
                    ForEach(reasonsList, id: \.text) { r in
                        chip(r.text, icon: r.symbol, on: store.s.reasons.contains(r.text)) { store.toggleReason(r.text) }
                    }
                }
                .padding(.top, 22)
                input("In your words (optional)", text: $store.s.whyText, tall: false)
            case .future:
                kicker("A note for the hard moment")
                h1("Write to your\nfuture self.")
                lede("Seal it, and it waits for you at the peak of every wave.")
                TextField("", text: $noteText, prompt: Text(notePlaceholder).foregroundStyle(Color(hex: 0x43321a).opacity(0.45)), axis: .vertical)
                    .font(.system(size: 18, weight: .semibold, design: .serif))
                    .foregroundStyle(Color(hex: 0x43321a))
                    .tint(Color(hex: 0x8a5a1e))
                    .lineLimit(3...6)
                    .focused($noteFocused)
                    .padding(18)
                    .frame(maxWidth: .infinity, minHeight: 120, alignment: .topLeading)
                    .background(RoundedRectangle(cornerRadius: 18).fill(Color(hex: 0xfff3d6))
                        .shadow(color: Color(hex: 0x03101a).opacity(0.35), radius: 12, y: 8))
                    .rotationEffect(.degrees(-1.5))
                    .scaleEffect(sealing ? 0.2 : 1)
                    .opacity(sealing ? 0 : 1)
                    .padding(.top, 20)
                PeakLine(bottle: sealing, landed: sunk).padding(.top, 20)
            case .mirror:
                // 11.7, the peak: everything you said, as one scene.
                YourSea(hour: CheckIns.hardest(store.s), urges: store.s.selectedUrges, reasons: store.s.reasons,
                        note: store.s.futureNotes.first != nil || !noteEmpty)
                    .padding(.bottom, 24)
                kicker("Here’s what we heard")
                h1("This is you,\nright now.")
                lede("You’re here to ride \(urgesSentence).\(whenLine) \(whyLine)")
                lede("We’ll be here for those moments. No fixing, no judging. Just the wave, and you, riding it.").padding(.top, -2)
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
        case .future: noteEmpty ? "Skip this" : "Seal it"
        case .mirror: "That’s me"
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
                else if step == .future && !noteEmpty { seal() }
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

// MARK: - 11.4 The sky

/// A window of sky over 11.4: each time you pick lights its sun (a moon late at night), and the
/// sky takes the hour of your latest pick. Only a picture: the chips are the answer.
private struct SkyArc: View, Animatable {
    var t: Double // the sky's hour, 0…1 along the arc
    let lit: Set<TimeBucket>
    var animatableData: Double {
        get { t }
        set { t = newValue }
    }

    static let stops: [(bucket: TimeBucket, label: String, t: Double)] = [
        (.morning, "Morning", 0.15), (.midday, "Midday", 0.5), (.evening, "Evening", 0.83), (.late, "Late night", 0.96),
    ]

    init(times: [TimeBucket]) {
        lit = times.contains(.allday) ? Set(Self.stops.map(\.bucket)) : Set(times)
        t = times.last.flatMap { b in Self.stops.first { $0.bucket == b }?.t } ?? 0.5
    }

    // The sky's top and horizon colours through the day.
    private static let skies: [(t: Double, top: SIMD3<Double>, low: SIMD3<Double>)] = [
        (0, [0.36, 0.55, 0.78], [0.98, 0.80, 0.66]), (0.5, [0.29, 0.62, 0.87], [0.74, 0.89, 0.96]),
        (0.83, [0.33, 0.33, 0.58], [0.96, 0.62, 0.44]), (0.94, [0.04, 0.08, 0.18], [0.13, 0.21, 0.35]),
        (1, [0.04, 0.08, 0.18], [0.13, 0.21, 0.35]),
    ]
    /// The sky at hour t: its top and horizon colours, and how much of it is night.
    static func sky(_ t: Double) -> (top: SIMD3<Double>, low: SIMD3<Double>, night: Double) {
        let i = max(skies.firstIndex { $0.t > t } ?? skies.count - 1, 1)
        let (s0, s1) = (skies[i - 1], skies[i])
        let f = min(max((t - s0.t) / (s1.t - s0.t), 0), 1)
        return (s0.top + (s1.top - s0.top) * f, s0.low + (s1.low - s0.low) * f, min(max((t - 0.86) / 0.08, 0), 1))
    }

    static let stars: [(x: Double, y: Double, r: Double)] = [
        (0.08, 0.2, 1.2), (0.17, 0.55, 0.9), (0.26, 0.12, 1), (0.34, 0.4, 1.3), (0.43, 0.22, 0.8), (0.55, 0.5, 1),
        (0.62, 0.15, 1.2), (0.71, 0.35, 0.9), (0.8, 0.1, 1.1), (0.88, 0.45, 0.8), (0.94, 0.25, 1.2), (0.48, 0.65, 0.9),
    ]

    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height, pad = 28.0, horizon = h - 26
            let (topV, lowV, night) = Self.sky(t)
            let control = CGPoint(x: w / 2, y: 2 * 26 - horizon) // the arc tops out 26pt from the top
            func point(_ u: Double) -> CGPoint {
                let a = (1 - u) * (1 - u), b = 2 * u * (1 - u), c = u * u
                return CGPoint(x: a * pad + b * control.x + c * (w - pad), y: (a + c) * horizon + b * control.y)
            }
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                Gradient(colors: [color(topV), color(lowV)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
            for s in Self.stars where night > 0 {
                ctx.fill(Path(ellipseIn: CGRect(x: s.x * w - s.r, y: s.y * horizon - s.r, width: 2 * s.r, height: 2 * s.r)),
                         with: .color(.white.opacity(0.85 * night)))
            }
            ctx.stroke(Path { p in
                p.move(to: point(0))
                p.addQuadCurve(to: point(1), control: control)
            }, with: .color(.white.opacity(0.4)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 7]))

            var labels = ctx
            labels.addFilter(.shadow(color: .black.opacity(0.35), radius: 2, y: 1))
            for s in Self.stops {
                let q = point(s.t), on = lit.contains(s.bucket)
                let disc = { (r: Double) in CGRect(x: q.x - r, y: q.y - r, width: 2 * r, height: 2 * r) }
                if on && s.bucket == .late {
                    let moon = Color(red: 0.9, green: 0.93, blue: 0.96)
                    ctx.fill(Path(ellipseIn: disc(22)), with: .color(moon.opacity(0.18)))
                    ctx.fill(Path(ellipseIn: disc(11)), with: .color(moon))
                    let behind = color(topV + (lowV - topV) * min(max(q.y / horizon, 0), 1)) // cuts the crescent
                    ctx.fill(Path(ellipseIn: CGRect(x: q.x - 4, y: q.y - 15, width: 20, height: 20)), with: .color(behind))
                } else if on {
                    let sun = Color(red: 1, green: 0.9, blue: 0.63)
                    ctx.fill(Path(ellipseIn: disc(22)), with: .color(sun.opacity(0.3)))
                    ctx.fill(Path(ellipseIn: disc(11)), with: .color(sun))
                } else {
                    ctx.fill(Path(ellipseIn: disc(4)), with: .color(.white.opacity(0.6)))
                }
                let gap = on ? 20.0 : 12.0
                let (at, anchor): (CGPoint, UnitPoint) = s.t < 0.4 ? (CGPoint(x: q.x + gap, y: q.y), .leading)
                    : s.t > 0.6 ? (CGPoint(x: q.x - gap, y: q.y), .trailing) : (CGPoint(x: q.x, y: q.y + gap), .top)
                labels.draw(Text(s.label).font(.system(size: 12, weight: on ? .heavy : .bold)).foregroundColor(.white.opacity(on ? 1 : 0.75)),
                            at: at, anchor: anchor)
            }
            // The water below the horizon darkens with the night.
            ctx.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)),
                     with: .color(color(SIMD3(0.18, 0.56, 0.66) + (SIMD3(0.08, 0.19, 0.29) - SIMD3(0.18, 0.56, 0.66)) * night)))
            ctx.stroke(Path { p in
                p.move(to: CGPoint(x: 0, y: horizon))
                p.addLine(to: CGPoint(x: w, y: horizon))
            }, with: .color(.white.opacity(0.75)), lineWidth: 2.5)
        }
        .frame(height: 180)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func color(_ v: SIMD3<Double>) -> Color { Color(red: v.x, green: v.y, blue: v.z) }
}

// MARK: - 11.5 Lanterns

/// A window of night over your sea for 11.5: each reason you pick lights a lantern that rises
/// out of the water and hangs over it, bobbing (still under Reduce Motion). Your own words light
/// one too. Only a picture: the chips are the answer.
private struct LanternSky: View {
    let lit: [String] // reasons, "" = your own words
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func slot(_ r: String) -> (x: Double, y: Double, symbol: String) {
        let i = reasonsList.firstIndex { $0.text == r } ?? reasonsList.count
        return (0.09 + Double(i) * 0.1025, i.isMultiple(of: 2) ? 0.62 : 0.3,
                i < reasonsList.count ? reasonsList[i].symbol : "quote.bubble")
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, horizon = h - 26
            TimelineView(.animation(paused: reduceMotion || lit.isEmpty)) { tl in
                let clock = tl.date.timeIntervalSinceReferenceDate
                let bob = { (x: Double) in reduceMotion ? 0 : sin(clock * 1.3 + x * 9) * 3 }
                ZStack {
                    LinearGradient(colors: [Color(hex: 0x0a142e), Color(hex: 0x22355a)], startPoint: .top, endPoint: .bottom)
                    Canvas { ctx, size in
                        for s in SkyArc.stars {
                            ctx.fill(Path(ellipseIn: CGRect(x: s.x * w - s.r, y: s.y * horizon - s.r, width: 2 * s.r, height: 2 * s.r)),
                                     with: .color(.white.opacity(0.8)))
                        }
                        ctx.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)), with: .color(Color(hex: 0x14304a)))
                        ctx.stroke(Path { p in
                            p.move(to: CGPoint(x: 0, y: horizon))
                            for i in 1...24 {
                                let x = w * Double(i) / 24
                                p.addLine(to: CGPoint(x: x, y: horizon + sin(Double(i) * 1.1 + clock * 0.8) * 1.2))
                            }
                        }, with: .color(.white.opacity(0.7)), lineWidth: 2)
                        // Each lantern's light on the water.
                        for r in lit {
                            let x = slot(r).x * w
                            ctx.fill(Path(ellipseIn: CGRect(x: x - 11, y: horizon + 7 - bob(slot(r).x) * 0.3, width: 22, height: 5)),
                                     with: .color(Color(hex: 0xffd98a).opacity(0.35)))
                        }
                    }
                    ForEach(lit, id: \.self) { r in
                        let s = slot(r)
                        Lantern(symbol: s.symbol)
                            .position(x: s.x * w, y: s.y * horizon + bob(s.x))
                            .transition(.offset(y: 70).combined(with: .opacity))
                    }
                }
            }
        }
        .frame(height: 140)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A paper lantern with your reason's sign on it.
private struct Lantern: View {
    let symbol: String

    var body: some View {
        ZStack {
            Circle().fill(Color(hex: 0xffd98a).opacity(0.25)).frame(width: 56, height: 56).blur(radius: 8)
            VStack(spacing: 0) {
                Capsule().fill(Color(hex: 0xc98f3a)).frame(width: 12, height: 4)
                RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0xffd98a)).frame(width: 26, height: 30)
                    .overlay(Image(systemName: symbol).font(.system(size: 13, weight: .bold)).foregroundStyle(Color(hex: 0x7a4a12)))
            }
        }
    }
}

// MARK: - The Guard step's one app

/// One slot, for one app: empty, it invites a tap; filled, it shows the app with the sea's
/// shield on it and what happens when it opens.
private struct AppSlot: View {
    let app: ApplicationToken?
    let sc: Scheme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 12) {
                ZStack(alignment: .bottomTrailing) {
                    RoundedRectangle(cornerRadius: 20)
                        .fill(app == nil ? Color.clear : sc.inputBg)
                        .overlay(RoundedRectangle(cornerRadius: 20)
                            .strokeBorder(sc.line, style: StrokeStyle(lineWidth: 1.5, dash: app == nil ? [5, 5] : [])))
                        .overlay {
                            if let app {
                                // Apple draws the app (Surf never sees it) and its view takes all the room
                                // it's given, so it gets a fixed size.
                                Label(app).labelStyle(.iconOnly).font(.system(size: 40)).frame(width: 56, height: 56)
                            } else {
                                Image(systemName: "plus").font(.system(size: 26, weight: .semibold)).foregroundStyle(sc.inkDim)
                            }
                        }
                        .frame(width: 84, height: 84)
                    if app != nil {
                        Image(systemName: "water.waves").font(.system(size: 13, weight: .bold)).foregroundStyle(Ocean.bgDeep)
                            .frame(width: 30, height: 30).background(Circle().fill(Ocean.crest))
                            .offset(x: 9, y: 9)
                    }
                }
                Group {
                    if let app {
                        Label(app).labelStyle(.titleOnly).font(.system(size: 15, weight: .bold)).foregroundStyle(sc.ink)
                            .lineLimit(1).frame(height: 20)
                    } else {
                        Text("The app that pulls you most").surf(15, .bold).foregroundStyle(sc.inkDim)
                    }
                }
                Text("When it opens, a wave rises first.\nYou can always carry on.")
                    .surf(13, .semibold).foregroundStyle(sc.inkDim).multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .buttonStyle(Bare())
        .accessibilityLabel(app == nil ? "Choose the app that pulls you" : "Change the guarded app")
    }
}

// MARK: - 11.6 The note in a bottle

/// Where your note waits: the peak of a wave. When you seal it, a bottle drops onto the crest.
private struct PeakLine: View {
    let bottle: Bool
    let landed: Bool
    @State private var bubbling = false

    var body: some View {
        ZStack(alignment: .top) {
            Canvas { ctx, size in
                let w = size.width, h = size.height, crest = 30.0
                var wave = Path()
                wave.move(to: CGPoint(x: 0, y: h))
                wave.addCurve(to: CGPoint(x: w / 2, y: crest), control1: CGPoint(x: w * 0.3, y: h), control2: CGPoint(x: w * 0.36, y: crest))
                wave.addCurve(to: CGPoint(x: w, y: h), control1: CGPoint(x: w * 0.64, y: crest), control2: CGPoint(x: w * 0.7, y: h))
                ctx.stroke(wave, with: .color(.white.opacity(0.35)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [3, 6]))
                ctx.fill(Path(ellipseIn: CGRect(x: w / 2 - 5, y: crest - 5, width: 10, height: 10)), with: .color(Ocean.crest))
            }
            Text("the peak").surf(11, .heavy).foregroundStyle(Ocean.crest).padding(.top, 40)
            if bottle {
                ZStack {
                    ForEach(0..<3) { i in
                        Circle().stroke(.white.opacity(0.6), lineWidth: 1).frame(width: 5 - Double(i), height: 5 - Double(i))
                            .offset(x: Double(i - 1) * 7, y: bubbling ? -40 : -4)
                            .opacity(bubbling ? 0 : 0.8)
                            .animation(.easeOut(duration: 1.1).repeatForever(autoreverses: false).delay(Double(i) * 0.3), value: bubbling)
                    }
                    MessageBottle().rotationEffect(.degrees(landed ? 12 : -24))
                }
                .offset(y: landed ? 0 : -110)
                .transition(.opacity)
                .onAppear { bubbling = true }
                .onDisappear { bubbling = false }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: 76)
        .accessibilityHidden(true)
    }
}

/// A glass bottle with your note rolled up inside.
private struct MessageBottle: View {
    var body: some View {
        let glass = Color(red: 0.75, green: 0.94, blue: 0.9).opacity(0.55)
        VStack(spacing: 0) {
            RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0xb98a55)).frame(width: 8, height: 5)
            RoundedRectangle(cornerRadius: 3).fill(glass)
                .overlay(RoundedRectangle(cornerRadius: 3).strokeBorder(.white.opacity(0.7), lineWidth: 1.5))
                .frame(width: 10, height: 11)
            RoundedRectangle(cornerRadius: 8).fill(glass)
                .overlay(RoundedRectangle(cornerRadius: 2).fill(Color(hex: 0xfff3d6)).frame(width: 12, height: 17))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.7), lineWidth: 1.5))
                .frame(width: 22, height: 32)
        }
    }
}

// MARK: - 11.7 Your sea

/// 11.7, the peak of the first run: everything you said as one scene. The sky at the hour it
/// hits hardest, a lantern for each reason, each urge riding a wave of its own, your note in
/// its bottle. Still under Reduce Motion.
private struct YourSea: View {
    let hour: TimeBucket?
    let urges: [UrgeType]
    let reasons: [String]
    let note: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let t = hour.flatMap { b in SkyArc.stops.first { $0.bucket == b }?.t } ?? 0.96 // all day or unsaid: night
        let (topV, lowV, night) = SkyArc.sky(t)
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, horizon = h * 0.56
            TimelineView(.animation(paused: reduceMotion)) { tl in
                let clock = tl.date.timeIntervalSinceReferenceDate
                let bob = { (seed: Double) in reduceMotion ? 0 : sin(clock * 1.2 + seed * 7) * 3 }
                ZStack(alignment: .topLeading) {
                    Canvas { ctx, size in
                        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: horizon)), with: .linearGradient(
                            Gradient(colors: [color(topV), color(lowV)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
                        for s in SkyArc.stars where night > 0 {
                            ctx.fill(Path(ellipseIn: CGRect(x: s.x * w - s.r, y: s.y * horizon - s.r, width: 2 * s.r, height: 2 * s.r)),
                                     with: .color(.white.opacity(0.85 * night)))
                        }
                        // The sun, or the moon, over your sea.
                        let c = CGPoint(x: w * 0.86, y: horizon * 0.24)
                        let body = night > 0.5 ? Color(red: 0.9, green: 0.93, blue: 0.96) : Color(red: 1, green: 0.9, blue: 0.63)
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 24, y: c.y - 24, width: 48, height: 48)), with: .color(body.opacity(night > 0.5 ? 0.08 : 0.25)))
                        ctx.fill(Path(ellipseIn: CGRect(x: c.x - 12, y: c.y - 12, width: 24, height: 24)), with: .color(body))
                        if night > 0.5 {
                            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 5, y: c.y - 16, width: 22, height: 22)), with: .color(color(topV + (lowV - topV) * 0.24)))
                        }
                        // The water, and each urge's own swell on it.
                        ctx.fill(Path(CGRect(x: 0, y: horizon, width: w, height: h - horizon)), with: .linearGradient(
                            Gradient(colors: [Color(hex: 0x1d4f6b).opacity(0.6 + 0.4 * (1 - night)), Color(hex: 0x0b1f30)]),
                            startPoint: CGPoint(x: 0, y: horizon), endPoint: CGPoint(x: 0, y: h)))
                        var surface = Path()
                        surface.move(to: CGPoint(x: 0, y: horizon))
                        for i in 1...40 {
                            let x = w * Double(i) / 40
                            var y = horizon + sin(Double(i) * 0.9 + clock * 0.8) * 1.2
                            for (k, _) in urges.enumerated() {
                                let ux = w * Double(k + 1) / Double(urges.count + 1)
                                y -= 14 * exp(-pow((x - ux) / 26, 2)) * (1 + 0.15 * sin(clock * 1.2 + Double(k) * 7))
                            }
                            surface.addLine(to: CGPoint(x: x, y: y))
                        }
                        ctx.stroke(surface, with: .color(.white.opacity(0.75)), lineWidth: 2.5)
                    }
                    ForEach(Array(reasons.enumerated()), id: \.element) { i, r in
                        let symbol = reasonsList.first { $0.text == r }?.symbol ?? "quote.bubble"
                        Lantern(symbol: symbol).scaleEffect(0.72)
                            .position(x: w * (0.1 + 0.62 * Double(i) / Double(max(reasons.count - 1, 1))),
                                      y: horizon * (i.isMultiple(of: 2) ? 0.28 : 0.5) + bob(Double(i)))
                    }
                    ForEach(Array(urges.enumerated()), id: \.element) { k, u in
                        Image(systemName: u.symbol).font(.system(size: 12, weight: .bold)).foregroundStyle(Ocean.bgDeep)
                            .frame(width: 28, height: 28).background(Circle().fill(Ocean.crest))
                            .position(x: w * Double(k + 1) / Double(urges.count + 1), y: horizon - 32 + bob(Double(k) + 0.5))
                    }
                    if note {
                        MessageBottle().rotationEffect(.degrees(12 + bob(3) * 2))
                            .position(x: w * 0.5, y: horizon + (h - horizon) * 0.55 + bob(2))
                    }
                }
            }
        }
        .frame(height: 230)
        .clipShape(RoundedRectangle(cornerRadius: 24))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.18), lineWidth: 1))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func color(_ v: SIMD3<Double>) -> Color { Color(red: v.x, green: v.y, blue: v.z) }
}
