import Foundation
import Combine
import AppKit
import ImageIO
import CoreLocation

enum MediaSort: String, CaseIterable, Identifiable {
    case name, date
    var id: String { rawValue }
    var label: String { self == .name ? "Nom" : "Date de prise de vue" }
    var shortLabel: String { self == .name ? "Nom" : "Date" }
}

@MainActor
final class HikeStore: ObservableObject {
    @Published var hikes: [Hike] = [] {
        didSet {
            guard !isApplyingWithoutSaving else { return }
            if isReadOnly {
                errorMessage = readOnlyMessage
                applyWithoutSaving(oldValue)
            } else if !save() {
                applyWithoutSaving(oldValue)
            }
        }
    }

    var isReadOnly: Bool { savingBlocked || writeFailed }
    @Published var recovery: RecoveryIssue?
    @Published var errorMessage: String?
    @Published private(set) var savingBlocked = false
    @Published private(set) var writeFailed = false
    @Published private(set) var snapshots: [SnapshotInfo] = []
    private var isApplyingWithoutSaving = false
    let root: URL
    
    // Nom historique conservé volontairement : changer ce nom ferait perdre l'accès aux données existantes.
    nonisolated static var defaultRoot: URL {
            FileManager.default
                .urls(for: .documentDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("MesRandos")
    }
    var mediaRoot: URL { root.appendingPathComponent("Medias") }
    var gpxRoot: URL { root.appendingPathComponent("GPX") }
    var snapshotRoot: URL { root.appendingPathComponent("Sauvegardes") }
    var dataURL: URL { root.appendingPathComponent("randos.json") }

    init(root: URL = HikeStore.defaultRoot) {
        self.root = root
        let fm = FileManager.default
        for dir in [mediaRoot, gpxRoot, snapshotRoot] {
            try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        if load() { dailySnapshot() }
        refreshSnapshots()
    }

    // MARK: Données

    @discardableResult
    private func load() -> Bool {
        guard FileManager.default.fileExists(atPath: dataURL.path) else { return true }
        guard let data = try? Data(contentsOf: dataURL), let h = Self.decode(data) else {
            savingBlocked = true
            showRecoveryAlert()
            return false
        }
        applyWithoutSaving(h)
        return true
    }

    static func decode(_ data: Data) -> [Hike]? {
        let dec = JSONDecoder()
        dec.dateDecodingStrategy = .iso8601
        return try? dec.decode([Hike].self, from: data)
    }

    @discardableResult
    private func save() -> Bool {
        guard !savingBlocked else { return false }
        let enc = JSONEncoder()
        enc.dateEncodingStrategy = .iso8601
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            let data = try enc.encode(hikes)
            try data.write(to: dataURL, options: .atomic)
            return true
        } catch {
            writeFailed = true
            errorMessage = "Les randonnées n'ont pas pu être enregistrées : \(error.localizedDescription)\n\nL'enregistrement est bloqué : les modifications sont refusées tant que le problème n'est pas résolu. Il faut libérer de la place ou vérifier que le dossier MesRandos est accessible, puis réessayer."
            return false
        }
    }
    
    static let notSavedMessage = "Opération annulée : les données n'ont pas pu être enregistrées. Rien n'a été modifié."

    private var readOnlyMessage: String {
        if writeFailed {
            return "L'enregistrement est bloqué : cette modification est refusée. Il faut libérer de la place ou vérifier que le dossier MesRandos est accessible, puis réessayer."
        }
        return "Les données n'ont pas été chargées : cette modification est refusée tant que le fichier randos.json n'est pas réparé."
    }

    private func applyWithoutSaving(_ list: [Hike]) {
        isApplyingWithoutSaving = true
        hikes = list
        isApplyingWithoutSaving = false
    }

    func replaceHikes(_ list: [Hike]) -> Bool {
        let wasBlocked = savingBlocked
        savingBlocked = false
        hikes = list
        guard !writeFailed else {
            savingBlocked = wasBlocked
            errorMessage = nil
            return false
        }
        return true
    }

    func retrySaving() {
        guard writeFailed else { return }
        writeFailed = false
        save()
    }
    
    func canModify() -> Bool {
        guard isReadOnly else { return true }
        errorMessage = readOnlyMessage
        return false
    }

    func canRestore() -> Bool {
        guard writeFailed else { return true }
        errorMessage = readOnlyMessage
        return false
    }
    
    private func canTrash(_ url: URL) -> Bool {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return true }
        guard fm.isWritableFile(atPath: url.deletingLastPathComponent().path) else { return false }
        return !isDir.boolValue || fm.isWritableFile(atPath: url.path)
    }
    
    func checkTrashable(_ urls: [URL]) -> Bool {
        guard let blocked = urls.first(where: { !canTrash($0) }) else { return true }
        errorMessage = "« \(blocked.lastPathComponent) » ne peut pas être mis à la corbeille : le dossier n'est pas accessible en écriture."
        return false
    }

