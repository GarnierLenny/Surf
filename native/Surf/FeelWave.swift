import CoreHaptics
import SwiftUI

// The first run's first step (his idea, 10 Dec): you put your thumb on the water and an urge
// rises under it. The phone vibrates harder and faster as it builds, it crests, and it falls
// away. You realise you just watched it pass. It always goes down.

/// One small urge, start to finish.
private let rideSeconds = 12.0
private let crestAt = 5.5

/// 0 → 1 at the crest → 0, smooth.
private func pull(_ t: Double) -> Double {
    if t <= 0 || t >= rideSeconds { return 0 }
    if t < crestAt { return pow(sin(.pi / 2 * t / crestAt), 2) }
    return pow(cos(.pi / 2 * (t - crestAt) / (rideSeconds - crestAt)), 2)
}

private let captions: [(until: Double, text: String)] = [
    (2, "Something’s rising."),
    (4.5, "It wants you to act. You don’t have to."),
    (7, "This is the peak. Just watch it."),
    (10, "It’s already going down."),
    (rideSeconds, "Almost gone."),
]

struct FeelWave: View {
    let onPassed: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var holding = false
    @State private var elapsed = 0.0       // seconds ridden, frozen while the thumb is off
    @State private var since: Date?        // when the current hold began
    @State private var passed = false
    @State private var haptics = UrgeHaptics()
    @State private var ending: Task<Void, Never>? // passes the wave when the time is up

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: !holding)) { tl in
            let t = now(tl.date)
            let f = pull(t)
            GeometryReader { geo in
                let center = CGPoint(x: geo.size.width / 2, y: geo.size.height * 0.5)
                ZStack {
                    // The wave under your thumb: it rises with the urge and falls with it.
                    WaveShape(height: (passed ? 0.04 : 0.06 + f * 0.94) * geo.size.height * 0.62)
                        .fill(Color.white.opacity(0.12 + f * 0.1))
                        .overlay(WaveShape(height: (passed ? 0.04 : 0.06 + f * 0.94) * geo.size.height * 0.62, open: true)
                            .stroke(Color.white.opacity(0.85), style: StrokeStyle(lineWidth: 3, lineCap: .round)))
                        .padding(.horizontal, -28)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .allowsHitTesting(false)

                    ring(t: t, f: f)
                        .position(center)
                        .offset(x: shake(f, tl.date, 0), y: shake(f, tl.date, 1))

                    Text(caption(t))
                        .surf(15, .semibold)
                        .foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                        .seaShadow(0.35)
                        .frame(width: geo.size.width)
                        .position(x: center.x, y: center.y + 84)
                        .animation(.easeInOut(duration: 0.4), value: caption(t))
                }
            }
        }
        .onAppear { haptics.prepare() }
        .onDisappear { haptics.stop() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(passed ? "The wave passed" : "Hold your thumb on the water")
        .accessibilityAction(named: "Ride it") { finish() }
    }

    private func now(_ date: Date) -> Double {
        guard holding, let since, !passed else { return passed ? rideSeconds : elapsed }
        return min(elapsed + date.timeIntervalSince(since), rideSeconds)
    }

    private func caption(_ t: Double) -> String {
        if passed { return "" }
        if !holding { return elapsed > 0 ? "Stay with it. Put your thumb back." : "Hold here" }
        return captions.first { t < $0.until }?.text ?? ""
    }

    /// A tremor that grows with the urge (none under Reduce Motion).
    private func shake(_ f: Double, _ date: Date, _ axis: Double) -> Double {
        guard !reduceMotion, holding else { return 0 }
        return sin(date.timeIntervalSinceReferenceDate * (37 + axis * 11)) * 2.5 * f * f
    }

    private func ring(t: Double, f: Double) -> some View {
        ZStack {
            Circle().fill(Color.white.opacity(holding ? 0.28 : 0.18))
            Circle().strokeBorder(Color.white, lineWidth: 2)
            Circle().stroke(Color.white.opacity(0.2), lineWidth: 4).padding(-8)
            Circle().trim(from: 0, to: t / rideSeconds)
                .stroke(Ocean.crest, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(-8)
            if passed {
                Image(systemName: "checkmark").font(.system(size: 26, weight: .bold)).foregroundStyle(Ocean.crest)
            }
        }
        .frame(width: 76, height: 76)
        .scaleEffect(holding ? 1.06 : 1)
        .animation(Motion.out, value: holding)
        .contentShape(Circle().inset(by: -24))
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in press() }
                .onEnded { _ in release() }
        )
    }

    private func press() {
        guard !holding, !passed else { return }
        holding = true
        since = Date()
        haptics.play()
        let left = rideSeconds - elapsed
        ending = Task {
            try? await Task.sleep(for: .seconds(left))
            if !Task.isCancelled { finish() }
        }
    }

    private func release() {
        guard holding, !passed else { return }
        if let since { elapsed += Date().timeIntervalSince(since) }
        holding = false
        since = nil
        ending?.cancel()
        haptics.pause()
    }

    private func finish() {
        guard !passed else { return }
        passed = true
        holding = false
        since = nil
        elapsed = rideSeconds
        haptics.stop()
        Haptic.impact(.soft)
        onPassed()
    }
}

