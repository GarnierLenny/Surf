import SwiftUI

// Settings as a gentle dip below the surface: glass cards over the living sea.

private let settingsDepth = 0.3

struct SettingsView: View {
    @Bindable var store: Store
    let sea: Sea
    let onGuard: () -> Void
    let onThemes: () -> Void
    let onReplay: () -> Void
    let onDeep: () -> Void

    private var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "2.0.0"
    }

    var body: some View {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("Settings").surf(36, .heavy).tracking(-0.5).foregroundStyle(Ocean.text).seaShadow()

                    section("Breathing")
                    BreathPicker(store: store)

                    section("Sound")
                    HStack(spacing: 14) {
                        rowIcon("water.waves")
                        rowText("Ocean sound", "Waves on the surface, muffled as you dive.")
                        Toggle("Ocean sound", isOn: Binding(get: { store.s.soundEnabled }, set: { v in
                            Haptic.selection()
                            store.s.soundEnabled = v
                        }))
                        .labelsHidden()
                        .tint(Ocean.crest)
                    }
                    .padding(16)
                    .glassCard()

                    section("Surf")
                    VStack(spacing: 0) {
                        link("shield", "The Guard", "Ride a wave when a distracting app opens.", action: onGuard)
                        Ocean.divider.frame(height: 1)
                        link("paintbrush", "Your sea", "Change how your sea looks.", action: onThemes)
                        Ocean.divider.frame(height: 1)
                        link("arrow.counterclockwise", "Replay the intro", "Take the dive through the science again.") {
                            Haptic.selection()
                            onReplay()
                        }
                        Ocean.divider.frame(height: 1)
                        link("heart", "Surf Deep", "Free forever. Deep is a one-time thank-you.", action: onDeep)
                    }
                    .glassCard()

                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "lock").font(.system(size: 13, weight: .semibold)).foregroundStyle(Ocean.textFaint)
                        Text("Nothing you enter ever leaves your phone. No account, no cloud, no tracking. When your device asks for reduced motion, Surf listens.")
                            .surf(13, .medium, lh: 20).foregroundStyle(Ocean.label)
                    }
                    .padding(.top, 30).padding(.horizontal, 4)

                    Text("Surf v\(version)").surf(12, .semibold).foregroundStyle(Ocean.textFaint)
                        .frame(maxWidth: .infinity).padding(.top, 30)
                }
                .padding(.horizontal, 24)
                .padding(.top, 24)
                .padding(.bottom, 48)
            }
        .onAppear { sea.depth.to(settingsDepth, 1200, Easing.inOutCubic) }
    }

    private func section(_ t: String) -> some View {
        Text(t).surf(13, .heavy).tracking(0.6).textCase(.uppercase).foregroundStyle(Ocean.label).seaShadow()
            .padding(.top, 28).padding(.bottom, 10)
    }

    private func rowIcon(_ name: String) -> some View {
        Image(systemName: name).font(.system(size: 18, weight: .semibold)).foregroundStyle(Ocean.crest).frame(width: 24)
            .accessibilityHidden(true)
    }

    private func rowText(_ title: String, _ sub: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).surf(17, .bold).foregroundStyle(Ocean.text)
            Text(sub).surf(13, .medium).foregroundStyle(Ocean.textDim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func link(_ icon: String, _ title: String, _ sub: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                rowIcon(icon)
                rowText(title, sub)
                Image(systemName: "chevron.right").font(.system(size: 15, weight: .semibold)).foregroundStyle(Ocean.textFaint)
            }
            .padding(16)
        }
        .buttonStyle(Bare())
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
