import SwiftUI
import UIKit

// Shared bits every layer uses: the palette, the urge list, the easing curves and
// timed values that mirror Reanimated's withTiming, haptics, and Dynamic Type fonts.

// MARK: - Colors

extension Color {
    init(hex: UInt32, _ alpha: Double = 1) {
        self.init(.sRGB,
                  red: Double((hex >> 16) & 0xff) / 255,
                  green: Double((hex >> 8) & 0xff) / 255,
                  blue: Double(hex & 0xff) / 255,
                  opacity: alpha)
    }

    static func rgba(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> Color {
        Color(.sRGB, red: r / 255, green: g / 255, blue: b / 255, opacity: a)
    }
}

/// Surf's identity: a calm night sea. Warm coral only ever marks "the urge".
enum Ocean {
    static let bg = Color(hex: 0x061620)
    static let bgDeep = Color(hex: 0x03101a)
    static let surface = Color(hex: 0x0f2c40)
    static let surfaceLine = Color(hex: 0x1b4761)
    static let text = Color(hex: 0xeaf4fb)
    static let textDim = Color(hex: 0x8fb0c6)
    static let textFaint = Color(hex: 0x4d6b7e)
    static let crest = Color(hex: 0x5ad1e6)
    static let urge = Color(hex: 0xe8615a)
    static let label = Color(hex: 0x9fc3d4)
    // Translucent glass: the living sea stays visible through every card.
    static let glass = Color.rgba(15, 44, 64, 0.72)
    static let glassLine = Color.rgba(27, 71, 97, 0.8)
    static let divider = Color.rgba(27, 71, 97, 0.5)
    // The seabed screens: dark ink on sand (design system "Seabed" place: every
    // text colour passes 4.5:1 on the whole sand gradient).
    static let sandInk = Color(hex: 0x241704)
    static let sandDim = Color(hex: 0x43321a)
    static let sandAccent = Color(hex: 0x0e6f57)     // fills: buttons, bars, the surfed days
    static let sandAccentInk = Color(hex: 0x08453a)  // accent-coloured words
    static let sandCard = Color.rgba(255, 248, 228, 0.45)
    static let sandLine = Color.rgba(36, 23, 4, 0.12)
    static let deepGround = Color(hex: 0x061620)
}

/// The design system's motion tokens (Motion section): quick controls, a slow sea.
enum Motion {
    static let press = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.16)
    static let out = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.2)
    static let drawer = Animation.timingCurve(0.32, 0.72, 0, 1, duration: 0.4) // sheets and pushes, the iOS curve
    static let pressScale: CGFloat = 0.97
}

/// Anything pressable shrinks a little at once; with Reduce Motion it dims instead.
struct Pressable: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .contentShape(Rectangle())
            .scaleEffect(configuration.isPressed && !reduce ? Motion.pressScale : 1)
            .opacity(configuration.isPressed && reduce ? 0.7 : 1)
            .animation(Motion.press, value: configuration.isPressed)
    }
}

enum UrgeType: String, Codable, CaseIterable, Identifiable {
    case scroll, smoke, vape, drink, snack, shop, porn, weed, gamble, custom

    var id: String { rawValue }
    var label: String {
        switch self {
        case .scroll: "Scroll"
        case .smoke: "Smoke"
        case .vape: "Vape"
        case .drink: "Drink"
        case .snack: "Snack"
        case .shop: "Shop"
        case .porn: "Porn"
        case .weed: "Weed"
        case .gamble: "Bet"
        case .custom: "Other"
        }
    }
    /// As it reads in a sentence: "You're here to ride scrolling and vaping."
    var doing: String {
        switch self {
        case .scroll: "scrolling"
        case .smoke: "smoking"
        case .vape: "vaping"
        case .drink: "drinking"
        case .snack: "snacking"
        case .shop: "shopping"
        case .porn: "porn"
        case .weed: "weed"
        case .gamble: "betting"
        case .custom: "something else"
        }
    }
    /// Its SF Symbol, for the chips you pick it from.
    var symbol: String {
        switch self {
        case .scroll: "iphone"
        case .smoke: "flame"
        case .vape: "smoke"
        case .drink: "wineglass"
        case .snack: "popcorn"
        case .shop: "bag"
        case .porn: "play.rectangle"
        case .weed: "leaf"
        case .gamble: "die.face.5"
        case .custom: "ellipsis"
        }
    }
}

