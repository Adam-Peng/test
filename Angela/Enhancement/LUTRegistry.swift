import Foundation

struct LUTProfile: Equatable, Sendable {
    let id: String
    let filename: String
    let displayName: String
}

struct LUTRegistry: Equatable, Sendable {
    let profiles: [LUTProfile]

    var ids: [String] { profiles.map(\.id) }

    func resolve(_ id: String) -> LUTProfile {
        profiles.first(where: { $0.id == id })
            ?? profiles.first(where: { $0.id == "neutral_clean" })
            ?? profiles[0]
    }

    static let v1 = LUTRegistry(profiles: [
        LUTProfile(id: "neutral_clean", filename: "neutral_clean.cube", displayName: "Neutral Clean"),
        LUTProfile(id: "soft_film_daylight", filename: "soft_film_daylight.cube", displayName: "Soft Film Daylight"),
        LUTProfile(id: "warm_indoor", filename: "warm_indoor.cube", displayName: "Warm Indoor"),
        LUTProfile(id: "night_clean", filename: "night_clean.cube", displayName: "Night Clean"),
        LUTProfile(id: "landscape_vivid", filename: "landscape_vivid.cube", displayName: "Landscape Vivid")
    ])
}
