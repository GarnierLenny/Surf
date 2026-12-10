import SwiftUI

// The sea picker, camera-filter style: the living sea stays full-screen and a snap
// carousel floats at the bottom. Each card is a little painted seascape of its world,
// and the real sea becomes whichever one you look at.
// Earn the days, Deep adds the nights: the day seas are earned by riding, the
// night seas (alive with weather and sound) come with Deep.

struct WaveTheme: Identifiable {
    let id: String, name: String
    let supporter: Bool
    var earn: String? = nil // how the sea is earned, for the earned ones
    let waveTop: Color, waveBottom: Color, crest: Color
}

let waveThemes = [
    WaveTheme(id: "night-sea", name: "Sunlit", supporter: false, waveTop: Color(hex: 0x2f8fa8), waveBottom: Color(hex: 0x0e3c52), crest: Color(hex: 0x5ad1e6)),
    WaveTheme(id: "dawn", name: "Dawn", supporter: false, earn: "7 days at sea", waveTop: Color(hex: 0xe8956b), waveBottom: Color(hex: 0x4a2f4e), crest: Color(hex: 0xffd9a0)),
    WaveTheme(id: "lagoon", name: "Lagoon", supporter: false, earn: "60 days at sea", waveTop: Color(hex: 0x7ef0e0), waveBottom: Color(hex: 0x22b4bf), crest: Color(hex: 0xf4fffd)),
    WaveTheme(id: "golden-hour", name: "Golden hour", supporter: false, earn: "250 waves", waveTop: Color(hex: 0xe0a040), waveBottom: Color(hex: 0x5a3a1e), crest: Color(hex: 0xfff0c0)),
    WaveTheme(id: "moonlit", name: "Moonlit", supporter: false, earn: "50 waves after 9 pm", waveTop: Color(hex: 0x2a4a6a), waveBottom: Color(hex: 0x0e1a2e), crest: Color(hex: 0xcfe0f5)),
    WaveTheme(id: "kelp-forest", name: "Kelp forest", supporter: false, earn: "150 days at sea", waveTop: Color(hex: 0x3f8a6a), waveBottom: Color(hex: 0x123a2a), crest: Color(hex: 0xe6f8ec)),
    WaveTheme(id: "bioluminescent", name: "Bioluminescent", supporter: true, waveTop: Color(hex: 0x0a2a40), waveBottom: Color(hex: 0x04101c), crest: Color(hex: 0x8ffce0)),
    WaveTheme(id: "aurora", name: "Aurora", supporter: true, waveTop: Color(hex: 0x3fbc82), waveBottom: Color(hex: 0x12304a), crest: Color(hex: 0x8ffce0)),
    WaveTheme(id: "midnight-bloom", name: "Midnight Bloom", supporter: true, waveTop: Color(hex: 0x4a3f86), waveBottom: Color(hex: 0x0a1226), crest: Color(hex: 0xb98af0)),
    WaveTheme(id: "storm", name: "Storm", supporter: true, waveTop: Color(hex: 0x4a5a66), waveBottom: Color(hex: 0x141e26), crest: Color(hex: 0x9fb4c2)),
]

nonisolated private let itemW = 128.0, itemH = 168.0, itemGap = 14.0
nonisolated private let pvW = itemW - 16, pvH = 112.0

struct ThemesView: View {
    let store: Store
    let sea: Sea
    let onDeep: (String) -> Void // a night sea, without Deep: the paywall, on that sea
    let onClose: () -> Void
    @State private var focused: String?
    /// The sea you were looking at, drawn over the real one and fading out as the next arrives.
    @State private var from = Sea()
    @State private var fromOpacity = 0.0
    @State private var fading = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Sunlit, the five seas you earn, then Deep's four night seas.
    private var seas: [WaveTheme] { SeaTheme.all.compactMap { s in waveThemes.first { $0.id == s.id } } }

    var body: some View {
        ZStack {
            if fading {
                DiveScene(sea: from, reef: [], motion: reduceMotion ? 0.15 : 1).opacity(fromOpacity)
            }
            picker
        }
        .onAppear {
            sea.depth.to(DiveScene.surfaceDepth, 900, Easing.inOutCubic)
            focused = SeaTheme.active(store.s).id
        }
        .onDisappear { sea.theme = SeaTheme.active(store.s) }
    }