// MARK: - Timed values (Reanimated's withTiming, sampled per frame)

typealias Ease = @Sendable (Double) -> Double

enum Easing {
    static let linear: Ease = { $0 }
    static let quad: Ease = { $0 * $0 }
    static let cubic: Ease = { $0 * $0 * $0 }
    static let sin: Ease = { 1 - cos($0 * .pi / 2) }
    static func back(_ s: Double) -> Ease { { t in t * t * ((s + 1) * t - s) } }
    static func inOut(_ f: @escaping Ease) -> Ease { { t in t < 0.5 ? f(t * 2) / 2 : 1 - f((1 - t) * 2) / 2 } }
    static func out(_ f: @escaping Ease) -> Ease { { t in 1 - f(1 - t) } }

    static let inOutQuad = inOut(quad) // Reanimated's default
    static let inOutCubic = inOut(cubic)
    static let inOutSin = inOut(sin)
    static let inCubic = cubic
    static let outCubic = out(cubic)
}

extension Date {
    var ms: Double { timeIntervalSinceReferenceDate * 1000 }
}

/// A number that animates like a Reanimated shared value: start a timing (or a
/// sequence of them, optionally looping) from wherever it is now, and sample it
/// on any frame. The sea, the sound and the pacer all read these.
final class Driven {
    struct Seg {
        var to: Double
        var ms: Double
        var ease: Ease = Easing.inOutQuad
        var delay: Double = 0
    }

    private var base: Double
    private var t0: Double = 0
    private var segs: [Seg] = []
    private var loops = false

    init(_ value: Double) { base = value }

    var value: Double { at(Date().ms) }

    func at(_ now: Double) -> Double {
        if segs.isEmpty { return base }
        var t = now - t0
        var v = base
        if loops {
            let total = segs.reduce(0) { $0 + $1.delay + $1.ms }
            if total > 0 { t = t.truncatingRemainder(dividingBy: total) }
        }
        for s in segs {
            if t < s.delay { return v }
            t -= s.delay
            if t < s.ms { return v + (s.to - v) * s.ease(t / s.ms) }
            t -= s.ms
            v = s.to
        }
        return v
    }

    func set(_ v: Double) {
        base = v
        segs = []
        loops = false
    }

    func run(_ segs: [Seg], loop: Bool = false) {
        let now = Date().ms
        base = at(now)
        t0 = now
        self.segs = segs
        loops = loop
    }

    func to(_ v: Double, _ ms: Double, _ ease: @escaping Ease = Easing.inOutQuad, delay: Double = 0) {
        run([Seg(to: v, ms: ms, ease: ease, delay: delay)])
    }
}

/// The seabed the Journal and the Reef share (his ask, 13 Dec: one sand level, so switching
/// between them doesn't move the sea). The Journal measures it; the Reef takes it whenever its
/// pieces still fit. Kept per screen height across launches, so the Reef knows it before you
/// open the Journal again.
enum Seabed {
    /// The lowest sand line (screen y) that keeps the Reef's front row clear of its hint and card.
    static func reefLowest(_ screen: CGSize) -> Double { screen.height - 260 - 112 * screen.width / 390 }

    /// The depth whose sand line (DiveScene.sandTop) sits at y on a screen h tall.
    static func depth(sandAt y: Double, _ h: Double) -> Double {
        min(1, max(0.9, 0.9 + 0.1 * (h + 120 - y) / (0.84 * h + 120)))
    }

