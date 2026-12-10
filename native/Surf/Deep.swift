import StoreKit
import SwiftUI

// Surf Deep (M2): the dive is free forever, Deep is for going further. StoreKit 2 and no
// server: three products, and what you own is read from the phone's own transactions.
// Perks: every app in the Guard, longer dives, your patterns. Shown at those locks, once
// after your first wave, and from You; never before or during a dive, never on a shield.

enum DeepProduct {
    static let yearly = "surf_deep_yearly"
    static let monthly = "surf_deep_monthly"
    static let lifetime = "surf_deep" // 1.0's one-time unlock (never sold), repriced
    static let all = [yearly, monthly, lifetime]
}

/// Dive lengths: 90 seconds free, 3 and 5 minutes with Deep.
let diveLengths = [90, 180, 300]

func diveLabel(_ seconds: Int) -> String {
    seconds < 120 ? "\(seconds) seconds" : "\(seconds / 60) minutes"
}

@Observable
final class Deep {
    static let shared = Deep()

    private(set) var products: [Product] = []
    private(set) var loadFailed = false
    private var store: Store?
    private var updates: Task<Void, Never>?

    /// Reads what you own and keeps listening (renewals, refunds, Ask to Buy).
    func start(_ store: Store) {
        self.store = store
        guard updates == nil else { return }
        updates = Task { [weak self] in
            for await result in Transaction.updates {
                if case .verified(let t) = result { await t.finish() }
                await self?.refresh()
            }
        }
        Task { await refresh() }
    }

    func load() async {
        guard products.isEmpty else { return }
        do {
            products = try await Product.products(for: DeepProduct.all)
            loadFailed = products.isEmpty
        } catch {
            loadFailed = true
        }
    }

    func product(_ id: String) -> Product? { products.first { $0.id == id } }

    /// Mirrors what you own onto the store, so Surf knows at launch, offline too.
    func refresh() async {
        var owned = false
        for await result in Transaction.currentEntitlements {
            if case .verified(let t) = result, DeepProduct.all.contains(t.productID), t.revocationDate == nil { owned = true }
        }
        if store?.s.isSupporter != owned { store?.s.isSupporter = owned }
    }

    /// True once it's yours. Cancelled or waiting for a parent (Ask to Buy): false, and
    /// Transaction.updates brings a later approval.
    func buy(_ p: Product) async throws -> Bool {
        guard case .success(let v) = try await p.purchase(), case .verified(let t) = v else { return false }
        await t.finish()
        await refresh()
        return true
    }

    func restore() async {
        try? await AppStore.sync()
        await refresh()
    }
}

// MARK: - The paywall

/// One sheet over the sea: what Deep adds, three ways to have it, and the small print
/// App Review asks for. Owned, it says thank you and lets you manage it.
struct DeepView: View {
    let store: Store
    let onBack: () -> Void

    @State private var deep = Deep.shared
    @State private var pick = DeepProduct.yearly
    @State private var trial = false // the 7 days free, for people who never had them
    @State private var busy = false
    @State private var message: String?
    @State private var managing = false

    private let perks: [(icon: String, title: String, body: String)] = [
        ("shield.lefthalf.filled", "Guard every app", "Free guards two. Deep guards every app that pulls you."),
        ("water.waves", "Longer dives", "3 and 5 minutes, for the big waves."),
        ("chart.bar.xaxis", "Your patterns", "The hardest hour for each urge, this week against last, how far each wave drops."),
    ]

