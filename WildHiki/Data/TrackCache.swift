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
    /// La lecture se fait hors de l'acteur : plusieurs GPX peuvent être lus en même temps.
    func coords(for url: URL) async -> [CLLocationCoordinate2D]? {
        let modified = Self.modificationDate(of: url)
        if let e = entries[url.path], e.modified == modified {
            return e.coords.isEmpty ? nil : e.coords
        }
        
        let pts = await Task.detached(priority: .userInitiated) {
            Self.simplifiedTrack(at: url)
        }.value
        
        entries[url.path] = Entry(modified: modified, coords: pts ?? [])
        return pts
    }
    
    nonisolated private static func modificationDate(of url: URL) -> Date {
        (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?
            .contentModificationDate ?? .distantPast
    }
    
    nonisolated private static func simplifiedTrack(at url: URL) -> [CLLocationCoordinate2D]? {
        let r = GPXLoader.load(from: url)
        guard r.error == nil, r.coords.count > 1 else { return nil }
        let step = max(1, r.coords.count / 400)
        var pts = stride(from: 0, to: r.coords.count, by: step).map { r.coords[$0] }
        if let last = r.coords.last { pts.append(last) }
        return pts
    }
}
