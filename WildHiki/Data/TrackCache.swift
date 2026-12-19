import Foundation
import CoreLocation

actor TrackCache {
    static let shared = TrackCache()

    private nonisolated struct Entry {
        let modified: Date
        let coords: [CLLocationCoordinate2D]
    }

    private var entries: [String: Entry] = [:]

    /// Tracé simplifié (environ 400 points) pour la carte globale, ou nil si le GPX est inutilisable.
    func coords(for url: URL) -> [CLLocationCoordinate2D]? {
        let modified = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate ?? .distantPast
        if let e = entries[url.path], e.modified == modified {
            return e.coords.isEmpty ? nil : e.coords
        }

        let r = GPXLoader.load(from: url)
        guard r.error == nil, r.coords.count > 1 else {
            entries[url.path] = Entry(modified: modified, coords: [])
            return nil
        }
        let step = max(1, r.coords.count / 400)
        var pts = stride(from: 0, to: r.coords.count, by: step).map { r.coords[$0] }
        if let last = r.coords.last { pts.append(last) }
        entries[url.path] = Entry(modified: modified, coords: pts)
        return pts
    }
}
