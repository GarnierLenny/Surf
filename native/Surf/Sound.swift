import AVFoundation

// The ocean ambience, driven by DEPTH so it is right wherever the sea is: quiet up
// in the sky, full at the waterline (home), muffled as you go deep. A ride adds a
// slow fade on top and random bubbles. The piano plays clear on the resting home,
// muffled and low on the other tabs, and never in a dive. Nothing here is the help: it is atmosphere, under the user's control (the
// home's speaker button). It plays through the silent switch (his call, 12 Dec) and
// still mixes with the user's own music.
enum Sound {
    private static let surfaceDepth = 0.16
    private static let base = 0.16      // surface loop: very discreet, barely there
    private static let deepVol = 0.32   // underwater loop when fully submerged
    private static let skyGain = 0.3    // surface presence up in the sky
    private static let musicVol = 0.4   // the home's dreamy piano loop (Music/home_music.py), level with the old one
    private static let belowVol = 0.24  // the same loop heard from under water, on Journal, Reef and You
    private static let rideFloor = 0.06 // the ambience all but disappears once you are down
    private static let rideFadeMs = 20_000.0

    private static var surface: AVAudioPlayer?
    private static var deep: AVAudioPlayer?
    private static var music: AVAudioPlayer?
    private static var musicBelow: AVAudioPlayer? // home_music.py --deep: same length, played in step
    private static var bubbles: [AVAudioPlayer] = []
    private static var ready = false
    private static var enabled = true
    /// Where the piano plays: clear on the resting home, muffled on the other tabs, never in a dive.
    enum Place { case home, below, none }
    private static var place = Place.none
    private static var bubbling = false
    private static var bubbleRun = 0
    private static let atten = Driven(1)
    private static var depth: () -> Double = { surfaceDepth }

    static func start(depth: @escaping () -> Double) {
        self.depth = depth
        guard !ready else { return }
        try? AVAudioSession.sharedInstance().setCategory(.playback, options: .mixWithOthers)
        try? AVAudioSession.sharedInstance().setActive(true)
        func player(_ name: String, loop: Bool) -> AVAudioPlayer? {
            guard let url = Bundle.main.url(forResource: name, withExtension: "m4a"),
                  let p = try? AVAudioPlayer(contentsOf: url) else { return nil }
            p.numberOfLoops = loop ? -1 : 0
            p.volume = 0
            p.prepareToPlay()
            return p
        }
        surface = player("ocean-surface", loop: true)
        deep = player("ocean-deep", loop: true)
        music = player("home-music", loop: true)
        musicBelow = player("home-music-deep", loop: true)
        bubbles = (1...6).compactMap { player("bubble-\($0)", loop: false) }
        ready = true
        if enabled { playLoops() }
        // 12.5 times a second, blend the loops toward what depth and the ride call for.
        Task {
            while true {
                tick()
                try? await Task.sleep(for: .milliseconds(80))
            }
        }
    }

    private static func clamp01(_ v: Double) -> Double { min(1, max(0, v)) }

    // Surface presence: rises from the sky to the waterline, fades as you sink.
    private static func surfaceGain(_ d: Double) -> Double {
        if d <= surfaceDepth { return skyGain + (1 - skyGain) * clamp01(d / surfaceDepth) }
        return 1 - clamp01((d - surfaceDepth) / (0.42 - surfaceDepth))
    }

    // Underwater presence: silent above the surface, rising as you descend.
    private static func deepGain(_ d: Double) -> Double {
        d <= surfaceDepth ? 0 : clamp01((d - surfaceDepth) / (0.5 - surfaceDepth))
    }

    private static func lerp(_ p: AVAudioPlayer?, _ target: Double) {
        guard let p else { return }
        let cur = Double(p.volume)
        p.volume = Float(clamp01(cur + (target - cur) * 0.25))
    }

    private static func tick() {
        guard ready, enabled else { return }
        let d = depth()
        let a = atten.value
        lerp(surface, surfaceGain(d) * base * a)
        lerp(deep, deepGain(d) * deepVol * a)
        lerp(music, place == .home ? surfaceGain(d) * musicVol : 0)
        lerp(musicBelow, place == .below ? belowVol : 0)
    }

    private static func playLoops() {
        surface?.play()
        deep?.play()
        // The two takes of the piano start on the same instant, so crossfading them only muffles it.
        let at = (music?.deviceCurrentTime ?? 0) + 0.05
        music?.play(atTime: at)
        musicBelow?.play(atTime: at)
    }

    private static func pauseLoops() {
        surface?.pause()
        deep?.pause()
        music?.pause()
        musicBelow?.pause()
    }

    /// Master on/off, from the Settings toggle.
    static func setEnabled(_ on: Bool) {
        enabled = on
        guard ready else { return }
        if on {
            playLoops()
        } else {
            [surface, deep, music, musicBelow].forEach { $0?.volume = 0 }
            pauseLoops()
            bubbling = false
        }
    }

    /// The app went to the background or came back.
    static func setActive(_ active: Bool) {
        guard ready, enabled else { return }
        active ? playLoops() : pauseLoops()
    }

    static func setPlace(_ p: Place) { place = p }

    /// A ride begins: the ambience fades fast to near-silence, then intermittent
    /// bubbles carry the deep.
    static func beginRide() {
        atten.to(rideFloor, rideFadeMs, Easing.linear)
        guard enabled, !bubbling else { return }
        bubbling = true
        bubbleRun += 1
        let run = bubbleRun
        Task {
            while bubbling && run == bubbleRun {
                // A random variant at a random volume, 2.6 to 8.8 s apart: never rhythmic.
                try? await Task.sleep(for: .milliseconds(2600 + Double.random(in: 0..<6200)))
                guard bubbling, run == bubbleRun, ready, enabled, let p = bubbles.randomElement() else { continue }
                p.volume = Float(0.12 + Double.random(in: 0..<0.22))
                p.currentTime = 0
                p.play()
            }
        }
    }

    /// Back to rest (home, about, reveal): restore the ambience, stop the bubbles.
    static func endRide() {
        atten.to(1, 1400, Easing.linear)
        bubbling = false
    }
}
