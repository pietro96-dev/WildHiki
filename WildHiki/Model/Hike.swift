import Foundation

nonisolated let videoExtensions: Set<String> = ["mp4", "mov", "m4v"]
nonisolated let imageExtensions: Set<String> = ["jpg", "jpeg", "png", "heic", "heif", "gif", "tiff", "webp"]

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
        canton.split(separator: "/")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }
    
    var topLevel: Int { Cotation.level(difficulty) }
    
    var weatherKind: Weather { Weather.guess(from: weather) }
    var weatherIcon: String { weatherKind.icon }
    
    static func safeFolderName(_ text: String) -> String {
        text.replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
    }
    
    static func suggestedFolder(date: Date, name: String) -> String {
        "\(date.fileDayText) - \(safeFolderName(name))"
    }
    
    var year: Int { Calendar.current.component(.year, from: date) }

    var isInFuture: Bool { Calendar.current.startOfDay(for: date) > Date() }

    mutating func pinPhotoFolder() {
        if photoFolder.isEmpty {
            photoFolder = Hike.suggestedFolder(date: date, name: name)
        }
    }
    
    mutating func toggleCover(_ fileName: String) {
        coverFile = (coverFile == fileName) ? "" : fileName
    }
    
    func matches(search text: String) -> Bool {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        
        let fields = [name, canton, companions, remark]
        if fields.contains(where: { $0.localizedStandardContains(query) }) { return true }
        
        return marmots && !isPlanned && Hike.isMarmotQuery(query)
    }

    static func isMarmotQuery(_ text: String) -> Bool {
        let q = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: .current)
        return q.count >= 4 && ("marmotte".hasPrefix(q) || q == "marmottes")
    }
}
