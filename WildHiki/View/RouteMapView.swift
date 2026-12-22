import SwiftUI
import MapKit

final class RouteAnnotation: MKPointAnnotation {
    enum Kind { case start, end, startEnd, km(Int), cursor }
    var kind: Kind = .start
    var isCursor: Bool { if case .cursor = kind { return true }; return false }
    var isKm: Bool { if case .km = kind { return true }; return false }
    var timeText: String?
}

struct RouteMapView: NSViewRepresentable {
    let coordinates: [CLLocationCoordinate2D]
    let kmMarks: [KmMark]
    let style: RouteMapStyle
    let recenter: Int
    let highlight: CLLocationCoordinate2D?

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        return map
    }

    func updateNSView(_ map: MKMapView, context: Context) {
        let c = context.coordinator
        let signature = "\(coordinates.count)-\(coordinates.first?.latitude ?? 0)-\(coordinates.last?.longitude ?? 0)"
        let marksSignature = kmMarks.map { String($0.km) }.joined(separator: ",")

        if c.signature != signature, coordinates.count > 1 {
            c.signature = signature
            c.marksSignature = nil
            map.removeOverlays(map.overlays.filter { $0 is MKPolyline })
            map.removeAnnotations(map.annotations.filter { !(($0 as? RouteAnnotation)?.isCursor ?? false) })

            let line = MKPolyline(coordinates: coordinates, count: coordinates.count)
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
            } else {
                let a = RouteAnnotation(); a.kind = .cursor; a.coordinate = h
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

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tile = overlay as? MKTileOverlay { return MKTileOverlayRenderer(tileOverlay: tile) }
            guard let line = overlay as? MKPolyline else { return MKOverlayRenderer(overlay: overlay) }
            let r = MKPolylineRenderer(polyline: line)
            r.strokeColor = .systemRed
            r.lineWidth = 3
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
                v.image = Self.dot
                v.displayPriority = .required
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

