import DeviceActivity
import FamilyControls
import ManagedSettings
import SwiftUI
import UserNotifications

// The Guard, through Screen Time (replaces the Shortcuts automation, 10 Dec): you pick
// the app that pulls you in Apple's picker; opening it shows Surf's shield first.

private let guardDepth = 0.5
/// Free guards two apps, one more than one sec (his call, 10 Dec); Deep will guard every app, on your hours.
let freeGuardedApps = 2
/// Apple's picker, and what Surf says about a pick it can't guard.
let guardPickerHeader = "Pick the apps that pull you."
func guardPickerFooter(deep: Bool) -> String { deep ? "Surf Deep guards every app you pick." : "Two apps are free." }
let guardTooMany = "Two apps are free. Pick the two that pull you most."
let guardOnlyApps = "Pick apps one by one: Surf guards apps, not whole categories or websites."

/// The Guard's state, kept in the App Group so the shield's extensions see it too.
@Observable
final class GuardModel {
    private(set) var selection = GuardShared.selection ?? FamilyActivitySelection()
    private(set) var isOn = GuardShared.isOn
    private(set) var authorized = AuthorizationCenter.shared.authorizationStatus == .approved

    /// The apps you guard. Surf only holds Apple's tokens; SwiftUI's Label draws each one's name and icon.
    var apps: [ApplicationToken] { Array(selection.applicationTokens) }
    var app: ApplicationToken? { apps.first }

    func refresh() {
        authorized = AuthorizationCenter.shared.authorizationStatus == .approved
    }

    /// Apple's Screen Time permission (Face ID). False when refused.
    func authorize() async -> Bool {
        if !authorized {
            try? await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            refresh()
        }
        // Before iOS 26.5 "Ride the wave" reaches Surf through a notification.
        if #unavailable(iOS 26.5) {
            _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        }
        return authorized
    }

    /// Guards what you picked, or says why it can't: more apps than the free Guard covers,
    /// or a category or website (Deep guards every app, one by one).
    func guardApps(_ s: FamilyActivitySelection, deep: Bool) -> String? {
        if !s.categoryTokens.isEmpty || !s.webDomainTokens.isEmpty { return guardOnlyApps }
        if !deep && s.applicationTokens.count > freeGuardedApps { return guardTooMany }
        selection = s
        GuardShared.selection = s
        setOn(!s.applicationTokens.isEmpty)
        return nil
    }

    func setOn(_ on: Bool) {
        isOn = on && app != nil
        GuardShared.isOn = isOn
        if !isOn { DeviceActivityCenter().stopMonitoring() } // no shield coming back later either
        GuardShared.apply()
    }
}

struct GuardView: View {
    let sea: Sea
    let model: GuardModel
    let deep: Bool // Surf Deep: every app
    let onDeep: () -> Void
    let onClose: () -> Void

    @State private var picking = false
    @State private var draft = FamilyActivitySelection()
    @State private var problem: String?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Spacer()
                CloseOrb(action: onClose).opacity(0.8)
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("The Guard").surf(14, .bold).tracking(1).textCase(.uppercase).foregroundStyle(Ocean.crest).padding(.bottom, 12)
                    Text("Meet the urge\nwhere it starts.").surf(34, .heavy, lh: 39).tracking(-0.6).foregroundStyle(Ocean.text).seaShadow(0.4)
                    Text("When you open the app you guard, Surf steps in first: ride the wave, or carry on. A gentle pause, never a block.")
                        .surf(17, .medium, lh: 25).foregroundStyle(Ocean.textDim).seaShadow(0.4).padding(.top, 18)

