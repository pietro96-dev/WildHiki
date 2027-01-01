import SwiftUI
import AppKit
import ImageIO
import CoreLocation

struct PDFExportOutcome {
    var error: String?
    var warnings: [String] = []
}

@MainActor
enum HikePDF {
    private static let pageW: CGFloat = 595
    private static let pageH: CGFloat = 842
    
    static func export(hike: Hike, store: HikeStore, to url: URL, photos selected: [URL]? = nil) async -> PDFExportOutcome {
        var warnings: [String] = []
        var route = RouteData()
        if let gpx = store.gpxURL(for: hike) {
            route = await Task.detached(priority: .userInitiated) {
                GPXLoader.load(from: gpx)
            }.value
            if route.error != nil {
                warnings.append("Le fichier GPX n'a pas pu être lu : le PDF n'a ni carte ni profil d'altitude.")
            }
        }
        let (map, missingTiles) = await mapImage(coords: route.coords, outW: 1030, outH: 420,
                                                 color: Cotation.nsColor(forLevel: hike.topLevel))
        if route.error == nil && route.coords.count > 1 {
            if map == nil {
                warnings.append("La carte n'a pas pu être téléchargée (connexion à swisstopo nécessaire) : elle est absente du PDF.")
            } else if missingTiles > 0 {
                warnings.append("\(missingTiles) morceau(x) de la carte n'ont pas pu être téléchargés : des zones grises apparaissent.")
            }
        }
        
        let files = store.mediaFiles(for: hike, sort: .name)
        let (picked, total) = pickPhotos(files, cover: hike.coverFile)
        let requested = selected ?? picked
        let photos = requested.compactMap { thumbnail($0) }
        if photos.count < requested.count {
            warnings.append("\(requested.count - photos.count) photo(s) n'ont pas pu être lues : elles sont absentes du PDF.")
        }
        
        var box = CGRect(x: 0, y: 0, width: pageW, height: pageH)
        guard let ctx = CGContext(url as CFURL, mediaBox: &box, nil) else {
            return PDFExportOutcome(error: "impossible de créer le fichier à cet emplacement.")
        }
        
        func add<V: View>(_ view: V) {
            let r = ImageRenderer(content: view)
            r.proposedSize = ProposedViewSize(width: pageW, height: pageH)
            ctx.beginPDFPage(nil)
            r.render { _, draw in draw(ctx) }
            ctx.endPDFPage()
        }
        
        add(PDFFirstPage(hike: hike, map: map, profile: route.profile))
        if !hike.remarkFitsOnFirstPage {
            add(PDFRemarkPage(hike: hike))
        }
        if !photos.isEmpty {
            add(PDFPhotosPage(hike: hike, photos: photos, total: total))
        }
        ctx.closePDF()
        return PDFExportOutcome(error: nil, warnings: warnings)
    }
    
    static func photoCandidates(for hike: Hike, store: HikeStore) -> [URL] {
        store.mediaFiles(for: hike, sort: .name)
            .filter { imageExtensions.contains($0.pathExtension.lowercased()) }
    }
    
    static func defaultPhotos(from images: [URL], cover: String) -> [URL] {
        pickPhotos(images, cover: cover).0
    }
    
    // MARK: Photos
    
    private static func pickPhotos(_ files: [URL], cover: String, max n: Int = 6) -> ([URL], Int) {
        var imgs = files.filter { imageExtensions.contains($0.pathExtension.lowercased()) }
        let total = imgs.count
        if let i = imgs.firstIndex(where: { $0.lastPathComponent == cover }) {
            imgs.insert(imgs.remove(at: i), at: 0)
        }
        guard imgs.count > n else { return (imgs, total) }
        
        var picked: [URL] = []
        if let first = imgs.first, first.lastPathComponent == cover { picked.append(first) }
        let step = Double(imgs.count) / Double(n)
        var i = 0.0
        while picked.count < n, Int(i) < imgs.count {
            let u = imgs[Int(i)]
            if !picked.contains(u) { picked.append(u) }
            i += step
        }
        return (picked, total)
    }
    
    private static func thumbnail(_ url: URL, maxPixel: Int = 800) -> NSImage? {
        guard let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }
    
    // MARK: Carte swisstopo
    
