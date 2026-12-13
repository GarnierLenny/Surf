import SwiftUI
import UIKit

// The dive scene, ported from 1.0's DiveScene.tsx with every number kept. One value
// drives the world: `depth` (0 = sky, 1 = seabed), plus a free-running clock (ms)
// for ambient motion. Each layer fades in over the depth band where it belongs:
// sky, surface, open water, twilight, midnight, sand. Layers whose band is out of
// view are skipped, so only what you see is drawn.

/// One clock for every copy of the sea, so the tabs' copies swell in step with the root one.
private let seaEpoch = Date().ms

struct DiveScene: View {
    /// The depth the home rests at: the ocean surface.
    static let surfaceDepth = 0.16

    let sea: Sea
    /// Your placed pieces, slot by slot ("" = empty).
    let reef: [String]
    /// Parallax scale: 1 = full plunge, 0.15 with Reduce Motion.
    let motion: Double
    /// Stops drawing while something opaque covers this copy of the sea.
    var paused = false
    /// The crab and the garden eels on the sand. The Journal's copy leaves them out: its own
    /// sand lies on this sand line, and they'd poke out of it.
    var residents = true

    var body: some View {
        TimelineView(.animation(paused: paused)) { tl in
            Canvas { ctx, size in
                let now = tl.date.ms
                let f = Frame(w: size.width, h: size.height, t: now - seaEpoch, d: sea.depth.at(now), m: motion)
                Painter(f: f, sea: sea, now: now, reef: reef, residents: residents).draw(ctx)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Screen-space y of the waterline at a given depth.
    static func surfaceY(_ depth: Double, _ h: Double) -> Double {
        band(depth, [0.08, 0.28], [h * 0.95, -300])
    }

    /// Screen-space y of the sand line at a given depth (the journal lays its sand on it).
    static func sandTop(_ depth: Double, _ h: Double) -> Double {
        band(depth, [0.9, 1], [h + 120, h * 0.16])
    }
}

/// Clamped piecewise-linear interpolation (Reanimated's interpolate with CLAMP).
func band(_ v: Double, _ input: [Double], _ output: [Double]) -> Double {
    if v <= input[0] { return output[0] }
    for k in 1..<input.count where v <= input[k] {
        let span = input[k] - input[k - 1]
        if span == 0 { return output[k] }
        return output[k - 1] + (output[k] - output[k - 1]) * (v - input[k - 1]) / span
    }
    return output[output.count - 1]
}

private func mod(_ a: Double, _ b: Double) -> Double { a.truncatingRemainder(dividingBy: b) }

/// Reanimated's interpolateColor in RGB: blended in linear light (gamma 2.2).
private func gradientColor(_ v: Double, _ stops: [Double], _ hexes: [UInt32]) -> Color {
    func ch(_ shift: UInt32) -> Double {
        let lin = hexes.map { pow(Double(($0 >> shift) & 0xff) / 255, 2.2) }
        return (pow(band(v, stops, lin), 1 / 2.2) * 255).rounded() / 255
    }
    return Color(.sRGB, red: ch(16), green: ch(8), blue: ch(0))
}

struct Frame {
    let w: Double, h: Double
    let t: Double // clock, ms
    let d: Double // depth
    let m: Double // motion (parallax scale)
}

private extension Path {
    mutating func m(_ x: Double, _ y: Double) { move(to: CGPoint(x: x, y: y)) }
    mutating func l(_ x: Double, _ y: Double) { addLine(to: CGPoint(x: x, y: y)) }
    mutating func q(_ cx: Double, _ cy: Double, _ x: Double, _ y: Double) {
        addQuadCurve(to: CGPoint(x: x, y: y), control: CGPoint(x: cx, y: cy))
    }
    mutating func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double) {
        addEllipse(in: CGRect(x: x, y: y, width: w, height: h))
    }
    mutating func z() { closeSubpath() }
}

private extension GraphicsContext {
    func fill(_ p: Path, _ c: Color) { fill(p, with: .color(c)) }
    func stroke(_ p: Path, _ c: Color, _ w: Double, round: Bool = false, roundJoin: Bool = false) {
        stroke(p, with: .color(c), style: StrokeStyle(lineWidth: w, lineCap: round ? .round : .butt,
                                                       lineJoin: roundJoin ? .round : .miter))
    }
    func circle(_ x: Double, _ y: Double, _ r: Double, _ c: Color) {
        fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(c))
    }
    /// Skia's BlurMask: the shapes drawn with it come out soft.
    func blurred(_ r: Double) -> GraphicsContext {
        var c = self
        c.addFilter(.blur(radius: r))
        return c
    }
    /// A Group with opacity and a transform list (translate, then scale, then rotate).
    func group(_ op: Double, x: Double = 0, y: Double = 0, sx: Double = 1, sy: Double = 1, rot: Double = 0) -> GraphicsContext {
        var c = self
        c.opacity *= op
        c.translateBy(x: x, y: y)
        if sx != 1 || sy != 1 { c.scaleBy(x: sx, y: sy) }
        if rot != 0 { c.rotate(by: .radians(rot)) }
        return c
    }
}

private func hex(_ v: UInt32, _ a: Double = 1) -> Color { Color(hex: v, a) }
private let rgba = Color.rgba

// MARK: - Layer data (1.0's tables, unchanged)

private let gradStops = [0, 0.2, 0.4, 0.62, 1.0]
// At the surface band the sky lightens toward the horizon, like the app icon.
private let gradTop: [UInt32] = [0x57a6db, 0x6db4dd, 0x2c86a0, 0x0a3648, 0x040d16]
private let gradBottom: [UInt32] = [0xdcebf0, 0xd6eaf2, 0x0e3a4e, 0x051520, 0x02080e]

// How far layers travel per unit of depth, in screen heights.
private let skyParallax = 9.0
private let seaParallax = 8.0
private let windParallax = 3.0
private let sunX = 0.86

private struct Cloud { let y, s, op, speed, phase: Double }
private let clouds = [
    Cloud(y: 0.13, s: 1.15, op: 0.95, speed: 0.006, phase: 40),
    Cloud(y: 0.23, s: 0.85, op: 0.8, speed: 0.009, phase: 260),
    Cloud(y: 0.31, s: 1.35, op: 0.6, speed: 0.004, phase: 520),
    Cloud(y: 0.09, s: 0.7, op: 0.75, speed: 0.011, phase: 700),
]
private let cloudPath: Path = {
    var p = Path() // flat bottom, angular bumped top
    p.m(0, 22); p.l(10, 8); p.l(26, 2); p.l(40, 9); p.l(54, 0); p.l(70, 7); p.l(84, 22); p.z()
    return p
}()

private struct Bird { let y, size, speed, phase: Double }
private let birds = [
    Bird(y: 0.18, size: 11, speed: 0.05, phase: 0),
    Bird(y: 0.22, size: 8, speed: 0.06, phase: 180),
    Bird(y: 0.15, size: 9, speed: 0.045, phase: 420),
]

private struct Wind { let y, len, w, speed, phase, op: Double }
private let winds = [
    Wind(y: 0.42, len: 90, w: 2, speed: 0.09, phase: 0, op: 0.5),
    Wind(y: 0.55, len: 130, w: 2.5, speed: 0.12, phase: 200, op: 0.4),
    Wind(y: 0.68, len: 70, w: 1.5, speed: 0.1, phase: 420, op: 0.45),
    Wind(y: 0.48, len: 110, w: 2, speed: 0.14, phase: 640, op: 0.35),
    Wind(y: 0.78, len: 80, w: 1.5, speed: 0.11, phase: 300, op: 0.4),
]

private struct Ray { let spread, w, sway, phase: Double }
private let rays = [
    Ray(spread: -1.15, w: 42, sway: 0.0007, phase: 0),
    Ray(spread: -0.7, w: 34, sway: 0.0009, phase: 1.5),
    Ray(spread: -0.35, w: 30, sway: 0.0006, phase: 3),
    Ray(spread: 0.05, w: 46, sway: 0.001, phase: 4.5),
    Ray(spread: 0.4, w: 28, sway: 0.0011, phase: 2.2),
]

/// A creature that crosses the screen through its depth band `appear` [in0, in1, out0, out1].
private struct Swimmer {
    var x = 0.0, y = 0.0, size: Double, speed = 0.0, dir = 1.0, phase: Double
    var drift = 0.0, color: Color = .white
    let appear: [Double]
    var center: Double { (appear[1] + appear[2]) / 2 }
}

private let fish = [
    Swimmer(y: 0.5, size: 24, speed: 0.03, dir: 1, phase: 0, color: hex(0xffb15a), appear: [0.18, 0.26, 0.4, 0.5]),
    Swimmer(y: 0.58, size: 17, speed: 0.045, dir: -1, phase: 120, color: hex(0xffd27a), appear: [0.22, 0.3, 0.46, 0.56]),
    Swimmer(y: 0.44, size: 14, speed: 0.06, dir: 1, phase: 300, color: hex(0x7fe3f0), appear: [0.26, 0.36, 0.52, 0.62]),
    Swimmer(y: 0.62, size: 12, speed: 0.07, dir: -1, phase: 900, color: hex(0x9fe8b0), appear: [0.3, 0.4, 0.56, 0.66]),
    Swimmer(y: 0.52, size: 20, speed: 0.028, dir: 1, phase: 220, color: hex(0x5aa0b8), appear: [0.38, 0.5, 0.66, 0.78]),
    Swimmer(y: 0.58, size: 30, speed: 0.022, dir: -1, phase: 80, color: hex(0x3f6f86), appear: [0.55, 0.68, 0.9, 1]),
    Swimmer(y: 0.54, size: 20, speed: 0.035, dir: 1, phase: 500, color: hex(0x2f5a72), appear: [0.6, 0.72, 0.92, 1]),
    Swimmer(y: 0.6, size: 16, speed: 0.05, dir: -1, phase: 640, color: hex(0x456f88), appear: [0.64, 0.76, 0.94, 1]),
]
/// The four bright shallow fish and the mid one, as rigs with their haze (the three deep fish stay silhouettes).
private let reefFish: [(rig: Rig, haze: Double)] = [
    (SeaRigs.clownfish, 0.1), (SeaRigs.butterflyfish, 0.2), (SeaRigs.parrotfish, 0.3), (SeaRigs.butterflyfish, 0.4), (SeaRigs.lanternfish, 0.5),
]
private let dolphins = [
    Swimmer(y: 0.42, size: 74, speed: 0.06, dir: 1, phase: 60, appear: [0.14, 0.18, 0.34, 0.44]),
    Swimmer(y: 0.52, size: 56, speed: 0.055, dir: 1, phase: 520, appear: [0.16, 0.22, 0.38, 0.48]),
]
private let whale = Swimmer(y: 0.52, size: 0.42, speed: 0.006, dir: 1, phase: 120, color: rgba(24, 58, 78, 0.72), appear: [0.72, 0.82, 0.94, 1])
private let turtle = Swimmer(y: 0.5, size: 58, speed: 0.016, dir: 1, phase: 90, appear: [0.28, 0.38, 0.54, 0.64])
private let manta = Swimmer(y: 0.52, size: 0.36, speed: 0.011, dir: -1, phase: 45, appear: [0.44, 0.56, 0.72, 0.84])
private let squid = Swimmer(y: 0.56, size: 30, speed: 0.02, dir: 1, phase: 210, appear: [0.5, 0.6, 0.76, 0.86])
private let angler = Swimmer(y: 0.5, size: 54, speed: 0.009, dir: -1, phase: 130, appear: [0.78, 0.87, 0.96, 1])
private let shoals = [
    Swimmer(y: 0.48, size: 10, speed: 0.022, dir: 1, phase: 0, color: rgba(178, 226, 240, 0.9), appear: [0.4, 0.52, 0.68, 0.8]),
    Swimmer(y: 0.62, size: 8, speed: 0.03, dir: -1, phase: 400, color: rgba(150, 210, 228, 0.8), appear: [0.46, 0.58, 0.74, 0.86]),
]
private let lanterns = Swimmer(y: 0.54, size: 9, speed: 0.026, dir: -1, phase: 340, appear: [0.62, 0.72, 0.88, 0.96])
private let baitBall = Swimmer(x: 0.5, y: 0.5, size: 7, speed: 0.0011, phase: 0, appear: [0.32, 0.44, 0.6, 0.7])
private let jellies = [
    Swimmer(x: 0.25, size: 46, phase: 0, drift: 0.0009, color: rgba(184, 150, 232, 0.5), appear: [0.42, 0.55, 0.72, 0.85]),
    Swimmer(x: 0.72, size: 34, phase: 2, drift: 0.0011, color: rgba(150, 202, 236, 0.5), appear: [0.5, 0.62, 0.8, 0.92]),
    Swimmer(x: 0.5, size: 56, phase: 4, drift: 0.0007, color: rgba(202, 160, 224, 0.42), appear: [0.56, 0.68, 0.86, 0.97]),
]
private let combJellies = [
    Swimmer(x: 0.3, y: 0.46, size: 36, phase: 1.2, drift: 0.0008, appear: [0.52, 0.62, 0.78, 0.88]),
    Swimmer(x: 0.76, y: 0.56, size: 27, phase: 4.4, drift: 0.001, appear: [0.58, 0.68, 0.84, 0.94]),
]
private let siphonophore = Swimmer(x: 0.66, size: 120, phase: 3.1, drift: 0.0006, appear: [0.68, 0.78, 0.93, 1])

private let shoalOffsets: [(Double, Double)] = [
    (0, 0), (16, -8), (30, 4), (44, -6), (12, 12), (28, -14), (50, 8), (60, -4),
    (8, -18), (40, 16), (56, -16), (20, 20), (68, 6), (36, -2),
]
private let lanternOffsets: [(Double, Double)] = [(0, 0), (18, -10), (34, 3), (12, 12), (30, -20), (48, -7), (44, 13)]
private let combRows = [-0.66, -0.22, 0.22, 0.66]
private let combColors = [hex(0xff9ed2), hex(0x9ff2ff), hex(0xffe9a6)]

private struct BubbleCfg { let x, r, speed, wobble, phase: Double }
private let bubbles = [
    BubbleCfg(x: 0.2, r: 3, speed: 0.03, wobble: 10, phase: 0),
    BubbleCfg(x: 0.35, r: 2, speed: 0.045, wobble: 8, phase: 300),
    BubbleCfg(x: 0.5, r: 4, speed: 0.025, wobble: 14, phase: 600),
    BubbleCfg(x: 0.62, r: 2.5, speed: 0.05, wobble: 9, phase: 150),
    BubbleCfg(x: 0.78, r: 3.5, speed: 0.035, wobble: 12, phase: 450),
    BubbleCfg(x: 0.28, r: 2, speed: 0.055, wobble: 7, phase: 800),
    BubbleCfg(x: 0.7, r: 3, speed: 0.03, wobble: 11, phase: 950),
    BubbleCfg(x: 0.45, r: 2.5, speed: 0.042, wobble: 9, phase: 1100),
    BubbleCfg(x: 0.86, r: 2, speed: 0.048, wobble: 8, phase: 260),
    BubbleCfg(x: 0.15, r: 3, speed: 0.033, wobble: 13, phase: 720),
]

// Bioluminescent plankton and marine snow, generated as in 1.0.
private let glow = (0..<16).map { i -> (x: Double, y: Double, r: Double, phase: Double, tw: Double) in
    let d = Double(i)
    return (mod(d * 0.0417 + 0.05, 1), mod(d * 0.137 + 0.08, 1), 1.2 + Double(i % 3) * 0.9, d * 0.9, 0.0016 + Double(i % 4) * 0.0008)
}
private let snow = (0..<18).map { i -> (fx: Double, r: Double, speed: Double, phase: Double, wob: Double) in
    let d = Double(i)
    return (mod(d * 0.053 + 0.03, 1), 0.8 + Double(i % 3) * 0.5, 0.008 + Double(i % 5) * 0.005, d * 137, 5 + Double(i % 4) * 4)
}

private struct Streak { let x, len, w, speed, phase: Double }
private let streaks = [
    Streak(x: 0.1, len: 60, w: 2, speed: 1.1, phase: 0),
    Streak(x: 0.22, len: 90, w: 2.5, speed: 1.4, phase: 130),
    Streak(x: 0.34, len: 50, w: 1.5, speed: 1.0, phase: 260),
    Streak(x: 0.46, len: 110, w: 3, speed: 1.6, phase: 60),
    Streak(x: 0.56, len: 70, w: 2, speed: 1.2, phase: 300),
    Streak(x: 0.66, len: 95, w: 2.5, speed: 1.5, phase: 180),
    Streak(x: 0.78, len: 55, w: 1.5, speed: 1.1, phase: 90),
    Streak(x: 0.88, len: 100, w: 3, speed: 1.7, phase: 240),
    Streak(x: 0.16, len: 80, w: 2, speed: 1.3, phase: 350),
    Streak(x: 0.72, len: 65, w: 2, speed: 1.2, phase: 400),
]

// Breath filaments: one-shot light streaks that ride past you as you breathe.
private struct BreathStreak { let x, sf, len, w, d, dur: Double; let inhale: Bool }
private let breathStreaks = [
    BreathStreak(x: 0.08, sf: 0.15, len: 92, w: 2, d: 0.0, dur: 0.52, inhale: true),
    BreathStreak(x: 0.2, sf: 0.75, len: 60, w: 1.4, d: 0.22, dur: 0.48, inhale: false),
    BreathStreak(x: 0.32, sf: 0.35, len: 112, w: 2.4, d: 0.1, dur: 0.55, inhale: false),
    BreathStreak(x: 0.57, sf: 0.9, len: 70, w: 1.5, d: 0.3, dur: 0.45, inhale: true),
    BreathStreak(x: 0.7, sf: 0.2, len: 100, w: 2, d: 0.05, dur: 0.52, inhale: false),
    BreathStreak(x: 0.84, sf: 0.55, len: 82, w: 1.8, d: 0.26, dur: 0.5, inhale: true),
    BreathStreak(x: 0.93, sf: 0.05, len: 64, w: 1.4, d: 0.16, dur: 0.48, inhale: false),
    BreathStreak(x: 0.45, sf: 0.62, len: 56, w: 1.2, d: 0.34, dur: 0.45, inhale: true),
]

// MARK: - The reef
// The pieces you placed stand on the seabed, two rows: three at the back, four in
// front. Their drawings are the app's piece assets (Reef.swift says who earns what).
// The crab and the garden eels live there from wave zero.

extension DiveScene {
    /// Where each slot stands, for a screen `w` wide whose sand starts at `top`.
    static func reefSpots(w: Double, top: Double) -> [(x: Double, base: Double, k: Double)] {
        let u = w / 390
        return [(0.22, 30, 2.0), (0.5, 22, 2.0), (0.78, 30, 2.0),
                (0.13, 100, 2.4), (0.38, 108, 2.4), (0.62, 108, 2.4), (0.87, 100, 2.4)]
            .map { (x: w * $0.0, base: top + $0.1 * u, k: $0.2 * u) }
    }
}

/// Pieces that swim rather than stand: they bob instead of sway.
private let reefSwimmers: Set<String> = ["clownfish", "jellyfish", "turtle", "ray", "puffer", "lanternfish", "butterflyfish",
                                         "parrotfish", "dolphin", "manta", "otter", "moonjelly", "whaleshark", "bluewhale",
                                         "cuttlefish", "shrimp", "seadragon"]

private let eels: [(fx: Double, h: Double, phase: Double)] = [
    (0.09, 34, 0.5), (0.15, 26, 2.1), (0.46, 38, 3.9), (0.87, 30, 1.3), (0.94, 24, 5.2),
]

// MARK: - The wordmark
// "SURF" at the scale of the app icon, standing on the waterline at the home
// depth. The submerged half goes through Wordmark.metal: thin-slice refraction,
// tinted and dissolving with depth. Half strength, so the UI keeps the front row.

private struct WordLayout {
    let size: Double
    let xs: [Double]
    let widths: [Double]