    private var picker: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let living = SeaTheme.active(store.s)
            let theme = SeaTheme.with(focused ?? living.id)
            let locked = !theme.unlocked(store.s)
            ZStack(alignment: .topTrailing) {
                VStack(spacing: 4) {
                    Spacer()
                    Text(theme.name).surf(24, .heavy).tracking(-0.4).foregroundStyle(Ocean.text).seaShadow()
                    Text(theme == living ? "The sea you live on" : !locked ? "Yours to live on"
                         : theme.deep ? "A night sea, with Surf Deep" : earnLine(theme))
                        .surf(14, .semibold).foregroundStyle(Ocean.text.opacity(0.92)).seaShadow(0.7) // readable on the bright seas too
                    Button { use(theme, locked: locked) } label: {
                        Text(locked ? "Get it with Surf Deep" : "Live on this sea").surf(15, .heavy).foregroundStyle(Ocean.bgDeep)
                            .padding(.horizontal, 22).frame(height: 44)
                            .background(Capsule().fill(Color(hex: theme.accent)))
                    }
                    .buttonStyle(Pressable())
                    .opacity(theme == living || (locked && !theme.deep) ? 0 : 1) // an earned sea can't be bought
                    .disabled(theme == living || (locked && !theme.deep))
                    .padding(.top, 10).padding(.bottom, 16)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: itemGap) {
                            ForEach(seas) { t in
                                card(t, current: t.id == living.id)
                                    .onTapGesture { withAnimation(.timingCurve(0.23, 1, 0.32, 1, duration: 0.45)) { focused = t.id } }
                                    // The centred card stands tall; neighbours shrink away on one baseline.
                                    .visualEffect { content, proxy in
                                        let k = min(1, abs(proxy.frame(in: .global).midX - width / 2) / (itemW + itemGap))
                                        return content.scaleEffect(1 - 0.14 * k, anchor: .bottom).opacity(1 - 0.45 * k)
                                    }
                                    .id(t.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .contentMargins(.horizontal, (width - itemW) / 2, for: .scrollContent)
                    .scrollTargetBehavior(.viewAligned)
                    .scrollPosition(id: $focused, anchor: .center)
                    .frame(height: itemH)
                    .onChange(of: focused) {
                        Haptic.selection()
                        show(SeaTheme.with(focused ?? living.id)) // the real sea becomes the one you look at
                    }
                }
                .padding(.bottom, 22)
                CloseOrb(action: close).padding(.trailing, 24).padding(.top, 12)
            }
        }
    }

    /// The real sea switches at once; a copy of the old one, on the same clock and at the same
    /// depth, sits on top and fades out, so one sea melts into the next.
    private func show(_ next: SeaTheme) {
        guard next != sea.theme else { return }
        from.theme = sea.theme
        from.depth.set(sea.depth.value)
        from.wordmark.set(sea.wordmark.value)
        fromOpacity = 1
        fading = true
        sea.theme = next
        DispatchQueue.main.async {
            withAnimation(.easeInOut(duration: reduceMotion ? 0.35 : 0.7)) { fromOpacity = 0 } completion: {
                if fromOpacity == 0 { fading = false }
            }
        }
    }

    /// "Earn it with 7 days at sea · 3 so far".
    private func earnLine(_ t: SeaTheme) -> String {
        guard let e = t.earn else { return "" }
        return "Earn it with \(e.label) · \(e.have(store.s)) so far"
    }

    private func use(_ t: SeaTheme, locked: Bool) {
        if locked {
            Haptic.selection()
            onDeep(t.id)
        } else {
            store.s.activeThemeId = t.id
            Haptic.success()
        }
    }

    private func close() {
        sea.theme = SeaTheme.active(store.s)
        onClose()
    }

    private func card(_ t: WaveTheme, current: Bool) -> some View {
        let sea = SeaTheme.with(t.id)
        let locked = !sea.unlocked(store.s)
        let tag = current ? "Current" : !locked ? "Yours" : sea.deep ? "Deep"
            : sea.earn.map { "\(min($0.have(store.s), $0.need))/\($0.need)" } ?? ""
        return VStack(spacing: 8) {
            SeaPreview(theme: t)
                .frame(width: pvW, height: pvH)
                .clipShape(RoundedRectangle(cornerRadius: 13))
            Text(tag).surf(12, .bold).monospacedDigit().foregroundStyle(current ? Ocean.crest : Ocean.textDim)
                .padding(.horizontal, 10).padding(.vertical, 4)
                .background(Capsule().fill(current ? Color.rgba(90, 209, 230, 0.16) : Color.rgba(6, 22, 32, 0.55)))
        }
        .padding(8)
        .frame(width: itemW, height: itemH, alignment: .top)
        .glassCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(t.name), \(current ? "current" : !locked ? "yours" : sea.deep ? "with Surf Deep" : earnLine(sea))")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { focused = t.id }
    }
}

