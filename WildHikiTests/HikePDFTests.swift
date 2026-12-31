import Testing
import Foundation
import AppKit
import CoreLocation
import PDFKit
@testable import WildHiki

// Aucun test ne touche au réseau : les tuiles de la carte sont fabriquées ici.
@MainActor
struct HikePDFTests {
    
    private let track = [
        CLLocationCoordinate2D(latitude: 46.00, longitude: 7.00),
        CLLocationCoordinate2D(latitude: 46.01, longitude: 7.02)
    ]
    private let width = 1030
    private let height = 420
    
    // MARK: Aides
    
    private func solidImage(_ color: NSColor, as type: NSBitmapImageRep.FileType) -> Data {
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 256, pixelsHigh: 256,
            bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
            colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        color.setFill()
        NSRect(x: 0, y: 0, width: 256, height: 256).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: type, properties: [:])!
    }
    
    private func drawnMap() throws -> NSBitmapImageRep {
        let layout = try #require(HikePDF.mapLayout(coords: track, outW: width, outH: height))
        let tile = solidImage(.blue, as: .png)
        var tiles: [(Int, Int, Data)] = []
        for tx in layout.tileXs {
            for ty in layout.tileYs { tiles.append((tx, ty, tile)) }
        }
        let image = try #require(HikePDF.drawMap(tiles: tiles, coords: track, layout: layout,
                                                 outW: width, outH: height, color: .red))
        return try #require(image.representations.first as? NSBitmapImageRep)
    }
    
    private func count(in rep: NSBitmapImageRep, rows: Range<Int>, cols: Range<Int>,
                       where match: (UInt8, UInt8, UInt8) -> Bool) -> Int {
        guard let data = rep.bitmapData else { return 0 }
        var n = 0
        for y in rows {
            let row = data + y * rep.bytesPerRow
            for x in cols {
                let p = row + x * 4
                if match(p[0], p[1], p[2]) { n += 1 }
            }
        }
        return n
    }
    
    private func pageCount(of url: URL) -> Int {
        PDFDocument(url: url)?.pageCount ?? 0
    }
    
    private func pdfURL(_ sb: Sandbox) throws -> URL {
        try FileManager.default.createDirectory(at: sb.externalDir, withIntermediateDirectories: true)
        return sb.externalDir.appendingPathComponent("test.pdf")
    }
    
    // MARK: Carte
    
    @Test func laMiseEnPageDeLaCarteChoisitUnZoomEntre5Et17() throws {
        let layout = try #require(HikePDF.mapLayout(coords: track, outW: width, outH: height))
        #expect((5...17).contains(layout.zoom))
        #expect(HikePDF.mapLayout(coords: [track[0]], outW: width, outH: height) == nil)
    }
    
    @Test func laCarteEstDessineeAvecLesTuilesLeTraceEtLesPoints() throws {
        let rep = try drawnMap()
        #expect(rep.pixelsWide == width)
        #expect(rep.pixelsHigh == height)
        
        let all = (0..<height, 0..<width)
        let blue = count(in: rep, rows: all.0, cols: all.1) { r, g, b in r < 50 && g < 50 && b > 200 }
        let red = count(in: rep, rows: all.0, cols: all.1) { r, g, b in r > 200 && g < 60 && b < 60 }
        let green = count(in: rep, rows: all.0, cols: all.1) { r, g, b in r < 80 && g > 150 && b < 120 }
        
        #expect(blue > 0)
        #expect(red > 0)
        #expect(green > 0)
    }
    
    @Test func laMentionSwisstopoEstDessineeEnBasADroite() throws {
        let rep = try drawnMap()
        let light = count(in: rep, rows: (height - 30)..<height, cols: (width - 160)..<width) { r, _, _ in r > 150 }
        #expect(light > 0)
    }
    
    // MARK: Export
    
    @Test func unExportSansGPXNiPhotoNiRemarqueDonneUnePage() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let url = try pdfURL(sb)
        
        let outcome = await HikePDF.export(hike: makeHike("A"), store: store, to: url)
        
        #expect(outcome.error == nil)
        #expect(outcome.warnings.isEmpty)
        #expect(pageCount(of: url) == 1)
    }
    
    @Test func uneRemarqueLongueAjouteUnePage() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let url = try pdfURL(sb)
        var h = makeHike("A")
        h.remark = String(repeating: "Une longue remarque. ", count: 40)
        
        let outcome = await HikePDF.export(hike: h, store: store, to: url)
        
        #expect(outcome.error == nil)
        #expect(pageCount(of: url) == 2)
    }
    
    @Test func uneRandonneeAvecUnePhotoAjouteUnePagePhotos() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let url = try pdfURL(sb)
        var h = makeHike("A")
        h.photoFolder = "A"
        let photo = store.folder(for: h).appendingPathComponent("photo.jpg")
        try FileManager.default.createDirectory(at: photo.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try solidImage(.green, as: .jpeg).write(to: photo)
        
        let outcome = await HikePDF.export(hike: h, store: store, to: url, photos: [photo])
        
        #expect(outcome.error == nil)
        #expect(outcome.warnings.isEmpty)
        #expect(pageCount(of: url) == 2)
    }
    
    @Test func uneImageIllisibleEstSignaleeEtLePDFEstCree() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let url = try pdfURL(sb)
        var h = makeHike("A")
        h.photoFolder = "A"
        let fake = store.folder(for: h).appendingPathComponent("faux.jpg")
        try sb.write("ceci n'est pas une image", to: fake)
        
        let outcome = await HikePDF.export(hike: h, store: store, to: url, photos: [fake])
        
        #expect(outcome.error == nil)
        #expect(outcome.warnings.count == 1)
        #expect(pageCount(of: url) == 1)
    }
    
    @Test func unGPXIllisibleEstSignaleEtLePDFEstCree() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let url = try pdfURL(sb)
        var h = makeHike("A")
        h.gpxFile = "trace.gpx"
        try sb.write("ceci n'est pas un GPX", to: sb.gpxDir.appendingPathComponent("trace.gpx"))
        
        let outcome = await HikePDF.export(hike: h, store: store, to: url)
        
        #expect(outcome.error == nil)
        #expect(!outcome.warnings.isEmpty)
        #expect(pageCount(of: url) == 1)
    }
    
    @Test func unEmplacementImpossibleDonneUneErreur() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let url = sb.externalDir.appendingPathComponent("inexistant/test.pdf")
        
        let outcome = await HikePDF.export(hike: makeHike("A"), store: store, to: url)
        
        #expect(outcome.error != nil)
    }
}
