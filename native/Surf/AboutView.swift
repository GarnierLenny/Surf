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
                    Text("The dive is free forever. Surf Deep goes further").surf(15, .bold).foregroundStyle(Ocean.crest).seaShadow()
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