// MARK: - The painted previews

nonisolated private func rand(_ n: Double, _ seed: Double) -> Double {
    let s = sin(n * 127.1 + seed * 311.7) * 43758.5453
    return s - s.rounded(.down)
}

/// Deterministic but genuinely scattered star fields (a sin-hash).
private func stars(_ seed: Double, _ count: Int) -> [(x: Double, y: Double, r: Double, a: Double)] {
    (0..<count).map { i in
        let d = Double(i)
        return (0.02 + rand(d * 2 + 1, seed) * 0.96, 0.02 + rand(d * 2 + 2, seed) * 0.56,
                0.35 + rand(d * 3 + 3, seed) * 0.75, 0.35 + rand(d * 5 + 4, seed) * 0.6)
    }
}
private let starsA = stars(1, 22)
private let starsB = stars(7, 26)

/// The same two-sine edge as the real surface, frozen in time.
private func edgeY(_ fx: Double, _ y: Double, _ amp: Double, _ freq: Double, _ phase: Double) -> Double {
    y + sin(fx * .pi * freq + phase) * amp + sin(fx * .pi * freq * 0.5 + phase * 0.7) * amp * 0.45
}

private func swellPath(_ y: Double, _ amp: Double, _ freq: Double, _ phase: Double, closed: Bool) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: 0, y: edgeY(0, y, amp, freq, phase)))
    for i in 1...24 {
        let fx = Double(i) / 24
        p.addLine(to: CGPoint(x: fx * pvW, y: edgeY(fx, y, amp, freq, phase)))
    }
    if closed {
        p.addLine(to: CGPoint(x: pvW, y: pvH))
        p.addLine(to: CGPoint(x: 0, y: pvH))
        p.closeSubpath()
    }
    return p
}

/// A real aurora curtain: thin vertical shafts hanging from a sinuous baseline.
private func curtain(_ x0: Double, _ x1: Double, _ cols: Int, base: (Double) -> Double, height: (Double) -> Double) -> Path {
    var p = Path()
    for i in 0...cols {
        let fx = Double(i) / Double(cols)
        let x = x0 + (x1 - x0) * fx
        p.move(to: CGPoint(x: x, y: base(fx) - height(fx)))
        p.addLine(to: CGPoint(x: x, y: base(fx)))
    }
    return p
}

private func hem(_ x0: Double, _ x1: Double, _ cols: Int, base: (Double) -> Double) -> Path {
    var p = Path()
    for i in 0...cols {
        let fx = Double(i) / Double(cols)
        let pt = CGPoint(x: x0 + (x1 - x0) * fx, y: base(fx))
        i == 0 ? p.move(to: pt) : p.addLine(to: pt)
    }
    return p
}

/// Everything above the front swell: the sky side of the waterline.
private func skyAbove(_ y: Double, _ amp: Double, _ freq: Double, _ phase: Double) -> Path {
    var p = swellPath(y, amp, freq, phase, closed: false)
    p.addLine(to: CGPoint(x: pvW, y: 0))
    p.addLine(to: CGPoint(x: 0, y: 0))
    p.closeSubpath()
    return p
}

/// The wordmark at preview scale: home's font, nearly the card's width.
private let wordSize: Double = {
    let font = UIFont(name: "HelveticaNeue-Medium", size: 100) ?? .systemFont(ofSize: 100, weight: .medium)
    let w = ("SURF" as NSString).size(withAttributes: [.font: font]).width + 9
    return pvW * 0.84 / (w / 100)
}()

/// Seas whose underwater letters keep the shader's own aqua.
private let aquaSeas: Set<String> = ["night-sea", "lagoon"]

private func wordText(_ color: Color) -> Text {
    Text("SURF").font(.custom("HelveticaNeue-Medium", size: wordSize)).tracking(wordSize * 0.03).foregroundStyle(color)
}

/// White letters shading into the sea's own crest toward the water.
private func previewWord(_ theme: WaveTheme) -> (Text, Double) {
    let font = UIFont(name: "HelveticaNeue-Medium", size: wordSize) ?? .systemFont(ofSize: wordSize, weight: .medium)
    let width = ("SURF" as NSString).size(withAttributes: [.font: font]).width + wordSize * 0.09
    let text = Text("SURF").font(.custom("HelveticaNeue-Medium", size: wordSize)).tracking(wordSize * 0.03)
        .foregroundStyle(LinearGradient(colors: [.white, .white, theme.crest],
                                        startPoint: .top, endPoint: .bottom))
    return (text, width)
}

struct SeaPreview: View {
    let theme: WaveTheme

