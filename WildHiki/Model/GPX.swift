import Foundation
import CoreLocation

// MARK: - Données

nonisolated struct GPXPoint {
    var coord: CLLocationCoordinate2D
    var ele: Double?
    var time: Date?
}

nonisolated struct ProfilePoint: Identifiable {
    let id: Int
    let km: Double
    let ele: Double
    let coord: CLLocationCoordinate2D
    var time: Date? = nil
}

nonisolated struct KmMark: Identifiable {
    let km: Int
    let coord: CLLocationCoordinate2D
    var time: Date? = nil
    var id: Int { km }
}

nonisolated struct RouteData {
    var coords: [CLLocationCoordinate2D] = []
    var profile: [ProfilePoint] = []
    var kmMarks: [KmMark] = []
    var totalKm = 0.0
    var ascent = 0.0
    var descent = 0.0
    var durationMinutes: Int?
    var error: String?
    var startDate: Date?
}

// MARK: - Chargement GPX

nonisolated enum GPXLoader {
    static func load(from url: URL) -> RouteData {
        guard var data = try? Data(contentsOf: url), !data.isEmpty else {
            return RouteData(error: "Fichier vide ou illisible")
        }
        if data.starts(with: [0xEF, 0xBB, 0xBF]) { data.removeFirst(3) }
        
        let parser = XMLParser(data: data)
        let delegate = Delegate()
        parser.delegate = delegate
        let ok = parser.parse()
        
        guard delegate.points.count > 1 else {
            if !ok, let e = parser.parserError {
                return RouteData(error: "XML invalide : \(e.localizedDescription)")
            }
            return RouteData(error: "Aucun point de trace trouvé")
        }
        return build(delegate.points)
    }
    
    static func gainLoss(_ e: [Double], threshold: Double = 3) -> (Double, Double) {
        guard var ref = e.first else { return (0, 0) }
        var up = 0.0, down = 0.0
        for v in e.dropFirst() {
            if v - ref >= threshold { up += v - ref; ref = v }
            else if ref - v >= threshold { down += ref - v; ref = v }
        }
        return (up, down)
    }
    
    static func build(_ pts: [GPXPoint]) -> RouteData {
        var cumulative = [Double](repeating: 0, count: pts.count)
        var prev = CLLocation(latitude: pts[0].coord.latitude, longitude: pts[0].coord.longitude)
        for i in 1..<pts.count {
            let cur = CLLocation(latitude: pts[i].coord.latitude, longitude: pts[i].coord.longitude)
            cumulative[i] = cumulative[i - 1] + cur.distance(from: prev)
            prev = cur
        }
        let total = cumulative[pts.count - 1]
        
        let totalKm = total / 1000
        let step = [1, 2, 5, 10, 20, 50].first { totalKm / Double($0) <= 12 } ?? 50
        var marks: [KmMark] = []
        var nextKm = step
        for i in 1..<pts.count {
            while cumulative[i] >= Double(nextKm) * 1000 {
                if total - Double(nextKm) * 1000 > 300 {
                    marks.append(KmMark(km: nextKm, coord: pts[i].coord, time: pts[i].time))
                }
                nextKm += step
            }
        }
        
        var elevs: [Double]?
        let withEle = pts.filter { $0.ele != nil }.count
        if Double(withEle) >= 0.9 * Double(pts.count),
           var last = pts.first(where: { $0.ele != nil })?.ele {
            var arr: [Double] = []
            for p in pts {
                if let e = p.ele { last = e }
                arr.append(last)
            }
            elevs = arr
        }
        
        var profile: [ProfilePoint] = []
        var up = 0.0, down = 0.0
        if let elevs {
            let profileStep = max(1, pts.count / 400)
            var idx = Array(stride(from: 0, to: pts.count, by: profileStep))
            if idx.last != pts.count - 1 { idx.append(pts.count - 1) }
            let raw = idx.map { elevs[$0] }
            for (k, i) in idx.enumerated() {
                let lo = max(0, k - 2), hi = min(raw.count - 1, k + 2)
                let avg = raw[lo...hi].reduce(0, +) / Double(hi - lo + 1)
                profile.append(ProfilePoint(id: k, km: cumulative[i] / 1000, ele: avg,
                                            coord: pts[i].coord, time: pts[i].time))
            }
            let smooth = elevs.indices.map { i -> Double in
                let lo = max(0, i - 2), hi = min(elevs.count - 1, i + 2)
                return elevs[lo...hi].reduce(0, +) / Double(hi - lo + 1)
            }
            (up, down) = gainLoss(smooth)
        }
        
        var minutes: Int?
        let times = pts.compactMap(\.time)
        if let a = times.first, let b = times.last, b > a {
            minutes = Int((b.timeIntervalSince(a) / 60).rounded())
        }
        
        return RouteData(coords: pts.map(\.coord), profile: profile, kmMarks: marks,
                         totalKm: total / 1000,
                         ascent: (up * 10).rounded() / 10,
                         descent: (down * 10).rounded() / 10,
                         durationMinutes: minutes, error: nil, startDate: times.first)
    }
    
    private final class Delegate: NSObject, XMLParserDelegate {
        private enum Kind { case track, route }
        
        private var trackPoints: [GPXPoint] = []
        private var routePoints: [GPXPoint] = []
        private var current: Kind?
        private var captureTag: String?
        private var buffer = ""
        
        /// Si le fichier contient une trace et une route, seule la trace est utilisée.
        var points: [GPXPoint] { trackPoints.count > 1 ? trackPoints : routePoints }
        
        private let isoFrac: ISO8601DateFormatter = {
            let f = ISO8601DateFormatter()
            f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            return f
        }()
        private let isoPlain = ISO8601DateFormatter()
        
        private func tag(_ name: String) -> String {
            (name.split(separator: ":").last.map(String.init) ?? name).lowercased()
        }
        
        private func updateLast(_ change: (inout GPXPoint) -> Void) {
            switch current {
            case .track where !trackPoints.isEmpty: change(&trackPoints[trackPoints.count - 1])
            case .route where !routePoints.isEmpty: change(&routePoints[routePoints.count - 1])
            default: break
            }
        }
        
        func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                    qualifiedName: String?, attributes: [String: String] = [:]) {
            let t = tag(name)
            if t == "trkpt" || t == "rtept" {
                let attrs = Dictionary(uniqueKeysWithValues: attributes.map { ($0.key.lowercased(), $0.value) })
                guard let lat = attrs["lat"].flatMap({ Double($0.replacingOccurrences(of: ",", with: ".")) }),
                      let lon = attrs["lon"].flatMap({ Double($0.replacingOccurrences(of: ",", with: ".")) })
                        else { return }
                let point = GPXPoint(coord: CLLocationCoordinate2D(latitude: lat, longitude: lon),
                                     ele: nil, time: nil)
                if t == "trkpt" {
                    trackPoints.append(point)
                    current = .track
                } else {
                    routePoints.append(point)
                    current = .route
                }
            } else if current != nil, t == "ele" || t == "time" {
                captureTag = t
                buffer = ""
            }
        }
        
        func parser(_ parser: XMLParser, foundCharacters string: String) {
            if captureTag != nil { buffer += string }
        }
        
        func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?,
                    qualifiedName qName: String?) {
            let t = tag(name)
            if let cap = captureTag, cap == t {
                let text = buffer.trimmingCharacters(in: .whitespacesAndNewlines)
                if cap == "ele", let v = Double(text) {
                    updateLast { $0.ele = v }
                } else if cap == "time" {
                    let date = isoFrac.date(from: text) ?? isoPlain.date(from: text)
                    updateLast { $0.time = date }
                }
                captureTag = nil
            }
            if t == "trkpt" || t == "rtept" { current = nil }
        }
    }
}