    static let word = ["S", "U", "R", "F"]
    static let fontName = "HelveticaNeue-Medium"
    nonisolated(unsafe) private static var cache: [Double: WordLayout] = [:]

    /// As big as the frame allows with all four letters visible.
    static func forWidth(_ width: Double) -> WordLayout {
        if let l = cache[width] { return l }
        func advance(_ s: String, _ size: Double) -> Double {
            let font = UIFont(name: fontName, size: size) ?? .systemFont(ofSize: size, weight: .medium)
            return (s as NSString).size(withAttributes: [.font: font]).width
        }
        let probeTotal = word.reduce(0) { $0 + advance($1, 100) } + 3 * Double(word.count - 1)
        let size = width * 0.97 / (probeTotal / 100)
        let gap = size * 0.03
        let widths = word.map { advance($0, size) }
        var cursor = (width - (widths.reduce(0, +) + gap * Double(word.count - 1))) / 2
        let xs = widths.map { w -> Double in
            defer { cursor += w + gap }
            return cursor
        }
        let l = WordLayout(size: size, xs: xs, widths: widths)
        cache[width] = l
        return l
    }
}

// MARK: - Painter

private struct Painter {
    let f: Frame
    let sea: Sea
    let now: Double
    let reef: [String]
    let residents: Bool

    var w: Double { f.w }
    var h: Double { f.h }
    var t: Double { f.t }
    var d: Double { f.d }
    var m: Double { f.m }
    var th: SeaTheme { sea.theme }