    static func journal(_ h: Double) -> Double? {
        let v = UserDefaults.standard.double(forKey: key(h))
        return v > 0 ? v : nil
    }

    static func setJournal(_ depth: Double, _ h: Double) { UserDefaults.standard.set(depth, forKey: key(h)) }

    private static func key(_ h: Double) -> String { "seabed.journal.\(Int(h.rounded()))" }
}

/// How a tab on the seabed (Journal, Reef) arrives: a full dive from above, or a short
/// glide along the bottom when you come from the other one (his call, 13 Dec: the words
/// took too long to show between them).
struct SeabedArrival {
    let ms: Double        // the depth's move
    let words: Double     // seconds before the words fade in
    let settled: Double   // seconds before what sits on the sand (the Reef's slots)

    init(from depth: Double, reduceMotion: Bool) {
        let along = depth >= 0.9 // the sand is already on screen
        ms = along ? 650 : 1400
        words = reduceMotion ? 0.2 : along ? 0.15 : 1.2
        settled = reduceMotion ? 0.2 : along ? 0.55 : 1.2
    }
}

/// The shared sea's moving parts (DiveScene's props in 1.0).
final class Sea {
    let depth = Driven(DiveScene.surfaceDepth) // 0 = sky, 1 = seabed
    let surge = Driven(0)                      // speed streaks between onboarding steps
    var direction: Double = 1                  // 1 diving, -1 surfacing
    let breathT = Driven(0)                    // breath filaments: phase progress 0…1
    var breathDir: Double = 1                  // 1 = sinking exhale, -1 = rising inhale
    let breathAmp = Driven(0)                  // filaments' master intensity
    let wordmark = Driven(0)                   // the SURF wordmark's gate, 1 only on home
    var urge = 0.0                             // the first run's wave: 0 calm → 1 its crest
    var urgeX = 0.5                            // where its crest is, rolling from 1 (right) to 0 (left)
    var quake = 0.0                            // how hard the screen shakes with it (0 with the thumb off)
    var theme = SeaTheme.sunlit                // the sea you live on (or the one being previewed)
}

// MARK: - Haptics (1.0's expo-haptics table)

enum Haptic {
    static func impact(_ style: UIImpactFeedbackGenerator.FeedbackStyle) {
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }
    static func selection() { UISelectionFeedbackGenerator().selectionChanged() }
    static func success() { UINotificationFeedbackGenerator().notificationOccurred(.success) }
}

// MARK: - Type

/// System font at 1.0's sizes, scaled with Dynamic Type. `lh` is 1.0's line height,
/// approximated with line spacing (SwiftUI can only add space, not remove it).
private struct SurfFont: ViewModifier {
    @ScaledMetric private var size: CGFloat
    let base: CGFloat
    let weight: Font.Weight
    let lh: CGFloat?

    init(_ size: CGFloat, _ weight: Font.Weight, _ lh: CGFloat?) {
        _size = ScaledMetric(wrappedValue: size, relativeTo: .body)
        base = size
        self.weight = weight
        self.lh = lh
    }

    func body(content: Content) -> some View {
        let spacing = lh.map { max(0, $0 * size / base - size * 1.193) } ?? 0
        content.font(.system(size: size, weight: weight)).lineSpacing(spacing)
    }
}

extension View {
    func surf(_ size: CGFloat, _ weight: Font.Weight = .regular, lh: CGFloat? = nil) -> some View {
        modifier(SurfFont(size, weight, lh))
    }

    /// 1.0's text shadow, so copy stays readable over the sun and the bright sky.
    func seaShadow(_ alpha: Double = 0.45) -> some View {
        shadow(color: .black.opacity(alpha), radius: 6, x: 0, y: 1)
    }

    /// A translucent glass card over the sea.
    func glassCard(radius: CGFloat = 20) -> some View {
        background(RoundedRectangle(cornerRadius: radius).fill(Ocean.glass))
            .overlay(RoundedRectangle(cornerRadius: radius).strokeBorder(Ocean.glassLine, lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: radius))
    }