/// A single swell across the width, `height` tall at its crest.
private struct WaveShape: Shape {
    var height: CGFloat
    var open = false
    var animatableData: CGFloat {
        get { height }
        set { height = newValue }
    }

    func path(in r: CGRect) -> Path {
        var p = Path()
        let base = r.maxY, mid = r.midX, top = base - height
        p.move(to: CGPoint(x: r.minX, y: base))
        p.addCurve(to: CGPoint(x: mid, y: top), control1: CGPoint(x: r.minX + r.width * 0.3, y: base),
                   control2: CGPoint(x: mid - r.width * 0.16, y: top))
        p.addCurve(to: CGPoint(x: r.maxX, y: base), control1: CGPoint(x: mid + r.width * 0.16, y: top),
                   control2: CGPoint(x: r.maxX - r.width * 0.3, y: base))
        if !open { p.closeSubpath() }
        return p
    }
}

/// The urge as vibration: a rumble that swells to the crest and fades, with a pulse that
/// quickens as it builds and slows as it goes. Silent on phones without haptics.
@MainActor
private final class UrgeHaptics {
    private var engine: CHHapticEngine?
    private var player: CHHapticAdvancedPatternPlayer?
    private var started = false

    func prepare() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics, engine == nil else { return }
        engine = try? CHHapticEngine()
        engine?.isAutoShutdownEnabled = true
        try? engine?.start()
        player = try? engine?.makeAdvancedPlayer(with: pattern())
    }

    func play() {
        guard let player else { return }
        try? engine?.start()
        if started {
            try? player.resume(atTime: CHHapticTimeImmediate)
        } else {
            try? player.start(atTime: CHHapticTimeImmediate)
            started = true
        }
    }

    func pause() { try? player?.pause(atTime: CHHapticTimeImmediate) }

    func stop() {
        try? player?.stop(atTime: CHHapticTimeImmediate)
        engine?.stop()
    }

    private func pattern() throws -> CHHapticPattern {
        var events = [CHHapticEvent(eventType: .hapticContinuous, parameters: [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.35),
        ], relativeTime: 0, duration: rideSeconds)]
        // The pulse: closer together and harder towards the crest.
        var t = 0.4
        while t < rideSeconds - 0.4 {
            let f = pull(t)
            events.append(CHHapticEvent(eventType: .hapticTransient, parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(0.25 + 0.75 * f)),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(0.3 + 0.5 * f)),
            ], relativeTime: t))
            t += 0.95 - 0.65 * f
        }
        let times = stride(from: 0.0, through: rideSeconds, by: rideSeconds / 14).map { $0 }
        let intensity = CHHapticParameterCurve(parameterID: .hapticIntensityControl,
                                               controlPoints: times.map { .init(relativeTime: $0, value: Float(0.04 + 0.96 * pull($0))) },
                                               relativeTime: 0)
        let sharpness = CHHapticParameterCurve(parameterID: .hapticSharpnessControl,
                                               controlPoints: times.map { .init(relativeTime: $0, value: Float(0.1 + 0.5 * pull($0))) },
                                               relativeTime: 0)
        return try CHHapticPattern(events: events, parameterCurves: [intensity, sharpness])
    }
}