    func draw(_ ctx: GraphicsContext) {
        let rect = Path(CGRect(x: 0, y: 0, width: w, height: h))
        ctx.fill(rect, with: .linearGradient(
            Gradient(colors: [gradientColor(d, gradStops, th.gradTop), gradientColor(d, gradStops, th.gradBottom)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: h)))
        sky(ctx)
        if dressed { dressing(ctx) }
        if th.weather == .aurora { aurora(ctx) }
        clouds.forEach { cloud(ctx, $0) }
        if th.weather == .storm { storm(ctx) }
        if !th.night && th.light != nil { birds.forEach { bird(ctx, $0) } }
        winds.forEach { wind(ctx, $0) }
        surface(ctx)
        wordmark(ctx)
        foam(ctx)
        if th.weather == .plankton { plankton(ctx) }
        if th.weather == .petals { petals(ctx) }
        if th.weather == .storm { splashes(ctx) }
        if dressed { waterDressing(ctx) }
        specks(ctx)
        godRays(ctx)
        whaleLayer(ctx)
        mantaLayer(ctx)
        for (i, cfg) in fish.enumerated() { fishLayer(ctx, cfg, i) }
        dolphins.forEach { dolphin(ctx, $0) }
        turtleLayer(ctx)
        shoals.forEach { shoal(ctx, $0) }
        baitBallLayer(ctx)
        for (i, cfg) in jellies.enumerated() { jelly(ctx, cfg, i) }
        squidLayer(ctx)
        combJellies.forEach { combJelly(ctx, $0) }
        bubbles.forEach { bubble(ctx, $0) }
        glowLayer(ctx)
        lanternLayer(ctx)
        siphonophoreLayer(ctx)
        anglerLayer(ctx)
        marineSnow(ctx)
        glowRibbon(ctx)
        breath(ctx)
        seabed(ctx)
        speedStreaks(ctx)
    }

    /// Parallax for creatures: centred at `cfg.y` in the middle of their band.
    func rise(_ s: Swimmer, _ k: Double = seaParallax) -> Double { (s.center - d) * h * k * m }

    /// x of a creature crossing the screen.
    func crossX(_ s: Swimmer, phaseK: Double, margin: Double, size: Double) -> Double {
        let span = w + size * margin * 2
        let p = mod(t * s.speed + s.phase * phaseK, span)
        return s.dir > 0 ? p - size * margin : w - p + size * margin
    }

    // MARK: Rigged swimmers (parts from SeaRigs.swift, generated from the reef pieces' art)

    /// The water's own colour at this depth: creatures are mixed toward it, so they sit in the sea.
    var waterColor: Color { gradientColor(max(d, 0.4), gradStops, th.gradTop) }

    /// Draws at `op` as one composite, so overlapping parts never show through each other while fading.
    func layered(_ ctx: GraphicsContext, _ op: Double, _ body: (GraphicsContext) -> Void) {
        guard op > 0 else { return }
        var c = ctx
        c.opacity *= op
        c.drawLayer { body($0) }
    }

    /// Where a part is at `clock` seconds: sine-eased, around its pivot. `amp` scales the gesture.
    func rigTransform(_ mo: RigMotion, _ clock: Double, _ amp: Double) -> CGAffineTransform {
        let tau = clock - mo.d
        func frac(_ v: Double) -> Double { v - v.rounded(.down) }
        func ease(_ v: Double) -> Double { (1 - cos(.pi * v)) / 2 }
        let a = mo.a * amp * .pi / 180
        let tr: CGAffineTransform
        switch mo.kind {
        case .swing:
            tr = CGAffineTransform(rotationAngle: -a * cos(.pi * tau / mo.t))
        case .stroke: // out in 42% of the cycle, back in the rest
            let u = frac(tau / (mo.t * 2))
            tr = CGAffineTransform(rotationAngle: a * (u < 0.42 ? -cos(.pi * u / 0.42) : cos(.pi * (u - 0.42) / 0.58)))
        case .skew:
            tr = CGAffineTransform(a: 1, b: tan(-a * cos(.pi * tau / mo.t)), c: 0, d: 1, tx: 0, ty: 0)
        case .bell:
            let u = frac(tau / mo.t)
            let e = (u < 0.3 ? ease(u / 0.3) : 1 - ease((u - 0.3) / 0.7)) * amp
            tr = CGAffineTransform(scaleX: 1 - 0.12 * e, y: 1 + 0.07 * e)
        case .skirt:
            tr = CGAffineTransform(scaleX: 1, y: 1 + (0.05 - 0.19 * ease(tau / mo.t)) * amp)
        }
        return CGAffineTransform(translationX: -mo.x, y: -mo.y).concatenating(tr)
            .concatenating(CGAffineTransform(translationX: mo.x, y: mo.y))
    }

    /// A rigged creature at (x, y), `k` points per art unit, facing the way it moves (the art faces left).
    /// Its parts move on `clock` (seconds; the scene's own by default). `haze` mixes it toward the water.
    func drawRig(_ ctx: GraphicsContext, _ rig: Rig, x: Double, y: Double, k: Double, dir: Double, op: Double,
                 haze: Double = 0, clock: Double? = nil, amp: Double = 1, rot: Double = 0) {
        let clk = clock ?? t / 1000
        let a = amp * min(m, 1)
        layered(ctx, op) { layer in
            var c = layer
            c.translateBy(x: x, y: y)
            c.scaleBy(x: -dir * k, y: k)
            if rot != 0 { c.rotate(by: .radians(rot)) }
            if rig.shiftY != 0 { c.translateBy(x: 0, y: rig.shiftY) }
            if let root = rig.root { c.concatenate(rigTransform(root, clk, a)) }
            for part in rig.parts {
                var pc = c
                if let mo = part.motion { pc.concatenate(rigTransform(mo, clk, a)) }
                for s in part.shapes {
                    var sc = pc
                    if let clip = s.clip { sc.clip(to: clip) }
                    if s.stroke > 0 { sc.stroke(s.path, s.color, s.stroke, round: true) } else { sc.fill(s.path, s.color) }
                }
            }
            if haze > 0 { // only where the creature is: the background is untouched
                var hz = layer
                hz.blendMode = .sourceAtop
                hz.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(waterColor.opacity(haze)))
            }
        }
    }

    // MARK: Sky

    func sky(_ ctx: GraphicsContext) {
        let op = band(d, [0, 0.25, 0.4], [1, 1, 0])
        guard op > 0 else { return }
        if th.night && !dressed { stars(ctx, op) }
        guard let light = th.light, !dressed else { return } // the free seas place their own light
        // Its own gentle parallax, so it stays in the corner through the surface band.
        let c = ctx.group(op, y: h * (0.18 - d * 0.44 * m) + sin(t * 0.0004) * 6)
        let cx = w * sunX
        if th.night { // the moon: smaller, cooler, a wide soft halo
            c.blurred(26).circle(cx, 0, 46, hex(light, 0.35))
            c.circle(cx, 0, 22, hex(light))
        } else {
            c.blurred(20).circle(cx, 0, 40, hex(0xfff6d8))
            c.circle(cx, 0, 30, hex(light))
        }
    }

    func cloud(_ ctx: GraphicsContext, _ cfg: Cloud) {
        let op = band(d, [0, 0.22, 0.4], [cfg.op, cfg.op, 0]) * th.clouds
        guard op > 0 else { return }
        let x = mod(t * cfg.speed + cfg.phase, w + 280) - 220
        let c = ctx.group(op, x: x, y: h * cfg.y - d * h * skyParallax * m, sx: cfg.s, sy: cfg.s)
        c.fill(cloudPath, hex(th.cloudTint))
        c.stroke(cloudPath, th.cloudTint == 0xffffff ? rgba(180, 210, 230, 0.5) : hex(th.cloudTint, 0.6), 1)
    }

    func bird(_ ctx: GraphicsContext, _ cfg: Bird) {
        let op = band(d, [0, 0.18, 0.32], [0.75, 0.75, 0])
        guard op > 0 else { return }
        let flap = 5 + sin(t * 0.008 + cfg.phase) * 4
        let s = cfg.size
        var p = Path()
        p.m(-s, 0); p.q(-s * 0.4, -flap, 0, 0); p.q(s * 0.4, -flap, s, 0)
        let x = mod(t * cfg.speed + cfg.phase * 3, w + 80) - 40
        let y = h * cfg.y - d * h * skyParallax * m + sin(t * 0.001 + cfg.phase) * 10
        ctx.group(op, x: x, y: y).stroke(p, hex(0x26435c), 2, round: true, roundJoin: true)
    }

    func wind(_ ctx: GraphicsContext, _ cfg: Wind) {
        let op = band(d, [0, 0.14, 0.28], [cfg.op, cfg.op, 0]) * (th == .sunlit ? 1 : 0.3)
        guard op > 0 else { return }
        let x = mod(t * cfg.speed + cfg.phase, w + cfg.len + 140) - cfg.len - 70
        let y = h * cfg.y - d * h * windParallax * m
        // A travelling ripple along the streak: the whole gust serpents.
        var p = Path()
        for i in 0...12 {
            let fx = Double(i) / 12
            let yy = sin(fx * .pi * 1.6 + t * 0.0035 + cfg.phase) * 1.3
            i == 0 ? p.m(fx * cfg.len, yy) : p.l(fx * cfg.len, yy)
        }
        ctx.group(op, x: x, y: y).stroke(p, rgba(255, 255, 255, 0.55), cfg.w, round: true)
    }

    // MARK: Surface

    var surfaceOpacity: Double { band(d, [0.05, 0.13, 0.4, 0.54], [0, 1, 1, 0]) }

    /// The first run's urge: one big swell rolls in from the right, crests under your thumb
    /// and rolls out to the left, its front steeper than its back.
    func heave(_ fx: Double) -> Double {
        let dx = fx - sea.urgeX
        return sea.urge * h * 0.2 * (0.4 + 0.6 * exp(-pow(dx / (dx < 0 ? 0.2 : 0.36), 2)))
    }

    /// The chop grows with the urge, up to three times at its crest.
    var chop: Double { (1 + 2 * sea.urge) * th.chop }

    /// A swell's top edge at fx: two summed sines. Under a storm, two short choppy waves ride
    /// on top, their strength rolling along the swell in groups, so no two crests look alike.
    func wave(_ fx: Double, _ amp: Double, _ freq: Double, _ phase: Double, _ speed: Double) -> Double {
        let a = amp * chop
        var y = sin(fx * .pi * freq + t * speed + phase) * a + sin(fx * .pi * freq * 0.5 - t * speed * 0.7 + phase) * a * 0.45
        if th.weather == .storm {
            let gusts = 0.5 + 0.5 * sin(fx * .pi * 1.3 - t * 0.0007 + phase * 2)
            y += (sin(fx * .pi * freq * 2.4 + t * speed * 2.1 + phase * 1.7) * 0.4
                + sin(fx * .pi * freq * 4.1 - t * speed * 2.9 + phase * 0.6) * 0.18) * a * gusts
        }
        return y
    }

    /// One filled swell: a wavy top edge closed to the bottom.
    func swell(_ y: Double, _ amp: Double, _ freq: Double, _ phase: Double, _ speed: Double) -> Path {
        var p = Path()
        p.m(0, y)
        for i in 0...42 {
            let fx = Double(i) / 42
            p.l(fx * w, y - heave(fx) + wave(fx, amp, freq, phase, speed))
        }
        p.l(w, h); p.l(0, h); p.z()
        return p
    }

    func surface(_ ctx: GraphicsContext) {
        let op = surfaceOpacity
        guard op > 0 else { return }
        let sy = DiveScene.surfaceY(d, h)
        let c = ctx.group(op)
        c.fill(swell(sy - 10, 8, 2.0, 0.0, 0.0012), hex(th.swellBack.0, th.swellBack.1))
        c.fill(swell(sy - 2, 7, 1.6, 1.3, 0.0016), hex(th.swellMid.0, th.swellMid.1))
        c.fill(swell(sy + 6, 9, 2.2, 2.4, 0.0019), with: .linearGradient(
            Gradient(stops: [.init(color: hex(th.swellFront[0]), location: 0), .init(color: hex(th.swellFront[1]), location: 0.45),
                             .init(color: hex(th.swellFront[2]), location: 1)]),
            startPoint: CGPoint(x: 0, y: sy), endPoint: CGPoint(x: 0, y: h)))
    }

    /// The front crest: the foam line's y at x, the front swell's own edge.
    func crestY(_ x: Double) -> Double {
        let fx = x / w
        return DiveScene.surfaceY(d, h) + 6 - heave(fx) + wave(fx, 9, 2.2, 2.4, 0.0019)
    }

    func crestPath() -> Path {
        var p = Path()
        for i in 0...42 {
            let x = Double(i) / 42 * w
            i == 0 ? p.m(x, crestY(x)) : p.l(x, crestY(x))
        }
        return p
    }

    /// The foam rides the front crest exactly; drawn after the wordmark so the
    /// letters pierce the surface and the foam passes in front of them.
    func foam(_ ctx: GraphicsContext) {
        let op = surfaceOpacity
        guard op > 0 else { return }
        let p = crestPath()
        let c = ctx.group(op)
        if th.weather == .plankton { c.blurred(8).stroke(p, hex(th.foamSoft.0, 0.5), 10, round: true) } // the crest glows
        c.stroke(p, hex(th.foamSoft.0, th.foamSoft.1), 14, round: true)
        c.stroke(p, hex(th.foamBright.0, th.foamBright.1), 4.5, round: true)
    }

    /// How far letter i has surfaced, 0 to 1: the wordmark's gate brings up S, U, R, F one after
    /// another, each over half the gate (his ask, 13 Dec: letter after letter, calmly).
    func letterUp(_ i: Int) -> Double {
        let n = Double(WordLayout.word.count), span = 0.5
        let x = min(1, max(0, (sea.wordmark.at(now) - Double(i) * (1 - span) / max(1, n - 1)) / span))
        return x * x * (3 - 2 * x)
    }