    private func putBack(_ moved: [(original: URL, trashed: URL)]) {
        var stuck: [String] = []
        for item in moved.reversed() {
            do {
                try FileManager.default.moveItem(at: item.trashed, to: item.original)
            } catch {
                stuck.append(item.original.lastPathComponent)
            }
        }
        if !stuck.isEmpty {
            let previous = errorMessage.map { $0 + "\n\n" } ?? ""
            errorMessage = previous + "Ces éléments n'ont pas pu être remis à leur place et se trouvent dans la Corbeille : \(stuck.joined(separator: ", "))."
        }
    }
    
    // MARK: Récupération

    func refreshSnapshots() {
        snapshots = snapshotFiles().compactMap { f in
            guard let data = try? Data(contentsOf: f.url), let h = Self.decode(data) else { return nil }
            return SnapshotInfo(url: f.url,
                                label: Self.snapshotLabel(date: f.date, manual: f.manual),
                                count: h.count)
        }
    }

    func update(_ hike: Hike) {
        if let i = hikes.firstIndex(where: { $0.id == hike.id }) { hikes[i] = hike }
    }

    @discardableResult
    func delete(_ hike: Hike, trashFiles: Bool) -> Bool {
        guard canModify() else { return false }

        var toTrash: [URL] = []
        if trashFiles {
            let mediaFolder = folder(for: hike)
            let folderShared = hikes.contains { $0.id != hike.id && folder(for: $0) == mediaFolder }
            if !folderShared, FileManager.default.fileExists(atPath: mediaFolder.path) {
                toTrash.append(mediaFolder)
            }
            let gpxShared = hikes.contains { $0.id != hike.id && $0.gpxFile == hike.gpxFile }
            if let gpx = gpxURL(for: hike), !gpxShared {
                toTrash.append(gpx)
            }
        }

        if let blocked = toTrash.first(where: { !canTrash($0) }) {
            errorMessage = "« \(blocked.lastPathComponent) » ne peut pas être mis à la corbeille : le dossier n'est pas accessible en écriture. La randonnée n'a pas été supprimée."
            return false
        }

        var moved: [(original: URL, trashed: URL)] = []
        for url in toTrash {
            var result: NSURL?
            do {
                try FileManager.default.trashItem(at: url, resultingItemURL: &result)
                if let trashed = result as URL? { moved.append((url, trashed)) }
            } catch {
                errorMessage = "« \(url.lastPathComponent) » n'a pas pu être mis à la corbeille : \(error.localizedDescription)\n\nLa randonnée n'a pas été supprimée."
                putBack(moved)
                return false
            }
        }

        hikes.removeAll { $0.id == hike.id }
        if hikes.contains(where: { $0.id == hike.id }) {
            putBack(moved)
            return false
        }
        return true
    }

    // MARK: Médias

    func folder(for hike: Hike) -> URL {
        let name = hike.photoFolder.isEmpty
            ? Hike.suggestedFolder(date: hike.date, name: hike.name) : hike.photoFolder
        return mediaRoot.appendingPathComponent(name, isDirectory: true)
    }

