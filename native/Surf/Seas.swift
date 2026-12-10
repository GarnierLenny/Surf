import SwiftUI

// The seas you can live on. A sea recolours the whole dive scene, sky to seabed: the
// gradient at every depth, the light (sun or moon), the swells and their foam, the rays.
// "Earn the days, Deep adds the nights": Sunlit is everyone's; five still seas are earned
// by riding (days at sea, waves, waves at night: facts Surf can see, never bought, never
// from what you answer); the four night seas come with Surf Deep and bring weather.

struct SeaTheme: Equatable {
    enum Weather { case none, plankton, aurora, petals, storm }

    /// How a free sea is earned.
    enum Earn {
        case days(Int), waves(Int), lateWaves(Int) // late: ridden between 9 pm and 5 am

        var need: Int { switch self { case .days(let n), .waves(let n), .lateWaves(let n): n } }

        func have(_ s: SurfState) -> Int {
            switch self {
            case .days: return Reef.collect(s).days
            case .waves: return s.entries.count
            case .lateWaves:
                return s.entries.filter {
                    let h = Calendar.current.component(.hour, from: Date(timeIntervalSince1970: $0.timestamp / 1000))
                    return h >= 21 || h < 5
                }.count
            }
        }

        var label: String {
            switch self {
            case .days(let n): "\(n) days at sea"
            case .waves(let n): "\(n) waves"
            case .lateWaves(let n): "\(n) waves after 9 pm"
            }
        }
    }

    let id: String
    let name: String
    let deep: Bool
    /// The depth gradient's top and bottom colours at depths 0, 0.2, 0.4, 0.62, 1.
    let gradTop: [UInt32], gradBottom: [UInt32]
    let night: Bool // stars and a moon, no birds
    let light: UInt32? // the sun or the moon; nil under a storm's clouds
    let clouds: Double // how much of the day's clouds show
    let cloudTint: UInt32
    let swellBack: (UInt32, Double), swellMid: (UInt32, Double)
    let swellFront: [UInt32] // surface, middle, deep
    let foamSoft: (UInt32, Double), foamBright: (UInt32, Double)
    let ray: UInt32, rayOp: Double
    let chop: Double // how rough the surface is
    let accent: UInt32 // buttons and highlights shown over this sea
    let weather: Weather
    var earn: Earn? = nil // a free sea you earn by riding

    static func == (a: SeaTheme, b: SeaTheme) -> Bool { a.id == b.id }

    static let sunlit = SeaTheme(
        id: "night-sea", name: "Sunlit", deep: false,
        gradTop: [0x57a6db, 0x6db4dd, 0x2c86a0, 0x0a3648, 0x040d16],
        gradBottom: [0xdcebf0, 0xd6eaf2, 0x0e3a4e, 0x051520, 0x02080e],
        night: false, light: 0xfff2c0, clouds: 1, cloudTint: 0xffffff,
        swellBack: (0x7fe0ee, 0.35), swellMid: (0x2f8fa8, 0.9), swellFront: [0x2f8fa8, 0x14526b, 0x072435],
        foamSoft: (0xbfe8f2, 0.35), foamBright: (0xffffff, 0.85),
        ray: 0xd4f0ff, rayOp: 1, chop: 1, accent: 0x5ad1e6, weather: .none)

    static let bioluminescent = SeaTheme(
        id: "bioluminescent", name: "Bioluminescent", deep: true,
        gradTop: [0x07142a, 0x0b1d36, 0x0a2a40, 0x061a28, 0x02080f],
        gradBottom: [0x14304a, 0x1a3a55, 0x082236, 0x04101c, 0x010508],
        night: true, light: 0xe8f4ff, clouds: 0.2, cloudTint: 0x9fb8cc,
        swellBack: (0x8ffce0, 0.18), swellMid: (0x0e3a52, 0.92), swellFront: [0x0e3a52, 0x082436, 0x02080f],
        foamSoft: (0x8ffce0, 0.4), foamBright: (0xc9fff1, 0.9),
        ray: 0x8ffce0, rayOp: 0.45, chop: 1, accent: 0x8ffce0, weather: .plankton)