    private static func mercator(_ c: CLLocationCoordinate2D, zoom: Int) -> (x: Double, y: Double) {
        let n = 256.0 * pow(2.0, Double(zoom))
        let lat = c.latitude * .pi / 180
        let x = (c.longitude + 180) / 360 * n
        let y = (1 - log(tan(lat) + 1 / cos(lat)) / .pi) / 2 * n
        return (x, y)
    }
    
    nonisolated private static func fetchTile(z: Int, x: Int, y: Int) async -> Data? {
        let s = "https://wmts.geo.admin.ch/1.0.0/ch.swisstopo.pixelkarte-farbe/default/current/3857/\(z)/\(x)/\(y).jpeg"
        guard let url = URL(string: s) else { return nil }
        let request = URLRequest(url: url, timeoutInterval: 15)
        guard let (data, resp) = try? await URLSession.shared.data(for: request),
              (resp as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }
    
    struct MapLayout {
        let zoom: Int
        let originX: Double
        let originY: Double
        let tileXs: ClosedRange<Int>
        let tileYs: ClosedRange<Int>
    }
    
    static func mapLayout(coords: [CLLocationCoordinate2D], outW: Int, outH: Int) -> MapLayout? {
        guard coords.count > 1 else { return nil }
        let norm = coords.map { mercator($0, zoom: 0) }
        guard let minX = norm.map(\.x).min(), let maxX = norm.map(\.x).max(),
              let minY = norm.map(\.y).min(), let maxY = norm.map(\.y).max() else { return nil }
        
        var z = 17
        while z > 5 {
            let s = pow(2.0, Double(z))
            if (maxX - minX) * s * 1.15 <= Double(outW), (maxY - minY) * s * 1.15 <= Double(outH) { break }
            z -= 1
        }
        let scale = pow(2.0, Double(z))
        let originX = (minX + maxX) / 2 * scale - Double(outW) / 2
        let originY = (minY + maxY) / 2 * scale - Double(outH) / 2
        let maxTile = Int(scale) - 1
        
        let x0 = max(0, Int(floor(originX / 256)))
        let x1 = min(maxTile, Int(floor((originX + Double(outW)) / 256)))
        let y0 = max(0, Int(floor(originY / 256)))
        let y1 = min(maxTile, Int(floor((originY + Double(outH)) / 256)))
        guard x0 <= x1, y0 <= y1 else { return nil }
        return MapLayout(zoom: z, originX: originX, originY: originY,
                         tileXs: x0...x1, tileYs: y0...y1)
    }
    
    private static func mapImage(coords: [CLLocationCoordinate2D], outW: Int, outH: Int,
                                 color: NSColor) async -> (NSImage?, Int) {
        guard let layout = mapLayout(coords: coords, outW: outW, outH: outH) else { return (nil, 0) }
        let zoom = layout.zoom
        
        var datas: [(Int, Int, Data)] = []
        var missing = 0
        await withTaskGroup(of: (Int, Int, Data?).self) { group in
            for tx in layout.tileXs {
                for ty in layout.tileYs {
                    group.addTask { (tx, ty, await HikePDF.fetchTile(z: zoom, x: tx, y: ty)) }
                }
            }
            for await (tx, ty, d) in group {
                if let d { datas.append((tx, ty, d)) } else { missing += 1 }
            }
        }
        guard !datas.isEmpty else { return (nil, missing) }
        guard let image = drawMap(tiles: datas, coords: coords, layout: layout,
                                  outW: outW, outH: outH, color: color) else { return (nil, 0) }
        return (image, missing)
    }
    
    static func drawMap(tiles: [(Int, Int, Data)], coords: [CLLocationCoordinate2D], layout: MapLayout,
                        outW: Int, outH: Int, color: NSColor) -> NSImage? {
        guard coords.count > 1,
              let rep = NSBitmapImageRep(
                bitmapDataPlanes: nil, pixelsWide: outW, pixelsHigh: outH,
                bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
              let gctx = NSGraphicsContext(bitmapImageRep: rep) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = gctx
        defer { NSGraphicsContext.restoreGraphicsState() }
        
        let zoom = layout.zoom
        let originX = layout.originX
        let originY = layout.originY
        let H = Double(outH)
        NSColor(white: 0.88, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: CGFloat(outW), height: CGFloat(outH)).fill()
        
        for (tx, ty, d) in tiles {
            guard let img = NSImage(data: d) else { continue }
            let rx = Double(tx * 256) - originX
            let ry = H - (Double((ty + 1) * 256) - originY)
            img.draw(in: NSRect(x: rx, y: ry, width: 256, height: 256))
        }
        
        func point(_ c: CLLocationCoordinate2D) -> NSPoint {
            let m = mercator(c, zoom: zoom)
            return NSPoint(x: m.x - originX, y: H - (m.y - originY))
        }
        
        let path = NSBezierPath()
        path.move(to: point(coords[0]))
        let step = max(1, coords.count / 2000)
        for i in stride(from: step, to: coords.count, by: step) {
            path.line(to: point(coords[i]))
        }
        path.line(to: point(coords[coords.count - 1]))
        path.lineJoinStyle = .round
        path.lineCapStyle = .round
        NSColor.white.setStroke()
        path.lineWidth = 8
        path.stroke()
        color.setStroke()
        path.lineWidth = 4.5
        path.stroke()
        
        func dot(_ p: NSPoint, _ color: NSColor) {
            let r: CGFloat = 10
            NSColor.white.setFill()
            NSBezierPath(ovalIn: NSRect(x: p.x - r - 2.5, y: p.y - r - 2.5,
                                        width: 2 * r + 5, height: 2 * r + 5)).fill()
            color.setFill()
            NSBezierPath(ovalIn: NSRect(x: p.x - r, y: p.y - r, width: 2 * r, height: 2 * r)).fill()
        }
        let first = coords[0], last = coords[coords.count - 1]
        let gap = CLLocation(latitude: first.latitude, longitude: first.longitude)
            .distance(from: CLLocation(latitude: last.latitude, longitude: last.longitude))
        if gap >= 100 { dot(point(last), NSColor(white: 0.15, alpha: 1)) }
        dot(point(first), NSColor(red: 0.15, green: 0.7, blue: 0.3, alpha: 1))
        
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 12), .foregroundColor: NSColor.darkGray
        ]
        let text = "© swisstopo" as NSString
        let size = text.size(withAttributes: attrs)
        NSColor.white.withAlphaComponent(0.8).setFill()
        NSRect(x: CGFloat(outW) - size.width - 14, y: 6, width: size.width + 8, height: size.height + 2).fill()
        text.draw(at: NSPoint(x: CGFloat(outW) - size.width - 10, y: 7), withAttributes: attrs)
        
        let image = NSImage(size: NSSize(width: outW, height: outH))
        image.addRepresentation(rep)
        return image
    }
}

