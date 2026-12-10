import StoreKit
import SwiftUI
import UserNotifications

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

    /// The paywall's day-5 promise: a word two days before the free week ends.
    static func remindTrialEnd() {
        let c = UNMutableNotificationContent()
        c.title = "Your free week of Surf Deep 🌙"
        c.body = "It ends in 2 days. Keep it and do nothing, or cancel in Settings, nothing charged."
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: "deep-trial", content: c,
            trigger: UNTimeIntervalNotificationTrigger(timeInterval: 5 * 86_400, repeats: false)))
    }
}

// MARK: - The paywall

/// Where Deep was opened from: the headline speaks to what you were trying to do.
enum DeepReason {
    case general, apps, length, patterns, firstWave
    case seas(String) // from the sea picker, on that night sea

    var title: String {
        switch self {
        case .apps: "Guard every app\nthat pulls you."
        case .length: "Stay with\nthe big waves."
        case .patterns: "See when your\nwaves come."
        case .firstWave: "That was\nyour first wave."
        case .seas: "Make the night\nyour sea."
        case .general: "Go deeper."
        }
    }

    var line: String {
        switch self {
        case .apps: "Free guards two apps. Deep guards every one, so a wave meets you wherever the pull starts."
        case .length: "Some urges don’t pass in 90 seconds. Deep adds 3 and 5 minute dives."
        case .patterns: "Your hardest hour for each urge, this week against last, how far each wave drops."
        case .firstWave: "The dive stays free forever. Deep is for going further."
        case .seas: "Four night seas that move: plankton that glows, an aurora, falling petals, a storm. Try each one."
        case .general: "The dive is free forever. Deep is for going further."
        }
    }

    /// The perk you came for goes first.
    var lead: Int { switch self { case .length: 1; case .patterns: 2; case .seas: 3; default: 0 } }
}

/// The paywall's ink over a night sea; the accent comes from the sea on show.
private enum Glow {
    static let top = Color(hex: 0x0a2340), bottom = Color(hex: 0x02080f)
    static let light = Color(hex: 0x8ffce0), soft = Color(hex: 0x5ad1e6)
    static let ink = Color(hex: 0xe6fbf6), dim = Color(hex: 0x9fc9c4), faint = Color(hex: 0x6a8f8c)
    static let card = Color.rgba(255, 255, 255, 0.06), line = Color.rgba(255, 255, 255, 0.16)
}

/// Surf Deep's paywall, in the bioluminescent sea: the plankton glows brighter where you
/// touch it. One headline for where you came from, three perks, a real review, the yearly
/// plan big with its trial shown as a timeline, the other two small, and the button always
/// in reach. A clear way out, no countdown, nothing to feel bad about.
struct DeepView: View {
    let store: Store
    let reason: DeepReason
    let onBack: () -> Void
    /// Deep's night seas, live behind the paywall: its own copy of the sea, just under the surface.
    @State private var preview: Sea
    /// The sea you were looking at, kept underneath while the new one fades in over it.
    @State private var fadingFrom: Sea
    @State private var fading = false
    @State private var reveal = 1.0
    @State private var seaID: String

    init(store: Store, reason: DeepReason = .general, onBack: @escaping () -> Void) {
        self.store = store
        self.reason = reason
        self.onBack = onBack
        var id = SeaTheme.bioluminescent.id
        if case .seas(let s) = reason, SeaTheme.with(s).deep { id = s }
        func copy() -> Sea {
            let sea = Sea()
            sea.depth.set(0.13)
            sea.theme = SeaTheme.with(id)
            return sea
        }
        _preview = State(initialValue: copy())
        _fadingFrom = State(initialValue: copy())
        _seaID = State(initialValue: id)
    }

    private var accent: Color { Color(hex: SeaTheme.with(seaID).accent) }

    @State private var deep = Deep.shared
    @State private var pick = DeepProduct.yearly
    @State private var trial = false // the 7 days free, for people who never had them
    @State private var canRemind = false // notifications on: the day-5 reminder is a promise we keep
    @State private var busy = false
    @State private var message: String?
    @State private var managing = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let perks: [(icon: String, title: String, body: String)] = [
        ("shield.lefthalf.filled", "Guard every app", "Free guards two. Deep guards every app that pulls you."),
        ("water.waves", "Longer dives", "3 and 5 minutes, for the big waves."),
        ("chart.bar.xaxis", "Your patterns", "The hardest hour for each urge, this week against last, how far each wave drops."),
        ("moon.stars.fill", "Four night seas", "Bioluminescent, Aurora, Midnight Bloom, Storm: alive with weather, everywhere in Surf."),
    ]