    static let aurora = SeaTheme(
        id: "aurora", name: "Aurora", deep: true,
        gradTop: [0x06122a, 0x0b1e3a, 0x12304a, 0x0a1e2e, 0x03080f],
        gradBottom: [0x163a4e, 0x1f4a5c, 0x0c2638, 0x061420, 0x02060c],
        night: true, light: 0xf0f6ff, clouds: 0.12, cloudTint: 0x9fc0c8,
        swellBack: (0x7cf5b4, 0.2), swellMid: (0x1d4f5f, 0.92), swellFront: [0x1d4f5f, 0x0f3040, 0x04101a],
        foamSoft: (0xb8ffd9, 0.32), foamBright: (0xe9fff4, 0.85),
        ray: 0x9cf7c8, rayOp: 0.5, chop: 1, accent: 0x7cf5b4, weather: .aurora)

    static let midnightBloom = SeaTheme(
        id: "midnight-bloom", name: "Midnight Bloom", deep: true,
        gradTop: [0x120f33, 0x1d1845, 0x2a2460, 0x141a3a, 0x06081a],
        gradBottom: [0x3a2f6e, 0x4a3a7e, 0x1a1a48, 0x0a1226, 0x04060f],
        night: true, light: 0xf6eaff, clouds: 0.18, cloudTint: 0xb8a8d8,
        swellBack: (0xb98af0, 0.25), swellMid: (0x3a3280, 0.9), swellFront: [0x3a3280, 0x1f1d52, 0x0a0c24],
        foamSoft: (0xd9b8ff, 0.35), foamBright: (0xf3e6ff, 0.9),
        ray: 0xd9b8ff, rayOp: 0.5, chop: 1, accent: 0xc9a2ff, weather: .petals)

    static let storm = SeaTheme(
        id: "storm", name: "Storm", deep: true,
        gradTop: [0x2a3540, 0x34424e, 0x2f4250, 0x182430, 0x080d12],
        gradBottom: [0x55636e, 0x5f6e78, 0x1c2a34, 0x0c141a, 0x05080b],
        night: false, light: nil, clouds: 1, cloudTint: 0x7d8b96,
        swellBack: (0x9fb4c2, 0.3), swellMid: (0x3a4c58, 0.92), swellFront: [0x3a4c58, 0x1e2c36, 0x0a1218],
        foamSoft: (0xcfd9e0, 0.35), foamBright: (0xf0f4f6, 0.85),
        ray: 0xb8c8d2, rayOp: 0.3, chop: 1.5, accent: 0xb8d4e3, weather: .storm)

    // MARK: Earned, free forever, still

    static let dawn = SeaTheme(
        id: "dawn", name: "Dawn", deep: false,
        gradTop: [0x3a2f5e, 0x7a3f63, 0x2c6a86, 0x0a3648, 0x040d16],
        gradBottom: [0xff9e6b, 0xffc08a, 0x0e3a4e, 0x051520, 0x02080e],
        night: false, light: 0xffd9a0, clouds: 0.8, cloudTint: 0xffd2c0,
        swellBack: (0xffb38a, 0.3), swellMid: (0x4a6a8a, 0.9), swellFront: [0x4a6a8a, 0x2a3f5e, 0x0a1a2a],
        foamSoft: (0xffd9a0, 0.35), foamBright: (0xfff4e6, 0.85),
        ray: 0xffd9a0, rayOp: 0.8, chop: 1, accent: 0xffb38a, weather: .none, earn: .days(7))

