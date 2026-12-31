import Foundation

enum Weather {
    case storm, snow, rain, fog, partlyCloudy, cloudy, sun, unknown
    
    static let chips: [(icon: String, word: String)] = [
        ("sun.max.fill", "soleil"), ("cloud.sun.fill", "nuages"), ("cloud.fill", "nuageux"),
        ("cloud.rain.fill", "pluie"), ("cloud.bolt.rain.fill", "orages"),
        ("snowflake", "neige"), ("cloud.fog.fill", "brouillard")
    ]
    
    private static let negations = [" pas ", " sans ", " aucun", " plus de ", " ni "]
    private static let separators = CharacterSet(charactersIn: "/,;+()")
    
    private static func segments(of text: String) -> [String] {
        var t = text.lowercased()
            .folding(options: .diacriticInsensitive, locale: .current)
            .replacingOccurrences(of: "’", with: "'")
        for word in [" puis ", " et ", " mais ", " avec "] {
            t = t.replacingOccurrences(of: word, with: "/")
        }
        return t.components(separatedBy: separators)
            .map { " " + $0.trimmingCharacters(in: .whitespaces) }
    }
    
    private static func mentions(_ words: [String], in segments: [String]) -> Bool {
        segments.contains { segment in
            words.contains { word in
                guard let range = segment.range(of: word) else { return false }
                let before = String(segment[..<range.lowerBound])
                return !negations.contains { before.contains($0) }
            }
        }
    }
    
    static func guess(from text: String) -> Weather {
        let s = segments(of: text)
        if mentions(["orage"], in: s) { return .storm }
        if mentions(["neige", "flocon"], in: s) { return .snow }
        if mentions(["pluie", "averse", "bruine"], in: s) { return .rain }
        if mentions(["brouillard", "brume"], in: s) { return .fog }
        let cloud = mentions(["nuag", "couvert"], in: s)
        let sun = mentions(["soleil", "ensoleill", "eclaircie", "degage",
                            "sans nuage", "ciel clair", "beau temps"], in: s)
        if cloud && sun { return .partlyCloudy }
        if cloud { return .cloudy }
        if sun { return .sun }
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
        case .unknown: return "thermometer.medium"
        }
    }
}
