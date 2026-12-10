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
    /// The sea behind the screen: its own waves rise into the urge and fall with it.
    let sea: Sea
    let onPassed: () -> Void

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
                    ring(t: t, f: f)
                        .position(center)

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
            .onChange(of: f, initial: true) {
                sea.urge = f
                sea.urgeX = 1 - t / rideSeconds
                sea.quake = holding ? f : 0
            }
        }
        .onAppear { haptics.prepare() }
        .onDisappear {
            haptics.stop()
            calm()
        }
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

    private func calm() {
        sea.urge = 0
        sea.quake = 0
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
        sea.quake = 0 // the wave hangs where it is; only the shaking stops
    }

    private func finish() {
        guard !passed else { return }
        passed = true
        holding = false
        since = nil
        elapsed = rideSeconds
        haptics.stop()
        calm()
        Haptic.impact(.soft)
        onPassed()
    }
}

/// The words step back as the wave rises: at its crest there is only the wave to watch.
struct Recede: ViewModifier {
    let sea: Sea
    let on: Bool

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: !on)) { _ in
            content.opacity(on ? 1 - 0.9 * sea.urge : 1)
        }
    }
}

/// The whole screen trembles with the urge, zoomed in a touch with it so the edges never
/// show. Still under Reduce Motion.
struct Quake: ViewModifier {
    let sea: Sea
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: !on || reduceMotion)) { tl in
            let s = tl.date.timeIntervalSinceReferenceDate
            let u = on && !reduceMotion ? sea.urge : 0
            let q = on && !reduceMotion ? sea.quake * sea.quake : 0 // only strong near the crest
            content
                .scaleEffect(1 + 0.035 * u)
                .offset(x: (sin(s * 41) + sin(s * 67) * 0.5) * 4 * q,
                        y: (sin(s * 53) + sin(s * 29) * 0.5) * 3.4 * q)
        }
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
