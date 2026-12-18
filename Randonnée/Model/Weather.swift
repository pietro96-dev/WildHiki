import Foundation

enum Weather {
    case storm, snow, rain, fog, partlyCloudy, cloudy, sun, unknown
    
    static let chips: [(icon: String, word: String)] = [
        ("sun.max.fill", "soleil"), ("cloud.sun.fill", "nuages"), ("cloud.fill", "nuageux"),
        ("cloud.rain.fill", "pluie"), ("cloud.bolt.rain.fill", "orages"),
        ("snowflake", "neige"), ("cloud.fog.fill", "brouillard")
    ]

    /// Devine le temps à partir du texte libre saisi dans la randonnée.
    static func guess(from text: String) -> Weather {
        let w = text.lowercased()
        if w.contains("orage") { return .storm }
        if w.contains("neige") { return .snow }
        if w.contains("pluie") { return .rain }
        if w.contains("brouillard") { return .fog }
        if w.contains("nuag") && w.contains("soleil") { return .partlyCloudy }
        if w.contains("nuag") { return .cloudy }
        if w.contains("soleil") { return .sun }
        return .unknown
    }

    var icon: String {
        switch self {
        case .storm: return "cloud.bolt.rain.fill"
        case .snow: return "cloud.snow.fill"
        case .rain: return "cloud.rain.fill"
        case .fog: return "cloud.fog.fill"
        case .partlyCloudy: return "cloud.sun.fill"
        case .cloudy: return "cloud.fill"
        case .sun: return "sun.max.fill"
        case .unknown: return "cloud.sun"
        }
    }
}