    var body: some View {
        let owned = store.s.isSupporter
        ZStack(alignment: .topTrailing) {
            if fading { DiveScene(sea: fadingFrom, reef: [], motion: reduceMotion ? 0.15 : 1) }
            DiveScene(sea: preview, reef: [], motion: reduceMotion ? 0.15 : 1).opacity(reveal)
            // The sky stays clear; the words below sit on the dark of the deep.
            LinearGradient(stops: [.init(color: Glow.bottom.opacity(0), location: 0.3), .init(color: Glow.bottom.opacity(0.88), location: 0.62),
                                   .init(color: Glow.bottom, location: 1)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("SURF DEEP").surf(13, .heavy).tracking(2).foregroundStyle(accent)
                        .shadow(color: accent.opacity(0.7), radius: 8)
                        .padding(.top, 56)
                    Text(owned ? "You’re in\nthe deep." : reason.title)
                        .surf(38, .heavy, lh: 42).tracking(-0.5).foregroundStyle(Glow.ink)
                        .shadow(color: accent.opacity(0.35), radius: 18)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, 12)
                    Text(owned ? "Every perk is yours. Thank you for keeping Surf going." : reason.line)
                        .surf(17, lh: 25).foregroundStyle(Glow.ink.opacity(0.85)).seaShadow(0.5).padding(.top, 14)

                    seaChips.padding(.top, 22)
                    perkList.padding(.top, 34)
                    if owned { ownedFooter } else { offer }
                }
                .padding(.horizontal, 28)
                .padding(.bottom, owned ? 40 : 190)
            }

            CloseOrb(action: onBack).padding(.trailing, 20).padding(.top, 8)
                .accessibilityLabel("Not now")
        }
        .safeAreaInset(edge: .bottom) { if !owned && hasPlans { buyBar } }
        .manageSubscriptionsSheet(isPresented: $managing)
        .task {
            await deep.load()
            trial = await deep.product(DeepProduct.yearly)?.subscription?.isEligibleForIntroOffer ?? false
            canRemind = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus == .authorized
        }
    }

    // MARK: The night seas, live

    private var seaChips: some View {
        ScrollViewReader { proxy in
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(SeaTheme.night, id: \.id) { t in
                    let on = t.id == seaID
                    Button { show(t) } label: {
                        HStack(spacing: 7) {
                            Circle().fill(Color(hex: t.accent)).frame(width: 9, height: 9)
                                .shadow(color: Color(hex: t.accent).opacity(0.8), radius: 4)
                            Text(t.name).surf(14, .bold)
                        }
                        .foregroundStyle(on ? Glow.bottom : Glow.ink)
                        .padding(.horizontal, 14).frame(height: 38)
                        .background(Capsule().fill(on ? Color(hex: t.accent) : Color.rgba(2, 8, 15, 0.45)))
                        .overlay(Capsule().strokeBorder(on ? .clear : Glow.line, lineWidth: 1))
                    }
                    .buttonStyle(Pressable())
                    .accessibilityLabel("Show \(t.name)")
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .id(t.id)
                }
            }
        }
        .scrollClipDisabled()
        .onAppear { proxy.scrollTo(seaID, anchor: .center) }
        }
    }

    /// Changes the sea behind the paywall: the new one fades in over the old (both seas run
    /// on one clock, so their swells line up), and the accent blends with it.
    private func show(_ t: SeaTheme) {
        guard t.id != seaID else { return }
        Haptic.selection()
        fadingFrom.theme = preview.theme
        preview.theme = t
        fading = true
        reveal = 0
        DispatchQueue.main.async { // after the frame that shows the old sea on top of nothing new
            withAnimation(.easeInOut(duration: reduceMotion ? 0.35 : 0.8)) {
                reveal = 1
                seaID = t.id
            } completion: {
                if reveal == 1 { fading = false }
            }
        }
    }

    // MARK: Perks

    private var perkList: some View {
        let ordered = perks.indices.sorted { ($0 == reason.lead ? -1 : $0) < ($1 == reason.lead ? -1 : $1) }.map { perks[$0] }
        return VStack(alignment: .leading, spacing: 18) {
            ForEach(ordered, id: \.title) { p in
                HStack(alignment: .top, spacing: 14) {
                    Image(systemName: p.icon).font(.system(size: 16, weight: .semibold)).foregroundStyle(accent)
                        .frame(width: 40, height: 40)
                        .background(Circle().fill(Glow.card))
                        .overlay(Circle().strokeBorder(Glow.line, lineWidth: 1))
                        .shadow(color: accent.opacity(0.35), radius: 10)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(p.title).surf(17, .bold).foregroundStyle(Glow.ink)
                        Text(p.body).surf(15, .medium, lh: 21).foregroundStyle(Glow.dim)
                    }
                    .padding(.top, 1)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    // MARK: The offer

    private var hasPlans: Bool { DeepProduct.all.contains { deep.product($0) != nil } }

    @ViewBuilder private var offer: some View {
        if !hasPlans {
            VStack(alignment: .leading, spacing: 10) {
                Text(deep.loadFailed ? "Deep can’t load right now. Check your connection and try again." : "Loading…")
                    .surf(15, .semibold, lh: 21).foregroundStyle(Glow.faint)
                if deep.loadFailed {
                    Button { Task { await deep.load() } } label: {
                        Text("Try again").surf(15, .heavy).foregroundStyle(accent).padding(.vertical, 8)
                    }
                    .buttonStyle(Bare())
                }
            }
            .padding(.top, 36)
        } else {
            review.padding(.top, 30)
            plans.padding(.top, 28)
            if chosen == DeepProduct.yearly && trial { timeline.padding(.top, 26) }
            smallPrint.padding(.top, 26)
        }
    }

    /// Surf's one App Store review, word for word: the only social proof there is, so no more.
    private var review: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("★★★★★").font(.system(size: 13)).foregroundStyle(accent).accessibilityLabel("Five stars")
            Text("“Just what I needed… beautiful and incredibly helpful.”").surf(15, .semibold, lh: 21).foregroundStyle(Glow.ink)
            Text("A review on the App Store").surf(12, .medium).foregroundStyle(Glow.faint)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 18).fill(Glow.card))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Glow.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private var plans: some View {
        let yearly = deep.product(DeepProduct.yearly), monthly = deep.product(DeepProduct.monthly)
        let lifetime = deep.product(DeepProduct.lifetime)
        return VStack(spacing: 10) {
            if let yearly {
                card(yearly, big: true) {
                    HStack(spacing: 8) {
                        Text("Yearly").surf(19, .heavy).foregroundStyle(Glow.ink)
                        if let s = saving(yearly, monthly) { badge("Save \(s)%") }
                        Spacer(minLength: 0)
                    }
                    Text(trial ? "7 days free, then \(yearly.displayPrice) a year" : "\(yearly.displayPrice) a year")
                        .surf(15, .semibold).foregroundStyle(Glow.dim)
                    Text("\(perMonth(yearly)) a month").surf(13, .semibold).foregroundStyle(Glow.faint)
                }
            }
            HStack(spacing: 10) {
                if let monthly {
                    card(monthly, big: false) {
                        Text("Monthly").surf(16, .heavy).foregroundStyle(Glow.ink)
                        Text("\(monthly.displayPrice) a month").surf(13, .semibold).foregroundStyle(Glow.dim)
                    }
                }
                if let lifetime {
                    card(lifetime, big: false) {
                        Text("For life").surf(16, .heavy).foregroundStyle(Glow.ink)
                        Text("\(lifetime.displayPrice) once").surf(13, .semibold).foregroundStyle(Glow.dim)
                    }
                }
            }
        }
    }

    private func card<C: View>(_ p: Product, big: Bool, @ViewBuilder _ content: () -> C) -> some View {
        let on = chosen == p.id
        return Button {
            Haptic.selection()
            withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.3)) { pick = p.id }
            message = nil
        } label: {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: big ? 4 : 3) { content() }
                Spacer(minLength: 0)
                ZStack {
                    Circle().strokeBorder(on ? accent : Glow.line, lineWidth: 2)
                    if on { Circle().fill(accent).padding(5) }
                }
                .frame(width: 22, height: 22)
            }
            .padding(big ? 18 : 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 20).fill(on ? Color.rgba(143, 252, 224, 0.12) : Glow.card))
            .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(on ? accent : Glow.line, lineWidth: on ? 2 : 1))
            .shadow(color: accent.opacity(on ? 0.3 : 0), radius: 16)
        }
        .buttonStyle(Pressable())
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private func badge(_ t: String) -> some View {
        Text(t).surf(11, .heavy).foregroundStyle(Glow.bottom)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(Capsule().fill(accent))
    }

    /// The trial, day by day: nothing charged today, a reminder before the end, then the price.
    private var timeline: some View {
        let price = deep.product(DeepProduct.yearly)?.displayPrice ?? ""
        let steps: [(String, String, String)] = [
            ("Today", "Every Deep perk, free", "sparkles"),
            ("Day 5", canRemind ? "Surf reminds you the free days end soon" : "Cancel any time in Settings, nothing to pay", "bell"),
            ("Day 7", "\(price) for the year, unless you cancelled", "water.waves"),
        ]
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(steps.indices, id: \.self) { i in
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 0) {
                        Image(systemName: steps[i].2).font(.system(size: 12, weight: .bold)).foregroundStyle(i == 0 ? Glow.bottom : accent)
                            .frame(width: 28, height: 28)
                            .background(Circle().fill(i == 0 ? accent : Glow.card))
                            .overlay(Circle().strokeBorder(Glow.line, lineWidth: 1))
                        if i < steps.count - 1 {
                            Rectangle().fill(LinearGradient(colors: [accent.opacity(0.6), Glow.line], startPoint: .top, endPoint: .bottom))
                                .frame(width: 2, height: 26)
                        }
                    }
                    VStack(alignment: .leading, spacing: 1) {
                        Text(steps[i].0).surf(15, .heavy).foregroundStyle(Glow.ink)
                        Text(steps[i].1).surf(14, .medium).foregroundStyle(Glow.dim)
                    }
                    .padding(.top, 4)
                }
                .accessibilityElement(children: .combine)
            }
        }
    }

    private var smallPrint: some View {
        VStack(spacing: 12) {
            Text(chosen == DeepProduct.lifetime
                 ? "Paid once. Yours for good, on every device with your Apple account."
                 : "Renews automatically until you cancel, at least 24 hours before the period ends, in your Apple account settings.")
                .surf(12, .medium, lh: 17).foregroundStyle(Glow.faint).multilineTextAlignment(.center)
            HStack(spacing: 18) {
                Button {
                    Task {
                        busy = true
                        await deep.restore()
                        busy = false
                        message = store.s.isSupporter ? nil : "Nothing to restore on this Apple account."
                    }
                } label: { Text("Restore") }
                Link("Terms", destination: URL(string: "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/")!)
                Link("Privacy", destination: URL(string: "https://lennygarnier.com/apps/surf/privacy")!)
            }
            .font(.system(size: 13, weight: .semibold))
            .buttonStyle(Bare())
            .foregroundStyle(Glow.faint)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: The button, always in reach

    private var buyBar: some View {
        VStack(spacing: 8) {
            if let message {
                Text(message).surf(13, .semibold, lh: 18).foregroundStyle(Glow.ink).multilineTextAlignment(.center)
            }
            Button(action: buy) {
                Text(busy ? "One moment…" : ctaTitle).surf(18, .heavy).foregroundStyle(Glow.bottom)
                    .frame(maxWidth: .infinity).frame(height: 58)
                    .background(Capsule().fill(accent))
                    .shadow(color: accent.opacity(0.55), radius: 18)
            }
            .buttonStyle(Pressable())
            .disabled(busy)
            Text(ctaLine).surf(13, .semibold).foregroundStyle(Glow.dim).multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
        .padding(.top, 28)
        .padding(.bottom, 8)
        .background(LinearGradient(colors: [Glow.bottom.opacity(0), Glow.bottom.opacity(0.92), Glow.bottom],
                                   startPoint: .top, endPoint: .center).ignoresSafeArea())
    }

    /// Your pick, or the first plan the store has when it isn't there.
    private var chosen: String {
        let have = [DeepProduct.yearly, DeepProduct.monthly, DeepProduct.lifetime].filter { deep.product($0) != nil }
        return have.contains(pick) ? pick : have.first ?? pick
    }

    private var ctaTitle: String {
        let price = deep.product(chosen)?.displayPrice ?? ""
        return switch chosen {
        case DeepProduct.lifetime: "Go Deep for life · \(price)"
        case DeepProduct.monthly: "Go Deep · \(price) a month"
        default: trial ? "Start my 7 free days" : "Go Deep · \(price) a year"
        }
    }

    private var ctaLine: String {
        let p = deep.product(chosen)
        return switch chosen {
        case DeepProduct.lifetime: "Paid once. Yours for good."
        case DeepProduct.monthly: "Cancel anytime."
        default: trial ? "No charge today. Cancel anytime." : p.map { "\(perMonth($0)) a month. Cancel anytime." } ?? ""
        }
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
        let withTrial = p.id == DeepProduct.yearly && trial
        Task {
            do {
                if try await deep.buy(p) {
                    Haptic.success()
                    if withTrial && canRemind { Deep.remindTrialEnd() }
                }
            } catch {
                message = "The purchase didn’t go through. Nothing was charged."
            }
            busy = false
        }
    }

    // MARK: Owned

    private var ownedFooter: some View {
        VStack(spacing: 14) {
            Button(action: onBack) {
                Text("Back to the sea").surf(18, .heavy).foregroundStyle(Glow.bottom)
                    .frame(maxWidth: .infinity).frame(height: 58)
                    .background(Capsule().fill(accent))
                    .shadow(color: accent.opacity(0.55), radius: 18)
            }
            .buttonStyle(Pressable())
            Button { managing = true } label: {
                Text("Manage subscription").surf(14, .semibold).foregroundStyle(Glow.faint).padding(8)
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