    func mediaFiles(for hike: Hike, sort: MediaSort = .name) -> [URL] {
        let all = (try? FileManager.default.contentsOfDirectory(
            at: folder(for: hike), includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles])) ?? []
        let urls = all.filter {
            let e = $0.pathExtension.lowercased()
            return imageExtensions.contains(e) || videoExtensions.contains(e)
        }
        func byName(_ a: URL, _ b: URL) -> Bool {
            a.lastPathComponent.localizedStandardCompare(b.lastPathComponent) == .orderedAscending
        }
        switch sort {
        case .name:
            return urls.sorted(by: byName)
        case .date:
            return Self.sortByDate(urls)
        }
    }
        
    func sortedByDate(_ urls: [URL]) async -> [URL] {
        await Task.detached(priority: .userInitiated) {
            Self.sortByDate(urls)
        }.value
    }

    nonisolated private static func sortByDate(_ urls: [URL]) -> [URL] {
        func byName(_ a: URL, _ b: URL) -> Bool {
            a.lastPathComponent.localizedStandardCompare(b.lastPathComponent) == .orderedAscending
        }
        let dated = urls.map { ($0, captureDate(of: $0)) }
        let known = dated.filter { $0.1 != .distantPast }
            .sorted { $0.1 != $1.1 ? $0.1 < $1.1 : byName($0.0, $1.0) }
            .map { $0.0 }
        let unknown = dated.filter { $0.1 == .distantPast }
            .map { $0.0 }
            .sorted(by: byName)
        return known + unknown
    }

    func coverURL(for hike: Hike) -> URL? {
        if !hike.coverFile.isEmpty {
            let url = folder(for: hike).appendingPathComponent(hike.coverFile)
            if FileManager.default.fileExists(atPath: url.path) { return url }
        }
        return mediaFiles(for: hike).first
    }

    @discardableResult
    func importMedia(_ urls: [URL], into hike: Hike) -> [URL] {
        guard canModify() else { return [] }
        let fm = FileManager.default
        var files: [URL] = []
        for url in urls {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: url.path, isDirectory: &isDir), isDir.boolValue {
                files += (try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: nil,
                                                      options: [.skipsHiddenFiles])) ?? []
            } else {
                files.append(url)
            }
        }

        let dest = folder(for: hike)
        do {
            try fm.createDirectory(at: dest, withIntermediateDirectories: true)
        } catch {
            errorMessage = "Le dossier « \(dest.lastPathComponent) » n'a pas pu être créé : \(error.localizedDescription)\n\nRien n'a été copié."
            return []
        }
        guard fm.isWritableFile(atPath: dest.path) else {
            errorMessage = "Le dossier « \(dest.lastPathComponent) » n'est pas accessible en écriture. Rien n'a été copié."
            return []
        }

        var copied: [URL] = []
        var failed: [String] = []
        for url in files {
            let ext = url.pathExtension.lowercased()
            guard imageExtensions.contains(ext) || videoExtensions.contains(ext) else { continue }
            if url.deletingLastPathComponent().standardizedFileURL == dest.standardizedFileURL { continue }
            let target = uniqueURL(for: url.lastPathComponent, in: dest)
            do {
                try fm.copyItem(at: url, to: target)
                copied.append(target)
            } catch {
                try? fm.removeItem(at: target)
                failed.append(url.lastPathComponent)
            }
        }
        if !failed.isEmpty {
            errorMessage = "Ces fichiers n'ont pas pu être copiés : \(failed.joined(separator: ", ")). Il peut manquer de la place sur le disque."
        }
        return copied
    }
    
    func uniqueURL(for name: String, in dir: URL) -> URL {
        let fm = FileManager.default
        let base = URL(fileURLWithPath: name).deletingPathExtension().lastPathComponent
        let ext = URL(fileURLWithPath: name).pathExtension
        var target = dir.appendingPathComponent(name)
        var n = 2
        while fm.fileExists(atPath: target.path) {
            let newName = ext.isEmpty ? "\(base) \(n)" : "\(base) \(n).\(ext)"
            target = dir.appendingPathComponent(newName)
            n += 1
        }
        return target
    }
    
    @discardableResult
    func removeMedia(_ url: URL) -> Bool {
        guard canModify() else { return false }
        guard canTrash(url) else {
            errorMessage = "« \(url.lastPathComponent) » ne peut pas être mis à la corbeille : le dossier n'est pas accessible en écriture."
            return false
        }
        do {
            try FileManager.default.trashItem(at: url, resultingItemURL: nil)
            return true
        } catch {
            errorMessage = "« \(url.lastPathComponent) » n'a pas pu être mis à la corbeille : \(error.localizedDescription)"
            return false
        }
    }

    nonisolated static func captureDate(of url: URL) -> Date {
        if imageExtensions.contains(url.pathExtension.lowercased()),
           let src = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(src, 0, nil) as? [CFString: Any],
           let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any],
           let s = exif[kCGImagePropertyExifDateTimeOriginal] as? String {
            let f = posixFormatter("yyyy:MM:dd HH:mm:ss")
            if let d = f.date(from: s) { return d }
        }
        let v = try? url.resourceValues(forKeys: [.creationDateKey, .contentModificationDateKey])
        return v?.creationDate ?? v?.contentModificationDate ?? .distantPast
    }

    // MARK: GPX

    func gpxURL(for hike: Hike) -> URL? {
        guard !hike.gpxFile.isEmpty else { return nil }
        let url = gpxRoot.appendingPathComponent(hike.gpxFile)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func importGPX(_ url: URL) -> String? {
        guard canModify() else { return nil }
        let fm = FileManager.default
        if url.deletingLastPathComponent().standardizedFileURL == gpxRoot.standardizedFileURL {
            return url.lastPathComponent
        }
        let same = gpxRoot.appendingPathComponent(url.lastPathComponent)
        if fm.fileExists(atPath: same.path), fm.contentsEqual(atPath: same.path, andPath: url.path) {
            return same.lastPathComponent
        }
        guard fm.isWritableFile(atPath: gpxRoot.path) else {
            errorMessage = "Le dossier GPX n'est pas accessible en écriture : le fichier n'a pas été copié."
            return nil
        }
        let target = uniqueURL(for: url.lastPathComponent, in: gpxRoot)
        do {
            try fm.copyItem(at: url, to: target)
        } catch {
            try? fm.removeItem(at: target)
            errorMessage = "Le fichier GPX n'a pas pu être copié : \(error.localizedDescription)"
            return nil
        }
        return target.lastPathComponent
    }
}