    var body: some View {
        let owned = store.s.isSupporter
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
                .padding(.bottom, 28)

                Kicker(text: "Surf Deep", color: Ocean.crest)
                Text(owned ? "You’re in\nthe deep." : "Go deeper.")
                    .surf(40, .heavy, lh: 44).tracking(-0.5).foregroundStyle(Ocean.text).seaShadow(0.4)
                Text(owned ? "Every perk is yours. Thank you for keeping Surf going."
                           : "The dive is free forever. Deep is for going further.")
                    .surf(18, lh: 27).foregroundStyle(Ocean.textDim).padding(.top, 14)

                VStack(alignment: .leading, spacing: 20) {
                    ForEach(perks, id: \.title) { p in
                        HStack(alignment: .top, spacing: 14) {
                            Image(systemName: p.icon).font(.system(size: 17, weight: .semibold)).foregroundStyle(Ocean.crest)
                                .frame(width: 26).padding(.top, 2).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(p.title).surf(17, .bold).foregroundStyle(Ocean.text)
                                Text(p.body).surf(15, .medium, lh: 21).foregroundStyle(Ocean.textDim)
                            }
                        }
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(.top, 32)

                if owned { ownedFooter } else { plans }
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 40)
        }
        .background(Ocean.bg.ignoresSafeArea())
        .manageSubscriptionsSheet(isPresented: $managing)
        .task {
            await deep.load()
            trial = await deep.product(DeepProduct.yearly)?.subscription?.isEligibleForIntroOffer ?? false
        }
    }

    // MARK: Plans

    @ViewBuilder private var plans: some View {
        let yearly = deep.product(DeepProduct.yearly), monthly = deep.product(DeepProduct.monthly)
        let lifetime = deep.product(DeepProduct.lifetime)
        if yearly == nil && monthly == nil && lifetime == nil {
            VStack(alignment: .leading, spacing: 12) {
                Text(deep.loadFailed ? "Deep can’t load right now. Check your connection and try again." : "Loading…")
                    .surf(15, .semibold, lh: 21).foregroundStyle(Ocean.textFaint)
                if deep.loadFailed {
                    Button { Task { await deep.load() } } label: {
                        Text("Try again").surf(15, .heavy).foregroundStyle(Ocean.crest).padding(.vertical, 8)
                    }
                    .buttonStyle(Bare())
                }
            }
            .padding(.top, 36)
        } else {
            VStack(spacing: 10) {
                if let yearly {
                    plan(yearly, "Yearly",
                         trial ? "7 days free, then \(yearly.displayPrice) a year" : "\(yearly.displayPrice) a year",
                         note: "\(perMonth(yearly)) a month", badge: saving(yearly, monthly).map { "Save \($0)%" })
                }
                if let monthly { plan(monthly, "Monthly", "\(monthly.displayPrice) a month") }
                if let lifetime { plan(lifetime, "For life", "\(lifetime.displayPrice) once") }
            }
            .padding(.top, 36)

            CTA(title: busy ? "One moment…" : ctaTitle, radius: 16, height: 18, size: 17) { buy() }
                .disabled(busy)
                .padding(.top, 20)
            if let message {
                Text(message).surf(14, .semibold, lh: 20).foregroundStyle(Ocean.textDim)
                    .frame(maxWidth: .infinity).multilineTextAlignment(.center).padding(.top, 14)
            }
            Text(chosen == DeepProduct.lifetime
                 ? "Paid once. Yours for good, on every device with your Apple account."
                 : "Renews automatically until you cancel, at least 24 hours before the period ends, in your Apple account settings."
                    + (trial && chosen == DeepProduct.yearly ? " If you cancel during the 7 days free, you pay nothing." : ""))
                .surf(12, .medium, lh: 17).foregroundStyle(Ocean.textFaint)
                .multilineTextAlignment(.center).frame(maxWidth: .infinity).padding(.top, 16)
            HStack(spacing: 18) {
                Button {
                    Task {
                        busy = true
                        await deep.restore()
                        busy = false
                        message = store.s.isSupporter ? nil : "Nothing to restore on this Apple account."
                    }
                } label: { Text("Restore").surf(13, .semibold) }
                Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Link("Privacy", destination: URL(string: "https://lennygarnier.com/apps/surf/privacy")!)
            }
            .font(.system(size: 13, weight: .semibold))
            .buttonStyle(Bare())
            .foregroundStyle(Ocean.textFaint)
            .frame(maxWidth: .infinity)
            .padding(.top, 14)
        }
    }

    /// Your pick, or the first plan the store has when it isn't there.
    private var chosen: String {
        let have = [DeepProduct.yearly, DeepProduct.monthly, DeepProduct.lifetime].filter { deep.product($0) != nil }
        return have.contains(pick) ? pick : have.first ?? pick
    }

    private var ctaTitle: String {
        switch chosen {
        case DeepProduct.lifetime: "Buy once"
        case DeepProduct.yearly where trial: "Start 7 days free"
        default: "Subscribe"
        }
    }

    private func plan(_ p: Product, _ title: String, _ price: String, note: String? = nil, badge: String? = nil) -> some View {
        let on = chosen == p.id
        return Button {
            Haptic.selection()
            pick = p.id
            message = nil
        } label: {
            HStack(spacing: 14) {
                ZStack {
                    Circle().strokeBorder(on ? Ocean.crest : Ocean.surfaceLine, lineWidth: 2)
                    if on { Circle().fill(Ocean.crest).padding(5) }
                }
                .frame(width: 22, height: 22)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 8) {
                        Text(title).surf(17, .bold).foregroundStyle(Ocean.text)
                        if let badge {
                            Text(badge).surf(11, .heavy).foregroundStyle(Ocean.bgDeep)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(Capsule().fill(Ocean.crest))
                        }
                    }
                    Text(price).surf(14, .medium).foregroundStyle(Ocean.textDim)
                }
                Spacer(minLength: 8)
                if let note { Text(note).surf(13, .semibold).foregroundStyle(Ocean.textFaint) }
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 68)
            .background(RoundedRectangle(cornerRadius: 18).fill(on ? Color.rgba(90, 209, 230, 0.1) : Ocean.surface))
            .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(on ? Ocean.crest : Ocean.surfaceLine, lineWidth: on ? 2 : 1))
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func perMonth(_ yearly: Product) -> String {
        (yearly.price / 12).formatted(yearly.priceFormatStyle)
    }

    /// How much the yearly plan saves against twelve months, in whole percent.
    private func saving(_ yearly: Product, _ monthly: Product?) -> Int? {
        guard let monthly, monthly.price > 0 else { return nil }
        let pct = (1 - NSDecimalNumber(decimal: yearly.price).doubleValue / (NSDecimalNumber(decimal: monthly.price).doubleValue * 12)) * 100
        return pct >= 5 ? Int(pct) : nil
    }

    private func buy() {
        guard let p = deep.product(chosen) else { return }
        Haptic.selection()
        busy = true
        message = nil
        Task {
            do {
                if try await deep.buy(p) { Haptic.success() } // cancelled: nothing to say
            } catch {
                message = "The purchase didn’t go through. Nothing was charged."
            }
            busy = false
        }
    }

    // MARK: Owned

    private var ownedFooter: some View {
        VStack(spacing: 14) {
            CTA(title: "Back to the sea", radius: 16, height: 18, size: 17, action: onBack)
            Button { managing = true } label: {
                Text("Manage subscription").surf(14, .semibold).foregroundStyle(Ocean.textFaint).padding(8)
            }
            .buttonStyle(Bare())
        }
        .padding(.top, 40)
    }
}

extension SurfState {
    /// The dive you get: your pick with Deep, 90 seconds without.
    var diveLength: Int { isSupporter && diveLengths.contains(diveSeconds) ? diveSeconds : 90 }
}