// MARK: - Pages

private struct PDFFirstPage: View {
    let hike: Hike
    let map: NSImage?
    let profile: [ProfilePoint]
    
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                Text(hike.name)
                    .font(.system(size: 24, weight: .bold))
                    .fixedSize(horizontal: false, vertical: true)
                Text([hike.date.longText, hike.canton].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            
            HStack(spacing: 8) {
                Text(hike.difficulty)
                    .font(.system(size: 12, weight: .bold))
                    .padding(.horizontal, 10).padding(.vertical, 3)
                    .background(Cotation.color(for: hike.difficulty), in: Capsule())
                    .foregroundStyle(Cotation.textColor(for: hike.difficulty))
                Text("Échelle CAS")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                if hike.isPlanned {
                    Text("Prévue")
                        .font(.system(size: 10, weight: .bold))
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Color.blue.opacity(0.15), in: Capsule())
                        .foregroundStyle(.blue)
                }
            }
            
            HStack(spacing: 8) {
                PDFStat(icon: "point.topleft.down.to.point.bottomright.curvepath",
                        label: "Distance", value: hike.distanceText, color: .blue)
                PDFStat(icon: "clock", label: "Durée", value: hike.durationText, color: .gray)
                PDFStat(icon: "arrow.up.right", label: "Dénivelé +", value: hike.ascentText)
                PDFStat(icon: "arrow.down.right", label: "Dénivelé −", value: hike.descentText,
                        color: .orange)
            }
            