    /// The four letters, each bobbing on its own phase through the waterline, and each rising out
    /// of the water as it surfaces (fading only, with Reduce Motion).
    func letters(_ c: GraphicsContext, _ L: WordLayout, _ color: Color, dy: Double = 0) {
        let waterY = DiveScene.surfaceY(DiveScene.surfaceDepth, h)
        for (i, letter) in WordLayout.word.enumerated() {
            let up = letterUp(i)
            guard up > 0.001 else { continue }
            var lc = c
            lc.opacity *= up
            let rise = m < 0.5 ? 0 : (1 - up) * L.size * 0.22
            let bob = sin(t * 0.0009 + Double(i) * 0.85) * L.size * 0.05
            let text = lc.resolve(Text(letter).font(.custom(WordLayout.fontName, fixedSize: L.size)).foregroundColor(color))
            let box = text.measure(in: CGSize(width: CGFloat.infinity, height: .infinity))
            lc.draw(text, in: CGRect(x: L.xs[i], y: waterY + L.size * 0.36 + bob + dy + rise - text.firstBaseline(in: box),
                                     width: box.width, height: box.height))
        }
    }

    func wordmark(_ ctx: GraphicsContext) {
        // Only around the resting home; sinks away as soon as you dive. The gate itself is per
        // letter (letterUp), so it isn't in this fade.
        let fade = band(d, [0.12, 0.15, 0.175, 0.205], [0, 1, 1, 0])
        guard fade > 0.001, sea.wordmark.at(now) > 0.001 else { return }
        let L = WordLayout.forWidth(w)
        let size = L.size
        let waterY = DiveScene.surfaceY(DiveScene.surfaceDepth, h)
        let top = waterY - size * 0.5
        var strip = ctx
        strip.clip(to: Path(CGRect(x: 0, y: top, width: w, height: size)))
        // Split along the moving crest, so the letters really sit in the swell.
        var below = crestPath(), above = crestPath()
        below.l(w, h); below.l(0, h); below.z()
        above.l(w, top); above.l(0, top); above.z()

        // Under the water: a dim, blurred deep copy, then the clear refracted letters.
        var deep = strip
        deep.clip(to: below)
        deep.opacity *= 0.35 * fade
        deep.addFilter(.blur(radius: 2.6))
        deep.drawLayer { letters($0, L, hex(th.wordShade), dy: 14) }

        var refr = strip
        let wrap = { (v: Double) in Float(v.truncatingRemainder(dividingBy: 2 * .pi)) }
        refr.addFilter(.layerShader(
            ShaderLibrary.wordmark(.float(DiveScene.surfaceY(d, h) + 6), .float(w), .float(wrap(t * 0.0019 + 2.4)),
                                   .float(wrap(-t * 0.00133 + 2.4)), .float(size * 0.4), .float(size * 0.03),
                                   .float(size * 0.05), .float(t * 0.00055 * m), .float(fade),
                                   .color(hex(th.wordTop)), .color(hex(th.wordDeep))),
            maxSampleOffset: CGSize(width: size * 0.12, height: 0)))
        refr.drawLayer { letters($0, L, .white) }

        // Above it: solid white, shading to ice blue toward the water, a soft shadow on the sky.
        var air = strip
        air.clip(to: above)
        air.opacity *= fade
        air.addFilter(.shadow(color: hex(th.wordShadow, 0.28), radius: 7, x: 0, y: 5))
        let baseline = waterY + size * 0.36
        air.drawLayer { l in
            l.clipToLayer { letters($0, L, .white) }
            l.fill(Path(CGRect(x: 0, y: top, width: w, height: size)), with: .linearGradient(
                Gradient(stops: [.init(color: .white, location: 0), .init(color: hex(th.wordMist), location: 0.72),
                                 .init(color: hex(th.wordIce), location: 1)]),
                startPoint: CGPoint(x: 0, y: baseline - size * 0.75), endPoint: CGPoint(x: 0, y: waterY + 8)))
        }
    }

    /// A few faint specks on the water under the letters, drifting and twinkling slowly.
    func specks(_ ctx: GraphicsContext) {
        let fade = sea.wordmark.at(now) * band(d, [0.12, 0.15, 0.175, 0.205], [0, 1, 1, 0])
        guard fade > 0.001 else { return }
        let L = WordLayout.forWidth(w)
        for i in 0..<WordLayout.word.count {
            for k in 0..<3 {
                let seed = Double(i * 3 + k)
                let x = L.xs[i] + L.widths[i] * (0.15 + 0.35 * Double(k)) + sin(t * 0.0004 + seed * 2.1) * 3
                let twinkle = 0.5 + 0.5 * sin(t * 0.0012 + seed * 1.7)
                ctx.group(fade * (0.1 + 0.2 * twinkle))
                    .circle(x, crestY(x) + 3 + Double(k % 2) * 2, 0.7 + Double((i + k) % 3) * 0.25, .white)
            }
        }
    }

    // MARK: Open water

    func godRays(_ ctx: GraphicsContext) {
        let op = band(d, [0.26, 0.42, 0.6, 0.76], [0, 1, 0.4, 0])
        guard op > 0 else { return }
        for r in rays {
            let sx = w * sunX
            let topX = sx + r.spread * w * 0.12 // tight near the sun
            let botX = sx + r.spread * w * 0.85 // splayed out at depth
            var p = Path()
            p.m(topX - r.w * 0.4, -40); p.l(topX + r.w * 0.4, -40); p.l(botX + r.w * 1.1, h); p.l(botX - r.w * 1.1, h); p.z()
            let beam = 0.1 + 0.14 * (0.5 + 0.5 * sin(t * 0.0009 + r.phase * 2))
            ctx.group(op * beam * th.rayOp, x: sin(t * r.sway + r.phase) * 26).blurred(20).fill(p, hex(th.ray))
        }
    }

    // A whale and her calf drifting through the abyss.
    func whaleLayer(_ ctx: GraphicsContext) {
        let cfg = whale
        let op = band(d, cfg.appear, [0, 0.9, 0.9, 0])
        guard op > 0 else { return }
        let s = w * cfg.size
        let span = w + s * 3.2
        let prog = mod(t * cfg.speed + cfg.phase, span)
        let x = cfg.dir > 0 ? prog - s * 1.6 : w - prog + s * 1.6
        let y = h * cfg.y + rise(cfg, 3) + sin(t * 0.0006 + cfg.phase) * 12
        // The calf swims behind and above, beating faster (2.4 s against 4).
        drawRig(ctx, SeaRigs.whale, x: x - cfg.dir * s * 0.5, y: y - s * 0.62 + sin(t * 0.0006 + cfg.phase - 1.5) * 4, k: s / 68, dir: cfg.dir,
                op: op * 0.9, haze: 0.7, clock: t / 1000 * 1.67)
        drawRig(ctx, SeaRigs.whale, x: x, y: y, k: s / 27, dir: cfg.dir, op: op, haze: 0.7)
    }

    // A manta ray gliding across the twilight boundary.
    func mantaLayer(_ ctx: GraphicsContext) {
        let cfg = manta
        let op = band(d, cfg.appear, [0, 0.9, 0.9, 0])
        guard op > 0 else { return }
        let s = w * cfg.size
        let span = w + s * 3
        let prog = mod(t * cfg.speed + cfg.phase * 8, span)
        let x = cfg.dir > 0 ? prog - s * 1.5 : w - prog + s * 1.5
        let y = h * cfg.y + rise(cfg, 4) + sin(t * 0.0008 + cfg.phase) * 14
        // Seen from above: banked toward the way it glides.
        drawRig(ctx, SeaRigs.manta, x: x, y: y, k: s * 0.0255, dir: cfg.dir, op: op, haze: 0.3, rot: -0.6)
    }

    // Fish drift up as you descend; bright reef fish in the shallows, dark ones deep.
    func fishLayer(_ ctx: GraphicsContext, _ cfg: Swimmer, _ i: Int) {
        let op = band(d, cfg.appear, [0, 1, 1, 0])
        guard op > 0 else { return }
        let s = cfg.size
        let x = crossX(cfg, phaseK: 1, margin: 1.5, size: s)
        let y = h * cfg.y + rise(cfg) + sin(t * 0.002 + cfg.phase) * 7
        if i < reefFish.count {
            drawRig(ctx, reefFish[i].rig, x: x, y: y, k: s / 32, dir: cfg.dir, op: op, haze: reefFish[i].haze, clock: t / 1000 + cfg.phase * 0.37)
            return
        }
        // The deep ones stay silhouettes, with a tail that beats at its joint.
        var body = Path()
        body.oval(-s * 0.5, -s * 0.3, s, s * 0.6)
        body.m(-s * 0.05, -s * 0.26); body.l(s * 0.14, -s * 0.52); body.l(s * 0.26, -s * 0.24); body.z() // dorsal fin
        var tail = Path()
        tail.m(-s * 0.4, 0); tail.l(-s * 0.85, -s * 0.34); tail.l(-s * 0.64, 0); tail.l(-s * 0.85, s * 0.34); tail.z() // forked
        layered(ctx, op) { layer in
            let c = layer.group(1, x: x, y: y, sx: cfg.dir)
            var tc = c
            tc.translateBy(x: -s * 0.42, y: 0)
            tc.rotate(by: .radians(sin(t * 0.009 + cfg.phase) * 0.26 * min(m, 1)))
            tc.translateBy(x: s * 0.42, y: 0)
            tc.fill(tail, cfg.color)
            c.fill(body, cfg.color)
            c.circle(s * 0.28, -s * 0.05, 1.6, hex(0x0b1a22))
        }
    }

    // Dolphins in the sunlit blue: close enough to glide past the home now and then.
    func dolphin(_ ctx: GraphicsContext, _ cfg: Swimmer) {
        let op = band(d, cfg.appear, [0, 0.95, 0.95, 0])
        guard op > 0 else { return }
        let s = cfg.size
        let x = crossX(cfg, phaseK: 4, margin: 2, size: s)
        // Porpoising: a long swimming undulation, the nose pitching along it, the tail beating in time.
        let swim = t * 0.0016 + cfg.phase
        let y = h * cfg.y + rise(cfg) + sin(swim) * 16
        drawRig(ctx, SeaRigs.dolphin, x: x, y: y, k: s / 38, dir: cfg.dir, op: op, haze: 0.2,
                clock: swim * 1.8 / .pi, rot: -cos(swim) * 0.12)
    }

    // A sea turtle rowing through the sunlit zone.
    func turtleLayer(_ ctx: GraphicsContext) {
        let cfg = turtle
        let op = band(d, cfg.appear, [0, 0.95, 0.95, 0])
        guard op > 0 else { return }
        let s = cfg.size
        let x = crossX(cfg, phaseK: 5, margin: 2, size: s)
        let y = h * cfg.y + rise(cfg) + sin(t * 0.0011 + cfg.phase) * 10
        drawRig(ctx, SeaRigs.turtle, x: x, y: y, k: s / 35, dir: cfg.dir, op: op, haze: 0.1)
    }

    // A shoal of tiny fish moving as one shimmering cluster.
    func shoal(_ ctx: GraphicsContext, _ cfg: Swimmer) {
        let op = band(d, cfg.appear, [0, 0.85, 0.85, 0])
        guard op > 0 else { return }
        let s = cfg.size
        var p = Path()
        for (k, o) in shoalOffsets.enumerated() {
            let cx = o.0
            let cy = o.1 + sin(t * 0.004 + Double(k)) * 3
            p.oval(cx - s * 0.55, cy - s * 0.32, s * 1.1, s * 0.64)
            p.m(cx - s * 0.45, cy); p.l(cx - s * 1.05, cy - s * 0.5); p.l(cx - s * 1.05, cy + s * 0.5); p.z()
        }
        let prog = mod(t * cfg.speed + cfg.phase, w + 200)
        let x = cfg.dir > 0 ? prog - 90 : w - prog + 90
        ctx.group(op, x: x, y: h * cfg.y + rise(cfg), sx: cfg.dir).fill(p, cfg.color)
    }

