import Testing
import Foundation
@testable import WildHiki


//Attention : aucun test sur la suppression de fichiers. Tester en tant qu'utilisateur
@MainActor
struct HikeStoreTests {

    // MARK: Préparation

    private func makeRoot() -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("WildHikiTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func names(in dir: URL) -> [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: dir.path)) ?? []).sorted()
    }

    private func hike(_ name: String) -> Hike {
        var h = Hike()
        h.name = name
        return h
    }

    // MARK: Enregistrement et lecture

    @Test func sansFichierLaListeEstVideEtLEcritureEstActive() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = HikeStore(root: root)
        #expect(store.hikes.isEmpty)
        #expect(store.savingBlocked == false)
        #expect(store.recovery == nil)
    }

    @Test func uneRandonneeAjouteeEstRelueAuLancementSuivant() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let first = HikeStore(root: root)
        first.hikes.append(hike("Col du Sanetsch"))
        let second = HikeStore(root: root)
        #expect(second.hikes.map(\.name) == ["Col du Sanetsch"])
    }

    @Test func unFichierIllisibleBloqueLEcritureEtEstConserve() throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let file = root.appendingPathComponent("randos.json")
        try "ceci n'est pas du json".write(to: file, atomically: true, encoding: .utf8)

        let store = HikeStore(root: root)
        #expect(store.savingBlocked)
        #expect(store.recovery != nil)

        store.hikes.append(hike("Ne doit pas être écrite"))
        #expect(try String(contentsOf: file, encoding: .utf8) == "ceci n'est pas du json")
        #expect(store.hikes.isEmpty)
        #expect(store.errorMessage != nil)
    }

    // MARK: Copies de sécurité

    @Test func uneCopieQuotidienneEstCreeeAuLancement() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        HikeStore(root: root).hikes.append(hike("A"))
        let store = HikeStore(root: root)
        #expect(store.snapshots.count == 1)
        #expect(store.snapshots.first?.label.hasSuffix("(auto)") == true)
    }

    @Test func seulesLesSeptCopiesQuotidiennesLesPlusRecentesSontGardees() throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let snaps = root.appendingPathComponent("Sauvegardes", isDirectory: true)
        try FileManager.default.createDirectory(at: snaps, withIntermediateDirectories: true)
        try "[]".write(to: root.appendingPathComponent("randos.json"), atomically: true, encoding: .utf8)
        for day in 1...20 {
            let name = String(format: "randos-2020-01-%02d.json", day)
            try "[]".write(to: snaps.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }

        _ = HikeStore(root: root)

        let left = names(in: snaps)
        #expect(left.count == 7)
        #expect(!left.contains("randos-2020-01-01.json"))
        #expect(left.contains("randos-2020-01-20.json"))
    }

    @Test func uneCopieManuelleNEstJamaisSupprimeeParLeMenage() throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let snaps = root.appendingPathComponent("Sauvegardes", isDirectory: true)
        try FileManager.default.createDirectory(at: snaps, withIntermediateDirectories: true)
        try "[]".write(to: root.appendingPathComponent("randos.json"), atomically: true, encoding: .utf8)
        try "[]".write(to: snaps.appendingPathComponent("randos-2020-01-01-101010.json"),
                       atomically: true, encoding: .utf8)
        for day in 1...20 {
            let name = String(format: "randos-2020-02-%02d.json", day)
            try "[]".write(to: snaps.appendingPathComponent(name), atomically: true, encoding: .utf8)
        }

        _ = HikeStore(root: root)

        #expect(names(in: snaps).contains("randos-2020-01-01-101010.json"))
    }

    // MARK: Restauration

    @Test func restaurerUneCopieRetrouveLaListeEtGardeLEtatPrecedent() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        HikeStore(root: root).hikes.append(hike("A"))
        let store = HikeStore(root: root)
        store.hikes.append(hike("B"))
        guard let snap = store.snapshots.first else {
            Issue.record("Aucune copie trouvée")
            return
        }

        let message = store.restoreSnapshot(snap)

        #expect(message.hasPrefix("Sauvegarde du"))
        #expect(store.hikes.map(\.name) == ["A"])
        #expect(names(in: root).contains { $0.hasPrefix("randos.avant-restauration-") })
    }

    @Test func restaurerLaDerniereCopieApresCorruptionGardeLeFichierAbime() throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let first = HikeStore(root: root)
        first.hikes.append(hike("A"))
        first.hikes.append(hike("B"))
        _ = HikeStore(root: root)
        try "xx".write(to: root.appendingPathComponent("randos.json"), atomically: true, encoding: .utf8)

        let store = HikeStore(root: root)
        #expect(store.savingBlocked)
        _ = store.restoreLatestSnapshot()

        #expect(store.hikes.count == 2)
        #expect(store.savingBlocked == false)
        #expect(names(in: root).contains { $0.hasPrefix("randos.corrompu-") })
    }

    @Test func restaurerEstRefuseSiLaCopieDuFichierAbimeEchoue() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        HikeStore(root: root).hikes.append(hike("A"))
        _ = HikeStore(root: root)
        let file = root.appendingPathComponent("randos.json")
        try "xx".write(to: file, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)

        let store = HikeStore(root: root)
        let message = store.restoreLatestSnapshot()

        #expect(message.hasPrefix("Opération annulée"))
        #expect(store.savingBlocked)
        #expect(try String(contentsOf: file, encoding: .utf8) == "xx")
    }

    @Test func uneRestaurationEstRefuseeQuandLEnregistrementEstBloque() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        HikeStore(root: root).hikes.append(hike("A"))
        let store = HikeStore(root: root)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)
        store.hikes.append(hike("B"))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
        guard let snap = store.snapshots.first else {
            Issue.record("Aucune copie trouvée")
            return
        }

        let message = store.restoreSnapshot(snap)

        #expect(message.hasPrefix("Opération annulée"))
        #expect(store.hikes.map(\.name) == ["A"])
    }

    // MARK: Import de fichiers

    @Test func unGPXIdentiqueEstReutiliseEtUnGPXDifferentEstNumerote() throws {
        let root = makeRoot()
        let other = makeRoot()
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: other)
        }
        let store = HikeStore(root: root)
        let a = other.appendingPathComponent("trace.gpx")
        try "a".write(to: a, atomically: true, encoding: .utf8)
        #expect(store.importGPX(a) == "trace.gpx")
        #expect(store.importGPX(a) == "trace.gpx")

        let sub = other.appendingPathComponent("autre", isDirectory: true)
        try FileManager.default.createDirectory(at: sub, withIntermediateDirectories: true)
        let b = sub.appendingPathComponent("trace.gpx")
        try "b".write(to: b, atomically: true, encoding: .utf8)
        #expect(store.importGPX(b) == "trace 2.gpx")
    }

    @Test func lImportDeMediasIgnoreLesAutresFichiersEtNumeroteLesDoublons() throws {
        let root = makeRoot()
        let other = makeRoot()
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: other)
        }
        let store = HikeStore(root: root)
        var h = hike("Test")
        h.photoFolder = "Test"

        let one = other.appendingPathComponent("un", isDirectory: true)
        let two = other.appendingPathComponent("deux", isDirectory: true)
        try FileManager.default.createDirectory(at: one, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: two, withIntermediateDirectories: true)
        let p1 = one.appendingPathComponent("photo.jpg")
        let p2 = two.appendingPathComponent("photo.jpg")
        let note = one.appendingPathComponent("notes.txt")
        try "1".write(to: p1, atomically: true, encoding: .utf8)
        try "2".write(to: p2, atomically: true, encoding: .utf8)
        try "n".write(to: note, atomically: true, encoding: .utf8)

        _ = store.importMedia([p1, note], into: h)
        _ = store.importMedia([p2], into: h)

        #expect(names(in: store.folder(for: h)) == ["photo 2.jpg", "photo.jpg"])
    }
    
    // MARK: Échecs d'écriture

    @Test func unEchecDEcritureEstSignaleEtLeChangementAnnule() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        let store = HikeStore(root: root)
        #expect(store.errorMessage == nil)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)

        store.hikes.append(hike("A"))

        #expect(store.errorMessage != nil)
        #expect(store.writeFailed)
        #expect(store.hikes.isEmpty)
    }

    @Test func apresUnEchecLesModificationsSontRefusees() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        let store = HikeStore(root: root)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)
        store.hikes.append(hike("A"))
        store.errorMessage = nil
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)

        store.hikes.append(hike("B"))

        #expect(store.hikes.isEmpty)
        #expect(store.errorMessage != nil)
    }

    @Test func reessayerDebloqueQuandLeProblemeEstResolu() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        let store = HikeStore(root: root)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)
        store.hikes.append(hike("A"))
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)

        store.retrySaving()
        store.hikes.append(hike("B"))

        #expect(!store.writeFailed)
        #expect(store.hikes.map(\.name) == ["B"])
    }

    @Test func reessayerEchoueTantQueLeProblemePersiste() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        let store = HikeStore(root: root)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)
        store.hikes.append(hike("A"))

        store.retrySaving()

        #expect(store.writeFailed)
    }

    @Test func uneSuppressionEstRefuseeQuandLEnregistrementEchoue() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        let store = HikeStore(root: root)
        let a = hike("A")
        store.hikes.append(a)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)

        #expect(store.delete(a, trashFiles: false) == false)

        #expect(store.hikes.count == 1)
        #expect(store.writeFailed)
        #expect(store.errorMessage != nil)
    }
    
    @Test func uneSuppressionEstRefuseeQuandLEnregistrementEstDejaBloque() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        let store = HikeStore(root: root)
        let a = hike("A")
        store.hikes.append(a)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)
        store.hikes.append(hike("B"))
        store.errorMessage = nil

        #expect(store.delete(a, trashFiles: false) == false)

        #expect(store.hikes.map(\.name) == ["A"])
        #expect(store.errorMessage != nil)
    }
    
    @Test func uneSuppressionAvecCorbeilleEstRefuseeSiLeDossierNEstPasDeplacable() throws {
        let root = makeRoot()
        let medias = root.appendingPathComponent("Medias", isDirectory: true)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: medias.path)
            try? FileManager.default.removeItem(at: root)
        }
        let store = HikeStore(root: root)
        var h = hike("A")
        h.photoFolder = "A"
        store.hikes.append(h)
        let folder = store.folder(for: h)
        let photo = folder.appendingPathComponent("photo.jpg")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "1".write(to: photo, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: medias.path)

        #expect(store.delete(h, trashFiles: true) == false)
        #expect(store.hikes.count == 1)
        #expect(FileManager.default.fileExists(atPath: photo.path))
        #expect(store.errorMessage != nil)
    }

    @Test func uneSuppressionSansCorbeilleRetireLaRandonneeEtGardeLesFichiers() throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = HikeStore(root: root)
        var h = hike("A")
        h.photoFolder = "A"
        store.hikes.append(h)
        let folder = store.folder(for: h)
        let photo = folder.appendingPathComponent("photo.jpg")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "1".write(to: photo, atomically: true, encoding: .utf8)

        #expect(store.delete(h, trashFiles: false))
        #expect(store.hikes.isEmpty)
        #expect(FileManager.default.fileExists(atPath: photo.path))
    }

    @Test func uneEcritureReussieNeSignaleRien() {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        let store = HikeStore(root: root)
        store.hikes.append(hike("A"))
        #expect(store.errorMessage == nil)
    }
    
    @Test func unLancementSansDroitDEcritureGardeLaListe() throws {
        let root = makeRoot()
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: root.path)
            try? FileManager.default.removeItem(at: root)
        }
        let first = HikeStore(root: root)
        first.hikes.append(hike("A"))
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: root.path)

        let store = HikeStore(root: root)

        #expect(store.hikes.map(\.name) == ["A"])
        #expect(store.errorMessage == nil)
        #expect(store.writeFailed == false)
    }
    
    @Test func lesImportsEtLaCorbeilleSontRefusesQuandLesDonneesNeSontPasChargees() throws {
        let root = makeRoot()
        let other = makeRoot()
        defer {
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: other)
        }
        try "xx".write(to: root.appendingPathComponent("randos.json"), atomically: true, encoding: .utf8)
        let store = HikeStore(root: root)
        var h = hike("Test")
        h.photoFolder = "Test"
        let photo = other.appendingPathComponent("photo.jpg")
        let gpx = other.appendingPathComponent("trace.gpx")
        try "1".write(to: photo, atomically: true, encoding: .utf8)
        try "a".write(to: gpx, atomically: true, encoding: .utf8)

        #expect(store.importMedia([photo], into: h).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.folder(for: h).path))
        #expect(store.importGPX(gpx) == nil)
        #expect(store.removeMedia(photo) == false)
        #expect(FileManager.default.fileExists(atPath: photo.path))
        #expect(store.errorMessage != nil)
    }

    @Test func unFichierIllisibleRefuseLesModificationsMaisPermetLaReparation() throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try "xx".write(to: root.appendingPathComponent("randos.json"), atomically: true, encoding: .utf8)
        let store = HikeStore(root: root)

        #expect(store.canModify() == false)
        #expect(store.canRestore())
    }
    
    @Test func unImportDeMediasEstRefuseSiLeDossierNEstPasInscriptible() throws {
        let root = makeRoot()
        let other = makeRoot()
        let store = HikeStore(root: root)
        var h = hike("Test")
        h.photoFolder = "Test"
        let dest = store.folder(for: h)
        try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dest.path)
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: other)
        }
        let photo = other.appendingPathComponent("photo.jpg")
        try "1".write(to: photo, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: dest.path)

        #expect(store.importMedia([photo], into: h).isEmpty)
        #expect(names(in: dest).isEmpty)
        #expect(store.errorMessage != nil)
    }

    @Test func unImportDeGPXEstRefuseSiLeDossierNEstPasInscriptible() throws {
        let root = makeRoot()
        let other = makeRoot()
        let store = HikeStore(root: root)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: store.gpxRoot.path)
            try? FileManager.default.removeItem(at: root)
            try? FileManager.default.removeItem(at: other)
        }
        let gpx = other.appendingPathComponent("trace.gpx")
        try "a".write(to: gpx, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: store.gpxRoot.path)

        #expect(store.importGPX(gpx) == nil)
        #expect(names(in: store.gpxRoot).isEmpty)
        #expect(store.errorMessage != nil)
    }

    @Test func laCorbeilleEstRefuseeSiLeDossierNEstPasInscriptible() throws {
        let root = makeRoot()
        let store = HikeStore(root: root)
        var h = hike("Test")
        h.photoFolder = "Test"
        let folder = store.folder(for: h)
        let photo = folder.appendingPathComponent("photo.jpg")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try "1".write(to: photo, atomically: true, encoding: .utf8)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path)
            try? FileManager.default.removeItem(at: root)
        }
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)

        #expect(store.checkTrashable([photo]) == false)
        #expect(store.removeMedia(photo) == false)
        #expect(FileManager.default.fileExists(atPath: photo.path))
    }
    
    @Test func uneCopieQuotidienneImpossibleEstSignaleeAuLancement() throws {
        let root = makeRoot()
        let snaps = root.appendingPathComponent("Sauvegardes", isDirectory: true)
        try FileManager.default.createDirectory(at: snaps, withIntermediateDirectories: true)
        try "[]".write(to: root.appendingPathComponent("randos.json"), atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o555], ofItemAtPath: snaps.path)
        defer {
            try? FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: snaps.path)
            try? FileManager.default.removeItem(at: root)
        }

        let store = HikeStore(root: root)

        #expect(store.errorMessage != nil)
        #expect(names(in: snaps).isEmpty)
        #expect(store.writeFailed == false)
    }
    
    
    // MARK: Zip et reconstitution

    @Test func unZipExporteEtRestaureRetrouveLaListeEtLesFichiers() async throws {
        let source = makeRoot()
        let target = makeRoot()
        let zip = FileManager.default.temporaryDirectory
            .appendingPathComponent("WildHikiTests-\(UUID().uuidString).zip")
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: target)
            try? FileManager.default.removeItem(at: zip)
        }
        let a = HikeStore(root: source)
        var h = hike("Col")
        h.photoFolder = "Col"
        a.hikes.append(h)
        let photoDir = a.folder(for: h)
        try FileManager.default.createDirectory(at: photoDir, withIntermediateDirectories: true)
        try "1".write(to: photoDir.appendingPathComponent("photo.jpg"), atomically: true, encoding: .utf8)
        try "g".write(to: a.gpxRoot.appendingPathComponent("trace.gpx"), atomically: true, encoding: .utf8)

        try HikeStore.makeZip(of: source, to: zip)
        let b = HikeStore(root: target)
        let plan = try await b.prepareZipRestore(zip)
        let message = b.applyZipRestore(plan)

        #expect(message.hasPrefix("Restauration terminée"))
        #expect(b.hikes.map(\.name) == ["Col"])
        #expect(FileManager.default.fileExists(atPath: b.folder(for: h).appendingPathComponent("photo.jpg").path))
        #expect(FileManager.default.fileExists(atPath: b.gpxRoot.appendingPathComponent("trace.gpx").path))
    }

    @Test func laReconstructionRetrouveLesRandonneesDepuisLesDossiers() async throws {
        let root = makeRoot()
        defer { try? FileManager.default.removeItem(at: root) }
        try "xx".write(to: root.appendingPathComponent("randos.json"), atomically: true, encoding: .utf8)
        let store = HikeStore(root: root)
        #expect(store.savingBlocked)
        let folder = store.mediaRoot.appendingPathComponent("2026-05-01 Col du Sanetsch", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let message = await store.reconstructFromFiles()

        #expect(message.contains("reconstituée"))
        #expect(store.hikes.count == 1)
        #expect(store.hikes.first?.name == "Col du Sanetsch")
        #expect(store.hikes.first?.photoFolder == "2026-05-01 Col du Sanetsch")
        #expect(store.savingBlocked == false)
    }
}
