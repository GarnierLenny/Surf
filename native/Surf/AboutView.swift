import SwiftUI

// "Why 90 seconds works": the science as a horizontal dive. Each swipe takes you
// one card further and a little deeper into the same sea.

private let startDepth = 0.5
private let endDepth = 0.88

private let cards: [(kicker: String, title: String, body: String)] = [
    ("Why 90 seconds", "An urge is a wave,\nnot a command.",
     "Urge surfing comes from Mindfulness-Based Relapse Prevention (Bowen, Marlatt). Cravings rise, crest, and fall on their own, usually within minutes, if you watch them instead of fighting or feeding them."),
    ("The pause", "A short pause changes\nwhat you do next.",
     "In a field study of the one sec app (PNAS, 2023), adding a brief pause before opening an app led people to abandon about 36% of those impulsive opens. The wave loses most of its pull while you wait."),
    ("Naming it", "Naming the feeling\nturns the volume down.",
     "Putting feelings into words, what researchers call affect labelling, lowers activity in the brain’s threat centre (Lieberman et al.). Rating your urge from 0 to 10 is a small version of exactly that."),
    ("Honest limits", "A tool for the moment,\nnot a cure.",
     "These studies are about attention and craving in general, not proof that Surf specifically will change your habits. Surf never blocks anything, tracks nothing, and nothing you enter ever leaves your phone."),
]

struct AboutView: View {
    let sea: Sea
    let onClose: () -> Void
    let onDeep: () -> Void
    var onRead: () -> Void = {} // reached the last card

    @State private var page: Int? = 0
    @State private var lastX: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            ZStack(alignment: .topTrailing) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 0) {
                        ForEach(cards.indices, id: \.self) { i in
                            card(i).frame(width: width).id(i)
                        }
                    }
                    .scrollTargetLayout()
                    // The swipe drives the descent: the further you go, the deeper you are.
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .scrollView).minX } action: { x in
                        guard abs(x - lastX) > 0.5 else { return }
                        lastX = x
                        sea.depth.set(startDepth + (-x / (width * Double(cards.count - 1))) * (endDepth - startDepth))
                    }
                }
                .scrollTargetBehavior(.paging)
                .scrollPosition(id: $page)
                .onChange(of: page) {
                    Haptic.selection()
                    if page == cards.count - 1 { onRead() }
                }

                CloseOrb(action: onClose).padding(.trailing, 24).padding(.top, 12)

                HStack(spacing: 8) {
                    ForEach(cards.indices, id: \.self) { i in
                        Circle().fill(i == (page ?? 0) ? Ocean.crest : Color.rgba(255, 255, 255, 0.3)).frame(width: 7, height: 7)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .padding(.bottom, 28)
                .allowsHitTesting(false)
                .accessibilityElement()
                .accessibilityLabel("Card \((page ?? 0) + 1) of \(cards.count)")
            }
        }
        .onAppear { sea.depth.to(startDepth, 1400, Easing.inOutCubic) }
    }

    private func card(_ i: Int) -> some View {
        let c = cards[i]
        return VStack(alignment: .leading, spacing: 0) {
            Spacer()
            Kicker(text: c.kicker).seaShadow()
            Text(c.title).surf(34, .heavy, lh: 40).tracking(-0.5).foregroundStyle(Ocean.text).seaShadow()
            Text(c.body).surf(17, lh: 26).foregroundStyle(Color(hex: 0xcfe3ee)).seaShadow().padding(.top, 18)
            if i == cards.count - 1 {
                Button(action: onDeep) {
                    Text("Surf is free. Leave a tip if it helped").surf(15, .bold).foregroundStyle(Ocean.crest).seaShadow()
                        .padding(.vertical, 10)
                }
                .buttonStyle(Bare())
                .padding(.top, 12)
            }
            Spacer()
            if i == 0 {
                Text("swipe to go deeper").surf(13, .semibold).foregroundStyle(Ocean.text).opacity(0.6).seaShadow()
                    .frame(maxWidth: .infinity).padding(.bottom, 6)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 32)
        .padding(.top, 76)
        .padding(.bottom, 90)
    }
}

