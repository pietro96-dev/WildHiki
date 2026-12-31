import SwiftUI
import MapKit

final class RouteAnnotation: MKPointAnnotation {
    enum Kind { case start, end, startEnd, km(Int), cursor, summit }
    var kind: Kind = .start
    var timeText: String?
    var labelText: String?
    var isCursor: Bool { if case .cursor = kind { return true }; return false }
    var isKm: Bool { if case .km = kind { return true }; return false }
}

final class RouteCasing: MKPolyline {}

final class HoverMapView: MKMapView {
    var onMove: ((CGPoint?) -> Void)?
    private var area: NSTrackingArea?
    
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let a = NSTrackingArea(rect: .zero,
                               options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                               owner: self, userInfo: nil)
        addTrackingArea(a)
        area = a
    }
    
    override func mouseMoved(with event: NSEvent) {
        super.mouseMoved(with: event)
        onMove?(convert(event.locationInWindow, from: nil))
    }
    
    override func mouseExited(with event: NSEvent) {
        super.mouseExited(with: event)
        onMove?(nil)
    }
}

// MARK: - Dessin des pastilles

nonisolated private func pillSize(_ text: String) -> NSSize {
    let font = NSFont.systemFont(ofSize: 11, weight: .bold)
    let w = (text as NSString).size(withAttributes: [.font: font]).width
    return NSSize(width: ceil(w) + 16, height: 20)
}

nonisolated private func drawPill(_ text: String, in rect: NSRect, stroke: NSColor) {
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: 11, weight: .bold),
        .foregroundColor: NSColor.darkGray
    ]
    let label = text as NSString
    let size = label.size(withAttributes: attrs)
    let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5),
                            xRadius: rect.height / 2, yRadius: rect.height / 2)
    NSColor.white.withAlphaComponent(0.95).setFill()
    path.fill()
    stroke.setStroke()
    path.lineWidth = 1
    path.stroke()
    label.draw(at: NSPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2),
               withAttributes: attrs)
}

nonisolated private func labeledDotImage(_ text: String, color: NSColor) -> NSImage {
    let pill = pillSize(text)
    let dot: CGFloat = 18
    let gap: CGFloat = 4
    let half = pill.height + gap + dot / 2
    let size = NSSize(width: max(pill.width, dot), height: half * 2)
    return NSImage(size: size, flipped: false) { rect in
        let cy = rect.midY
        let dotRect = NSRect(x: rect.midX - dot / 2, y: cy - dot / 2, width: dot, height: dot)
        NSColor.white.setFill()
        NSBezierPath(ovalIn: dotRect).fill()
        color.setFill()
        NSBezierPath(ovalIn: dotRect.insetBy(dx: 3, dy: 3)).fill()
        let pillRect = NSRect(x: rect.midX - pill.width / 2, y: cy + dot / 2 + gap,
                              width: pill.width, height: pill.height)
        drawPill(text, in: pillRect, stroke: color.withAlphaComponent(0.8))
        return true
    }
}

// MARK: - Carte

struct RouteMapView: NSViewRepresentable {
    let coordinates: [CLLocationCoordinate2D]
    let kmMarks: [KmMark]
    let style: RouteMapStyle
    let recenter: Int
    let highlight: CLLocationCoordinate2D?
    var highlightLabel: String? = nil
    var lineColor: NSColor = .systemRed
    var emphasized = false
    var summit: ProfilePoint? = nil
    var summitLabel: String? = nil
    var profile: [ProfilePoint] = []
    var onHover: ((ProfilePoint?) -> Void)? = nil
    
    func makeCoordinator() -> Coordinator { Coordinator() }
    
    func makeNSView(context: Context) -> MKMapView {
        let map = HoverMapView()
        let coordinator = context.coordinator
        map.delegate = coordinator
        map.onMove = { [weak map, weak coordinator] point in
            guard let map, let coordinator else { return }
            coordinator.handleMove(point, map: map)
        }
        return map
    }
    