    /// An entrance like Reanimated's FadeIn / FadeInDown / FadeInUp: fade (and
    /// slide `dy` points) in after `delay` ms.
    func enter(_ ms: Double, delay: Double = 0, dy: CGFloat = 0) -> some View {
        modifier(Enter(ms: ms, delay: delay, dy: dy))
    }
}

private struct Enter: ViewModifier {
    let ms: Double, delay: Double, dy: CGFloat
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : dy)
            .onAppear {
                withAnimation(.timingCurve(0.455, 0.03, 0.515, 0.955, duration: ms / 1000).delay(delay / 1000)) {
                    shown = true
                }
            }
    }
}

/// Pressable without any pressed look, like 1.0's.
struct Bare: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.contentShape(Rectangle())
    }
}

// MARK: - Shared pieces

/// Chips that wrap onto new lines, like 1.0's flex-wrap rows.
struct Flow: Layout {
    var spacing: CGFloat = 10

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(width: proposal.width ?? .infinity, subviews)
        return CGSize(width: proposal.width ?? rows.width, height: rows.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (i, p) in arrange(width: bounds.width, subviews).points.enumerated() {
            subviews[i].place(at: CGPoint(x: bounds.minX + p.x, y: bounds.minY + p.y), proposal: .unspecified)
        }
    }

    private func arrange(width: CGFloat, _ subviews: Subviews) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
        var points: [CGPoint] = []
        var x: CGFloat = 0, y: CGFloat = 0, rowH: CGFloat = 0, maxX: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x > 0 && x + s.width > width {
                x = 0
                y += rowH + spacing
                rowH = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += s.width + spacing
            maxX = max(maxX, x - spacing)
            rowH = max(rowH, s.height)
        }
        return (points, maxX, y + rowH)
    }
}

/// The floating close button every layer shares: a small dark glass orb, so the X
/// stays readable over the sun, the bright sky, and the deep alike.
struct CloseOrb: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Ocean.text)
                .frame(width: 40, height: 40)
                .background(Circle().fill(Color.rgba(6, 22, 32, 0.45)))
                .overlay(Circle().strokeBorder(Color.rgba(234, 244, 251, 0.14), lineWidth: 1))
                .padding(10)
        }
        .buttonStyle(Bare())
        .padding(-10)
        .accessibilityLabel("Close")
    }
}

/// The breath pacer: a rounded pill whose fill rises on the inhale and drains on
/// the exhale. Shared by the ride and the Settings pace picker.
struct LungBar: View {
    let fill: Driven
    var body: some View {
        TimelineView(.animation) { tl in
            let f = fill.at(tl.date.ms)
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 26).strokeBorder(Ocean.crest, lineWidth: 2)
                RoundedRectangle(cornerRadius: 20)
                    .fill(Ocean.crest)
                    .frame(width: 36, height: max(0, f * 166))
                    .opacity(0.8 + f * 0.2)
                    .padding(.bottom, 8)
            }
            .frame(width: 52, height: 182)
            .clipShape(RoundedRectangle(cornerRadius: 26))
        }
        .accessibilityHidden(true)
    }
}

/// The big filled call to action used across layers.
struct CTA: View {
    let title: String
    var color: Color = Ocean.crest
    var radius: CGFloat = 18
    var height: CGFloat = 20
    var size: CGFloat = 18
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title)
                .surf(size, .heavy)
                .foregroundStyle(Ocean.bgDeep)
                .frame(maxWidth: .infinity)
                .padding(.vertical, height)
                .background(RoundedRectangle(cornerRadius: radius).fill(color))
        }
        .buttonStyle(Bare())
    }
}

/// A small all-caps kicker above a headline.
struct Kicker: View {
    let text: String
    var color: Color = Ocean.crest
    var body: some View {
        Text(text).surf(15, .bold).tracking(0.5).textCase(.uppercase).foregroundStyle(color).padding(.bottom, 14)
    }
}
