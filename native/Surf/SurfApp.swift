import SwiftUI

@main
struct SurfApp: App {
    @State private var store = Store()
    @State private var sea = Sea()

    var body: some Scene {
        WindowGroup {
            RootView(store: store, sea: sea)
                .preferredColorScheme(.dark)
        }
    }
}

enum Mode: String { case surface, ride, about, journal, settings, themes, guardian }

/// The whole experience lives on one screen over one persistent sea: onboarding,
/// the calm surface (home), the ride and every other screen are layers that
/// cross-fade. The sea never redraws from scratch, so there is never a flash.
struct RootView: View {
    let store: Store
    let sea: Sea
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var mode: Mode = .surface
    // Opened by an interception (deep link) rather than tapped from home.
    @State private var rideIntercepted = false
    // A deep link asked for a wave; consumed once the app is ready.
    @State private var pendingRide = false
    @State private var showDeep = false

    private var onHome: Bool { store.s.hasOnboarded && mode == .surface }

    var body: some View {
        ZStack {
            Ocean.bg.ignoresSafeArea()
            DiveScene(sea: sea, reefCount: store.s.entries.count, motion: reduceMotion ? 0.15 : 1)
            layer
                .id(store.s.hasOnboarded ? mode.rawValue : "onboarding")
                .transition(.asymmetric(insertion: .opacity.animation(.easeInOut(duration: 0.5)),
                                        removal: .opacity.animation(.easeInOut(duration: 0.4))))
            if showDeep {
                DeepView(store: store) { withAnimation(.easeInOut(duration: 0.35)) { showDeep = false } }
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .onAppear {
            Sound.start { sea.depth.value }
            Sound.setEnabled(store.s.soundEnabled)
            Sound.endRide()
            settle(onHome)
        }
        .onChange(of: onHome) { _, v in settle(v) }
        // A ride fades the ambience to bubbles; every other scene rests at full.
        .onChange(of: mode) { _, m in m == .ride ? Sound.beginRide() : Sound.endRide() }
        .onChange(of: store.s.soundEnabled) { _, v in Sound.setEnabled(v) }
        .onChange(of: scenePhase) { _, p in Sound.setActive(p == .active) }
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
            rideIntercepted = true
            pendingRide = false
            go(.ride)
        }
        // Surface "The Guard" intro once, shortly after the home first settles.
        .task(id: "\(store.s.hasOnboarded)\(store.s.guardIntroSeen)\(pendingRide)\(mode)") {
            guard store.s.hasOnboarded, !store.s.guardIntroSeen, !pendingRide, mode == .surface else { return }
            try? await Task.sleep(for: .milliseconds(1100))
            guard !Task.isCancelled else { return }
            store.s.guardIntroSeen = true
            go(.guardian)
        }
    }

    @ViewBuilder private var layer: some View {
        if !store.s.hasOnboarded {
            OnboardingView(store: store, sea: sea) { withAnimation { store.s.hasOnboarded = true } }
        } else {
            switch mode {
            case .ride:
                RideView(store: store, sea: sea, intercepted: rideIntercepted) {
                    rideIntercepted = false
                    go(.surface)
                }
            case .about:
                AboutView(sea: sea, onClose: { go(.surface) }, onDeep: openDeep)
            case .journal:
                JournalView(store: store, sea: sea, onClose: { go(.surface) }, onDeep: openDeep)
            case .settings:
                SettingsView(store: store, sea: sea, onClose: { go(.surface) }, onDeep: openDeep)
            case .themes:
                ThemesView(store: store, sea: sea) { go(.surface) }
            case .guardian:
                GuardView(sea: sea, onClose: { go(.surface) }) {
                    rideIntercepted = true
                    go(.ride)
                }
            case .surface:
                HomeSurface(onRide: {
                    Haptic.impact(.medium)
                    rideIntercepted = false
                    go(.ride)
                }, onMode: { m in
                    Haptic.selection()
                    go(m)
                })
            }
        }
    }

    private func go(_ m: Mode) {
        withAnimation(.easeInOut(duration: 0.45)) { mode = m }
    }

    private func openDeep() {
        withAnimation(.easeInOut(duration: 0.35)) { showDeep = true }
    }

    /// Back at rest on the surface: rise gently, and show the wordmark only there.
    private func settle(_ home: Bool) {
        if home {
            sea.surge.set(0)
            sea.breathAmp.set(0)
            sea.sprout.set(0)
            sea.depth.to(DiveScene.surfaceDepth, 1600, Easing.inOutCubic)
            sea.wordmark.to(1, 700, delay: 500)
        } else {
            sea.wordmark.to(0, 200)
        }
        Sound.setOnHome(home)
    }
}

/// The calm surface: the whole sea is the button.
struct HomeSurface: View {
    let onRide: () -> Void
    let onMode: (Mode) -> Void
    // Deep ink: these icons sit on the bright sky, near the sun.
    private let ink = Color(hex: 0x0d3247)

    var body: some View {
        ZStack {
            Button(action: onRide) { Color.clear }
                .buttonStyle(Bare())
                .ignoresSafeArea()
                .accessibilityLabel("Ride a wave")
                .accessibilityHint("Starts a 90 second dive")
            GeometryReader { geo in
              VStack(spacing: 0) {
                HStack(spacing: 20) {
                    Spacer()
                    icon("paintbrush", "Themes", .themes)
                    icon("book", "Your waves", .journal)
                    icon("shield", "The Guard", .guardian)
                    icon("gearshape", "Settings", .settings)
                }
                // Pushed below the wordmark's submerged letters.
                VStack(spacing: 8) {
                    Text("Ride a wave").surf(36, .heavy).tracking(-0.5)
                    Text("tap anywhere · 90 seconds").surf(15, .semibold).opacity(0.85)
                }
                .foregroundStyle(Ocean.text)
                .seaShadow(0.5)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .offset(y: (geo.size.height + geo.safeAreaInsets.top + geo.safeAreaInsets.bottom) * 0.1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                Button { onMode(.about) } label: {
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
              .padding(.horizontal, 28)
              .padding(.top, 16)
              .padding(.bottom, 18)
            }
        }
    }

    private func icon(_ name: String, _ label: String, _ mode: Mode) -> some View {
        Button { onMode(mode) } label: {
            Image(systemName: name)
                .font(.system(size: 20, weight: .semibold))
                .foregroundStyle(ink)
                .frame(width: 26, height: 26)
                .padding(12)
        }
        .buttonStyle(Bare())
        .padding(-12)
        .accessibilityLabel(label)
    }
}