    func updateNSView(_ map: MKMapView, context: Context) {
        let c = context.coordinator
        c.profile = profile
        c.onHover = onHover
        c.lineColor = lineColor
        c.emphasized = emphasized
        
        let signature = "\(coordinates.count)-\(coordinates.first?.latitude ?? 0)-\(coordinates.last?.longitude ?? 0)"
        let marksSignature = kmMarks.map { String($0.km) }.joined(separator: ",")
        
        if c.signature != signature, coordinates.count > 1 {
            c.signature = signature
            c.marksSignature = nil
            map.removeOverlays(map.overlays.filter { $0 is MKPolyline })
            map.removeAnnotations(map.annotations.filter { !(($0 as? RouteAnnotation)?.isCursor ?? false) })
            
            let line = MKPolyline(coordinates: coordinates, count: coordinates.count)
            if emphasized {
                map.addOverlay(RouteCasing(coordinates: coordinates, count: coordinates.count),
                               level: .aboveLabels)
            }
            map.addOverlay(line, level: .aboveLabels)
            
            let first = coordinates.first!, last = coordinates.last!
            let gap = CLLocation(latitude: first.latitude, longitude: first.longitude)
                .distance(from: CLLocation(latitude: last.latitude, longitude: last.longitude))
            var pins: [RouteAnnotation] = []
            if gap < 100 {
                let a = RouteAnnotation(); a.kind = .startEnd; a.coordinate = first
                a.title = "Départ et arrivée"; pins.append(a)
            } else {
                let s = RouteAnnotation(); s.kind = .start; s.coordinate = first
                s.title = "Départ"; pins.append(s)
                let e = RouteAnnotation(); e.kind = .end; e.coordinate = last
                e.title = "Arrivée"; pins.append(e)
            }
            if let s = summit, let text = summitLabel {
                let a = RouteAnnotation(); a.kind = .summit; a.coordinate = s.coord
                a.labelText = text; pins.append(a)
            }
            map.addAnnotations(pins)
            
            c.rect = line.boundingMapRect
            c.fit(map, animated: false)
        }
        
        if c.marksSignature != marksSignature {
            c.marksSignature = marksSignature
            map.removeAnnotations(map.annotations.filter { ($0 as? RouteAnnotation)?.isKm ?? false })
            let marks: [RouteAnnotation] = kmMarks.map { m in
                let a = RouteAnnotation(); a.kind = .km(m.km); a.coordinate = m.coord
                a.title = "\(m.km) km"
                a.timeText = m.time.map { $0.formatted(date: .omitted, time: .shortened) }
                return a
            }
            map.addAnnotations(marks)
        }
        
        if c.style != style { c.applyStyle(style, on: map) }
        
        if c.recenterValue != recenter {
            c.recenterValue = recenter
            c.fit(map, animated: true)
        }
        
        if let h = highlight {
            if let cur = c.cursor {
                cur.coordinate = h
                if cur.labelText != highlightLabel {
                    cur.labelText = highlightLabel
                    map.view(for: cur)?.image = highlightLabel.map { labeledDotImage($0, color: .systemBlue) }
                    ?? Coordinator.dot
                }
            } else {
                let a = RouteAnnotation(); a.kind = .cursor; a.coordinate = h
                a.labelText = highlightLabel
                c.cursor = a
                map.addAnnotation(a)
            }
        } else if let cur = c.cursor {
            map.removeAnnotation(cur)
            c.cursor = nil
        }
    }
    
    final class Coordinator: NSObject, MKMapViewDelegate {
        var signature = ""
        var marksSignature: String?
        var recenterValue = 0
        var rect = MKMapRect.null
        var style: RouteMapStyle?
        var cursor: RouteAnnotation?
        var profile: [ProfilePoint] = []
        var onHover: ((ProfilePoint?) -> Void)?
        var lineColor: NSColor = .systemRed
        var emphasized = false
        private var lastHoverID: Int?
        
        func fit(_ map: MKMapView, animated: Bool) {
            guard !rect.isNull else { return }
            map.setVisibleMapRect(rect,
                                  edgePadding: NSEdgeInsets(top: 40, left: 30, bottom: 30, right: 50),
                                  animated: animated)
        }
        
        func applyStyle(_ style: RouteMapStyle, on map: MKMapView) {
            self.style = style
            style.apply(to: map)
        }
        
        func handleMove(_ point: CGPoint?, map: MKMapView) {
            var best: ProfilePoint?
            if let point, !profile.isEmpty {
                var bestDistance: CGFloat = 24
                for p in profile {
                    let pt = map.convert(p.coord, toPointTo: map)
                    let d = hypot(pt.x - point.x, pt.y - point.y)
                    if d < bestDistance {
                        bestDistance = d
                        best = p
                    }
                }
            }
            if best?.id != lastHoverID {
                lastHoverID = best?.id
                onHover?(best)
            }
        }
        
        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tile = overlay as? MKTileOverlay { return MKTileOverlayRenderer(tileOverlay: tile) }
            guard let line = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
            let r = MKPolylineRenderer(polyline: line)
            r.lineCap = .round
            r.lineJoin = .round
            if line is RouteCasing {
                r.strokeColor = NSColor.white.withAlphaComponent(0.9)
                r.lineWidth = 8
            } else {
                r.strokeColor = lineColor
                r.lineWidth = emphasized ? 4.5 : 3
            }
            return r
        }
        
