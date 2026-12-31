import Testing
import Foundation
import CoreLocation
@testable import WildHiki

// Ces tests vérifient des promesses visibles (distance, repères, durée, dénivelé),
// avec une marge confortable par rapport aux seuils internes de l'algorithme.
struct GPXLoaderTests {
    
    // MARK: Préparation
    
    private func load(data: Data) -> RouteData {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("test-\(UUID().uuidString).gpx")
        try? data.write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        return GPXLoader.load(from: url)
    }
    
    private func load(_ xml: String) -> RouteData {
        load(data: Data(xml.utf8))
    }
    
    private func gpx(_ body: String) -> String {
        """
        <?xml version="1.0" encoding="UTF-8"?>
        <gpx version="1.1" creator="test" xmlns="http://www.topografix.com/GPX/1/1">
        <trk><trkseg>\(body)</trkseg></trk>
        </gpx>
        """
    }
    
    /// Trace qui monte vers le nord de 0,001° (≈ 111 m) par point.
    private func route(_ count: Int,
                       ele: (Int) -> Double? = { _ in nil },
                       time: (Int) -> String? = { _ in nil }) -> String {
        var body = ""
        for i in 0..<count {
            let lat = String(format: "%.6f", 46.0 + Double(i) * 0.001)
            body += "<trkpt lat=\"\(lat)\" lon=\"7.000000\">"
            if let e = ele(i) { body += "<ele>\(e)</ele>" }
            if let t = time(i) { body += "<time>\(t)</time>" }
            body += "</trkpt>"
        }
        return gpx(body)
    }
    
    // MARK: Erreurs
    
    @Test func fichierVideDonneUneErreur() {
        let r = load("")
        #expect(r.error != nil)
        #expect(r.coords.isEmpty)
    }
    
    @Test func fichierIntrouvableDonneUneErreur() {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("absent-\(UUID().uuidString).gpx")
        let r = GPXLoader.load(from: url)
        #expect(r.error != nil)
        #expect(r.coords.isEmpty)
    }
    
    @Test func fichierSansPointDonneUneErreur() {
        let r = load(gpx(""))
        #expect(r.error != nil)
        #expect(r.coords.isEmpty)
    }
    
    @Test func unSeulPointDonneUneErreur() {
        let r = load(gpx("<trkpt lat=\"46\" lon=\"7\"></trkpt>"))
        #expect(r.error != nil)
    }
    
    @Test func lesPointsDInteretNeFormentPasUneTrace() {
        let r = load("""
        <gpx><wpt lat="46.0" lon="7.0"></wpt><wpt lat="46.1" lon="7.0"></wpt></gpx>
        """)
        #expect(r.error != nil)
    }
    
    // MARK: Lecture
    
    @Test func lesPointsDeRouteSontLus() {
        let r = load("""
        <gpx><rte>
        <rtept lat="46.0" lon="7.0"></rtept>
        <rtept lat="46.01" lon="7.0"></rtept>
        </rte></gpx>
        """)
        #expect(r.error == nil)
        #expect(r.coords.count == 2)
    }
    
    @Test func laVirguleDecimaleEstReconnue() {
        let r = load(gpx("""
        <trkpt lat="46,5" lon="7,25"></trkpt>
        <trkpt lat="46,51" lon="7,25"></trkpt>
        """))
        #expect(r.coords.first?.latitude == 46.5)
        #expect(r.coords.first?.longitude == 7.25)
    }
    
    @Test func leBOMEstIgnore() {
        var data = Data([0xEF, 0xBB, 0xBF])
        data.append(Data(route(5).utf8))
        let r = load(data: data)
        #expect(r.error == nil)
        #expect(r.coords.count == 5)
    }
    
    @Test func lesBalisesAvecEspaceDeNomsSontLues() {
        let r = load("""
        <gpx:gpx xmlns:gpx="http://www.topografix.com/GPX/1/1"><gpx:trk><gpx:trkseg>
        <gpx:trkpt lat="46.0" lon="7.0"></gpx:trkpt>
        <gpx:trkpt lat="46.01" lon="7.0"></gpx:trkpt>
        </gpx:trkseg></gpx:trk></gpx:gpx>
        """)
        #expect(r.coords.count == 2)
    }
    
    @Test func plusieursSegmentsSontMisBoutABout() {
        let r = load(gpx("""
        <trkpt lat="46.00" lon="7.0"></trkpt><trkpt lat="46.01" lon="7.0"></trkpt>
        </trkseg><trkseg>
        <trkpt lat="46.02" lon="7.0"></trkpt><trkpt lat="46.03" lon="7.0"></trkpt>
        """))
        #expect(r.error == nil)
        #expect(r.coords.count == 4)
    }
    
    @Test func unPointSansCoordonneesValidesEstIgnore() {
        let r = load(gpx("""
        <trkpt lat="abc" lon="7"></trkpt>
        <trkpt lat="46.00" lon="7"></trkpt>
        <trkpt lat="46.01" lon="7"></trkpt>
        """))
        #expect(r.error == nil)
        #expect(r.coords.count == 2)
    }
    
    @Test func quandLeFichierContientUneRouteEtUneTraceSeuleLaTraceEstUtilisee() {
        let r = load("""
        <gpx>
        <rte>
        <rtept lat="46.00" lon="7.0"></rtept>
        <rtept lat="46.01" lon="7.0"></rtept>
        <rtept lat="46.02" lon="7.0"></rtept>
        </rte>
        <trk><trkseg>
        <trkpt lat="46.00" lon="7.0"></trkpt>
        <trkpt lat="46.01" lon="7.0"></trkpt>
        <trkpt lat="46.02" lon="7.0"></trkpt>
        <trkpt lat="46.03" lon="7.0"></trkpt>
        </trkseg></trk>
        </gpx>
        """)
        #expect(r.error == nil)
        #expect(r.coords.count == 4)
        #expect(abs(r.totalKm - 3.34) < 0.1)
    }
    
