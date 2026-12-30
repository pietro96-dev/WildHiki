import Testing
import Foundation
import CoreLocation
@testable import WildHiki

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
        #expect(r.error == "Fichier vide ou illisible")
    }

    @Test func fichierSansPointDonneUneErreur() {
        let r = load(gpx(""))
        #expect(r.error == "Aucun point de trace trouvé")
    }

    @Test func unSeulPointDonneUneErreur() {
        let r = load(gpx("<trkpt lat=\"46\" lon=\"7\"></trkpt>"))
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

    // MARK: Distance et repères

    @Test func laDistanceEstCalculeeEnKilometres() {
        let r = load(route(11))
        #expect(abs(r.totalKm - 1.111) < 0.02)
    }

    @Test func lesReperesSontTousLesKilometresSurUneCourteTrace() {
        let r = load(route(31))
        #expect(r.kmMarks.map(\.km) == [1, 2, 3])
    }

    @Test func unReperePresDeLArriveeEstOmis() {
        let r = load(route(28))
        #expect(r.kmMarks.map(\.km) == [1, 2])
    }

    @Test func lePasDesReperesGrandit() {
        let r = load(route(136))
        #expect(r.kmMarks.first?.km == 2)
        #expect(r.kmMarks.count == 7)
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

    @Test func sansHorodatageLaDureeEstAbsente() {
        let r = load(route(5))
        #expect(r.durationMinutes == nil)
        #expect(r.startDate == nil)
    }

    // MARK: Altitude

    @Test func sansAltitudeLeProfilEtLesDenivelesSontVides() {
        let r = load(route(20))
        #expect(r.profile.isEmpty)
        #expect(r.ascent == 0)
        #expect(r.descent == 0)
    }

    @Test func avecAssezDAltitudesLeProfilExiste() {
        let r = load(route(10, ele: { $0 < 9 ? Double($0) : nil }))
        #expect(!r.profile.isEmpty)
    }

    @Test func avecTropPeuDAltitudesLeProfilEstVide() {
        let r = load(route(10, ele: { $0 < 8 ? Double($0) : nil }))
        #expect(r.profile.isEmpty)
    }

    @Test func uneMonteRegulierePartageLeDenivele() {
        let r = load(route(50, ele: { 2.0 * Double($0) }))
        #expect(r.ascent > 90 && r.ascent < 100)
        #expect(r.descent == 0)
    }

    @Test func leProfilResteLimite() {
        let r = load(route(1200, ele: { _ in 1000 }))
        #expect(r.profile.count <= 800)
        #expect(abs((r.profile.last?.km ?? 0) - r.totalKm) < 0.001)
    }

    // MARK: Seuil de dénivelé

    @Test func lesPetitesVariationsSousLeSeuilSontIgnorees() {
        let (up, down) = GPXLoader.gainLoss([0, 2, 1, 2, 1])
        #expect(up == 0)
        #expect(down == 0)
    }

    @Test func gainLossCompteMonteeEtDescente() {
        let (up, down) = GPXLoader.gainLoss([0, 5, 10, 4])
        #expect(up == 10)
        #expect(down == 6)
    }

    @Test func gainLossSurListeVideDonneZero() {
        let (up, down) = GPXLoader.gainLoss([])
        #expect(up == 0)
        #expect(down == 0)
    }
}