            VStack(alignment: .leading, spacing: 5) {
                PDFRow(icon: hike.weatherIcon, color: hike.weatherColor,
                       label: "Météo", value: hike.weather)
                PDFRow(icon: "person.2", color: .indigo, label: "Avec", value: hike.companions)
                if !hike.isPlanned {
                    PDFRow(icon: hike.marmots ? "pawprint.fill" : "pawprint",
                           color: hike.marmots ? .brown : .gray,
                           label: "Marmottes", value: hike.marmots ? "Observées" : "Non vues")
                }
                if !(hike.start.isEmpty && hike.end.isEmpty) {
                    if hike.start == hike.end {
                        PDFRow(icon: "mappin.and.ellipse", color: HoverTheme.color,
                               label: "Départ et arrivée", value: coordinateDisplayText(hike.start))
                    } else {
                        PDFRow(icon: "figure.walk.departure", color: HoverTheme.color,
                               label: "Départ", value: coordinateDisplayText(hike.start))
                        PDFRow(icon: "figure.walk.arrival", color: HoverTheme.color,
                               label: "Arrivée", value: coordinateDisplayText(hike.end))
                    }
                }
                if !hike.topoSource.isEmpty {
                    PDFRow(icon: "link", color: .blue, label: "Topo",
                           value: hike.topoSource, small: true)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.gray.opacity(0.25)))
            
            if let map {
                Image(nsImage: map)
                    .resizable()
                    .frame(width: 515, height: 210)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
            }
            
            if profile.count > 1 {
                PDFProfile(points: profile)
            }
            
            if !hike.remark.isEmpty {
                if hike.remarkFitsOnFirstPage {
                    PDFRemarkBox(text: hike.remark)
                } else {
                    Text("La remarque complète est sur la page suivante.")
                        .font(.system(size: 10))
                        .italic()
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 40)
        .padding(.vertical, 30)
        .frame(width: 595, height: 842, alignment: .topLeading)
        .overlay(alignment: .bottomLeading) {
            Text("WildHiki · exporté le \(Date().shortText)")
                .font(.system(size: 8))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 40)
                .padding(.bottom, 14)
        }
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

private struct PDFStat: View {
    let icon: String
    let label: String
    let value: String
    var color: Color = HoverTheme.color
    
    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 26, height: 26)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 7))
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.system(size: 8)).foregroundStyle(.secondary)
                Text(value)
                    .font(.system(size: 12.5, weight: .bold))
                    .lineLimit(1).minimumScaleFactor(0.7)
            }
            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(maxWidth: .infinity)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.gray.opacity(0.25)))
    }
}

private struct PDFRow: View {
    let icon: String
    let color: Color
    let label: String
    let value: String
    var small = false
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 18, height: 18)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
            Text(label)
                .foregroundStyle(.secondary)
                .frame(width: 95, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .font(.system(size: small ? 8 : 11))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.system(size: 11))
    }
}

private struct PDFProfile: View {
    let points: [ProfilePoint]
    private let w: CGFloat = 495
    private let h: CGFloat = 80
    
    private func yPos(_ ele: Double, lo: Double, span: Double) -> CGFloat {
        h - CGFloat((ele - lo) / span) * h * 0.9 - h * 0.05
    }
    
    private func pt(_ p: ProfilePoint, lo: Double, span: Double, maxKm: Double) -> CGPoint {
        CGPoint(x: CGFloat(p.km / maxKm) * w, y: yPos(p.ele, lo: lo, span: span))
    }
    
    private func ticks(lo: Double, hi: Double) -> [Double] {
        let span = hi - lo
        let step = [50.0, 100, 200, 250, 500, 1000, 2000].first { span / $0 <= 4 } ?? 2000
        var t = (lo / step).rounded(.up) * step
        var out: [Double] = []
        while t <= hi {
            out.append(t)
            t += step
        }
        return out
    }
    