    static let lagoon = SeaTheme(
        id: "lagoon", name: "Lagoon", deep: false,
        gradTop: [0x4fb6e8, 0x62c4ec, 0x22b4bf, 0x0c5a66, 0x04161c],
        gradBottom: [0xd8f4ff, 0xe0f8ff, 0x1a8f99, 0x073038, 0x020c10],
        night: false, light: 0xfff6d8, clouds: 1, cloudTint: 0xffffff,
        swellBack: (0x9ff7ec, 0.4), swellMid: (0x3fd6cf, 0.9), swellFront: [0x3fd6cf, 0x1a9aa5, 0x0a4a55],
        foamSoft: (0xe0fffb, 0.4), foamBright: (0xffffff, 0.9),
        ray: 0xe0fffb, rayOp: 1, chop: 0.8, accent: 0x5fe6dc, weather: .none, earn: .days(60))

    static let goldenHour = SeaTheme(
        id: "golden-hour", name: "Golden hour", deep: false,
        gradTop: [0x6a6fae, 0xc98a5a, 0x8a6a3a, 0x2a2414, 0x0a0806],
        gradBottom: [0xffc070, 0xffd890, 0x5a4a2a, 0x1a1408, 0x050402],
        night: false, light: 0xffcf70, clouds: 0.9, cloudTint: 0xffe0b0,
        swellBack: (0xffd890, 0.35), swellMid: (0xb07a3a, 0.9), swellFront: [0xb07a3a, 0x6a4a22, 0x24180a],
        foamSoft: (0xffe6b0, 0.4), foamBright: (0xfff6e0, 0.9),
        ray: 0xffe0a0, rayOp: 1, chop: 1, accent: 0xffc870, weather: .none, earn: .waves(250))

    static let moonlit = SeaTheme(
        id: "moonlit", name: "Moonlit", deep: false,
        gradTop: [0x0e1a2e, 0x16263e, 0x2a4a6a, 0x101e30, 0x04080e],
        gradBottom: [0x2a3f5e, 0x34506e, 0x183048, 0x08121e, 0x02050a],
        night: true, light: 0xf2f6ff, clouds: 0.25, cloudTint: 0xa8b8cc,
        swellBack: (0xcfe0f5, 0.2), swellMid: (0x2a4a6a, 0.92), swellFront: [0x2a4a6a, 0x16283c, 0x060c16],
        foamSoft: (0xcfe0f5, 0.3), foamBright: (0xf2f6ff, 0.85),
        ray: 0xcfe0f5, rayOp: 0.5, chop: 0.8, accent: 0xcfe0f5, weather: .none, earn: .lateWaves(50))

    static let kelpForest = SeaTheme(
        id: "kelp-forest", name: "Kelp forest", deep: false,
        gradTop: [0x5aa9b8, 0x6ab8c0, 0x3f8a6a, 0x123a2a, 0x040e0a],
        gradBottom: [0xcfe8dc, 0xd6eee2, 0x1e5a40, 0x081e14, 0x020805],
        night: false, light: 0xfff2c0, clouds: 0.8, cloudTint: 0xffffff,
        swellBack: (0xa8e6c8, 0.35), swellMid: (0x3f8a6a, 0.9), swellFront: [0x3f8a6a, 0x1e5a40, 0x082416],
        foamSoft: (0xe6f8ec, 0.35), foamBright: (0xffffff, 0.85),
        ray: 0xe6f8ec, rayOp: 0.9, chop: 1, accent: 0x7fd9a8, weather: .none, earn: .days(150))

    /// The free seas you earn, then Deep's, in the order they're shown.
    static let earned = [dawn, lagoon, goldenHour, moonlit, kelpForest]
    static let night = [bioluminescent, aurora, midnightBloom, storm]
    static let all = [sunlit] + earned + night

    static func with(_ id: String) -> SeaTheme { all.first { $0.id == id } ?? sunlit }

    /// Whether this sea is yours to live on: earned ones once earned, night ones with Deep.
    func unlocked(_ s: SurfState) -> Bool {
        if deep { return s.isSupporter }
        if let earn { return earn.have(s) >= earn.need }
        return true
    }

    /// The sea you live on: the one you picked while it's yours, else Sunlit (the pick is kept).
    static func active(_ s: SurfState) -> SeaTheme {
        let t = with(s.activeThemeId)
        return t.unlocked(s) ? t : sunlit
    }
}