    // A bait ball: a ring of tiny fish swirling as one silver vortex.
    func baitBallLayer(_ ctx: GraphicsContext) {
        let cfg = baitBall
        let op = band(d, cfg.appear, [0, 0.9, 0.9, 0]) * (0.72 + 0.28 * sin(t * 0.0014 + cfg.phase))
        guard op > 0 else { return }
        let n = 16, r = 62.0, s = cfg.size
        var p = Path()
        for k in 0..<n {
            let dk = Double(k)
            let a = t * cfg.speed + dk / Double(n) * .pi * 2 + sin(t * 0.0009 + dk * 2.1) * 0.18
            let rx = r * (1 + sin(t * 0.0007 + dk) * 0.14)
            let ry = r * 0.58 * (1 + cos(t * 0.0008 + dk * 1.7) * 0.14)
            let cx = cos(a) * rx, cy = sin(a) * ry
            let tx = -sin(a) * rx, ty = cos(a) * ry // along the orbit
            let len = (tx * tx + ty * ty).squareRoot()
            let L = len == 0 ? 1 : len
            let dx = tx / L * s, dy = ty / L * s
            let px = -dy * 0.38, py = dx * 0.38
            p.m(cx + dx, cy + dy); p.l(cx + px, cy + py); p.l(cx - dx * 1.1, cy - dy * 1.1); p.l(cx - px, cy - py); p.z()
        }
        let x = w * cfg.x + sin(t * 0.0003 + cfg.phase) * w * 0.16
        let y = h * cfg.y + rise(cfg) + sin(t * 0.0005 + cfg.phase) * 18
        ctx.group(op, x: x, y: y).fill(p, rgba(196, 226, 238, 0.9))
    }

    // Jellyfish drift and pulse in the twilight and midnight zones.
    func jelly(_ ctx: GraphicsContext, _ cfg: Swimmer, _ i: Int) {
        let op = band(d, cfg.appear, [0, 0.9, 0.9, 0])
        guard op > 0 else { return }
        let s = cfg.size
        let k = s / 34
        let clock = t / 1000 + cfg.phase
        // The push: after the bell squeezes it rises, then sinks back (2.8 s, with the bell).
        let u = clock / 2.8 - (clock / 2.8).rounded(.down)
        func ease(_ v: Double) -> Double { (1 - cos(.pi * v)) / 2 }
        let lift = (u < 0.3 ? 2 * ease(u / 0.3) : u < 0.65 ? 2 - 12 * ease((u - 0.3) / 0.35) : -10 + 10 * ease((u - 0.65) / 0.35)) * k * min(m, 1)
        let x = w * cfg.x + sin(t * cfg.drift + cfg.phase) * 22
        let y = h * 0.5 + rise(cfg) + sin(t * 0.0012 + cfg.phase) * 14 + lift
        ctx.group(op * 0.7).blurred(s * 0.3).circle(x, y - s * 0.15, s * 0.6, cfg.color)
        drawRig(ctx, i == 1 ? SeaRigs.moonjelly : SeaRigs.jellyfish, x: x, y: y, k: k, dir: -1, op: op, haze: i == 0 ? 0.1 : 0.3, clock: clock)
    }

    // A cuttlefish hovering through the twilight: its fin skirt ripples, its arms sway.
    func squidLayer(_ ctx: GraphicsContext) {
        let cfg = squid
        let op = band(d, cfg.appear, [0, 0.9, 0.9, 0])
        guard op > 0 else { return }
        let s = cfg.size
        let x = crossX(cfg, phaseK: 3, margin: 2, size: s)
        let y = h * cfg.y + rise(cfg) + sin(t * 0.0013 + cfg.phase) * 9
        drawRig(ctx, SeaRigs.cuttlefish, x: x, y: y, k: s / 29, dir: cfg.dir, op: op, haze: 0.5)
    }

    // Comb jellies: glassy bells with rows of running rainbow lights.
    func combJelly(_ ctx: GraphicsContext, _ cfg: Swimmer) {
        let op = band(d, cfg.appear, [0, 0.9, 0.9, 0])
        guard op > 0 else { return }
        let s = cfg.size
        let bell = Path(ellipseIn: CGRect(x: -s * 0.5, y: -s * 0.62, width: s, height: s * 1.24))
        let x = w * cfg.x + sin(t * cfg.drift + cfg.phase) * 26
        let y = h * cfg.y + rise(cfg) + sin(t * 0.0009 + cfg.phase) * 12
        let c = ctx.group(op, x: x, y: y, rot: sin(t * 0.0005 + cfg.phase) * 0.16)
        c.blurred(3).fill(bell, rgba(190, 222, 236, 0.14))
        c.stroke(bell, rgba(196, 230, 242, 0.45), 1.2)
        // Bead j on row r belongs to color (j + r) % 3; every bead slides toward the tail.
        let a = s * 0.5, b = s * 0.62
        for ci in 0..<3 {
            var p = Path()
            for r in 0..<combRows.count {
                for j in 0..<6 where (j + r) % 3 == ci {
                    let tt = mod(mod(Double(j) / 6 + t * 0.00035 + Double(r) * 0.17 + cfg.phase, 1) + 1, 1)
                    let by = -b + tt * b * 2
                    let bulge = max(0, 1 - (by / b) * (by / b)).squareRoot()
                    p.oval(combRows[r] * a * bulge - 1.6, by - 1.6, 3.2, 3.2)
                }
            }
            c.fill(p, combColors[ci])
        }
    }

    func bubble(_ ctx: GraphicsContext, _ cfg: BubbleCfg) {
        let op = band(d, [0.42, 0.55, 1], [0, 0.55, 0.55])
        guard op > 0 else { return }
        // The depth term makes bubbles rush up as you dive, wrapping in from below.
        let y = h + 30 - mod(t * cfg.speed + cfg.phase + d * h * seaParallax * m, h + 60)
        let x = w * cfg.x + sin(t * 0.003 + cfg.phase) * cfg.wobble
        ctx.group(op, x: x, y: y).stroke(Path(ellipseIn: CGRect(x: -cfg.r, y: -cfg.r, width: cfg.r * 2, height: cfg.r * 2)),
                                         rgba(255, 255, 255, 0.6), 1.2)
    }

    // Bioluminescent plankton twinkling in the deep.
    func glowLayer(_ ctx: GraphicsContext) {
        let dband = band(d, [0.55, 0.68, 0.95, 1], [0, 1, 1, 0.3])
        guard dband > 0 else { return }
        let r0 = (0.8 - d) * h * 4.5 * m
        for g in glow {
            let op = dband * (0.35 + 0.65 * (0.5 + 0.5 * sin(t * g.tw + g.phase)))
            let x = w * g.x + sin(t * 0.0006 + g.phase) * 10
            ctx.group(op, x: x, y: h * g.y + r0).circle(0, 0, g.r, hex(0x8ffce0))
        }
    }

    // Lanternfish: small dark bodies stitched with glowing photophores.
    func lanternLayer(_ ctx: GraphicsContext) {
        let cfg = lanterns
        let op = band(d, cfg.appear, [0, 0.9, 0.9, 0])
        guard op > 0 else { return }
        let s = cfg.size
        var bodies = Path(), lights = Path()
        for (k, o) in lanternOffsets.enumerated() {
            let cx = o.0, cy = o.1 + sin(t * 0.004 + Double(k) * 1.3) * 2.5
            bodies.oval(cx - s * 0.55, cy - s * 0.3, s * 1.1, s * 0.6)
            bodies.m(cx - s * 0.45, cy); bodies.l(cx - s * 1.0, cy - s * 0.45); bodies.l(cx - s * 1.0, cy + s * 0.45); bodies.z()
            lights.oval(cx - s * 0.25 - 1.1, cy + s * 0.16 - 1.1, 2.2, 2.2)
            lights.oval(cx + s * 0.2 - 1.1, cy + s * 0.18 - 1.1, 2.2, 2.2)
        }
        let prog = mod(t * cfg.speed + cfg.phase, w + 220)
        let x = cfg.dir > 0 ? prog - 100 : w - prog + 100
        let c = ctx.group(op, x: x, y: h * cfg.y + rise(cfg), sx: cfg.dir)
        c.fill(bodies, rgba(28, 50, 68, 0.95))
        c.fill(lights, rgba(143, 252, 224, 0.95))
    }

    // A siphonophore: a drifting chain of linked glowing bells.
    func siphonophoreLayer(_ ctx: GraphicsContext) {
        let cfg = siphonophore
        let op = band(d, cfg.appear, [0, 0.75, 0.75, 0])
        guard op > 0 else { return }
        var line = Path(), beads = Path()
        for i in 0...10 {
            let y = Double(i) / 10 * cfg.size
            let x = sin(Double(i) * 0.8 + t * 0.0012 + cfg.phase) * 9
            i == 0 ? line.m(x, y) : line.l(x, y)
            let r = i % 2 == 0 ? 2.4 : 1.4
            beads.oval(x - r, y - r, r * 2, r * 2)
        }
        let x = w * cfg.x + sin(t * cfg.drift + cfg.phase) * 20
        let y = h * 0.35 + rise(cfg, 5) + sin(t * 0.0009 + cfg.phase) * 10
        let c = ctx.group(op, x: x, y: y)
        c.stroke(line, rgba(150, 220, 255, 0.4), 1.5)
        c.fill(beads, rgba(174, 242, 255, 0.85))
    }

    // The anglerfish: the darkest stretch of the dive gets its lantern.
    func anglerLayer(_ ctx: GraphicsContext) {
        let cfg = angler
        let op = band(d, cfg.appear, [0, 0.95, 0.95, 0])
        guard op > 0 else { return }
        let s = cfg.size
        // An open mouth: upper jaw tip (0.58, -0.06), corner (0.28, 0.07), jutting lower jaw (0.64, 0.24).
        var body = Path()
        body.m(s * 0.58, -s * 0.06)
        body.q(s * 0.2, -s * 0.46, -s * 0.16, -s * 0.36)
        body.q(-s * 0.52, -s * 0.22, -s * 0.66, -s * 0.02)
        body.l(-s * 0.66, s * 0.06)
        body.q(-s * 0.3, s * 0.4, s * 0.12, s * 0.34)
        body.q(s * 0.42, s * 0.31, s * 0.64, s * 0.24)
        body.l(s * 0.28, s * 0.07)
        body.z()
        // Fangs rooted on each jaw, pointing into the gape and interlocking.
        var teeth = Path()
        teeth.m(s * 0.38, s * 0.027); teeth.l(s * 0.44, s * 0.001); teeth.l(s * 0.41, s * 0.099); teeth.z()
        teeth.m(s * 0.48, -s * 0.017); teeth.l(s * 0.54, -s * 0.043); teeth.l(s * 0.51, s * 0.055); teeth.z()
        teeth.m(s * 0.43, s * 0.141); teeth.l(s * 0.49, s * 0.169); teeth.l(s * 0.46, s * 0.07); teeth.z()
        teeth.m(s * 0.53, s * 0.188); teeth.l(s * 0.59, s * 0.216); teeth.l(s * 0.56, s * 0.117); teeth.z()
        // The tail fin is its own part, overlapping the joint: it swings 12° each way in 1.4 s.
        var tail = Path()
        tail.m(-s * 0.6, -s * 0.07); tail.l(-s * 0.9, -s * 0.2); tail.q(-s * 0.8, 0, -s * 0.9, s * 0.2); tail.l(-s * 0.6, s * 0.11); tail.z()
        let lx = s * 0.52, ly = -s * 0.56
        var rod = Path()
        rod.m(s * 0.14, -s * 0.32) // rooted in the head, not floating above it
        rod.q(s * 0.3, -s * 0.72, lx, ly)
        let gesture = min(m, 1)
        let x = crossX(cfg, phaseK: 6, margin: 2, size: s)
        let y = h * cfg.y + rise(cfg, 3.5) + sin(t * 0.0009 + cfg.phase) * 9
        let c = ctx.group(op, x: x, y: y, sx: cfg.dir)
        var tc = c
        tc.translateBy(x: -s * 0.6, y: s * 0.02)
        tc.rotate(by: .radians(-cos(.pi * t / 1400) * 0.21 * gesture))
        tc.translateBy(x: s * 0.6, y: -s * 0.02)
        tc.fill(tail, hex(0x0d1e2c))
        c.fill(body, hex(0x0d1e2c))
        c.fill(teeth, hex(0xcfe8f0))
        c.circle(s * 0.2, -s * 0.14, 2.6, hex(0x9fd2e2))
        // The rod and its lure sway 7° each way around the rod's base, 3.2 s.
        var rc = c
        rc.translateBy(x: s * 0.14, y: -s * 0.32)
        rc.rotate(by: .radians(-cos(.pi * t / 3200 + cfg.phase) * 0.122 * gesture))
        rc.translateBy(x: -s * 0.14, y: s * 0.32)
        rc.stroke(rod, rgba(174, 242, 255, 0.65), 2, round: true)
        let lure = rc.group(0.65 + 0.35 * sin(t * 0.003 + cfg.phase), x: lx, y: ly)
        lure.blurred(10).circle(0, 0, 8, hex(0xaef2ff))
        lure.circle(0, 0, 3.2, hex(0xeefcff))
    }