        static let dot = NSImage(size: NSSize(width: 18, height: 18), flipped: false) { rect in
            NSColor.white.setFill()
            NSBezierPath(ovalIn: rect).fill()
            NSColor.systemBlue.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: 3, dy: 3)).fill()
            return true
        }
        
        private static var kmImages: [String: NSImage] = [:]
        
        static func kmImage(_ km: Int, time: String?) -> NSImage {
            let key = "\(km)|\(time ?? "")"
            if let cached = kmImages[key] { return cached }
            
            func attrs() -> (km: [NSAttributedString.Key: Any], time: [NSAttributedString.Key: Any]) {
                ([.font: NSFont.systemFont(ofSize: 10, weight: .bold),
                  .foregroundColor: NSColor.darkGray],
                 [.font: NSFont.monospacedDigitSystemFont(ofSize: 9, weight: .medium),
                  .foregroundColor: NSColor.gray])
            }
            
            let a = attrs()
            let kmSize = ("\(km) km" as NSString).size(withAttributes: a.km)
            let timeSize = time.map { ($0 as NSString).size(withAttributes: a.time) } ?? .zero
            let size = NSSize(width: ceil(max(kmSize.width, timeSize.width)) + 12,
                              height: time == nil ? 17 : 32)
            
            let image = NSImage(size: size, flipped: false) { rect in
                let a = attrs()
                let path = NSBezierPath(roundedRect: rect.insetBy(dx: 0.5, dy: 0.5), xRadius: 8, yRadius: 8)
                NSColor.white.withAlphaComponent(0.92).setFill()
                path.fill()
                NSColor.systemRed.withAlphaComponent(0.8).setStroke()
                path.lineWidth = 1
                path.stroke()
                
                let kmLabel = "\(km) km" as NSString
                let ks = kmLabel.size(withAttributes: a.km)
                if let time {
                    let label = time as NSString
                    let ts = label.size(withAttributes: a.time)
                    kmLabel.draw(at: NSPoint(x: (rect.width - ks.width) / 2,
                                             y: rect.height - ks.height - 3),
                                 withAttributes: a.km)
                    label.draw(at: NSPoint(x: (rect.width - ts.width) / 2, y: 3),
                               withAttributes: a.time)
                } else {
                    kmLabel.draw(at: NSPoint(x: (rect.width - ks.width) / 2,
                                             y: (rect.height - ks.height) / 2),
                                 withAttributes: a.km)
                }
                return true
            }
            kmImages[key] = image
            return image
        }
        
        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let a = annotation as? RouteAnnotation else { return nil }
            
            switch a.kind {
            case .cursor:
                let v = mapView.dequeueReusableAnnotationView(withIdentifier: "cursor")
                ?? MKAnnotationView(annotation: a, reuseIdentifier: "cursor")
                v.annotation = a
                v.image = a.labelText.map { labeledDotImage($0, color: .systemBlue) } ?? Self.dot
                v.displayPriority = .required
                v.zPriority = .max
                v.canShowCallout = false
                return v
                
            case .summit:
                let v = mapView.dequeueReusableAnnotationView(withIdentifier: "summit")
                ?? MKAnnotationView(annotation: a, reuseIdentifier: "summit")
                v.annotation = a
                v.image = labeledDotImage(a.labelText ?? "", color: .systemRed)
                v.displayPriority = .defaultHigh
                v.collisionMode = .rectangle
                v.canShowCallout = false
                return v
                
            case .km(let n):
                let v = mapView.dequeueReusableAnnotationView(withIdentifier: "km")
                ?? MKAnnotationView(annotation: a, reuseIdentifier: "km")
                v.annotation = a
                v.image = Self.kmImage(n, time: a.timeText)
                v.canShowCallout = false
                v.displayPriority = .defaultLow
                v.collisionMode = .rectangle
                return v
                
            default:
                let v = (mapView.dequeueReusableAnnotationView(withIdentifier: "pin") as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: a, reuseIdentifier: "pin")
                v.annotation = a
                v.glyphText = nil
                v.canShowCallout = true
                v.displayPriority = .required
                switch a.kind {
                case .start:
                    v.markerTintColor = .systemGreen
                    v.glyphImage = NSImage(systemSymbolName: "figure.walk", accessibilityDescription: nil)
                case .end:
                    v.markerTintColor = .systemRed
                    v.glyphImage = NSImage(systemSymbolName: "flag.checkered", accessibilityDescription: nil)
                default:
                    v.markerTintColor = .systemGreen
                    v.glyphImage = NSImage(systemSymbolName: "flag.checkered", accessibilityDescription: nil)
                }
                return v
            }
        }
    }
}
