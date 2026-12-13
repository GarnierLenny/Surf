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

private enum Step: CaseIterable { case feel, name, urges, before, timing, checkIns, guardApps, why, future, mirror, arrival }

/// Each step's ink, matched to the sea behind it: dark ink on the sky, light in the
/// water, sand ink on the seabed.
private struct Scheme { let ink, inkDim, accent, line, inputBg: Color }
private let schemes: [Scheme] = [
    Scheme(ink: Color(hex: 0x0a2a3a), inkDim: Color(hex: 0x35617a), accent: Color(hex: 0x0e6f96), line: Color(hex: 0xa9cfe0), inputBg: Color(hex: 0xeef6fa)),
    Scheme(ink: Color(hex: 0xf2fbfe), inkDim: Color(hex: 0xcfeaf4), accent: Color(hex: 0x7fe6f2), line: .rgba(255, 255, 255, 0.35), inputBg: .rgba(4, 24, 36, 0.45)),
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
    @FocusState private var nameFocused: Bool
    @State private var sealing = false // 11.6: the note rolls into its bottle…
    @State private var sunk = false    // …which sinks to the peak
    @State private var felt = false // the first wave under your thumb has passed
    @State private var waveStage: String? // what that wave is doing, while you hold it
    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var guardProblem: String?
    @State private var guardAsked = false // Apple's Screen Time prompt has had its say
    @State private var checkInProblem: String?
    @State private var pickedSlots: Set<TimeBucket>? // the check-in's ticks, once you touch one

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
                        .opacity(skipHidden ? 0 : 1)
                        .disabled(skipHidden)
                        .accessibilityHidden(skipHidden)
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
        .familyActivityPicker(headerText: guardPickerHeader, footerText: guardPickerFooter(deep: store.s.isSupporter),
                              isPresented: $picking, selection: $draft)
        .onChange(of: picking) { _, open in
            guard !open, draft != guardModel.selection else { return }
            if let problem = guardModel.guardApps(draft, deep: store.s.isSupporter) {
                guardProblem = problem
                draft = guardModel.selection
            } else {
                guardProblem = nil
                Haptic.success()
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
        nameFocused = false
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

    /// Rise from the seabed back to the surface, and home.
    private func rise() {
        Haptic.success()
        if !noteText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { store.addFutureNote(noteText, origin: "calm") }
        surface(after: 2600, ride: false)
    }

    private func skip() { surface(after: 1100, ride: false) }

    // App Review (5.1.1(iv), 12 Dec): a step that explains a permission leads only to Apple's
    // prompt, so these two have no "Not now" or Skip until it has been asked.
    private var asksScreenTime: Bool { guardModel.app == nil && !guardAsked }
    private var asksNotifications: Bool { store.s.checkIns.isEmpty && !tickedSlots.isEmpty && checkInProblem == nil }
    private var skipHidden: Bool {
        (steps[index] == .guardApps && asksScreenTime) || (steps[index] == .checkIns && asksNotifications)
    }

    private func turnOnCheckIns() {
        Haptic.selection()
        Task {
            if await CheckIns.enable(store, at: checkInSlots.filter(tickedSlots.contains).map { CheckIns.minutes(for: $0) }) {
                checkInProblem = nil
                Haptic.success()
                go(1)
            } else {
                checkInProblem = "Notifications are off for Surf. You can allow them later in the Settings app."
            }
        }
    }

    /// The check-in's slots: the times you said it hits (all day or none said: the evening).
    private var checkInSlots: [TimeBucket] {
        let t = TimeBucket.allCases.filter { $0 != .allday && store.times.contains($0) }
        return t.isEmpty ? [.evening] : t
    }

    /// The slots that get a check-in: what's on, or before that your hardest time alone (one a day).
    private var tickedSlots: Set<TimeBucket> {
        if let pickedSlots { return pickedSlots }
        if !store.s.checkIns.isEmpty { return Set(checkInSlots.filter { store.s.checkIns.contains(CheckIns.minutes(for: $0)) }) }
        return [CheckIns.hardest(store.s).flatMap { checkInSlots.contains($0) ? $0 : nil } ?? checkInSlots[0]]
    }

    private func tickSlot(_ b: TimeBucket) {
        Haptic.selection()
        var t = tickedSlots
        if t.contains(b) { t.remove(b) } else { t.insert(b) }
        pickedSlots = t
        if !store.s.checkIns.isEmpty { store.s.checkIns = checkInSlots.filter(t.contains).map { CheckIns.minutes(for: $0) } }
    }

    private func slotRow(_ b: TimeBucket) -> some View {
        let on = tickedSlots.contains(b)
        let item = timesList.first { $0.bucket == b }!
        return Button { tickSlot(b) } label: {
            HStack(spacing: 12) {
                Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(on ? sc.accent : sc.inkDim)
                Image(systemName: item.symbol).font(.system(size: 16, weight: .semibold)).foregroundStyle(sc.ink)
                Text(item.text).surf(16, .semibold).foregroundStyle(sc.ink)
                Spacer(minLength: 8)
                Text(CheckIns.label(CheckIns.minutes(for: b))).surf(16, .bold).foregroundStyle(on ? sc.ink : sc.inkDim)
            }
            .padding(.horizontal, 16)
            .frame(height: 52)
            .background(RoundedRectangle(cornerRadius: 16).fill(sc.inputBg))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(on ? sc.accent : sc.line, lineWidth: 1.5))
        }
        .buttonStyle(Bare())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// Apple's Screen Time permission, then Apple's app picker.
    private func chooseApp() {
        Haptic.selection()
        Task {
            let allowed = await guardModel.authorize()
            guardAsked = true
            guard allowed else {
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
            if step == .feel {
                // The wave fills the room left, and its hold can't sit in a scroll view.
                Spacer(minLength: 24)
                content(step)
                Spacer(minLength: 24)
            } else {
                // On a short screen (an iPhone SE, or Surf on an iPad) a long step scrolls under
                // its buttons instead of pushing them off (App Review, 12 Dec).
                GeometryReader { geo in
                    ScrollView {
                        content(step)
                            .padding(.vertical, 24)
                            .frame(maxWidth: .infinity, minHeight: geo.size.height, alignment: .leading)
                            .padding(.horizontal, 28)
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicators(.hidden)
                    // What scrolls under the header and the buttons fades out instead of being cut.
                    .mask {
                        VStack(spacing: 0) {
                            LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom).frame(height: 16)
                            Color.black
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom).frame(height: 28)
                        }
                    }
                }
                .padding(.horizontal, -28) // edge to edge, so shadows and the tilted note aren't clipped
            }
            if step != .feel || felt { footer(for: step) }
            // People often install mid-craving: help first, setup later. The Guard and the
            // check-in have no "Not now": Apple's own prompt is where you say no (5.1.1(iv)).
            if step == .feel {
                Button { surface(after: 1100, ride: true) } label: {
                    Text("An urge right now? Ride a wave first")
                        .surf(15, .semibold).foregroundStyle(Color.white.opacity(0.8))
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                }
                .buttonStyle(Bare())
                .padding(.top, 4).padding(.bottom, -12)
            }
        }
    }

    @ViewBuilder private func content(_ step: Step) -> some View {
        VStack(alignment: .leading, spacing: 0) {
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
            case .name:
                // You sign your sea, right where "Make it mine" promised it. Optional; the
                // check-in and "This is you" use it.
                kicker("Make it yours")
                h1("Whose sea\nis this?")
                Signature(name: $store.s.name, sc: sc, focused: $nameFocused) { go(1) }
                    .padding(.top, 36)
                    .task {
                        try? await Task.sleep(for: .milliseconds(450)) // once the step has landed
                        nameFocused = true
                    }
                hint("Optional. Only this phone knows it.").padding(.top, 14)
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
                // 11.4: one answer for every urge.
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
                // Two apps, free (his call, 13 Dec: other apps guard one): the one that pulls you most,
                // and the one you'd switch to. Not everything: blocking everything at once rarely lasts.
                kicker("Guard two apps")
                h1("Start with what\npulls you most.")
                lede("Two apps are free. Blocking everything at once rarely lasts.")
                let apps = guardModel.apps
                VStack(spacing: 10) {
                    GuardRow(app: apps.first, empty: "The app that pulls you most",
                             detail: "When it opens, a wave rises first.", sc: sc, action: chooseApp)
                    GuardRow(app: apps.dropFirst().first, empty: "The one you’d switch to",
                             detail: apps.count > 2 ? "And \(apps.count - 2) more, all guarded."
                                 : apps.count > 1 ? "When it opens, a wave rises first." : "Optional, and free too.",
                             sc: sc, action: chooseApp)
                }
                .padding(.top, 24)
                if let guardProblem { hint(guardProblem) }
                hint("Only this phone knows which ones.")
            case .checkIns:
                kicker("A gentle check-in")
                h1("We’ll check in\nwhen it’s hardest.")
                CheckInPreview(message: CheckIns.line(for: store.s, 0)).padding(.top, 22)
                VStack(spacing: 10) {
                    ForEach(checkInSlots, id: \.self) { b in slotRow(b) }
                }
                .padding(.top, 20)
                hint(store.s.checkIns.isEmpty ? "It skips days you’ve already ridden, and goes quiet if you’re away."
                                               : "On. You can change the times from You.")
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
                h1(store.s.name.trimmingCharacters(in: .whitespaces).isEmpty ? "This is you,\nright now."
                                                                     : "This is you,\n\(store.s.name.trimmingCharacters(in: .whitespaces)).")
                lede("You’re here to ride \(urgesSentence).\(whenLine) \(whyLine)")
                lede("We’ll be here for those moments. No fixing, no judging. Just the wave, and you, riding it.").padding(.top, -2)
            case .arrival:
                // No pretend wave here: you rode one under your thumb, and the next one should
                // be a real urge (the check-in and the Guard bring you back for it).
                kicker("You’ve seen the deep")
                h1("Your sea\nis ready.")
                lede("When the next urge rises, open Surf and ride it: 90 seconds, breathing with the sea.")
            }
        }
    }

    @ViewBuilder private func footer(for step: Step) -> some View {
        let label: String = switch step {
        case .feel: "Make it mine"
        case .future: noteEmpty ? "Skip this" : "Seal it"
        case .mirror: "That’s me"
        case .arrival: "Rise to the surface"
        case .guardApps: asksScreenTime ? "Choose an app" : "Continue"
        case .checkIns: asksNotifications ? "Turn on check-ins" : "Continue"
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
                if step == .arrival { rise() }
                else if step == .guardApps && asksScreenTime { chooseApp() }
                else if step == .checkIns && asksNotifications { turnOnCheckIns() }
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

// MARK: - The sky over your sea (11.7)

/// The sky through the day, for the scenes over your sea.
private enum Sky {
    /// Where each time of day sits, 0 (dawn) to 1 (deep night).
    static let stops: [(bucket: TimeBucket, t: Double)] = [(.morning, 0.15), (.midday, 0.5), (.evening, 0.83), (.late, 0.96)]

    private static let skies: [(t: Double, top: SIMD3<Double>, low: SIMD3<Double>)] = [
        (0, [0.36, 0.55, 0.78], [0.98, 0.80, 0.66]), (0.5, [0.29, 0.62, 0.87], [0.74, 0.89, 0.96]),
        (0.83, [0.33, 0.33, 0.58], [0.96, 0.62, 0.44]), (0.94, [0.04, 0.08, 0.18], [0.13, 0.21, 0.35]),
        (1, [0.04, 0.08, 0.18], [0.13, 0.21, 0.35]),
    ]

    /// The sky at hour t: its top and horizon colours, and how much of it is night.
    static func at(_ t: Double) -> (top: SIMD3<Double>, low: SIMD3<Double>, night: Double) {
        let i = max(skies.firstIndex { $0.t > t } ?? skies.count - 1, 1)
        let (s0, s1) = (skies[i - 1], skies[i])
        let f = min(max((t - s0.t) / (s1.t - s0.t), 0), 1)
        return (s0.top + (s1.top - s0.top) * f, s0.low + (s1.low - s0.low) * f, min(max((t - 0.86) / 0.08, 0), 1))
    }

    static let stars: [(x: Double, y: Double, r: Double)] = [
        (0.08, 0.2, 1.2), (0.17, 0.55, 0.9), (0.26, 0.12, 1), (0.34, 0.4, 1.3), (0.43, 0.22, 0.8), (0.55, 0.5, 1),
        (0.62, 0.15, 1.2), (0.71, 0.35, 0.9), (0.8, 0.1, 1.1), (0.88, 0.45, 0.8), (0.94, 0.25, 1.2), (0.48, 0.65, 0.9),
    ]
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
                        for s in Sky.stars {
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

// MARK: - The Guard step's two apps

/// One guarded app as a row like the check-in's: empty, it says what the slot is for; filled, it shows the
/// app (Apple draws it, Surf never sees which) and lets you change it.
private struct GuardRow: View {
    let app: ApplicationToken?
    let empty: String // what the slot is for, until an app fills it
    let detail: String
    let sc: Scheme
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                RoundedRectangle(cornerRadius: 11)
                    .strokeBorder(sc.line, style: StrokeStyle(lineWidth: 1.5, dash: app == nil ? [4, 4] : []))
                    .overlay {
                        if let app {
                            // Apple's view takes all the room it's given: fixed sizes.
                            Label(app).labelStyle(.iconOnly).font(.system(size: 28)).frame(width: 36, height: 36)
                        } else {
                            Image(systemName: "plus").font(.system(size: 18, weight: .semibold)).foregroundStyle(sc.inkDim)
                        }
                    }
                    .frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 2) {
                    Group {
                        if let app {
                            Label(app).labelStyle(.titleOnly).font(.system(size: 16, weight: .semibold))
                        } else {
                            Text(empty).surf(16, .semibold)
                        }
                    }
                    .foregroundStyle(sc.ink).lineLimit(1).frame(height: 21)
                    Text(detail).surf(13, .semibold).foregroundStyle(sc.inkDim)
                }
                Spacer(minLength: 8)
                if app != nil { Text("Change").surf(14, .bold).foregroundStyle(sc.accent) }
            }
            .padding(.horizontal, 14)
            .frame(height: 72)
            .background(RoundedRectangle(cornerRadius: 16).fill(sc.inputBg))
            .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(app == nil ? sc.line : sc.accent, lineWidth: 1.5))
        }
        .buttonStyle(Bare())
        .accessibilityLabel(app == nil ? "Choose \(empty.lowercased())" : "Change the guarded apps")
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
        let t = hour.flatMap { b in Sky.stops.first { $0.bucket == b }?.t } ?? 0.96 // all day or unsaid: night
        let (topV, lowV, night) = Sky.at(t)
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, horizon = h * 0.56
            TimelineView(.animation(paused: reduceMotion)) { tl in
                let clock = tl.date.timeIntervalSinceReferenceDate
                let bob = { (seed: Double) in reduceMotion ? 0 : sin(clock * 1.2 + seed * 7) * 3 }
                ZStack(alignment: .topLeading) {
                    Canvas { ctx, size in
                        ctx.fill(Path(CGRect(x: 0, y: 0, width: w, height: horizon)), with: .linearGradient(
                            Gradient(colors: [color(topV), color(lowV)]), startPoint: .zero, endPoint: CGPoint(x: 0, y: horizon)))
                        for s in Sky.stars where night > 0 {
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

// MARK: - The check-in, as it arrives

/// What the check-in looks like on your screen: a notification with your words.
/// Your name, signed: a big serif hand on a line that draws itself in your sea's colour.
private struct Signature: View {
    @Binding var name: String
    let sc: Scheme
    var focused: FocusState<Bool>.Binding
    let onDone: () -> Void

    var body: some View {
        let signed = !name.trimmingCharacters(in: .whitespaces).isEmpty
        VStack(alignment: .leading, spacing: 8) {
            TextField("", text: $name, prompt: Text("Your first name").foregroundStyle(sc.inkDim.opacity(0.45)))
                .font(.system(size: 40, weight: .medium, design: .serif).italic())
                .foregroundStyle(sc.ink)
                .tint(sc.accent)
                .lineLimit(1)
                .textContentType(.givenName)
                .textInputAutocapitalization(.words)
                .autocorrectionDisabled()
                .submitLabel(.continue)
                .onSubmit(onDone)
                .focused(focused)
            ZStack(alignment: .leading) {
                Capsule().fill(sc.line).frame(height: 1.5)
                Capsule().fill(sc.accent).frame(height: 2)
                    .shadow(color: sc.accent.opacity(0.7), radius: 6)
                    .scaleEffect(x: signed ? 1 : 0, anchor: .leading)
                    .animation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.6), value: signed)
            }
            .accessibilityHidden(true)
        }
    }
}

private struct CheckInPreview: View {
    let message: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image("surf-icon").resizable() // the real app icon, as iOS shows it
                .frame(width: 38, height: 38)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text("SURF").font(.system(size: 12, weight: .semibold)).foregroundStyle(.secondary)
                    Spacer()
                    Text("now").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Text("A gentle check-in 🌊").font(.system(size: 15, weight: .semibold))
                Text(message).font(.system(size: 15)).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 22).fill(.regularMaterial))
        .environment(\.colorScheme, .light)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Preview of the check-in: \(message)")
    }
}
