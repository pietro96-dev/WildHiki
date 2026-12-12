import Foundation

let appLocale = Locale(identifier: Locale.preferredLanguages.first ?? "fr_CH")

let difficulties = ["T1", "T1/T2", "T2", "T2/T3", "T3", "T3/T4", "T4", "T4/T5", "T5", "T6"]
nonisolated let videoExtensions: Set<String> = ["mp4", "mov", "m4v"]
nonisolated let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "gif", "tiff", "webp"]

func durationString(_ minutes: Int) -> String {
    "\(minutes / 60) h \(String(format: "%02d", minutes % 60)) min"
}

struct Hike: Identifiable, Codable, Hashable {
    var id = UUID()
    var date = Date()
    var name = ""
    var canton = ""
    var start = ""
    var end = ""
    var difficulty = "T2"
    var distanceKm = 0.0
    var ascent = 0.0
    var descent = 0.0
    var durationMinutes = 0
    var weather = ""
    var companions = "seul"
    var gpxFile = ""
    var photoFolder = ""
    var topoSource = ""
    var remark = ""
    var isPlanned = false
    var coverFile = ""
    var marmots = false

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        date = try c.decodeIfPresent(Date.self, forKey: .date) ?? Date()
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        canton = try c.decodeIfPresent(String.self, forKey: .canton) ?? ""
        start = try c.decodeIfPresent(String.self, forKey: .start) ?? ""
        end = try c.decodeIfPresent(String.self, forKey: .end) ?? ""
        difficulty = try c.decodeIfPresent(String.self, forKey: .difficulty) ?? "T2"
        distanceKm = try c.decodeIfPresent(Double.self, forKey: .distanceKm) ?? 0
        ascent = try c.decodeIfPresent(Double.self, forKey: .ascent) ?? 0
        descent = try c.decodeIfPresent(Double.self, forKey: .descent) ?? 0
        durationMinutes = try c.decodeIfPresent(Int.self, forKey: .durationMinutes) ?? 0
        weather = try c.decodeIfPresent(String.self, forKey: .weather) ?? ""
        companions = try c.decodeIfPresent(String.self, forKey: .companions) ?? "seul"
        gpxFile = try c.decodeIfPresent(String.self, forKey: .gpxFile) ?? ""
        photoFolder = try c.decodeIfPresent(String.self, forKey: .photoFolder) ?? ""
        topoSource = try c.decodeIfPresent(String.self, forKey: .topoSource) ?? ""
        remark = try c.decodeIfPresent(String.self, forKey: .remark) ?? ""
        isPlanned = try c.decodeIfPresent(Bool.self, forKey: .isPlanned) ?? false
        coverFile = try c.decodeIfPresent(String.self, forKey: .coverFile) ?? ""
        marmots = try c.decodeIfPresent(Bool.self, forKey: .marmots) ?? false
    }

    var durationText: String { durationString(durationMinutes) }

    var cantons: [String] {
        canton.split(separator: "/").map { String($0).trimmingCharacters(in: .whitespaces) }
    }

    var topLevel: Int { Cotation.level(difficulty) }

    var weatherIcon: String {
        let w = weather.lowercased()
        if w.contains("orage") { return "cloud.bolt.rain.fill" }
        if w.contains("neige") { return "cloud.snow.fill" }
        if w.contains("pluie") { return "cloud.rain.fill" }
        if w.contains("brouillard") { return "cloud.fog.fill" }
        if w.contains("nuag") && w.contains("soleil") { return "cloud.sun.fill" }
        if w.contains("nuag") { return "cloud.fill" }
        if w.contains("soleil") { return "sun.max.fill" }
        return "cloud.sun"
    }

    static func suggestedFolder(date: Date, name: String) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return "\(f.string(from: date)) - \(name)"
    }
}

extension Hike {
    var distanceText: String {
        "\(distanceKm.formatted(.number.precision(.fractionLength(0...2)).locale(appLocale))) km"
    }
    var ascentText: String {
        "\(ascent.formatted(.number.precision(.fractionLength(0...1)).locale(appLocale))) m"
    }
    var descentText: String {
        "\(descent.formatted(.number.precision(.fractionLength(0...1)).locale(appLocale))) m"
    }
}

extension Date {
    var longText: String {
        let s = formatted(.dateTime.weekday(.wide).day().month(.wide).year().locale(appLocale))
        return s.prefix(1).uppercased() + s.dropFirst()
    }
    var shortText: String {
        formatted(.dateTime.day().month(.abbreviated).year().locale(appLocale))
    }
}
