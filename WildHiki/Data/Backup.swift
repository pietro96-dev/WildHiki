import Foundation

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

extension HikeStore {
    
    // MARK: Copies automatiques
    
    private static let dailyCopiesToKeep = 7
    
    @discardableResult
    func dailySnapshot() -> Bool {
        guard !savingBlocked else { return false }
        let fm = FileManager.default
        guard fm.fileExists(atPath: dataURL.path) else { return false }
        let target = snapshotRoot.appendingPathComponent("randos-\(Date().fileDayText).json")
        let hasValidCopy = (try? Data(contentsOf: target)).flatMap(Self.decode) != nil
        var created = false
        if !hasValidCopy {
            try? fm.removeItem(at: target)
            do {
                try fm.copyItem(at: dataURL, to: target)
                created = true
            } catch {
                errorMessage = "La copie automatique du jour n'a pas pu être créée : \(error.localizedDescription)"
                return false
            }
        }
        for old in snapshotFiles().filter({ !$0.manual }).dropFirst(Self.dailyCopiesToKeep) {
            try? fm.removeItem(at: old.url)
        }
        return created
    }
    
    func snapshotFiles() -> [(url: URL, date: Date, manual: Bool)] {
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
    
    static func snapshotLabel(date: Date, manual: Bool) -> String {
        if manual { return date.shortDateTimeText }
        return "\(date.shortText) (auto)"
    }
    
    // MARK: Restauration
    
    func restoreSnapshot(_ s: SnapshotInfo) -> String {
        guard let data = try? Data(contentsOf: s.url), let h = Self.decode(data) else {
            return "Cette sauvegarde est illisible."
        }
        if let failure = replaceKeepingCopy(h, prefix: "randos.avant-restauration") { return failure }
        refreshSnapshots()
        return "Sauvegarde du \(s.label) restaurée : \(h.count) randonnée(s). L'état d'avant est gardé dans randos.avant-restauration-….json."
    }
    
    private func backupCurrentFile(prefix: String) -> Bool {
        let fm = FileManager.default
        guard fm.fileExists(atPath: dataURL.path) else { return true }
        let copy = uniqueURL(for: "\(prefix)-\(Date().fileStampText).json", in: root)
        return (try? fm.copyItem(at: dataURL, to: copy)) != nil
    }
    
    /// Remplace la liste après avoir gardé une copie du fichier actuel.
    /// Renvoie nil en cas de succès, sinon le message à afficher (rien n'a été modifié).
    func replaceKeepingCopy(_ list: [Hike], prefix: String) -> String? {
        guard !writeFailed else { return Self.notSavedMessage }
        guard backupCurrentFile(prefix: prefix) else {
            return "Opération annulée : impossible de garder une copie du fichier de données actuel. Rien n'a été modifié."
        }
        return replaceHikes(list) ? nil : Self.notSavedMessage
    }
    
    // MARK: Zip complet
    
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
        
        if let failure = replaceKeepingCopy(plan.hikes, prefix: "randos.avant-restauration") { return failure }
        
        var failed = 0
        let addedMedia = mergeFolder(plan.contentRoot.appendingPathComponent("Medias"), into: mediaRoot, failed: &failed)
        let addedGPX = mergeFolder(plan.contentRoot.appendingPathComponent("GPX"), into: gpxRoot, failed: &failed)
        
        refreshSnapshots()
        
        var message = """
        Restauration terminée : \(plan.hikes.count) randonnée(s) rechargée(s).
        
        Fichiers ajoutés depuis le zip : \(addedMedia) photo(s)/vidéo(s) et \(addedGPX) GPX manquants. Les fichiers déjà présents n'ont pas été touchés.
        
        L'ancienne liste est gardée dans randos.avant-restauration-….json (dossier MesRandos).
        """
        if failed > 0 {
            message += "\n\n\(failed) fichier(s) n'ont pas pu être ajoutés (place insuffisante ?). Refais la restauration depuis le même zip pour compléter."
        }
        return message
    }
    
    private func mergeFolder(_ src: URL, into dst: URL, failed: inout Int) -> Int {
        let fm = FileManager.default
        guard fm.fileExists(atPath: src.path) else { return 0 }
        try? fm.createDirectory(at: dst, withIntermediateDirectories: true)
        var added = 0
        let items = (try? fm.contentsOfDirectory(at: src, includingPropertiesForKeys: [.isDirectoryKey],
                                                 options: [.skipsHiddenFiles])) ?? []
        for item in items {
            let target = dst.appendingPathComponent(item.lastPathComponent)
            if (try? item.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                added += mergeFolder(item, into: target, failed: &failed)
            } else if !fm.fileExists(atPath: target.path) {
                do {
                    try fm.moveItem(at: item, to: target)
                    added += 1
                } catch {
                    failed += 1
                }
            }
        }
        return added
    }
    
    // MARK: Export
    
    nonisolated static func makeZip(of folder: URL, to dest: URL) throws {
        var coordError: NSError?
        var outcome: Result<Void, Error> = .failure(CocoaError(.fileWriteUnknown))
        NSFileCoordinator().coordinate(readingItemAt: folder, options: .forUploading,
                                       error: &coordError) { zipURL in
            let fm = FileManager.default
            let partial = dest.deletingLastPathComponent()
                .appendingPathComponent(".\(UUID().uuidString).partial")
            do {
                try fm.copyItem(at: zipURL, to: partial)
                if fm.fileExists(atPath: dest.path) {
                    _ = try fm.replaceItemAt(dest, withItemAt: partial)
                } else {
                    try fm.moveItem(at: partial, to: dest)
                }
                outcome = .success(())
            } catch {
                try? fm.removeItem(at: partial)
                outcome = .failure(error)
            }
        }
        if let coordError { throw coordError }
        try outcome.get()
    }
}
