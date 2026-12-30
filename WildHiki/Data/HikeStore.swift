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

struct RecoveryIssue {
    let snapshotDate: String?
    let snapshotCount: Int
}

nonisolated struct GPXInfo {
    let file: String
    let route: RouteData
    let date: Date
}

struct SnapshotInfo: Identifiable {
    let url: URL
    let label: String
    let count: Int
    var id: URL { url }
}

struct ZipRestorePlan {
    let tempDir: URL
    let contentRoot: URL
    let hikes: [Hike]
    let mediaFolders: Int
    let gpxFiles: Int
}

struct RestoreError: LocalizedError {
    let message: String
    var errorDescription: String? { message }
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
    private var dataURL: URL { root.appendingPathComponent("randos.json") }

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

    private static func decode(_ data: Data) -> [Hike]? {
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
    
    private static let notSavedMessage = "Opération annulée : les données n'ont pas pu être enregistrées. Rien n'a été modifié."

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

    private func replaceHikes(_ list: [Hike]) -> Bool {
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

    private static let dailyCopiesToKeep = 7

    private func dailySnapshot() {
        let fm = FileManager.default
        guard fm.fileExists(atPath: dataURL.path) else { return }
        let target = snapshotRoot.appendingPathComponent("randos-\(Date().fileDayText).json")
        if !fm.fileExists(atPath: target.path) {
            guard fm.isWritableFile(atPath: snapshotRoot.path) else {
                errorMessage = "La copie automatique du jour n'a pas pu être créée : le dossier Sauvegardes n'est pas accessible en écriture."
                return
            }
            do {
                try fm.copyItem(at: dataURL, to: target)
            } catch {
                errorMessage = "La copie automatique du jour n'a pas pu être créée : \(error.localizedDescription)"
                return
            }
        }
        for old in snapshotFiles().filter({ !$0.manual }).dropFirst(Self.dailyCopiesToKeep) {
            try? fm.removeItem(at: old.url)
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

    func snapshotNow() -> String {
        guard !savingBlocked else {
            return "Sauvegarde impossible : les données ne sont pas chargées."
        }
        guard !writeFailed else {
            return "Sauvegarde impossible : l'enregistrement est bloqué. Il faut libérer de la place ou vérifier que le dossier MesRandos est accessible, puis réessayer."
        }
        guard save() else {
            errorMessage = nil
            return "Sauvegarde impossible : l'enregistrement a échoué."
        }
        let fm = FileManager.default
        let target = snapshotRoot.appendingPathComponent("randos-\(Date().fileStampText).json")
        try? fm.removeItem(at: target)
        do {
            try fm.copyItem(at: dataURL, to: target)
        } catch {
            return "Échec de la sauvegarde : \(error.localizedDescription)"
        }
        refreshSnapshots()

        let done = hikes.filter { !$0.isPlanned }.count
        let planned = hikes.count - done
        let time = Date().timeText
        return """
        Sauvegarde créée à \(time).

        Contenu : la liste de tes \(hikes.count) randonnées (\(done) faites, \(planned) prévues) avec toutes leurs informations : cotation, distance, dénivelés, durée, météo, accompagnants, remarques, ainsi que les noms des fichiers GPX et des dossiers photos.

        Non inclus : les photos, les vidéos et les fichiers GPX eux-mêmes. Ils restent dans leurs dossiers et ne sont pas copiés ici. Pour tout sauvegarder, utilise « Exporter une sauvegarde complète (zip) ».
        """
    }

    func restoreSnapshot(_ s: SnapshotInfo) -> String {
        guard let data = try? Data(contentsOf: s.url), let h = Self.decode(data) else {
            return "Cette sauvegarde est illisible."
        }
        guard backupCurrentFile(prefix: "randos.avant-restauration") else {
            return "Opération annulée : impossible de garder une copie de l'état actuel. Rien n'a été modifié."
        }
        guard replaceHikes(h) else { return Self.notSavedMessage }
        refreshSnapshots()
        return "Sauvegarde du \(s.label) restaurée : \(h.count) randonnée(s). L'état d'avant est gardé dans randos.avant-restauration-….json."
    }
    
    private func snapshotFiles() -> [(url: URL, date: Date, manual: Bool)] {
        let day = posixFormatter("yyyy-MM-dd")
        let full = posixFormatter("yyyy-MM-dd-HHmmss")
        let files = (try? FileManager.default.contentsOfDirectory(
            at: snapshotRoot, includingPropertiesForKeys: nil)) ?? []
        return files.compactMap { url -> (url: URL, date: Date, manual: Bool)? in
            guard url.pathExtension == "json" else { return nil }
            let raw = url.deletingPathExtension().lastPathComponent
            guard raw.hasPrefix("randos-") else { return nil }
            let stamp = String(raw.dropFirst(7))
            if let d = full.date(from: stamp) { return (url, d, true) }
            if let d = day.date(from: stamp) { return (url, d, false) }
            return nil
        }
        .sorted { $0.date > $1.date }
    }

    private static func snapshotLabel(date: Date, manual: Bool) -> String {
        if manual { return date.shortDateTimeText }
        return "\(date.shortText) (auto)"
    }
    
    nonisolated private static func unzip(_ zip: URL, to dest: URL) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        p.arguments = ["-x", "-k", zip.path, dest.path]
        let err = Pipe()
        p.standardError = err
        p.standardOutput = FileHandle.nullDevice
        try p.run()
        let errData = err.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else {
            let msg = String(data: errData, encoding: .utf8) ?? ""
            throw RestoreError(message: msg.isEmpty ? "Décompression impossible." : msg)
        }
    }

    private static func findContentRoot(in dir: URL) -> URL? {
        let fm = FileManager.default
        if fm.fileExists(atPath: dir.appendingPathComponent("randos.json").path) { return dir }
        let subs = (try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil,
                                                options: [.skipsHiddenFiles])) ?? []
        return subs.first {
            $0.lastPathComponent != "__MACOSX"
                && fm.fileExists(atPath: $0.appendingPathComponent("randos.json").path)
        }
    }

    func prepareZipRestore(_ zip: URL) async throws -> ZipRestorePlan {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory
            .appendingPathComponent("WildHiki-restore-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        do {
            try await Task.detached(priority: .userInitiated) {
                try Self.unzip(zip, to: tmp)
            }.value

            guard let content = Self.findContentRoot(in: tmp) else {
                throw RestoreError(message: "Ce zip ne contient pas de fichier randos.json : ce n'est pas une sauvegarde complète de WildHiki.")
            }
            guard let data = try? Data(contentsOf: content.appendingPathComponent("randos.json")),
                  let h = Self.decode(data) else {
                throw RestoreError(message: "Le fichier randos.json contenu dans le zip est illisible.")
            }
            let media = (try? fm.contentsOfDirectory(
                at: content.appendingPathComponent("Medias"), includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles])) ?? []
            let gpx = (try? fm.contentsOfDirectory(
                at: content.appendingPathComponent("GPX"), includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles])) ?? []
            return ZipRestorePlan(
                tempDir: tmp, contentRoot: content, hikes: h,
                mediaFolders: media.count,
                gpxFiles: gpx.filter { $0.pathExtension.lowercased() == "gpx" }.count)
        } catch {
            try? fm.removeItem(at: tmp)
            throw error
        }
    }

