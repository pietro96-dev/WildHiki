import Testing
import Foundation
@testable import WildHiki

@MainActor
struct DataFormatTests {
    
    private func decode(_ json: String) throws -> [Hike] {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try dec.decode([Hike].self, from: Data(json.utf8))
    }
    
    @Test func unFichierCompletDeLaVersion1_2_2SeLitEncore() throws {
        let json = """
        [{
          "id": "11111111-1111-1111-1111-111111111111",
          "date": "2026-05-01T08:00:00Z",
          "name": "Col du Sanetsch", "canton": "Valais",
          "start": "46.33, 7.29", "end": "46.34, 7.30",
          "difficulty": "T3", "distanceKm": 12.5, "ascent": 900.5, "descent": 880,
          "durationMinutes": 330, "weather": "Soleil", "companions": "avec Anne",
          "gpxFile": "trace.gpx", "photoFolder": "2026-05-01 - Col du Sanetsch",
          "topoSource": "https://example.org", "remark": "Belle sortie",
          "isPlanned": true, "coverFile": "p.jpg", "marmots": true
        }]
        """
        let h = try #require(decode(json).first)
        #expect(h.id == UUID(uuidString: "11111111-1111-1111-1111-111111111111"))
        #expect(h.date == ISO8601DateFormatter().date(from: "2026-05-01T08:00:00Z"))
        #expect(h.name == "Col du Sanetsch")
        #expect(h.canton == "Valais")
        #expect(h.start == "46.33, 7.29")
        #expect(h.end == "46.34, 7.30")
        #expect(h.difficulty == "T3")
        #expect(h.distanceKm == 12.5)
        #expect(h.ascent == 900.5)
        #expect(h.descent == 880)
        #expect(h.durationMinutes == 330)
        #expect(h.weather == "Soleil")
        #expect(h.companions == "avec Anne")
        #expect(h.gpxFile == "trace.gpx")
        #expect(h.photoFolder == "2026-05-01 - Col du Sanetsch")
        #expect(h.topoSource == "https://example.org")
        #expect(h.remark == "Belle sortie")
        #expect(h.isPlanned)
        #expect(h.coverFile == "p.jpg")
        #expect(h.marmots)
    }
    
    @Test func unFichierAncienAuxChampsManquantsSeLitAvecDesValeursParDefaut() throws {
        let h = try #require(decode(#"[{"name": "Ancienne"}]"#).first)
        #expect(h.name == "Ancienne")
        #expect(h.difficulty == "T2")
        #expect(h.companions == "seul")
        #expect(h.marmots == false)
        #expect(h.isPlanned == false)
    }
    
    @Test func lesNomsDesChampsEnregistresNeChangentPas() throws {
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        let data = try enc.encode(Hike())
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(Set(object.keys) == [
            "id", "date", "name", "canton", "start", "end", "difficulty", "distanceKm",
            "ascent", "descent", "durationMinutes", "weather", "companions", "gpxFile",
            "photoFolder", "topoSource", "remark", "isPlanned", "coverFile", "marmots"
        ])
    }
    
    @Test func toutChampEcritEstRelu() throws {
        var h = Hike()
        h.name = "N"; h.canton = "C"; h.start = "s"; h.end = "e"; h.difficulty = "T5"
        h.distanceKm = 1.5; h.ascent = 2.5; h.descent = 3.5; h.durationMinutes = 42
        h.weather = "w"; h.companions = "c"; h.gpxFile = "g.gpx"; h.photoFolder = "p"
        h.topoSource = "t"; h.remark = "r"; h.isPlanned = true; h.coverFile = "c.jpg"
        h.marmots = true
        h.date = Date(timeIntervalSince1970: 1_780_000_000)
        
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        let back = try dec.decode(Hike.self, from: enc.encode(h))
        
        #expect(back == h)
    }
}
