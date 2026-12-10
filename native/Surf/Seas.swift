import SwiftUI

// The seas you can live on. A sea recolours the whole dive scene, sky to seabed: the
// gradient at every depth, the light (sun or moon), the swells and their foam, the rays.
// Sunlit is everyone's. The four night seas come with Surf Deep and bring weather:
// plankton that glows, an aurora, petals drifting down, a storm. ("Earn the days, Deep
// adds the nights": the earned day seas come later, once earning them is built.)

struct SeaTheme: Equatable {
    enum Weather { case none, plankton, aurora, petals, storm }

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

    /// Deep's seas, in the order they're shown.
    static let night = [bioluminescent, aurora, midnightBloom, storm]
    static let all = [sunlit] + night

    static func with(_ id: String) -> SeaTheme { all.first { $0.id == id } ?? sunlit }

    /// The sea you live on: a night sea only while you have Deep.
    static func active(_ s: SurfState) -> SeaTheme {
        let t = with(s.activeThemeId)
        return t.deep && !s.isSupporter ? sunlit : t
    }
}