    func discardZipRestore(_ plan: ZipRestorePlan) {
        try? FileManager.default.removeItem(at: plan.tempDir)
    }

    func applyZipRestore(_ plan: ZipRestorePlan) -> String {
        let fm = FileManager.default
        defer { try? fm.removeItem(at: plan.tempDir) }

        guard backupCurrentFile(prefix: "randos.avant-restauration") else {
            return "Opération annulée : impossible de garder une copie de l'état actuel. Rien n'a été modifié."
        }
        
        guard replaceHikes(plan.hikes) else { return Self.notSavedMessage }

        let addedMedia = mergeFolder(plan.contentRoot.appendingPathComponent("Medias"), into: mediaRoot)
        let addedGPX = mergeFolder(plan.contentRoot.appendingPathComponent("GPX"), into: gpxRoot)

        refreshSnapshots()

        return """
        Restauration terminée : \(plan.hikes.count) randonnée(s) rechargée(s).

        Fichiers ajoutés depuis le zip : \(addedMedia) photo(s)/vidéo(s) et \(addedGPX) GPX manquants. Les fichiers déjà présents n'ont pas été touchés.

        L'ancienne liste est gardée dans randos.avant-restauration-….json (dossier MesRandos).
        """
    }

    private func mergeFolder(_ src: URL, into dst: URL) -> Int {
        let fm = FileManager.default
        guard fm.fileExists(atPath: src.path) else { return 0 }
        try? fm.createDirectory(at: dst, withIntermediateDirectories: true)
        var added = 0
        let items = (try? fm.contentsOfDirectory(at: src, includingPropertiesForKeys: [.isDirectoryKey],
                                                 options: [.skipsHiddenFiles])) ?? []
        for item in items {
            let target = dst.appendingPathComponent(item.lastPathComponent)
            let isDir = (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
            if isDir {
                added += mergeFolder(item, into: target)
            } else if !fm.fileExists(atPath: target.path) {
                if (try? fm.copyItem(at: item, to: target)) != nil { added += 1 }
            }
        }
        return added
    }
    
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

    private func backupCurrentFile(prefix: String) -> Bool {
        let fm = FileManager.default
        guard fm.fileExists(atPath: dataURL.path) else { return true }
        let copy = root.appendingPathComponent("\(prefix)-\(Date().fileStampText).json")
        do {
            try fm.copyItem(at: dataURL, to: copy)
            return true
        } catch {
            return false
        }
    }

    func restoreLatestSnapshot() -> String {
        guard let snap = latestValidSnapshot() else { return "Aucune sauvegarde valide trouvée." }
        guard backupCurrentFile(prefix: "randos.corrompu") else {
            return "Opération annulée : impossible de garder une copie du fichier abîmé. Rien n'a été modifié."
        }
        guard replaceHikes(snap.hikes) else { return Self.notSavedMessage }
        return "Sauvegarde du \(snap.date) restaurée : \(snap.hikes.count) randonnée(s). Le fichier abîmé a été gardé (randos.corrompu-….json)."
    }

    func reconstructFromFiles() async -> String {
        guard backupCurrentFile(prefix: "randos.corrompu") else {
            return "Opération annulée : impossible de garder une copie du fichier abîmé. Rien n'a été modifié."
        }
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
        guard replaceHikes(rebuilt) else { return Self.notSavedMessage }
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
                failed.append(url.lastPathComponent)
            }
        }
        if !failed.isEmpty {
            errorMessage = "Ces fichiers n'ont pas pu être copiés : \(failed.joined(separator: ", ")). Il peut manquer de la place sur le disque."
        }
        return copied
    }
    
    private func uniqueURL(for name: String, in dir: URL) -> URL {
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
            errorMessage = "Le fichier GPX n'a pas pu être copié : \(error.localizedDescription)"
            return nil
        }
        return target.lastPathComponent
    }

    // MARK: Sauvegarde

    nonisolated static func makeZip(of folder: URL, to dest: URL) throws {
        var coordError: NSError?
        var outcome: Result<Void, Error> = .failure(CocoaError(.fileWriteUnknown))
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading,
                                       error: &coordError) { zipURL in
            do {
                try? FileManager.default.removeItem(at: dest)
                try FileManager.default.copyItem(at: zipURL, to: dest)
                outcome = .success(())
            } catch {
                outcome = .failure(error)
            }
        }
        if let coordError { throw coordError }
        try outcome.get()
    }
}