    // Marine snow: pale specks sinking through the deep, rushing up as you descend.
    func marineSnow(_ ctx: GraphicsContext) {
        let op = band(d, [0.48, 0.6, 0.96, 1], [0, 0.45, 0.45, 0.2])
        guard op > 0 else { return }
        var p = Path()
        let total = h + 40
        for c in snow {
            var y = mod(t * c.speed + c.phase - d * h * 5 * m, total)
            if y < 0 { y += total }
            y -= 20
            let x = w * c.fx + sin(t * 0.0006 + c.phase) * c.wob
            p.oval(x - c.r, y - c.r, c.r * 2, c.r * 2)
        }
        ctx.group(op).fill(p, rgba(224, 240, 248, 0.7))
    }

    // A current of glowing motes flowing along a standing wave, a river of light.
    func glowRibbon(_ ctx: GraphicsContext) {
        let op = band(d, [0.62, 0.72, 0.94, 1], [0, 0.9, 0.9, 0.35])
        guard op > 0 else { return }
        var p = Path()
        let span = w + 160
        let yBase = h * 0.5 + (0.82 - d) * h * 5 * m
        for k in 0..<26 {
            let x = mod(Double(k) / 26 * span + t * 0.014, span) - 80
            let y = yBase + sin(x * 0.016 + t * 0.0009) * 34 + sin(x * 0.007 - t * 0.0006) * 18
            let r = 1 + Double(k % 3) * 0.7
            p.oval(x - r, y - r, r * 2, r * 2)
        }
        let c = ctx.group(op)
        c.blurred(6).fill(p, rgba(143, 252, 224, 0.5))
        c.fill(p, rgba(214, 255, 244, 0.9))
    }

    // On the exhale you sink and the filaments glide up past you; on the inhale a
    // few drift back down, fainter. Each fires once per breath.
    func breath(_ ctx: GraphicsContext) {
        let amp = sea.breathAmp.at(now)
        guard amp > 0 else { return }
        let bt = sea.breathT.at(now)
        let up = sea.breathDir >= 0
        for c in breathStreaks {
            let u = min(1, max(0, (bt - c.d) / c.dur))
            let op = sin(.pi * u) * amp * (up || c.inhale ? 1 : 0) * 0.26 * (0.4 + 0.6 * m)
            guard op > 0 else { continue }
            let travel = (up ? h * 0.5 : h * 0.3) * (0.5 + 0.5 * m)
            let y0 = up ? h * (0.45 + c.sf * 0.45) : h * (0.1 + c.sf * 0.35)
            let y = up ? y0 - u * travel : y0 + u * travel
            let sway = sin(u * .pi * 2 + c.sf * 7) * 3
            var p = Path()
            p.m(0, -c.len / 2); p.l(0, c.len / 2)
            ctx.group(op, x: w * c.x + sway, y: y, sy: 0.7 + sin(.pi * u) * 0.5).stroke(p, hex(0xdbf3ff), c.w, round: true)
        }
    }

    // MARK: Seabed and reef

    func seabed(_ ctx: GraphicsContext) {
        // Full by the Reef tab's resting depth (0.965), and faded as one composite: `opacity` on a context applies to each
        // draw on its own, which let the sand's edge show through the pieces.
        let op = band(d, [0.9, 0.96, 1], [0, 1, 1])
        layered(ctx, op) { seabedContent($0) }
    }

    /// Garden eels easing in and out of their burrows, and the crab: the reef's permanent residents.
    func drawResidents(_ c: GraphicsContext, _ top: Double) {
        var eelPath = Path()
        for (i, e) in eels.enumerated() {
            let x = w * e.fx
            let base = top + 26 + Double(i) * 2
            let hh = e.h * (0.55 + 0.45 * sin(t * 0.00042 + e.phase * 2))
            eelPath.m(x, base)
            eelPath.q(x + sin(t * 0.0016 + e.phase) * 5, base - hh * 0.55, x + sin(t * 0.0011 + e.phase * 1.7) * 8, base - hh)
        }
        c.stroke(eelPath, hex(0x9fb08e), 3, round: true)

        // The crab: the reef's permanent resident.
        var legs = Path()
        for i in -1...1 {
            let di = Double(i)
            let lift = sin(t * 0.004 + di * 2) * 1.5
            legs.m(-6 + di * 2, 2); legs.q(-12 + di * 3, 6 + lift, -15 + di * 3, 10)
            legs.m(6 - di * 2, 2); legs.q(12 - di * 3, 6 - lift, 15 - di * 3, 10)
        }
        let crab = c.group(1, x: w * 0.78 + sin(t * 0.0004) * 24, y: top + 30)
        crab.stroke(legs, hex(0xb34a36), 2, round: true)
        crab.circle(0, 0, 7, hex(0xcf5a3f))
        crab.circle(-8, -3, 2.6, hex(0xcf5a3f))
        crab.circle(8, -3, 2.6, hex(0xcf5a3f))
        crab.circle(-3, -2, 1.1, hex(0x2a1208))
        crab.circle(3, -2, 1.1, hex(0x2a1208))
    }

    func seabedContent(_ c: GraphicsContext) {
        // Surfaces on the final stretch and sits high, so the copy rests on sand.
        let top = DiveScene.sandTop(d, h)
        var sand = Path()
        sand.m(0, top + 14)
        for i in 0...14 {
            let fx = Double(i) / 14
            sand.l(fx * w, top + sin(fx * .pi * 3) * 10)
        }
        sand.l(w, h); sand.l(0, h); sand.z()
        c.fill(sand, with: .linearGradient(Gradient(colors: [hex(0xe8c878), hex(0xc79a4e)]),
                                           startPoint: CGPoint(x: 0, y: top - 10), endPoint: CGPoint(x: 0, y: h)))

        // The eels and the crab live behind every piece (drawn last, they showed through them).
        if residents { drawResidents(c, top) }


        // Your pieces, back row first. At the very bottom of a ride the front row washes into the sand
        // (never vanishes: nothing on your reef goes away, and it stays solid, so nothing shows
        // through), so the questions over it stay readable.
        let wash = band(d, [0.98, 0.995], [0, 0.72])
        let spots = DiveScene.reefSpots(w: w, top: top)
        for i in spots.indices where i < reef.count && !reef[i].isEmpty {
            let spot = spots[i]
            let id = reef[i]
            let swims = reefSwimmers.contains(id)
            let image = Reef.piece(id)?.image ?? "piece-\(id)"
            let y = spot.base + (swims ? sin(t * 0.0012 + Double(i)) * 3 - 8 * spot.k : 0)
            layered(c, 1) { l in
                if !swims { l.fill(Path(ellipseIn: CGRect(x: spot.x - 17 * spot.k, y: spot.base - 3 * spot.k, width: 34 * spot.k, height: 7 * spot.k)),
                                   rgba(36, 23, 4, 0.12)) }
                if swims, let rig = SeaRigs.byName[String(image.dropFirst(6))] {
                    // A placed swimmer swims in place, gently (the image's centre is 20 units above its base).
                    drawRig(l, rig, x: spot.x, y: y - 20 * spot.k, k: spot.k, dir: -1, op: 1, clock: t / 1000 * 0.7 + Double(i), amp: 0.6)
                } else {
                    let g = l.group(1, x: spot.x, y: y, sx: spot.k, sy: spot.k, rot: swims ? 0 : sin(t * 0.0015 + Double(i) * 1.7) * 0.035)
                    g.draw(g.resolve(Image(image)), in: CGRect(x: -24, y: -44, width: 48, height: 48))
                }
                if i >= 3 && wash > 0 {
                    var sand = l
                    sand.blendMode = .sourceAtop // only over the piece itself
                    sand.fill(Path(CGRect(x: 0, y: 0, width: w, height: h)), with: .color(hex(0xdcb469).opacity(wash)))
                }
            }
        }
    }

    func speedStreaks(_ ctx: GraphicsContext) {
        let op = sea.surge.at(now) * 0.35
        guard op > 0 else { return }
        for s in streaks {
            let total = h + s.len + 60
            let base = mod(t * s.speed + s.phase * 40, total)
            let y = sea.direction >= 0 ? h + 30 - base : base - s.len - 30
            var p = Path()
            p.m(0, 0); p.l(0, s.len)
            ctx.group(op, x: w * s.x, y: y).stroke(p, hex(0xdbf3ff), s.w, round: true)
        }
    }
}

// MARK: - The night seas' weather (Deep)

private func hash01(_ v: Double) -> Double {
    let x = sin(v) * 43758.5453
    return x - x.rounded(.down)
}

/// A remainder that stays positive, for things that loop.
private func wrap(_ a: Double, _ b: Double) -> Double {
    let r = a.truncatingRemainder(dividingBy: b)
    return r < 0 ? r + b : r
}

extension Painter {
    /// Stars over a night sea, twinkling, with a little of the sky's parallax.
    func stars(_ ctx: GraphicsContext, _ op: Double) {
        // Measured from the home's resting depth, so they sit in view at the surface.
        let c = ctx.group(op, y: -(d - DiveScene.surfaceDepth) * h * skyParallax * m * 0.35)
        for i in 0..<46 {
            let s = Double(i)
            let twinkle = 0.45 + 0.55 * (0.5 + 0.5 * sin(t * 0.002 * (0.6 + hash01(s * 3.1)) + s))
            c.circle(hash01(s * 12.99) * w, hash01(s * 78.23) * h * 0.55, 0.6 + hash01(s * 5.7) * 1.1, hex(0xffffff, 0.85 * twinkle))
        }
    }