// MARK: - The Guard

// The deep link a Shortcuts automation opens.
private let rideURL = "surf://?action=ride"
private let guardDepth = 0.5

private let guardSteps: [(t: String, d: String)] = [
    ("Open the Shortcuts app", "Then go to the Automation tab at the bottom."),
    ("New automation → App", "Tap +, choose Create Personal Automation, then App."),
    ("Pick the apps that pull you", "Instagram, TikTok, X… Set it to Is Opened, and Run Immediately."),
    ("Add action → Open URL", "Search “Open URL”, add it, and paste the link below."),
    ("Done", "Now opening those apps rides a wave first. You can always continue after."),
]

struct GuardView: View {
    let sea: Sea
    let onClose: () -> Void
    let onTest: () -> Void
    @Environment(\.openURL) private var openURL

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
                    Text("Catch the urge\nbefore it catches you.").surf(34, .heavy, lh: 39).tracking(-0.6).foregroundStyle(Ocean.text).seaShadow(0.4)
                    Text("The moment you reach for a distracting app \(Text("is").italic().bold().foregroundStyle(Ocean.text)) the urge. With one iOS automation, Surf can meet you right there — a wave before the scroll.")
                        .surf(17, .medium, lh: 25).foregroundStyle(Ocean.textDim).seaShadow(0.4).padding(.top, 18)

                    VStack(alignment: .leading, spacing: 22) {
                        ForEach(guardSteps.indices, id: \.self) { i in
                            HStack(alignment: .top, spacing: 16) {
                                Text(String(format: "%02d", i + 1)).surf(16, .heavy).tracking(1).foregroundStyle(Ocean.crest)
                                    .frame(width: 26, alignment: .leading).padding(.top, 2)
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(guardSteps[i].t).surf(18, .bold).tracking(-0.3).foregroundStyle(Ocean.text)
                                    Text(guardSteps[i].d).surf(15, .medium, lh: 21).foregroundStyle(Ocean.textDim)
                                }
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                    .padding(.top, 34)

                    Text("PASTE THIS AS THE URL").surf(12, .heavy).tracking(1.6).foregroundStyle(Ocean.textFaint)
                        .padding(.top, 34).padding(.bottom, 10)
                    Text(rideURL)
                        .font(.custom("Menlo", size: 18, relativeTo: .body)).fontWeight(.semibold).tracking(0.2)
                        .foregroundStyle(Ocean.crest)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 18).padding(.vertical, 16)
                        .background(RoundedRectangle(cornerRadius: 14).fill(Color.rgba(6, 22, 34, 0.55)))
                        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Ocean.surfaceLine, lineWidth: 1.5))

                    CTA(title: "Open the Shortcuts app", height: 19, size: 17) {
                        Haptic.selection()
                        openURL(URL(string: "shortcuts://")!)
                    }
                    .padding(.top, 26)

                    Button {
                        Haptic.impact(.medium)
                        onTest()
                    } label: {
                        HStack(spacing: 6) {
                            Text("Test a wave now").surf(16, .bold)
                            Image(systemName: "arrow.right").font(.system(size: 15, weight: .bold))
                        }
                        .foregroundStyle(Ocean.crest)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(Bare())
                    .padding(.top, 6)

                    Text("A gentle pause, never a block. You can always continue to the app — Surf just gives the urge its 90 seconds first.")
                        .surf(14, .medium, lh: 20).foregroundStyle(Ocean.textFaint).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity).padding(.top, 20)
                }
                .padding(.horizontal, 28)
                .padding(.top, 6)
                .padding(.bottom, 40)
            }
        }
        .onAppear { sea.depth.to(guardDepth, 1400, Easing.inOutCubic) }
    }
}