    // MARK: Distance et repères
    
    @Test func laDistanceEstCalculeeEnKilometres() {
        let r = load(route(11))
        #expect(abs(r.totalKm - 1.111) < 0.02)
    }
    
    @Test func uneTraceImmobileNeDonneNiDistanceNiRepere() {
        let r = load(gpx("""
        <trkpt lat="46.0" lon="7.0"></trkpt>
        <trkpt lat="46.0" lon="7.0"></trkpt>
        """))
        #expect(r.error == nil)
        #expect(r.totalKm == 0)
        #expect(r.kmMarks.isEmpty)
    }
    
    @Test func lesReperesMarquentLesKilometresSurUneCourteTrace() {
        let r = load(route(26))
        #expect(r.kmMarks.map(\.km) == [1, 2])
    }
    
    @Test func unReperePresDeLArriveeEstOmis() {
        let r = load(route(28))
        #expect(r.kmMarks.map(\.km) == [1, 2])
    }
    
    @Test func lesReperesSontRegulierementEspacesEtAvantLArrivee() {
        let r = load(route(136))
        let kms = r.kmMarks.map(\.km)
        let gaps = Set(zip(kms, kms.dropFirst()).map { $1 - $0 })
        #expect(kms.count > 1)
        #expect(gaps.count == 1)
        #expect(r.kmMarks.allSatisfy { Double($0.km) < r.totalKm })
    }
    
    @Test func lesReperesNeSontJamaisTropNombreux() {
        for count in [31, 136, 300, 541, 1000] {
            let r = load(route(count))
            #expect(r.kmMarks.count <= 15)
        }
    }
    
    @Test func uneTracePlusLongueUtiliseUnPasPlusGrand() {
        let short = load(route(31))
        let long = load(route(300))
        #expect((long.kmMarks.first?.km ?? 0) > (short.kmMarks.first?.km ?? 0))
    }
    
    // MARK: Durée
    
    @Test func laDureeVautDernierMoinsPremierHorodatage() {
        let r = load(route(3, time: { i in
            ["2026-05-01T08:00:00Z", "2026-05-01T08:20:00Z", "2026-05-01T09:30:00Z"][i]
        }))
        #expect(r.durationMinutes == 90)
        #expect(r.startDate != nil)
    }
    
    @Test func lesSecondesFractionnairesSontLues() {
        let r = load(route(2, time: { i in
            i == 0 ? "2026-05-01T08:00:00.500Z" : "2026-05-01T08:10:00.500Z"
        }))
        #expect(r.durationMinutes == 10)
    }
    
    @Test func leDecalageHoraireEstPrisEnCompte() {
        let r = load(route(2, time: { i in
            i == 0 ? "2026-05-01T10:00:00+02:00" : "2026-05-01T08:30:00Z"
        }))
        #expect(r.durationMinutes == 30)
    }
    
    @Test func laDureeNEstJamaisNegative() {
        let r = load(route(2, time: { i in
            i == 0 ? "2026-05-01T09:00:00Z" : "2026-05-01T08:00:00Z"
        }))
        #expect((r.durationMinutes ?? 0) >= 0)
    }
    
    @Test func sansHorodatageLaDureeEstAbsente() {
        let r = load(route(5))
        #expect(r.durationMinutes == nil)
        #expect(r.startDate == nil)
    }
    
    // MARK: Altitude et profil
    
    @Test func sansAltitudeLeProfilEtLesDenivelesSontVides() {
        let r = load(route(20))
        #expect(r.profile.isEmpty)
        #expect(r.ascent == 0)
        #expect(r.descent == 0)
    }
    
    @Test func avecPresqueToutesLesAltitudesLeProfilExiste() {
        let r = load(route(50, ele: { $0 == 0 ? nil : 1000 + Double($0) }))
        #expect(!r.profile.isEmpty)
    }
    
    @Test func avecLaMoitieDesAltitudesLeProfilEstVide() {
        let r = load(route(10, ele: { $0 < 5 ? Double($0) : nil }))
        #expect(r.profile.isEmpty)
    }
    
    @Test func leProfilCommenceAZeroEtNeRecuLePas() {
        let r = load(route(100, ele: { _ in 1000 }))
        let kms = r.profile.map(\.km)
        #expect(kms.first == 0)
        #expect(zip(kms, kms.dropFirst()).allSatisfy { $0 <= $1 })
    }
    
    @Test func leProfilResteLimite() {
        let r = load(route(1200, ele: { _ in 1000 }))
        #expect(r.profile.count <= 800)
        #expect(abs((r.profile.last?.km ?? 0) - r.totalKm) < 0.001)
    }
    
    // MARK: Dénivelé
    
    @Test func uneMonteRegulierePartageLeDenivele() {
        let r = load(route(50, ele: { 2.0 * Double($0) }))
        #expect(abs(r.ascent - 98) < 10)
        #expect(r.descent == 0)
    }
    
    @Test func uneDescenteRegulierePartageLeDenivele() {
        let r = load(route(50, ele: { 98.0 - 2.0 * Double($0) }))
        #expect(abs(r.descent - 98) < 10)
        #expect(r.ascent == 0)
    }
    
    @Test func unBruitDAltitudeDUnMetreNeCreePasDeDenivele() {
        let r = load(route(100, ele: { 1000 + ($0 % 10 < 5 ? 0 : 1) }))
        #expect(r.ascent < 5)
        #expect(r.descent < 5)
    }
}