    var body: some View {
        Canvas { ctx, _ in
            // The sky is the hero: the waterline sits low so each world's heavens breathe.
            let seaY = pvH * 0.66
            func grad(_ colors: [Color], _ y0: Double, _ y1: Double, _ stops: [Double]? = nil) -> GraphicsContext.Shading {
                let g = stops.map { s in Gradient(stops: zip(colors, s).map { .init(color: $0, location: $1) }) } ?? Gradient(colors: colors)
                return .linearGradient(g, startPoint: CGPoint(x: 0, y: y0), endPoint: CGPoint(x: 0, y: y1))
            }
            func blur(_ r: Double) -> GraphicsContext { var c = ctx; c.addFilter(.blur(radius: r)); return c }
            func dot(_ c: GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ color: Color) {
                c.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color))
            }
            func oval(_ x: Double, _ y: Double, _ w: Double, _ h: Double, _ color: Color, _ b: Double) {
                blur(b).fill(Path(ellipseIn: CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
            }
            func line(_ p: Path, _ shading: GraphicsContext.Shading, _ w: Double, opacity: Double = 1, blurR: Double = 0) {
                var c = blurR > 0 ? blur(blurR) : ctx
                c.opacity = opacity
                c.stroke(p, with: shading, style: StrokeStyle(lineWidth: w, lineCap: .round))
            }
            let full = Path(CGRect(x: 0, y: 0, width: pvW, height: pvH))
            let rgba = Color.rgba

            switch theme.id {
            case "dawn":
                ctx.fill(full, with: grad([Color(hex: 0x1c1633), Color(hex: 0x7a3f63), Color(hex: 0xff9e6b)], 0, seaY + 4, [0, 0.55, 1]))
                // Sunrise clouds: dark silhouettes with their undersides burning.
                oval(pvW * 0.06, pvH * 0.26, pvW * 0.42, 5.5, rgba(46, 26, 58, 0.75), 2.5)
                oval(pvW * 0.18, pvH * 0.24, pvW * 0.22, 4, rgba(46, 26, 58, 0.6), 2.5)
                oval(pvW * 0.34, pvH * 0.4, pvW * 0.58, 6.5, rgba(58, 30, 62, 0.8), 3)
                oval(pvW * 0.46, pvH * 0.375, pvW * 0.3, 5, rgba(58, 30, 62, 0.65), 3)
                oval(pvW * 0.38, pvH * 0.445, pvW * 0.5, 2.2, rgba(255, 178, 120, 0.85), 1.5)
                oval(pvW * 0.08, pvH * 0.55, pvW * 0.34, 4.5, rgba(74, 36, 60, 0.85), 2.5)
                oval(pvW * 0.1, pvH * 0.585, pvW * 0.28, 1.8, rgba(255, 150, 95, 0.9), 1.2)
                // A huge sun melting into the horizon.
                dot(blur(9), pvW * 0.5, seaY - 27, 15, Color(hex: 0xffd9a0))
                dot(ctx, pvW * 0.5, seaY - 27, 8, Color(hex: 0xffd9a0))
            case "aurora":
                ctx.fill(full, with: grad([Color(hex: 0x02060f), Color(hex: 0x071a2a), Color(hex: 0x0c3033)], 0, seaY + 4, [0, 0.55, 1]))
                drawStars(ctx, starsA)
                let mainBase = { (fx: Double) in pvH * (0.3 + 0.08 * sin(fx * .pi * 1.6 + 0.4) + 0.1 * fx) }
                let mainH = { (fx: Double) in pvH * (0.15 + 0.1 * (0.5 + 0.5 * sin(fx * .pi * 2.3 + 1.2))) }
                let main = curtain(pvW * 0.04, pvW * 0.96, 64, base: mainBase, height: mainH)
                line(main, grad([rgba(143, 124, 240, 0), rgba(82, 242, 168, 0.55)], pvH * 0.06, pvH * 0.52), 4, opacity: 0.45, blurR: 5)
                line(main, grad([rgba(143, 124, 240, 0.12), rgba(120, 240, 190, 0.55), rgba(82, 242, 168, 0.95)],
                                pvH * 0.06, pvH * 0.52, [0, 0.6, 1]), 1.3)
                line(hem(pvW * 0.04, pvW * 0.96, 64, base: mainBase), .color(rgba(143, 252, 224, 0.9)), 1.8, blurR: 2)
                line(curtain(pvW * 0.4, pvW * 0.98, 40, base: { pvH * (0.16 + 0.05 * sin($0 * .pi * 2.1 + 2.4)) },
                             height: { pvH * (0.08 + 0.05 * (0.5 + 0.5 * sin($0 * .pi * 1.7 + 0.6))) }),
                     grad([rgba(143, 124, 240, 0.1), rgba(120, 240, 190, 0.7)], pvH * 0.04, pvH * 0.3), 1, opacity: 0.5)
                line(curtain(pvW * 0.02, pvW * 0.55, 30, base: { pvH * (0.5 + 0.04 * sin($0 * .pi * 1.3 + 3.1)) },
                             height: { pvH * (0.06 + 0.04 * (0.5 + 0.5 * sin($0 * .pi * 1.9 + 0.9))) }),
                     grad([rgba(143, 124, 240, 0.15), rgba(82, 242, 168, 0.8)], pvH * 0.38, pvH * 0.55), 0.9, opacity: 0.4)
            case "midnight-bloom":
                let sky0 = Color(hex: 0x060618)
                ctx.fill(full, with: grad([sky0, Color(hex: 0x1a1238), Color(hex: 0x2a1a4a)], 0, seaY + 4, [0, 0.55, 1]))
                drawStars(ctx, starsB)
                // Violet mist drifting under the moon.
                blur(5).fill(Path(CGRect(x: pvW * 0.1, y: pvH * 0.34, width: pvW * 0.7, height: 4)), with: .color(rgba(150, 120, 220, 0.28)))
                blur(5).fill(Path(CGRect(x: pvW * 0.35, y: pvH * 0.48, width: pvW * 0.6, height: 3.5)), with: .color(rgba(185, 138, 240, 0.22)))
                dot(blur(6), pvW * 0.72, pvH * 0.18, 8, Color(hex: 0xe8e0ff))
                dot(ctx, pvW * 0.72, pvH * 0.18, 5, Color(hex: 0xe8e0ff))
                dot(ctx, pvW * 0.72 + 3, pvH * 0.18 - 2, 4.2, sky0) // the crescent bite
            case "storm":
                ctx.fill(full, with: grad([Color(hex: 0x232b33), Color(hex: 0x39434c), Color(hex: 0x6a7a86)], 0, seaY + 4, [0, 0.55, 1]))
                dot(blur(7), pvW * 0.25, pvH * 0.2, 12, rgba(24, 30, 36, 0.6))
                dot(blur(8), pvW * 0.48, pvH * 0.15, 15, rgba(24, 30, 36, 0.6))
                dot(blur(7), pvW * 0.74, pvH * 0.21, 12, rgba(24, 30, 36, 0.6))
                // Two depths of fine rain: a faint far veil and sharper near strands.
                func rain(_ n: Int, _ k: Double, _ y0: Double, _ yr: Double, _ l0: Double, _ lr: Double, _ k3: Double) -> Path {
                    var p = Path()
                    for i in 0..<n {
                        let d = Double(i)
                        let rx = pvW * (0.04 + rand(d * 2 + 1 + k, 3.7 / 311.7) * 0.92)
                        let ry = pvH * (y0 + rand(d * 2 + 2 + k, 3.7 / 311.7) * yr)
                        let len = l0 + rand(d * 3 + k3, 3.7 / 311.7) * lr
                        p.move(to: CGPoint(x: rx, y: ry))
                        p.addLine(to: CGPoint(x: rx - len * 0.24, y: ry + len))
                    }
                    return p
                }
                line(rain(18, 39, 0.26, 0.34, 5, 4, 42), .color(rgba(220, 235, 242, 0.18)), 0.5)
                line(rain(16, 0, 0.28, 0.3, 8, 5, 5), .color(rgba(220, 235, 242, 0.32)), 0.7)
            case "lagoon": // dreamy: a warm haze on the horizon, pastel clouds, a big soft sun
                ctx.fill(full, with: grad([Color(hex: 0x86dcf2), Color(hex: 0xc4f2f2), Color(hex: 0xfff0dc)], 0, seaY + 4, [0, 0.5, 1]))
                dot(blur(16), pvW * 0.74, pvH * 0.2, 26, rgba(255, 250, 230, 0.75))
                dot(blur(6), pvW * 0.74, pvH * 0.2, 10, rgba(255, 255, 245, 0.95))
                dot(ctx, pvW * 0.74, pvH * 0.2, 6.5, .white)
                oval(pvW * 0.04, pvH * 0.3, pvW * 0.34, 7, rgba(255, 236, 240, 0.8), 3.5)
                oval(pvW * 0.14, pvH * 0.27, pvW * 0.2, 6, rgba(255, 255, 255, 0.85), 3)
                oval(pvW * 0.44, pvH * 0.44, pvW * 0.4, 5, rgba(255, 228, 236, 0.7), 3.5)
                oval(pvW * 0.02, pvH * 0.52, pvW * 0.96, 6, rgba(255, 244, 226, 0.7), 4) // the haze
            case "golden-hour":
                ctx.fill(full, with: grad([Color(hex: 0xc2733a), Color(hex: 0xf2a85a), Color(hex: 0xffe2a4)], 0, seaY + 4, [0, 0.55, 1]))
                oval(pvW * 0.42, pvH * 0.22, pvW * 0.5, 2.4, rgba(255, 214, 150, 0.8), 1.2)
                oval(pvW * 0.5, pvH * 0.3, pvW * 0.42, 2, rgba(255, 200, 130, 0.7), 1.2)
                oval(pvW * 0.06, pvH * 0.14, pvW * 0.3, 2, rgba(255, 220, 160, 0.6), 1.2)
                dot(blur(10), pvW * 0.28, seaY - 30, 18, rgba(255, 196, 110, 0.75))
                dot(ctx, pvW * 0.28, seaY - 30, 10, Color(hex: 0xffd27a))
            case "moonlit":
                ctx.fill(full, with: grad([Color(hex: 0x060e22), Color(hex: 0x12223e), Color(hex: 0x22365a)], 0, seaY + 4, [0, 0.55, 1]))
                drawStars(ctx, starsA)
                dot(blur(8), pvW * 0.74, pvH * 0.2, 12, rgba(220, 232, 250, 0.35))
                dot(ctx, pvW * 0.74, pvH * 0.2, 7, Color(hex: 0xe6eef5))
                dot(ctx, pvW * 0.74 + 2, pvH * 0.2 - 1.5, 2, rgba(180, 196, 220, 0.5))
            case "kelp-forest":
                ctx.fill(full, with: grad([Color(hex: 0x86c4a2), Color(hex: 0xbfe3cc), Color(hex: 0xe4f6e8)], 0, seaY + 4, [0, 0.55, 1]))
                oval(pvW * 0.02, pvH * 0.44, pvW * 0.6, 4, rgba(255, 255, 255, 0.45), 3)
                oval(pvW * 0.4, pvH * 0.5, pvW * 0.58, 3.5, rgba(255, 255, 255, 0.4), 3)
                dot(blur(8), pvW * 0.72, pvH * 0.2, 12, rgba(245, 255, 225, 0.7))
                dot(ctx, pvW * 0.72, pvH * 0.2, 6.5, Color(hex: 0xfbffe8))
            case "bioluminescent":
                ctx.fill(full, with: grad([Color(hex: 0x01040a), Color(hex: 0x05101f), Color(hex: 0x0a1a30)], 0, seaY + 4, [0, 0.55, 1]))
                drawStars(ctx, starsB)
                dot(blur(4), pvW * 0.76, pvH * 0.2, 6, rgba(220, 232, 250, 0.25))
                dot(ctx, pvW * 0.76, pvH * 0.2, 4, Color(hex: 0xe6eef5))
                dot(ctx, pvW * 0.76 + 1.6, pvH * 0.2 - 1.2, 3.4, Color(hex: 0x01040a))
            default: // Night Sea: a gentle day, soft clouds and a pair of distant birds
                ctx.fill(full, with: grad([Color(hex: 0x5aa9d6), Color(hex: 0xa8d4ec), Color(hex: 0xd6eaf2)], 0, seaY + 4, [0, 0.55, 1]))
                dot(blur(5), pvW * 0.24, pvH * 0.38, 7, rgba(255, 255, 255, 0.7))
                dot(blur(6), pvW * 0.33, pvH * 0.36, 9, rgba(255, 255, 255, 0.7))
                dot(blur(5), pvW * 0.62, pvH * 0.14, 6, rgba(255, 255, 255, 0.7))
                var birds = Path()
                for (bx, by, s) in [(pvW * 0.4, pvH * 0.3, 3.2), (pvW * 0.52, pvH * 0.24, 2.4)] {
                    birds.move(to: CGPoint(x: bx - s, y: by))
                    birds.addQuadCurve(to: CGPoint(x: bx, y: by), control: CGPoint(x: bx - s / 2, y: by - s * 0.9))
                    birds.addQuadCurve(to: CGPoint(x: bx + s, y: by), control: CGPoint(x: bx + s / 2, y: by - s * 0.9))
                }
                line(birds, .color(rgba(13, 50, 71, 0.55)), 1)
                dot(blur(7), pvW * 0.76, pvH * 0.2, 11, Color(hex: 0xfff6d8))
                dot(ctx, pvW * 0.76, pvH * 0.2, 6, Color(hex: 0xfff6d8))
            }

            // The sea in the theme's own palette, layered like the real home.
            var back = ctx
            back.opacity = 0.35
            back.fill(swellPath(seaY - 3, 2.3, 2.0, 0.6, closed: true), with: .color(theme.crest))
            var mid = ctx
            mid.opacity = 0.9
            mid.fill(swellPath(seaY - 0.5, 2.0, 1.6, 1.3, closed: true), with: .color(theme.waveTop))
            // The water deepens from the sea's bright surface colour to its deep one, as on home.
            ctx.fill(swellPath(seaY + 2, 2.6, 2.2, 2.4, closed: true),
                     with: grad([theme.waveTop, theme.waveBottom], seaY, pvH))

            // What lives on or under each sea's surface.
            // The sun's glitter path: a soft column of light under the sun, then thin glints that
            // taper at both ends, packed tight at the horizon and spreading apart toward you.
            func streak(_ x: Double, _ color: Color) {
                let top = seaY + 3, depth = pvH - top
                let fade = { (a: Double) in GraphicsContext.Shading.linearGradient(
                    Gradient(colors: [color.opacity(a), color.opacity(0)]),
                    startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: pvH)) }
                blur(5).fill(Path(ellipseIn: CGRect(x: x - 10, y: top - 3, width: 20, height: depth * 0.9)), with: fade(0.4))
                let rows: [(Double, [(Double, Double)])] = [
                    (2.5, [(0, 13)]), (5, [(-2.5, 7), (3, 5)]), (8, [(0.5, 10)]), (11.5, [(-4, 5), (2.5, 7)]),
                    (15.5, [(-1, 8), (5, 3.5)]), (20.5, [(-5, 4), (1.5, 6)]), (26.5, [(-2, 5), (4.5, 3)]), (33, [(0.5, 4)]),
                ]
                var glints = Path()
                for (dy, row) in rows {
                    for (dx, w) in row {
                        glints.addEllipse(in: CGRect(x: x + dx - w / 2, y: top + dy - 0.6, width: w, height: 1.2))
                    }
                }
                blur(1.2).fill(glints, with: fade(0.6))
                ctx.fill(glints, with: fade(0.95))
            }
            switch theme.id {
            case "dawn": streak(pvW * 0.5, Color(hex: 0xffd9a0))
            case "golden-hour": streak(pvW * 0.28, Color(hex: 0xffe7a8))
            case "moonlit": streak(pvW * 0.74, Color(hex: 0xdfeaf7))
            case "lagoon":
                // Clear, shallow water: the sand shows through, with sunlight rippling over it.
                var sand = Path()
                sand.move(to: CGPoint(x: 0, y: pvH * 0.86))
                sand.addQuadCurve(to: CGPoint(x: pvW, y: pvH * 0.9), control: CGPoint(x: pvW * 0.5, y: pvH * 0.8))
                sand.addLine(to: CGPoint(x: pvW, y: pvH)); sand.addLine(to: CGPoint(x: 0, y: pvH)); sand.closeSubpath()
                // Seen through the water: half see-through so the aqua tints it, a soft edge.
                var sandCtx = blur(2.5)
                sandCtx.opacity = 0.5
                sandCtx.fill(sand, with: grad([Color(hex: 0xfff0c4), Color(hex: 0xf2d898)], pvH * 0.8, pvH))
                var ripples = Path()
                for (i, y) in [0.8, 0.86, 0.93].enumerated() {
                    for k in 0..<4 {
                        let x0 = pvW * (Double(k) * 0.27 + Double(i % 2) * 0.12)
                        ripples.move(to: CGPoint(x: x0, y: pvH * y))
                        ripples.addQuadCurve(to: CGPoint(x: x0 + pvW * 0.16, y: pvH * y + 1),
                                             control: CGPoint(x: x0 + pvW * 0.08, y: pvH * y - 3))
                    }
                }
                line(ripples, .color(rgba(255, 255, 255, 0.4)), 0.9, blurR: 0.6)
                for (x, y, r) in [(0.2, 0.71, 1.1), (0.42, 0.69, 0.8), (0.63, 0.72, 1.2), (0.82, 0.7, 0.9), (0.33, 0.76, 0.7)] {
                    dot(blur(1.2), pvW * x, pvH * y, r * 2.2, rgba(255, 255, 255, 0.5))
                    dot(ctx, pvW * x, pvH * y, r, .white)
                }
            case "kelp-forest":
                var kelp = Path()
                for (x, h, sway) in [(0.12, 0.26, 3.0), (0.3, 0.2, -2.5), (0.7, 0.24, 2.5), (0.88, 0.18, -3.0)] {
                    kelp.move(to: CGPoint(x: pvW * x, y: pvH))
                    kelp.addQuadCurve(to: CGPoint(x: pvW * x + sway, y: pvH * (1 - h)), control: CGPoint(x: pvW * x - sway * 2, y: pvH * (1 - h / 2)))
                }
                line(kelp, .color(rgba(30, 80, 52, 0.7)), 3.2)
            case "bioluminescent":
                for i in 0..<16 {
                    let d = Double(i)
                    let x = pvW * (0.04 + rand(d * 2 + 1, 9.1) * 0.92), y = seaY + 6 + rand(d * 2 + 2, 9.1) * (pvH - seaY - 8)
                    let r = 0.7 + rand(d * 3 + 3, 9.1) * 0.9
                    dot(blur(2), x, y, r * 2.6, rgba(143, 252, 224, 0.45))
                    dot(ctx, x, y, r, Color(hex: 0xc8fff0))
                }
            default: break
            }

            // SURF standing on the water, as on home, frozen: the letters' lower half under
            // the surface, faint and slightly bent, the upper half white against the sky.
            let (text, wordW) = previewWord(theme)
            let word = ctx.resolve(text)
            let baseline = seaY + wordSize * 0.36
            let box = CGRect(x: (pvW - wordW) / 2, y: baseline - word.firstBaseline(in: CGSize(width: pvW * 2, height: pvH)),
                             width: pvW * 2, height: pvH)
            // Under the water, as on home: a dim deep copy, then the letters bent by the
            // same refraction shader, frozen at one moment (a flat crest, clipped to the swell).
            let water = swellPath(seaY + 2, 2.6, 2.2, 2.4, closed: true)
            var deep = ctx
            deep.clip(to: water)
            deep.opacity = 0.35
            deep.addFilter(.blur(radius: 0.7))
            deep.draw(ctx.resolve(wordText(theme.waveTop)), in: box.offsetBy(dx: 0, dy: wordSize * 0.09))
            var refr = ctx
            refr.clip(to: water)
            // The shader paints Night Sea's aqua; each sea takes its own crest colour instead
            // (filters run last-added first, so these two apply after the shader).
            if !aquaSeas.contains(theme.id) {
                refr.addFilter(.colorMultiply(theme.crest))
                refr.addFilter(.grayscale(1))
            }
            refr.addFilter(.layerShader(
                ShaderLibrary.wordmark(.float(seaY), .float(1e9), .float(0), .float(0), .float(wordSize * 0.4),
                                       .float(wordSize * 0.03), .float(wordSize * 0.065), .float(2.2), .float(1)),
                maxSampleOffset: CGSize(width: wordSize * 0.2, height: 0)))
            let white = ctx.resolve(wordText(.white))
            refr.drawLayer { $0.draw(white, in: box) }
            var air = ctx
            air.clip(to: skyAbove(seaY + 2, 2.6, 2.2, 2.4))
            // A soft shadow in the sea's deep colour keeps the white letters clear on any sky.
            air.addFilter(.shadow(color: theme.waveBottom.opacity(0.6), radius: 2, x: 0, y: 1.2))
            air.draw(word, in: box)

            // The foam rides on top of the letters, as on home.
            let foam = swellPath(seaY + 2, 2.6, 2.2, 2.4, closed: false)
            if theme.id == "bioluminescent" { // a crest that glows instead of foaming
                line(foam, .color(rgba(143, 252, 224, 0.6)), 4, blurR: 3)
                line(foam, .color(rgba(143, 252, 224, 0.95)), 1.4)
            } else {
                line(foam, .color(rgba(191, 232, 242, 0.35)), 4)
                line(foam, .color(rgba(255, 255, 255, 0.85)), 1.4)
            }
        }
    }

    private func drawStars(_ ctx: GraphicsContext, _ field: [(x: Double, y: Double, r: Double, a: Double)]) {
        var halo = ctx
        halo.addFilter(.blur(radius: 1.5))
        for s in field {
            let x = s.x * pvW, y = s.y * pvH
            if s.r > 0.85 { // the brightest stars get a soft halo
                let r = s.r * 2.4
                halo.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                          with: .color(.white.opacity((s.a * 0.25 * 100).rounded() / 100)))
            }
            ctx.fill(Path(ellipseIn: CGRect(x: x - s.r, y: y - s.r, width: s.r * 2, height: s.r * 2)),
                     with: .color(.white.opacity((s.a * 100).rounded() / 100)))
        }
    }
}