                    if !model.apps.isEmpty {
                        VStack(spacing: 0) {
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 10) {
                                    ForEach(model.apps, id: \.self) { app in
                                        Label(app).labelStyle(.titleAndIcon).font(.system(size: 17, weight: .bold)).foregroundStyle(Ocean.text)
                                    }
                                }
                                Spacer(minLength: 8)
                                Button(action: choose) {
                                    Text(!deep && model.apps.count < freeGuardedApps ? "Add" : "Change").surf(14, .heavy).foregroundStyle(Ocean.crest)
                                        .padding(.horizontal, 14).frame(height: 36)
                                        .background(Capsule().fill(Color.rgba(90, 209, 230, 0.12)))
                                }
                                .buttonStyle(Pressable())
                                .accessibilityLabel(!deep && model.apps.count < freeGuardedApps ? "Add a second app" : "Change the guarded apps")
                            }
                            .padding(16)
                            Ocean.divider.frame(height: 1)
                            HStack(spacing: 14) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text("Guard on").surf(17, .bold).foregroundStyle(Ocean.text)
                                    Text(model.isOn ? (model.apps.count > 1 ? "Opening either starts with a wave." : "Opening it starts with a wave.")
                                                    : "Paused: it opens as usual.")
                                        .surf(13, .medium).foregroundStyle(Ocean.textDim)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                Toggle("Guard on", isOn: Binding(get: { model.isOn }, set: { v in
                                    Haptic.selection()
                                    model.setOn(v)
                                }))
                                .labelsHidden()
                                .tint(Ocean.crest)
                            }
                            .padding(16)
                        }
                        .glassCard()
                        .padding(.top, 32)
                    } else {
                        CTA(title: "Choose an app", height: 19, size: 17, action: choose).padding(.top, 32)
                    }

                    if let problem {
                        Text(problem).surf(15, .semibold, lh: 21).foregroundStyle(Ocean.urge).padding(.top, 14)
                        if problem == guardTooMany {
                            Button(action: onDeep) {
                                Text("Guard every app with Surf Deep").surf(15, .heavy).foregroundStyle(Ocean.crest).padding(.vertical, 8)
                            }
                            .buttonStyle(Bare())
                        }
                    } else if !deep && model.apps.count >= freeGuardedApps {
                        Button(action: onDeep) {
                            Text("More apps? Surf Deep guards every one").surf(14, .semibold).foregroundStyle(Ocean.textDim).padding(.vertical, 8)
                        }
                        .buttonStyle(Bare())
                        .padding(.top, 10)
                    }

                    VStack(alignment: .leading, spacing: 18) {
                        how("water.waves", "Ride the wave", "A dive opens here. After it, that app waits 15 minutes before guarding again.")
                        how("wind", "Continue", "One breath first: tap again after 5 seconds and you’re in that app for 15 minutes.")
                        how("tortoise", "It counts", "Every wave you ride from the Guard is yours, and the Guard brings its own piece.")
                    }
                    .padding(.top, 34)

                    Text("Apple shows the app picker. Surf never learns which apps you guard, and nothing leaves your phone.")
                        .surf(14, .medium, lh: 20).foregroundStyle(Ocean.textFaint).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity).padding(.top, 30)
                }
                .padding(.horizontal, 28)
                .padding(.top, 6)
                .padding(.bottom, 40)
            }
        }
        .familyActivityPicker(headerText: guardPickerHeader, footerText: guardPickerFooter(deep: deep),
                              isPresented: $picking, selection: $draft)
        .onChange(of: picking) { _, open in
            guard !open, draft != model.selection else { return }
            if let p = model.guardApps(draft, deep: deep) {
                problem = p
                draft = model.selection
            } else {
                problem = nil
                Haptic.success()
            }
        }
        .onAppear {
            sea.depth.to(guardDepth, 1400, Easing.inOutCubic)
            model.refresh()
        }
    }

    private func choose() {
        Haptic.selection()
        Task {
            guard await model.authorize() else {
                problem = "Surf needs Screen Time permission to guard an app. Allow it, then try again."
                return
            }
            draft = model.selection
            picking = true
        }
    }

    private func how(_ icon: String, _ title: String, _ body: String) -> some View {
        HStack(alignment: .top, spacing: 14) {
            Image(systemName: icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(Ocean.crest)
                .frame(width: 24).padding(.top, 2).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).surf(17, .bold).foregroundStyle(Ocean.text)
                Text(body).surf(15, .medium, lh: 21).foregroundStyle(Ocean.textDim)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