    /// Aurora: three soft curtains of light that sway and breathe over the sky.
    func aurora(_ ctx: GraphicsContext) {
        let op = band(d, [0, 0.25, 0.4], [1, 1, 0])
        guard op > 0 else { return }
        let lift = -(d - DiveScene.surfaceDepth) * h * skyParallax * m * 0.5
        let curtains: [(y: Double, color: UInt32, phase: Double)] = [(0.16, 0x7cf5b4, 0), (0.24, 0x8ffce0, 1.7), (0.1, 0xb98af0, 3.1)]
        for (i, c) in curtains.enumerated() {
            var p = Path()
            for k in 0...40 {
                let fx = Double(k) / 40
                let y = h * c.y + lift + sin(fx * .pi * 2.2 + t * 0.00025 + c.phase) * h * 0.035
                    + sin(fx * .pi * 5 - t * 0.0004 + c.phase) * h * 0.012
                k == 0 ? p.m(fx * w, y) : p.l(fx * w, y)
            }
            let breathe = 0.55 + 0.45 * sin(t * 0.0006 + Double(i) * 2)
            ctx.group(op * 0.55 * breathe).blurred(22).stroke(p, hex(c.color), 46, round: true)
            ctx.group(op * 0.45 * breathe).blurred(5).stroke(p, hex(c.color), 5, round: true)
        }
    }

    /// Storm: slanted rain down to the water and, now and then, distant lightning
    /// (a soft flash, never under Reduce Motion).
    func storm(_ ctx: GraphicsContext) {
        let op = band(d, [0, 0.25, 0.4], [1, 1, 0])
        let top = DiveScene.surfaceY(d, h)
        guard op > 0, top > 0 else { return }
        if m >= 1 {
            let p = wrap(t, 11_000)
            let flash = p < 90 ? 1 - p / 90 : (p > 220 && p < 300 ? (1 - (p - 220) / 80) * 0.6 : 0)
            if flash > 0 { ctx.group(op * flash * 0.28).fill(Path(CGRect(x: 0, y: 0, width: w, height: top)), hex(0xdfe8f0)) }
        }
        var rain = Path()
        for i in 0..<80 {
            let s = Double(i)
            let len = 14 + hash01(s * 7.1) * 12
            let y = wrap(t * (0.9 + hash01(s * 3.3) * 0.6) + hash01(s * 78.2) * (top + 40), top + 40) - 20
            guard y < top else { continue }
            let x = hash01(s * 12.9) * (w + 60) - 30
            let sea = crestY(x - y * 0.12)
            guard y < sea else { continue }
            let l = min(len, sea - y)
            rain.m(x - y * 0.12, y)
            rain.l(x - (y + l) * 0.12, y + l)
        }
        ctx.group(op * 0.45).stroke(rain, hex(0xc9d6df), 1.2, round: true)
    }

    /// Where the storm's rain hits: small splashes all over the crest, drawn over the foam.
    func splashes(_ ctx: GraphicsContext) {
        let op = band(d, [0, 0.25, 0.4], [1, 1, 0]) * surfaceOpacity
        guard op > 0 else { return }
        for j in 0..<24 {
            let s = Double(j)
            let period = 1_000 + 700 * hash01(s * 3.1), at = t + hash01(s * 9.7) * period
            let n = (at / period).rounded(.down)
            ripple(ctx, x: hash01(s * 7.7 + n * 13.37) * w, dt: at - n * period, op: op,
                   k: 0.55, ring: 0xeef3f6, drop: 0xeef3f6)
        }
    }

    /// Bioluminescent plankton in the water: specks that pulse and drift up as you sink.
    func plankton(_ ctx: GraphicsContext) {
        let op = band(d, [0.06, 0.14, 0.75, 0.9], [0, 1, 1, 0])
        guard op > 0 else { return }
        let top = max(0, DiveScene.surfaceY(d, h))
        let span = h - top + 40
        guard span > 60 else { return }
        for i in 0..<60 {
            let s = Double(i)
            let r1 = hash01(s * 12.99), r2 = hash01(s * 78.23), r3 = hash01(s * 3.17)
            let x = r1 * w + sin(t * 0.0003 * (1 + r2) + s) * 14
            let y = top + wrap(r2 * span - t * (0.004 + 0.012 * r3) - d * h * 3 * m, span) - 20
            let a = op * (0.25 + 0.75 * r3) * (0.3 + 0.7 * pow((sin(t * 0.0012 * (0.7 + r1) + s * 2.1) + 1) / 2, 3))
            let r = 1 + 1.8 * r1
            ctx.fill(Path(ellipseIn: CGRect(x: x - r * 6, y: y - r * 6, width: r * 12, height: r * 12)),
                     with: .radialGradient(Gradient(colors: [hex(0x8ffce0, a * 0.45), hex(0x8ffce0, 0)]),
                                           center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r * 6))
            ctx.circle(x, y, r, hex(0xc9fff1, a))
        }
    }

    /// Midnight Bloom: petals drift down through the night, touch the swell with a tiny ripple,
    /// float a while, then slowly sink. Each petal lives one unbroken cycle with fixed lengths,
    /// so diving never makes one jump, and each state starts from where, how fast and at what
    /// angle the last one left it. A raft of petals always floats on the crest, more hang just under it.
    func petals(_ ctx: GraphicsContext) {
        let op = band(d, [0, 0.6, 0.85], [1, 1, 0])
        guard op > 0 else { return }
        let colors: [UInt32] = [0xf3b6e0, 0xc9a2ff, 0xffe6f4]
        let surface = surfaceOpacity
        var petal = Path()
        petal.addEllipse(in: CGRect(x: -5, y: -2.6, width: 10, height: 5.2))
        func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
        func tilt(_ x: Double) -> Double { atan2(crestY(x + 4) - crestY(x - 4), 8) } // lie along the swell
        // The raft: petals that always float, rocking and drifting on the crest.
        if surface > 0 {
            // Under it, for depth: petals hanging 3 to 15 pt down, dimmer, smaller and riding
            // less of the swell the deeper they are, drifting slower than the raft above.
            let level = DiveScene.surfaceY(d, h) + 6
            for i in 0..<20 {
                let s = Double(i) + 90
                let r1 = hash01(s * 12.99), r2 = hash01(s * 78.23), r3 = hash01(s * 3.17)
                let down = 3 + 12 * r3, keep = 1 - down / 30
                let x = wrap(r1 * (w + 40) + t * 0.0025 * (r2 - 0.5), w + 40) - 20
                ctx.group(op * surface * (0.6 - 0.025 * down), x: x, y: level + (crestY(x) - level) * keep + down,
                          sx: 1 - down / 40, sy: 0.6 - down / 60, rot: tilt(x) * keep + sin(t * 0.0006 + s) * 0.2)
                    .fill(petal, hex(colors[i % 3]))
            }
            for i in 0..<36 {
                let s = Double(i) + 40
                let r1 = hash01(s * 12.99), r2 = hash01(s * 78.23), r3 = hash01(s * 3.17)
                let x = wrap(r1 * (w + 40) + t * 0.004 * (r2 - 0.5), w + 40) - 20
                ctx.group(op * surface * (0.65 + 0.3 * r2), x: x, y: crestY(x) - 1 + (r2 - 0.5) * 4,
                          sx: 0.85 + 0.35 * r3, sy: 0.7, rot: tilt(x) + sin(t * 0.001 + s) * 0.12)
                    .fill(petal, hex(colors[i % 3]))
            }
        }
        let top = -30.0, bottom = h + 30
        for i in 0..<30 {
            let s = Double(i)
            let r1 = hash01(s * 12.99), r2 = hash01(s * 78.23), r3 = hash01(s * 3.17), r4 = hash01(s * 51.7)
            let fall = 11_000 + 7_000 * r3, float = 4_000 + 8_000 * r4, sink = 36_000 + 12_000 * r3 // ms
            let period = fall + float + sink
            let a = wrap(t + r2 * period, period) // ms into this petal's cycle; it restarts off screen
            let sway = 0.0007 * (0.7 + r2), flutter = 0.0011 * (0.7 + r3), drift = 0.004 * (r1 - 0.5)
            let x0 = r1 * (w + 40) - 20
            func airX(_ tt: Double) -> Double { x0 + sin(tt * sway + s) * 22 }
            func airRot(_ tt: Double) -> Double { (r4 - 0.5) * 0.8 + sin(tt * flutter + s * 1.3) * 0.9 }
            func airSy(_ tt: Double) -> Double { 0.3 + 0.7 * abs(cos(tt * flutter * 0.8 + s)) } // turning over
            var x: Double, y: Double, rot: Double, sy: Double, alpha = 0.6 + 0.35 * r3
            if a < fall {
                // Falling: linear, a petal falls at its terminal speed, straight onto the moving crest.
                x = airX(t)
                y = top + (crestY(x) - 1 - top) * (a / fall)
                rot = airRot(t); sy = airSy(t)
            } else {
                // On the water: the sideways speed it landed with dies away, it dips 2 pt at the
                // touch and comes back up, and it settles flat in 700 ms (ease-out, no faster than it turned in the air).
                let landed = t - a + fall, landX = airX(landed)
                let carry = cos(landed * sway + s) * 22 * sway * 450 // its sideways speed × 450 ms
                let dt = min(a - fall, float)
                x = landX + carry * (1 - exp(-dt / 450)) + drift * dt
                let settle = 1 - pow(1 - min(1, dt / 700), 2)
                rot = mix(airRot(landed), tilt(x) + sin(t * 0.001 + s) * 0.12, settle)
                sy = mix(airSy(landed), 0.7, settle)
                if a < fall + float {
                    y = crestY(x) - 1 + 2.2 * (dt / 180) * exp(1 - dt / 180)
                    if surface > 0 { ripple(ctx, x: landX, dt: a - fall, op: op * surface) }
                } else {
                    // Sinking: it slips under slowly, then goes down steadily, far slower than it fell.
                    let under = a - fall - float, u = under / sink
                    let k = 0.12, f = (u < k ? u * u / (2 * k) : u - k / 2) / (1 - k / 2)
                    let e = min(1, u / 0.1), ease = e * e * (3 - 2 * e)
                    x += drift * under + sin(t * sway + s) * 10 * ease
                    y = mix(crestY(x) - 1, bottom, f)
                    rot = mix(rot, sin(t * flutter * 0.4 + s) * 0.7, ease)
                    sy = mix(sy, 0.45 + 0.5 * abs(cos(t * flutter * 0.3 + s)), ease)
                    alpha *= 1 - 0.5 * f
                }
            }
            ctx.group(op * alpha, x: x, y: y, sy: sy, rot: rot).fill(petal, hex(colors[i % 3]))
        }
    }

    /// An impact on the water: droplets hop up against the sky and fall back, and two rings
    /// open around the spot and fade. Ease-out, and the rings start small, never from nothing.
    /// k scales it all: 1 for a petal, less for a raindrop.
    func ripple(_ ctx: GraphicsContext, x: Double, dt: Double, op: Double, k: Double = 1,
                ring: UInt32 = 0xffffff, drop: UInt32 = 0xffe6f4) {
        let y = crestY(x) - 1, q = sqrt(k), span = 1100 * q
        for (delay, reach, strength) in [(0.0, 14.0, 0.75), (150.0, 9.0, 0.5)] {
            let p = (dt - delay * q) / span
            guard p > 0, p < 1 else { continue }
            let r = (2 + reach * (1 - pow(1 - p, 4))) * k
            ctx.group(op * strength * min(1, p * 15) * pow(1 - p, 1.5))
                .stroke(Path(ellipseIn: CGRect(x: x - r, y: y - r * 0.4, width: r * 2, height: r * 0.8)), hex(ring), 1.2 * q)
        }
        let g = 0.00025 // pt per ms², the droplets' gravity
        for (vx, vy) in [(-0.024, 0.055), (0.007, 0.068), (0.028, 0.05), (-0.008, 0.045)] {
            let v = vy * q, life = 2 * v / g // height grows with k
            guard dt < life else { continue }
            let up = v * dt - g * dt * dt / 2
            ctx.circle(x + vx * q * dt, y - 2 * k - up, 1.1 * q, hex(drop, op * 0.9 * (1 - dt / life)))
        }
    }
}

// MARK: - The free seas' own skies and water (ported from their picker cards)

extension Painter {
    /// Sunlit and the five earned seas draw their sky and water the way their picker cards do.
    var dressed: Bool { ["night-sea", "dawn", "lagoon", "golden-hour", "moonlit", "kelp-forest"].contains(th.id) }

