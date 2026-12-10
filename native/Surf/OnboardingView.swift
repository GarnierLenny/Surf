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

private let timeBuckets: [(TimeBucket, String)] = [
    (.morning, "Morning"), (.midday, "Midday"), (.evening, "Evening"), (.late, "Late night"), (.allday, "All day"),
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
        let l = store.s.selectedUrges.map { $0.label.lowercased() }
        switch l.count {
        case 0: return "the pulls that catch you"
        case 1: return l[0]
        case 2: return "\(l[0]) and \(l[1])"
        default: return l.dropLast().joined(separator: ", ") + ", and " + l[l.count - 1]
        }
    }

    private var hardest: String? {
        let vals = UrgeType.allCases.flatMap { store.s.urgeTiming[$0.rawValue] ?? [] }
        var counts: [TimeBucket: Int] = [:]
        var order: [TimeBucket] = []
        for v in vals {
            if counts[v] == nil { order.append(v) }
            counts[v, default: 0] += 1
        }
        let top = order.max { counts[$0]! < counts[$1]! || (counts[$0]! == counts[$1]! && order.firstIndex(of: $0)! > order.firstIndex(of: $1)!) }
        return top.flatMap { timePhrase[$0] }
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
                kicker("When it hits")
                h1("When does it\nhit hardest?")
                if store.s.selectedUrges.isEmpty {
                    hint("Go back and pick an urge, then you can set this.")
                } else {
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .leading, spacing: 20) {
                            ForEach(store.s.selectedUrges) { u in
                                VStack(alignment: .leading, spacing: 10) {
                                    Text(u.label).surf(18, .bold).foregroundStyle(sc.ink)
                                    Flow(spacing: 8) {
                                        ForEach(timeBuckets, id: \.0) { item in
                                            pill(item.1, on: (store.s.urgeTiming[u.rawValue] ?? []).contains(item.0)) {
                                                store.toggleUrgeTime(u, item.0)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                        .padding(.top, 16)
                        .padding(.bottom, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxHeight: 300)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
                }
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
                lede("When an urge is at its peak, we’ll show you this. From the calm you, to the you who’s about to cave.")
                input("You’ve got this. Remember why you started…", text: $noteText, tall: true)
            case .mirror:
                kicker("Here’s what we heard")
                h1("This is you,\nright now.")
                lede("You’re here to ride \(urgesSentence).\(hardest.map { " It’s hardest \($0)." } ?? "") \(whyLine)")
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

    private func pill(_ label: String, on: Bool, _ action: @escaping () -> Void) -> some View {
        Button {
            Haptic.selection()
            action()
        } label: {
            Text(label).surf(15, .bold)
                .foregroundStyle(on ? Ocean.bgDeep : sc.ink)
                .padding(.horizontal, 16).padding(.vertical, 9)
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
