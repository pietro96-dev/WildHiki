import Foundation
import CoreLocation

struct RecoveryIssue {
    let snapshotDate: String?
    let snapshotCount: Int
}

nonisolated struct GPXInfo {
    let file: String
    let route: RouteData
    let date: Date
}

extension HikeStore {
    
    // MARK: Fichier illisible
    
    func showRecoveryAlert() {
        let snap = latestValidSnapshot()
        recovery = RecoveryIssue(snapshotDate: snap?.date, snapshotCount: snap?.hikes.count ?? 0)
    }
    
    private func latestValidSnapshot() -> (date: String, hikes: [Hike])? {
        for f in snapshotFiles() {
            guard let data = try? Data(contentsOf: f.url),
                  let h = Self.decode(data), !h.isEmpty else { continue }
            return (Self.snapshotLabel(date: f.date, manual: f.manual), h)
        }
        return nil
    }
    
    func restoreLatestSnapshot() -> String {
        guard let snap = latestValidSnapshot() else { return "Aucune sauvegarde valide trouvée." }
        if let failure = replaceKeepingCopy(snap.hikes, prefix: "randos.corrompu") { return failure }
        return "Sauvegarde du \(snap.date) restaurée : \(snap.hikes.count) randonnée(s). Le fichier abîmé a été gardé (randos.corrompu-….json)."
    }
    
    // MARK: Reconstitution
    
    func reconstructFromFiles() async -> String {
        let gpxDir = gpxRoot
        var remaining = await Task.detached(priority: .userInitiated) {
            Self.scanGPX(in: gpxDir)
        }.value
        
        let fm = FileManager.default
        let cal = Calendar.current
        let folders = ((try? fm.contentsOfDirectory(
            at: mediaRoot, includingPropertiesForKeys: [.isDirectoryKey, .creationDateKey],
            options: [.skipsHiddenFiles])) ?? [])
            .filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        
        var rebuilt: [Hike] = []
        for folder in folders {
            let name = folder.lastPathComponent
            var h = Hike()
            if let p = Self.parseFolderName(name) {
                h.date = p.date
                h.name = p.title
            } else {
                h.date = (try? folder.resourceValues(forKeys: [.creationDateKey]))?.creationDate ?? Date()
                h.name = name
            }
            h.photoFolder = name
            if let i = remaining.firstIndex(where: { cal.isDate($0.date, inSameDayAs: h.date) }) {
                Self.apply(remaining.remove(at: i), to: &h)
            }
            rebuilt.append(h)
        }
        for info in remaining {
            var h = Hike()
            h.date = info.date
            h.name = URL(fileURLWithPath: info.file).deletingPathExtension().lastPathComponent
            h.isPlanned = info.date > Date()
            Self.apply(info, to: &h)
            rebuilt.append(h)
        }
        
        guard !rebuilt.isEmpty else {
            return "Rien à reconstituer : aucun dossier dans Medias et aucun GPX dans GPX."
        }
        if let failure = replaceKeepingCopy(rebuilt, prefix: "randos.corrompu") { return failure }
        return "\(rebuilt.count) randonnée(s) reconstituée(s) à partir des dossiers et des GPX. Météo, canton, cotation, accompagnants et remarques sont à refaire (cotation mise à T2 par défaut)."
    }
    
    nonisolated private static func scanGPX(in dir: URL) -> [GPXInfo] {
        let fm = FileManager.default
        let files = ((try? fm.contentsOfDirectory(
            at: dir, includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey],
            options: [.skipsHiddenFiles])) ?? [])
            .filter { $0.pathExtension.lowercased() == "gpx" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
        return files.map { url in
            let route = GPXLoader.load(from: url)
            let v = try? url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
            let date = route.startDate ?? v?.creationDate ?? v?.contentModificationDate ?? Date()
            return GPXInfo(file: url.lastPathComponent, route: route, date: date)
        }
    }
    
    private static func parseFolderName(_ name: String) -> (date: Date, title: String)? {
        let f = posixFormatter("yyyy-MM-dd")
        guard name.count >= 10, let d = f.date(from: String(name.prefix(10))) else { return nil }
        var rest = String(name.dropFirst(10)).trimmingCharacters(in: .whitespaces)
        if rest.hasPrefix("-") {
            rest = String(rest.dropFirst()).trimmingCharacters(in: .whitespaces)
        }
        return (d, rest.isEmpty ? name : rest)
    }
    
    private static func apply(_ info: GPXInfo, to h: inout Hike) {
        h.gpxFile = info.file
        let r = info.route
        guard r.error == nil, let first = r.coords.first, let last = r.coords.last else { return }
        h.distanceKm = (r.totalKm * 100).rounded() / 100
        h.ascent = r.ascent
        h.descent = r.descent
        h.durationMinutes = r.durationMinutes ?? 0
        h.start = coordText(first)
        let gap = CLLocation(latitude: first.latitude, longitude: first.longitude)
            .distance(from: CLLocation(latitude: last.latitude, longitude: last.longitude))
        h.end = gap < 100 ? h.start : coordText(last)
    }
}