    /// The card is 112 points wide with its waterline 74 points down: sizes scale by the
    /// width, heights in the sky by the waterline, so everything sits against the horizon.
    private var cardScale: Double { w / 112 }

    func dressing(_ ctx: GraphicsContext) {
        let op = band(d, [0, 0.25, 0.4], [1, 1, 0])
        let sy = DiveScene.surfaceY(d, h)
        guard op > 0, sy > 0 else { return }
        let k = cardScale, c = ctx.group(op)
        let drift = sin(t * 0.00004) * w * 0.03 // clouds drift a little
        /// A card y (fraction of the card's height) placed in this sky.
        func y(_ fy: Double) -> Double { fy * 112 / 74 * sy }
        func oval(_ fx: Double, _ fy: Double, _ fw: Double, _ hp: Double, _ col: Color, _ b: Double) {
            c.blurred(b * k).fill(Path(ellipseIn: CGRect(x: fx * w + drift, y: y(fy), width: fw * w, height: hp * k)), with: .color(col))
        }
        func light(_ x: Double, _ cy: Double, glow: Double, blur: Double, _ glowColor: Color, core: Double, _ coreColor: Color) {
            c.blurred(blur * k).circle(x, cy, glow * k, glowColor)
            c.circle(x, cy, core * k, coreColor)
        }
        func sky(_ colors: [UInt32], _ stops: [Double]) {
            c.fill(Path(CGRect(x: 0, y: 0, width: w, height: sy + 24)), with: .linearGradient(
                Gradient(stops: zip(colors, stops).map { .init(color: hex($0.0), location: $0.1) }),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: sy + 10)))
        }
        switch th.id {
        case "night-sea": // Sunlit: a clear sky paling down to the horizon, soft clouds
            sky([0x5aa9d6, 0xa8d4ec, 0xd6eaf2], [0, 0.55, 1])
            c.blurred(5 * k).circle(w * 0.24 + drift, y(0.38), 7 * k, rgba(255, 255, 255, 0.7))
            c.blurred(6 * k).circle(w * 0.33 + drift, y(0.36), 9 * k, rgba(255, 255, 255, 0.7))
            c.blurred(5 * k).circle(w * 0.62 + drift, y(0.14), 6 * k, rgba(255, 255, 255, 0.7))
            light(w * 0.76, y(0.2), glow: 11, blur: 7, hex(0xfff6d8), core: 6, hex(0xfff6d8))
        case "dawn":
            sky([0x1c1633, 0x7a3f63, 0xff9e6b], [0, 0.55, 1])
            // Sunrise clouds: dark silhouettes with their undersides burning.
            oval(0.06, 0.26, 0.42, 5.5, rgba(46, 26, 58, 0.75), 2.5)
            oval(0.18, 0.24, 0.22, 4, rgba(46, 26, 58, 0.6), 2.5)
            oval(0.34, 0.4, 0.58, 6.5, rgba(58, 30, 62, 0.8), 3)
            oval(0.46, 0.375, 0.3, 5, rgba(58, 30, 62, 0.65), 3)
            oval(0.38, 0.445, 0.5, 2.2, rgba(255, 178, 120, 0.85), 1.5)
            oval(0.08, 0.55, 0.34, 4.5, rgba(74, 36, 60, 0.85), 2.5)
            oval(0.1, 0.585, 0.28, 1.8, rgba(255, 150, 95, 0.9), 1.2)
            // A huge sun in the middle, melting into the horizon, a warm glow all along it.
            c.blurred(14 * k).fill(Path(CGRect(x: 0, y: sy - 10 * k, width: w, height: 12 * k)), with: .color(rgba(255, 170, 110, 0.55)))
            light(w * 0.5, sy - 15 * k, glow: 17, blur: 9, hex(0xffd9a0, 0.9), core: 10, hex(0xffe2b0))
        case "lagoon":
            sky([0x86dcf2, 0xc4f2f2, 0xfff0dc], [0, 0.5, 1])
            light(w * 0.74, y(0.2), glow: 26, blur: 16, rgba(255, 250, 230, 0.75), core: 10, rgba(255, 255, 245, 0.95))
            c.circle(w * 0.74, y(0.2), 6.5 * k, .white)
            oval(0.04, 0.3, 0.34, 7, rgba(255, 236, 240, 0.8), 3.5)
            oval(0.14, 0.27, 0.2, 6, rgba(255, 255, 255, 0.85), 3)
            oval(0.44, 0.44, 0.4, 5, rgba(255, 228, 236, 0.7), 3.5)
            oval(0.02, 0.6, 0.96, 6, rgba(255, 244, 226, 0.75), 4) // the warm haze on the horizon
        case "golden-hour":
            sky([0xc2733a, 0xf2a85a, 0xffe2a4], [0, 0.55, 1])
            oval(0.42, 0.22, 0.5, 2.4, rgba(255, 214, 150, 0.8), 1.2)
            oval(0.5, 0.3, 0.42, 2, rgba(255, 200, 130, 0.7), 1.2)
            oval(0.06, 0.14, 0.3, 2, rgba(255, 220, 160, 0.6), 1.2)
            c.blurred(14 * k).fill(Path(CGRect(x: 0, y: sy - 10 * k, width: w, height: 12 * k)), with: .color(rgba(255, 220, 150, 0.5)))
            light(w * 0.28, sy - 24 * k, glow: 18, blur: 10, rgba(255, 196, 110, 0.75), core: 10, hex(0xffd27a))
        case "moonlit":
            sky([0x060e22, 0x12223e, 0x22365a], [0, 0.55, 1])
            stars(ctx, op)
            light(w * 0.74, y(0.2), glow: 12, blur: 8, rgba(220, 232, 250, 0.35), core: 7, hex(0xe6eef5))
            c.circle(w * 0.74 + 2 * k, y(0.2) - 1.5 * k, 2 * k, rgba(180, 196, 220, 0.5))
        case "kelp-forest":
            sky([0x86c4a2, 0xbfe3cc, 0xe4f6e8], [0, 0.55, 1])
            oval(0.02, 0.44, 0.6, 4, rgba(255, 255, 255, 0.45), 3)
            oval(0.4, 0.5, 0.58, 3.5, rgba(255, 255, 255, 0.4), 3)
            light(w * 0.72, y(0.2), glow: 12, blur: 8, rgba(245, 255, 225, 0.7), core: 6.5, hex(0xfbffe8))
        default: break
        }
    }

    /// Under the free seas' surface: the light's path on the water, Lagoon's sand and
    /// rippling light, Kelp forest's strands.
    func waterDressing(_ ctx: GraphicsContext) {
        let op = surfaceOpacity
        guard op > 0 else { return }
        let sy = DiveScene.surfaceY(d, h)
        switch th.id {
        case "dawn": glitter(ctx, op, sy, w * 0.5, hex(0xffd9a0))
        case "golden-hour": glitter(ctx, op, sy, w * 0.28, hex(0xffe7a8))
        case "moonlit": glitter(ctx, op, sy, w * 0.74, hex(0xdfeaf7))
        case "lagoon": shallows(ctx, op, sy)
        case "kelp-forest": kelpStrands(ctx, op, sy)
        default: break
        }
    }

    /// The sun's (or moon's) path on the water: a soft column, then thin glints packed at the
    /// horizon and spreading toward you, shimmering.
    private func glitter(_ ctx: GraphicsContext, _ op: Double, _ sy: Double, _ x: Double, _ color: Color) {
        let k = cardScale, top = sy + 4 * k
        let fade = { (a: Double) in GraphicsContext.Shading.linearGradient(
            Gradient(colors: [color.opacity(a), color.opacity(0)]),
            startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: top + 40 * k)) }
        let c = ctx.group(op)
        c.blurred(5 * k).fill(Path(ellipseIn: CGRect(x: x - 10 * k, y: top - 3 * k, width: 20 * k, height: 36 * k)), with: fade(0.4))
        let rows: [(Double, [(Double, Double)])] = [
            (2.5, [(0, 13)]), (5, [(-2.5, 7), (3, 5)]), (8, [(0.5, 10)]), (11.5, [(-4, 5), (2.5, 7)]),
            (15.5, [(-1, 8), (5, 3.5)]), (20.5, [(-5, 4), (1.5, 6)]), (26.5, [(-2, 5), (4.5, 3)]), (33, [(0.5, 4)]),
        ]
        var glints = Path()
        for (i, row) in rows.enumerated() {
            for (dx, gw) in row.1 {
                let shimmer = sin(t * 0.004 + Double(i) * 1.7 + dx) * 1.2
                let gx = x + (dx + shimmer) * k
                glints.addEllipse(in: CGRect(x: gx - gw * k / 2, y: top + row.0 * k - 0.6 * k, width: gw * k, height: 1.2 * k))
            }
        }
        c.blurred(1.2 * k).fill(glints, with: fade(0.6))
        c.fill(glints, with: fade(0.95))
    }

    /// Lagoon: clear shallow water, sand showing through, sunlight rippling over it.
    private func shallows(_ ctx: GraphicsContext, _ op: Double, _ sy: Double) {
        let k = cardScale, water = h - sy
        guard water > 60 else { return }
        let c = ctx.group(op)
        let st = sy + water * 0.58
        var sand = Path()
        sand.m(0, st + water * 0.06)
        sand.q(w * 0.5, st - water * 0.1, w, st + water * 0.1)
        sand.l(w, h); sand.l(0, h); sand.z()
        c.group(0.5).blurred(2.5 * k).fill(sand, with: .linearGradient(Gradient(colors: [hex(0xfff0c4), hex(0xf2d898)]),
                                                                    startPoint: CGPoint(x: 0, y: st), endPoint: CGPoint(x: 0, y: h)))
        var ripples = Path()
        for (i, fy) in [0.41, 0.58, 0.79].enumerated() {
            for n in 0..<4 {
                let x0 = wrap(w * (Double(n) * 0.27 + Double(i % 2) * 0.12) + t * 0.008 * (i % 2 == 0 ? 1 : -1), w * 1.08) - w * 0.04
                let ry = sy + water * fy
                ripples.m(x0, ry)
                ripples.q(x0 + w * 0.08, ry - 3 * k, x0 + w * 0.16, ry + k)
            }
        }
        c.blurred(0.6 * k).stroke(ripples, hex(0xffffff, 0.4), 0.9 * k, round: true)
        for (i, (fx, fy, r)) in [(0.2, 0.1, 1.1), (0.42, 0.06, 0.8), (0.63, 0.14, 1.2), (0.82, 0.08, 0.9), (0.33, 0.24, 0.7)].enumerated() {
            let twinkle = 0.5 + 0.5 * sin(t * 0.003 + Double(i) * 2)
            c.blurred(1.2 * k).circle(fx * w, sy + water * fy, r * 2.2 * k, hex(0xffffff, 0.5 * twinkle))
            c.circle(fx * w, sy + water * fy, r * k, hex(0xffffff, twinkle))
        }
    }

    /// Kelp forest: tall strands rising from below, swaying with the swell.
    private func kelpStrands(_ ctx: GraphicsContext, _ op: Double, _ sy: Double) {
        let k = cardScale, water = min(h - sy, h * 0.6)
        guard water > 60 else { return }
        var kelp = Path()
        for (i, (fx, fh, sway)) in [(0.12, 0.76, 3.0), (0.3, 0.59, -2.5), (0.7, 0.71, 2.5), (0.88, 0.53, -3.0)].enumerated() {
            let bend = sway * k + sin(t * 0.0008 + Double(i) * 1.3) * 6 * k
            let x = fx * w
            kelp.m(x, h)
            kelp.q(x - bend * 2, h - water * fh / 2, x + bend, h - water * fh)
        }
        ctx.group(op).stroke(kelp, rgba(30, 80, 52, 0.7), 3.2 * k, round: true)
    }
}
