import SwiftUI
import UserNotifications

@main
struct SurfApp: App {
    @State private var store = Store()
    @State private var sea = Sea()

    init() { UNUserNotificationCenter.current().delegate = Notices.shared }

    var body: some Scene {
        WindowGroup {
            RootView(store: store, sea: sea)
                .preferredColorScheme(.dark)
        }
    }
}

/// Where you are among the tabs, all over one sea.
enum Tab: Hashable { case surf, journal, reef, you }

/// Full-screen moments that cover the tabs: the ride (no tab bar during a dive),
/// the science, the Guard and the seas. `.surface` means none: the tabs show.
enum Mode: String { case surface, ride, about, themes, guardian }

/// The whole experience lives over one persistent sea: onboarding, the four tabs
/// (Apple's tab bar) and every full-screen moment are layers that cross-fade, and
/// switching tabs moves the sea's depth instead of a page. The sea never redraws
/// from scratch, so there is never a flash.
struct RootView: View {
    let store: Store
    let sea: Sea
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var mode: Mode = .surface
    @State private var tab: Tab = .surf
    // Opened by an interception (deep link) rather than tapped from home.
    @State private var rideIntercepted = false
    // A deep link asked for a wave; consumed once the app is ready.
    @State private var pendingRide = false
    // Whether that wave came from the Guard (a check-in's doesn't: no greeting, no lift).
    @State private var pendingFromGuard = true
    @State private var showDeep = false
    @State private var deepReason = DeepReason.general
    @State private var guardModel = GuardModel()

    /// Your placed pieces, for every copy of the sea.
    private var reef: [String] { Reef.placed(store.s, Reef.collect(store.s)) }

    private var face: Piece? { Face.current(store.s, Reef.collect(store.s)) }

    private var onHome: Bool { store.s.hasOnboarded && mode == .surface && tab == .surf }

    /// The piano: clear on the home, muffled on the other tabs (you're under water there), silent in a dive.
    private var musicPlace: Sound.Place {
        guard store.s.hasOnboarded, mode == .surface else { return .none }
        return tab == .surf ? .home : .below
    }