    var body: some View {
        let eles = points.map(\.ele)
        let lo = eles.min() ?? 0
        let hi = eles.max() ?? 1
        let span = max(hi - lo, 1)
        let maxKm = max(points.last?.km ?? 1, 0.1)
        let coords = points.map { pt($0, lo: lo, span: span, maxKm: maxKm) }
        let kmText = numberText(maxKm, maxDecimals: 1)
        let tickValues = ticks(lo: lo, hi: hi).filter { abs($0 - hi) > span * 0.12 }
        let peak = points.max(by: { $0.ele < $1.ele })
        let peakPt = peak.map { pt($0, lo: lo, span: span, maxKm: maxKm) }
        
        return VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Profil d'altitude").font(.system(size: 11, weight: .bold))
                Spacer()
                Text("Point haut \(metersText(hi))  ·  Point bas \(metersText(lo))")
                    .font(.system(size: 9))
                    .foregroundStyle(.secondary)
            }
            ZStack(alignment: .topLeading) {
                Path { p in
                    guard let f = coords.first, let l = coords.last else { return }
                    p.move(to: CGPoint(x: f.x, y: h))
                    for c in coords { p.addLine(to: c) }
                    p.addLine(to: CGPoint(x: l.x, y: h))
                    p.closeSubpath()
                }
                .fill(HoverTheme.color.opacity(0.22))
                
                ForEach(tickValues, id: \.self) { v in
                    Path { p in
                        let y = yPos(v, lo: lo, span: span)
                        p.move(to: CGPoint(x: 0, y: y))
                        p.addLine(to: CGPoint(x: w, y: y))
                    }
                    .stroke(Color.gray.opacity(0.45), style: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
                }
                
                Path { p in
                    guard let f = coords.first else { return }
                    p.move(to: f)
                    for c in coords.dropFirst() { p.addLine(to: c) }
                }
                .stroke(HoverTheme.color, lineWidth: 1.5)
                
                ForEach(tickValues, id: \.self) { v in
                    Text(metersText(v))
                        .font(.system(size: 7.5))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 2)
                        .background(Color.white.opacity(0.75))
                        .position(x: 24, y: yPos(v, lo: lo, span: span) - 6)
                }
                
                if let peak, let peakPt {
                    Circle().fill(Color.red).frame(width: 5, height: 5)
                        .position(peakPt)
                    Text(metersText(peak.ele))
                        .font(.system(size: 8, weight: .bold))
                        .padding(.horizontal, 2)
                        .background(Color.white.opacity(0.8))
                        .position(x: min(max(peakPt.x, 30), w - 30), y: max(peakPt.y - 9, 6))
                }
            }
            .frame(width: w, height: h)
            HStack {
                Text("0 km")
                Spacer()
                Text("\(kmText) km")
            }
            .font(.system(size: 8))
            .foregroundStyle(.secondary)
        }
        .padding(10)
        .frame(width: 515, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(Color.gray.opacity(0.25)))
    }
}

private struct PDFSectionTitle: View {
    let icon: String
    let title: String
    let subtitle: String
    
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(HoverTheme.color)
                .frame(width: 30, height: 30)
                .background(HoverTheme.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
            Text(title).font(.system(size: 18, weight: .bold))
            Text(subtitle)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
}

private struct PDFPhotosPage: View {
    let hike: Hike
    let photos: [NSImage]
    let total: Int
    
    private func cell(_ img: NSImage) -> some View {
        Image(nsImage: img)
            .resizable()
            .scaledToFill()
            .frame(width: 251, height: 225)
            .clipped()
            .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            PDFSectionTitle(icon: "photo.on.rectangle.angled", title: "Photos",
                            subtitle: "\(photos.count) sur \(total) · \(hike.name)")
            ForEach(Array(stride(from: 0, to: photos.count, by: 2)), id: \.self) { i in
                HStack(spacing: 12) {
                    cell(photos[i])
                    if i + 1 < photos.count {
                        cell(photos[i + 1])
                    } else {
                        Color.clear.frame(width: 251, height: 225)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(40)
        .frame(width: 595, height: 842, alignment: .topLeading)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

private struct PDFRemarkBox: View {
    let text: String
    
    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "text.bubble").foregroundStyle(.orange)
            Text(text)
                .font(.system(size: 11))
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
    }
}

private struct PDFRemarkPage: View {
    let hike: Hike
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            PDFSectionTitle(icon: "text.bubble", title: "Remarque", subtitle: hike.name)
            PDFRemarkBox(text: hike.remark)
            Spacer(minLength: 0)
        }
        .padding(40)
        .frame(width: 595, height: 842, alignment: .topLeading)
        .background(Color.white)
        .environment(\.colorScheme, .light)
    }
}

private extension Hike {
    var remarkFitsOnFirstPage: Bool {
        let maxChars = topoSource.isEmpty ? 380 : 200
        let maxLines = topoSource.isEmpty ? 6 : 4
        return remark.isEmpty
        || (remark.count <= maxChars
            && remark.split(separator: "\n", omittingEmptySubsequences: false).count <= maxLines)
    }
}