    var body: some View {
        ZStack {
            Ocean.bg.ignoresSafeArea()
                .onChange(of: musicPlace, initial: true) { Sound.setPlace(musicPlace) }
            // The tabs draw their own copy of the sea (their pages are opaque), so this one rests meanwhile.
            DiveScene(sea: sea, reef: reef, motion: reduceMotion ? 0.15 : 1,
                      paused: store.s.hasOnboarded && mode == .surface)
            layer
                .id(store.s.hasOnboarded ? mode.rawValue : "onboarding")
                .transition(.asymmetric(insertion: .opacity.animation(.easeInOut(duration: 0.5)),
                                        removal: .opacity.animation(.easeInOut(duration: 0.4))))
            if showDeep {
                DeepView(store: store, reason: deepReason) { withAnimation(.easeInOut(duration: 0.35)) { showDeep = false } }
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        // The first run's wave shakes everything, sea and words alike.
        .modifier(Quake(sea: sea, on: !store.s.hasOnboarded))
        .task { Deep.shared.start(store) }
        // The sea you live on: a night sea only while you have Deep.
        .onChange(of: SeaTheme.active(store.s).id, initial: true) { sea.theme = SeaTheme.active(store.s) }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onAppear {
            Sound.start { sea.depth.value }
            Sound.setEnabled(store.s.soundEnabled)
            Sound.endRide()
            settle(onHome)
            wordmark(showsWordmark)
            GuardShared.note = store.s.futureNotes.first?.text
            takeShieldRide()
        }
        .onChange(of: onHome) { _, v in settle(v) }
        .onChange(of: showsWordmark) { _, v in wordmark(v) }
        .onChange(of: tab) { _, _ in Haptic.selection() }
        // A ride fades the ambience to bubbles; every other scene rests at full.
        .onChange(of: mode) { _, m in m == .ride ? Sound.beginRide() : Sound.endRide() }
        .onChange(of: store.s.soundEnabled) { _, v in Sound.setEnabled(v) }
        .onChange(of: scenePhase) { _, p in
            Sound.setActive(p == .active)
            if p == .active { takeShieldRide() }
        }
        // A tap on a check-in opens a wave.
        .onChange(of: Notices.shared.rides) { _, _ in
            pendingFromGuard = false
            pendingRide = true
        }
        // The next week of check-ins, re-planned whenever something they depend on changes.
        .task(id: "\(store.s.checkIns)\(store.s.entries.count)\(store.s.futureNotes.first?.id ?? "")\(scenePhase == .active)") {
            await CheckIns.refresh(store.s)
        }
        // The shield shows your newest note to yourself.
        .onChange(of: store.s.futureNotes.first?.text) { _, t in GuardShared.note = t }
        // ...and your face.
        .onChange(of: face?.id, initial: true) { _, _ in SeaFace.publish(face) }
        // The interception hook: `surf://?action=ride` or `surf://ride`, fired by a
        // Shortcuts automation when a distracting app opens.
        .onOpenURL { url in
            let c = URLComponents(url: url, resolvingAgainstBaseURL: false)
            if c?.queryItems?.contains(where: { $0.name == "action" && $0.value == "ride" }) == true
                || url.host() == "ride" || url.path().trimmingCharacters(in: ["/"]) == "ride" {
                pendingRide = true
            }
        }
        // Consume a pending wave once onboarded, never interrupting a ride in progress.
        .task(id: "\(pendingRide)\(store.s.hasOnboarded)\(mode)") {
            guard pendingRide, store.s.hasOnboarded, mode != .ride else { return }
            Haptic.impact(.medium)
            rideIntercepted = pendingFromGuard
            pendingFromGuard = true
            pendingRide = false
            go(.ride)
        }
        // Surface "The Guard" intro once, shortly after the home first settles.
        .task(id: "\(store.s.hasOnboarded)\(store.s.guardIntroSeen)\(pendingRide)\(mode)\(tab)") {
            guard store.s.hasOnboarded, !store.s.guardIntroSeen, !pendingRide, onHome else { return }
            try? await Task.sleep(for: .milliseconds(1100))
            guard !Task.isCancelled else { return }
            store.s.guardIntroSeen = true
            go(.guardian)
        }
    }

    @ViewBuilder private var layer: some View {
        if !store.s.hasOnboarded {
            OnboardingView(store: store, sea: sea, guardModel: guardModel) { ride in
                withAnimation {
                    if ride {
                        rideIntercepted = false
                        mode = .ride
                    }
                    store.s.hasOnboarded = true
                }
            }
        } else {
            switch mode {
            case .ride:
                RideView(store: store, sea: sea, intercepted: rideIntercepted) {
                    // You rode the wave the Guard caught: the app is yours for 15 minutes.
                    if rideIntercepted { GuardShared.lift(GuardShared.rideApp) }
                    rideIntercepted = false
                    go(.surface)
                    // Once, after your first wave's reveal: what Deep adds. Closable, never again.
                    if store.s.entries.count == 1, !store.s.isSupporter, !store.s.deepOffered {
                        store.s.deepOffered = true
                        Task {
                            try? await Task.sleep(for: .milliseconds(900))
                            openDeep(.firstWave)
                        }
                    }
                }
            case .about:
                AboutView(sea: sea, onClose: { go(.surface) }, onDeep: { openDeep() }, onRead: { store.s.scienceRead = true })
            case .themes:
                ThemesView(store: store, sea: sea, onDeep: { openDeep(.seas($0)) }) { go(.surface) }
            case .guardian:
                GuardView(sea: sea, model: guardModel, deep: store.s.isSupporter, onDeep: { openDeep(.apps) }, onClose: { go(.surface) })
            case .surface:
                tabs
            }
        }
    }

    private var tabs: some View {
        TabView(selection: $tab) {
            HomeSurface(ridden: store.s.entries.count, seconds: store.s.diveLength, soundOn: store.s.soundEnabled,
                        wordsDelay: homeArrival.words, onRide: {
                Haptic.impact(.medium)
                rideIntercepted = false
                go(.ride)
            }, onAbout: {
                Haptic.selection()
                go(.about)
            }, onReef: { tab = .reef }, onSound: {
                Haptic.selection()
                store.s.soundEnabled.toggle()
            })
            .tabItem { Label("Surf", image: "tab-surf") }
            .background { seaCopy }
            .tag(Tab.surf)

            JournalView(store: store, sea: sea, onDeep: { openDeep(.patterns) })
                .tabItem { Label("Journal", image: "tab-journal") }
                .background { seaCopy }
                .toolbarColorScheme(.light, for: .tabBar) // dark ink on the sand
                .tag(Tab.journal)

            ReefView(store: store, sea: sea, onGuard: { go(.guardian) })
                .tabItem { Label("Reef", image: "tab-reef") }
                .background { seaCopy }
                .toolbarColorScheme(.light, for: .tabBar) // dark ink on the sand
                .tag(Tab.reef)

            YouView(store: store, sea: sea, guardModel: guardModel,
                    onGuard: { go(.guardian) },
                    onDeep: { openDeep($0) },
                    onThemes: { go(.themes) },
                    onReplay: {
                        tab = .surf
                        store.s.hasOnboarded = false
                    },
                    onJournal: { tab = .journal },
                    onReef: { tab = .reef })
                .tabItem { Label { Text("You") } icon: { Image(uiImage: SeaFace.tabIcon(face)) } }
                .background { Ocean.bg.ignoresSafeArea() } // no sea: You hides it (and doesn't draw one for nothing)
                .toolbarColorScheme(.light, for: .tabBar) // dark ink in the shallows
                .tag(Tab.you)
        }
        // Cyan on the water. Apple's light bar on the sand ignores the tint: its selected tab is ink in the glass pill.
        .tint(Ocean.crest)
    }

    /// Apple's tab pages paint an opaque background, so each tab sits on its own copy of the sea.
    private var seaCopy: some View {
        ZStack {
            Ocean.bg
            DiveScene(sea: sea, reef: reef, motion: reduceMotion ? 0.15 : 1)
        }
        .ignoresSafeArea()
    }

    /// "Ride the wave" on the shield opened Surf: start the dive (a stale tap is ignored).
    private func takeShieldRide() {
        guard let asked = GuardShared.rideAsked else { return }
        GuardShared.rideAsked = nil
        if Date().timeIntervalSince(asked) < 600 { pendingRide = true }
    }

    private func go(_ m: Mode) {
        withAnimation(.easeInOut(duration: 0.45)) { mode = m }
    }

    private func openDeep(_ reason: DeepReason = .general) {
        deepReason = reason
        withAnimation(.easeInOut(duration: 0.35)) { showDeep = true }
    }

    /// Back at rest on the surface: rise gently.
    private func settle(_ home: Bool) {
        if home {
            sea.surge.set(0)
            sea.breathAmp.set(0)
            sea.depth.to(DiveScene.surfaceDepth, 1600, Easing.inOutCubic)
        }
    }

    /// The SURF wordmark stands on the water at home, and behind the sea picker.
    private var showsWordmark: Bool {
        store.s.hasOnboarded && ((mode == .surface && tab == .surf) || mode == .themes)
    }

    /// SURF surfaces letter by letter (DiveScene.letterUp) once the sea is up: on launch soon,
    /// and only as you reach the surface when you rise from a tab under water (13 Dec).
    private func wordmark(_ on: Bool) {
        on ? sea.wordmark.to(1, 1800, Easing.linear, delay: homeArrival.letters * 1000) : sea.wordmark.to(0, 250)
    }

    /// When home's wordmark and words arrive, in seconds: later when the sea still has to rise.
    private var homeArrival: (letters: Double, words: Double) {
        sea.depth.value > 0.25 ? (1.3, 2.2) : (0.4, 1.3)
    }
}

/// The calm surface: the whole sea is the button.
struct HomeSurface: View {
    let ridden: Int
    let seconds: Int // the dive's length
    let soundOn: Bool
    /// Seconds before the words fade in: after the wordmark has started to surface (13 Dec).
    let wordsDelay: Double
    let onRide: () -> Void
    let onAbout: () -> Void
    let onReef: () -> Void
    let onSound: () -> Void

    @State private var shown = false

    var body: some View {
        ZStack {
            // The whole sea rides at once, words or not.
            Button(action: onRide) { Color.clear }
                .buttonStyle(Bare())
                .ignoresSafeArea()
                .accessibilityLabel("Ride a wave")
                .accessibilityHint("Starts a \(diveLabel(seconds)) dive")
            GeometryReader { geo in
              VStack(spacing: 0) {
                // Pushed below the wordmark's submerged letters.
                VStack(spacing: 8) {
                    Text("Ride a wave").surf(36, .heavy).tracking(-0.5)
                    Text("tap anywhere · \(diveLabel(seconds))").surf(15, .semibold).opacity(0.85)
                }
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .foregroundStyle(Ocean.text)
                .seaShadow(0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .offset(y: (geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom) * 0.1)
                Button(action: onAbout) {
                    HStack(spacing: 6) {
                        Text("Why 90 seconds works").surf(15, .semibold).opacity(0.85).seaShadow(0.5)
                        Image(systemName: "arrow.down").font(.system(size: 13, weight: .semibold))
                    }
                    .foregroundStyle(Ocean.text)
                    .padding(10)
                }
                .buttonStyle(Bare())
                .padding(-10)
              }
              .overlay(alignment: .topTrailing) { corner }
              .padding(.horizontal, 28)
              .padding(.top, 16)
              .padding(.bottom, 18)
              .opacity(shown ? 1 : 0)
              .offset(y: shown ? 0 : 6)
            }
        }
        .onAppear { withAnimation(.easeOut(duration: 0.8).delay(wordsDelay)) { shown = true } }
        .onDisappear { shown = false }
    }

    /// Top right, out of the way: the waves you've ridden (a total that only counts up, never
    /// a streak) and the sound.
    private var corner: some View {
        HStack(spacing: 8) {
            if ridden > 0 {
                Button(action: onReef) {
                    HStack(spacing: 6) {
                        Image(systemName: "water.waves").font(.system(size: 14, weight: .bold))
                        Text("\(ridden)").surf(15, .bold).monospacedDigit()
                    }
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(Capsule().fill(.black.opacity(0.22)))
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(Bare())
                .accessibilityLabel("\(ridden) \(ridden == 1 ? "wave" : "waves") ridden")
                .accessibilityHint("Opens your reef")
            }
            Button(action: onSound) {
                Image(systemName: soundOn ? "speaker.wave.2.fill" : "speaker.slash.fill")
                    .font(.system(size: 14, weight: .bold))
                    .contentTransition(.symbolEffect(.replace))
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(.black.opacity(0.22)))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(Bare())
            .accessibilityLabel("Sound")
            .accessibilityValue(soundOn ? "On" : "Off")
        }
        .foregroundStyle(Ocean.text)
        .padding(.top, -4)
    }
}
