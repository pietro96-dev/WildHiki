import Testing
import Foundation
@testable import WildHiki

// Ces tests vérifient des états (liste, fichiers, drapeaux), jamais le texte des messages.
// Les noms de fichiers et de dossiers écrits ici sont des promesses faites aux données existantes : ils ne doivent pas changer.
// Attention : aucun test ne met de vrais fichiers à la corbeille. Tester en tant qu'utilisateur.
@MainActor
struct HikeStoreTests {
    
    private let promisedDailyCopies = 7
    
    // MARK: Enregistrement et lecture
    
    @Test func sansFichierLaListeEstVideEtLEcritureEstActive() {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        #expect(store.hikes.isEmpty)
        #expect(store.savingBlocked == false)
        #expect(store.recovery == nil)
    }
    
    @Test func uneRandonneeAjouteeEstRelueAuLancementSuivant() {
        let sb = Sandbox(); defer { sb.cleanUp() }
        sb.makeStore().hikes.append(makeHike("Col du Sanetsch"))
        #expect(sb.makeStore().hikes.map(\.name) == ["Col du Sanetsch"])
    }
    
    @Test func uneEcritureReussieNeSignaleRien() {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        store.hikes.append(makeHike("A"))
        #expect(store.errorMessage == nil)
        #expect(store.writeFailed == false)
    }
    
    @Test func unFichierIllisibleBloqueLEcritureEtEstConserve() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.corruptDataFile()
        let original = try String(contentsOf: sb.dataFile, encoding: .utf8)
        
        let store = sb.makeStore()
        #expect(store.savingBlocked)
        #expect(store.recovery != nil)
        
        store.hikes.append(makeHike("Ne doit pas être écrite"))
        #expect(try String(contentsOf: sb.dataFile, encoding: .utf8) == original)
        #expect(store.hikes.isEmpty)
        #expect(store.errorMessage != nil)
    }
    
    @Test func unFichierIllisibleRefuseLesModificationsMaisPermetLaReparation() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.corruptDataFile()
        let store = sb.makeStore()
        #expect(store.canModify() == false)
        #expect(store.canRestore())
    }
    
    // MARK: Copies automatiques
    
    @Test func uneCopieQuotidienneEstCreeeAuLancement() {
        let sb = Sandbox(); defer { sb.cleanUp() }
        sb.makeStore().hikes.append(makeHike("A"))
        let store = sb.makeStore()
        #expect(sb.names(in: sb.snapshotsDir).count == 1)
        #expect(store.snapshots.count == 1)
        #expect(store.snapshots.first?.count == 1)
    }
    
    @Test func uneCopieEstCreeeUneSeuleFoisParJourQuandLAppResteOuverte() {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        store.hikes.append(makeHike("A"))
        
        #expect(store.dailySnapshot())
        #expect(store.dailySnapshot() == false)
        #expect(sb.names(in: sb.snapshotsDir).count == 1)
    }
    
    @Test func aucuneCopieNEstFaiteQuandLesDonneesNeSontPasChargees() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.corruptDataFile()
        let store = sb.makeStore()
        
        #expect(store.dailySnapshot() == false)
        #expect(sb.names(in: sb.snapshotsDir).isEmpty)
    }
    
    @Test func seulesLesCopiesQuotidiennesLesPlusRecentesSontGardees() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.write("[]", to: sb.dataFile)
        for day in 1...20 {
            try sb.write("[]", to: sb.snapshotsDir
                .appendingPathComponent(String(format: "randos-2020-01-%02d.json", day)))
        }
        
        _ = sb.makeStore()
        
        let left = sb.names(in: sb.snapshotsDir)
        #expect(left.count == promisedDailyCopies)
        #expect(!left.contains("randos-2020-01-01.json"))
        #expect(left.contains("randos-2020-01-20.json"))
    }
    
    @Test func uneCopieManuelleNEstJamaisSupprimeeParLeMenage() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.write("[]", to: sb.dataFile)
        try sb.write("[]", to: sb.snapshotsDir.appendingPathComponent("randos-2020-01-01-101010.json"))
        for day in 1...20 {
            try sb.write("[]", to: sb.snapshotsDir
                .appendingPathComponent(String(format: "randos-2020-02-%02d.json", day)))
        }
        
        _ = sb.makeStore()
        
        #expect(sb.names(in: sb.snapshotsDir).contains("randos-2020-01-01-101010.json"))
    }
    
    @Test(.permissionsEnforced) func uneCopieQuotidienneImpossibleEstSignaleeAuLancement() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.write("[]", to: sb.dataFile)
        _ = sb.makeStore()
        for name in sb.names(in: sb.snapshotsDir) {
            try FileManager.default.removeItem(at: sb.snapshotsDir.appendingPathComponent(name))
        }
        try sb.lock(sb.snapshotsDir)
        
        let store = sb.makeStore()
        
        #expect(store.errorMessage != nil)
        #expect(sb.names(in: sb.snapshotsDir).isEmpty)
        #expect(store.writeFailed == false)
    }
    
    // MARK: Restauration d'une copie
    
    @Test func restaurerUneCopieRetrouveLaListeEtGardeLEtatPrecedent() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.writeSnapshot([makeHike("A")])
        let store = sb.makeStore()
        store.hikes.append(makeHike("B"))
        let snap = try #require(store.snapshots.first)
        
        _ = store.restoreSnapshot(snap)
        
        #expect(store.hikes.map(\.name) == ["A"])
        #expect(sb.names(in: sb.root).contains { $0.hasPrefix("randos.avant-restauration-") })
    }
    
    @Test func restaurerLaDerniereCopieApresCorruptionGardeLeFichierAbime() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.writeSnapshot([makeHike("A"), makeHike("B")])
        try sb.corruptDataFile()
        let store = sb.makeStore()
        #expect(store.savingBlocked)
        
        _ = store.restoreLatestSnapshot()
        
        #expect(store.hikes.count == 2)
        #expect(store.savingBlocked == false)
        #expect(sb.names(in: sb.root).contains { $0.hasPrefix("randos.corrompu-") })
    }
    
    @Test(.permissionsEnforced) func restaurerEstRefuseSiLaCopieDuFichierAbimeEchoue() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.writeSnapshot([makeHike("A")])
        try sb.corruptDataFile()
        let original = try String(contentsOf: sb.dataFile, encoding: .utf8)
        try sb.lock(sb.root)
        
        let store = sb.makeStore()
        _ = store.restoreLatestSnapshot()
        
        #expect(store.savingBlocked)
        #expect(store.hikes.isEmpty)
        #expect(try String(contentsOf: sb.dataFile, encoding: .utf8) == original)
    }
    
    @Test(.permissionsEnforced) func uneRestaurationEstRefuseeQuandLEnregistrementEchoue() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        store.hikes.append(makeHike("A"))
        try sb.lock(sb.root)
        store.hikes.append(makeHike("B"))
        try sb.unlock(sb.root)
        try sb.writeSnapshot([makeHike("Y"), makeHike("Z")])
        store.refreshSnapshots()
        let snap = try #require(store.snapshots.first { $0.count == 2 })
        
        _ = store.restoreSnapshot(snap)
        
        #expect(store.hikes.map(\.name) == ["A"])
    }
    
    // MARK: Zip complet et reconstitution
    
    @Test func unZipCompletRestaureLaListeEtLesFichiersDansUnDossierVide() async throws {
        let source = Sandbox(), target = Sandbox()
        defer { source.cleanUp(); target.cleanUp() }
        let a = source.makeStore()
        var h = makeHike("Col")
        h.photoFolder = "Col"
        h.gpxFile = "trace.gpx"
        a.hikes.append(h)
        try source.write("1", to: a.folder(for: h).appendingPathComponent("photo.jpg"))
        try source.write("g", to: source.gpxDir.appendingPathComponent("trace.gpx"))
        let zip = target.externalDir.appendingPathComponent("sauvegarde.zip")
        try target.makeZip(of: source.root, to: zip)
        
        let b = target.makeStore()
        let plan = try await b.prepareZipRestore(zip)
        _ = b.applyZipRestore(plan)
        
        #expect(b.hikes.map(\.name) == ["Col"])
        #expect(FileManager.default.fileExists(
            atPath: b.folder(for: h).appendingPathComponent("photo.jpg").path))
        #expect(FileManager.default.fileExists(
            atPath: target.gpxDir.appendingPathComponent("trace.gpx").path))
    }
    
    @Test func unZipQuiNEstPasUneSauvegardeEstRefuseSansRienModifier() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        store.hikes.append(makeHike("A"))
        try sb.write("x", to: sb.externalDir.appendingPathComponent("contenu/note.txt"))
        let zip = sb.externalDir.appendingPathComponent("autre.zip")
        try sb.makeZip(of: sb.externalDir.appendingPathComponent("contenu"), to: zip)
        
        do {
            _ = try await store.prepareZipRestore(zip)
            Issue.record("Un zip sans randos.json aurait dû être refusé.")
        } catch {
            #expect(error is RestoreError)
        }
        #expect(store.hikes.map(\.name) == ["A"])
    }
    
    @Test func laReconstructionRetrouveLesRandonneesDepuisLesDossiers() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.corruptDataFile()
        let store = sb.makeStore()
        #expect(store.savingBlocked)
        try FileManager.default.createDirectory(
            at: store.mediaRoot.appendingPathComponent("2026-05-01 Col du Sanetsch"),
            withIntermediateDirectories: true)
        
        _ = await store.reconstructFromFiles()
        
        #expect(store.hikes.count == 1)
        #expect(store.hikes.first?.name == "Col du Sanetsch")
        #expect(store.hikes.first?.photoFolder == "2026-05-01 Col du Sanetsch")
        #expect(store.savingBlocked == false)
        #expect(sb.names(in: sb.root).contains { $0.hasPrefix("randos.corrompu-") })
    }
    
    @Test func laReconstructionRetrouveUneRandonneeDepuisUnGPXSeul() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.corruptDataFile()
        let store = sb.makeStore()
        try sb.write("""
        <gpx><trk><trkseg>
        <trkpt lat="46.00" lon="7.0"><time>2026-05-01T08:00:00Z</time></trkpt>
        <trkpt lat="46.01" lon="7.0"><time>2026-05-01T09:00:00Z</time></trkpt>
        </trkseg></trk></gpx>
        """, to: sb.gpxDir.appendingPathComponent("trace.gpx"))
        
        _ = await store.reconstructFromFiles()
        
        #expect(store.hikes.count == 1)
        #expect(store.hikes.first?.gpxFile == "trace.gpx")
        #expect((store.hikes.first?.distanceKm ?? 0) > 1)
    }
    
    @Test func sansDossierNiGPXLaReconstructionNeChangeRien() async throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.corruptDataFile()
        let store = sb.makeStore()
        
        _ = await store.reconstructFromFiles()
        
        #expect(store.hikes.isEmpty)
        #expect(store.savingBlocked)
    }
    
    // MARK: Import de fichiers
    
    @Test func unGPXIdentiqueEstReutiliseEtUnGPXDifferentEstRenomme() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let a = sb.externalDir.appendingPathComponent("trace.gpx")
        let b = sb.externalDir.appendingPathComponent("autre/trace.gpx")
        try sb.write("a", to: a)
        try sb.write("b", to: b)
        
        let first = try #require(store.importGPX(a))
        #expect(store.importGPX(a) == first)
        let second = try #require(store.importGPX(b))
        
        #expect(second != first)
        #expect(Set(sb.names(in: store.gpxRoot)) == [first, second])
    }
    
    @Test func lImportDeMediasIgnoreLesAutresFichiersEtGardeLesDoublons() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        var h = makeHike("Test")
        h.photoFolder = "Test"
        let p1 = sb.externalDir.appendingPathComponent("un/photo.jpg")
        let p2 = sb.externalDir.appendingPathComponent("deux/photo.jpg")
        let note = sb.externalDir.appendingPathComponent("un/notes.txt")
        try sb.write("1", to: p1)
        try sb.write("2", to: p2)
        try sb.write("n", to: note)
        
        store.importMedia([p1, note], into: h)
        store.importMedia([p2], into: h)
        
        let folder = store.folder(for: h)
        let names = sb.names(in: folder)
        let contents = try names.map {
            try String(contentsOf: folder.appendingPathComponent($0), encoding: .utf8)
        }
        #expect(names.count == 2)
        #expect(!names.contains("notes.txt"))
        #expect(Set(contents) == ["1", "2"])
    }
    
    @Test func lesImportsEtLaCorbeilleSontRefusesQuandLesDonneesNeSontPasChargees() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        try sb.corruptDataFile()
        let store = sb.makeStore()
        var h = makeHike("Test")
        h.photoFolder = "Test"
        let photo = sb.externalDir.appendingPathComponent("photo.jpg")
        let gpx = sb.externalDir.appendingPathComponent("trace.gpx")
        try sb.write("1", to: photo)
        try sb.write("a", to: gpx)
        
        #expect(store.importMedia([photo], into: h).isEmpty)
        #expect(!FileManager.default.fileExists(atPath: store.folder(for: h).path))
        #expect(store.importGPX(gpx) == nil)
        #expect(store.removeMedia(photo) == false)
        #expect(FileManager.default.fileExists(atPath: photo.path))
        #expect(store.errorMessage != nil)
    }
    
    @Test(.permissionsEnforced) func unImportDeMediasEstRefuseSiLeDossierNEstPasInscriptible() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        var h = makeHike("Test")
        h.photoFolder = "Test"
        let dest = store.folder(for: h)
        try FileManager.default.createDirectory(at: dest, withIntermediateDirectories: true)
        let photo = sb.externalDir.appendingPathComponent("photo.jpg")
        try sb.write("1", to: photo)
        try sb.lock(dest)
        
        #expect(store.importMedia([photo], into: h).isEmpty)
        #expect(sb.names(in: dest).isEmpty)
        #expect(store.errorMessage != nil)
    }
    
    @Test(.permissionsEnforced) func unImportDeGPXEstRefuseSiLeDossierNEstPasInscriptible() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let gpx = sb.externalDir.appendingPathComponent("trace.gpx")
        try sb.write("a", to: gpx)
        try sb.lock(store.gpxRoot)
        
        #expect(store.importGPX(gpx) == nil)
        #expect(sb.names(in: store.gpxRoot).isEmpty)
        #expect(store.errorMessage != nil)
    }
    
    @Test(.permissionsEnforced) func laCorbeilleEstRefuseeSiLeDossierNEstPasInscriptible() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        var h = makeHike("Test")
        h.photoFolder = "Test"
        let folder = store.folder(for: h)
        let photo = folder.appendingPathComponent("photo.jpg")
        try sb.write("1", to: photo)
        try sb.lock(folder)
        
        #expect(store.checkTrashable([photo]) == false)
        #expect(store.removeMedia(photo) == false)
        #expect(FileManager.default.fileExists(atPath: photo.path))
    }
    
    // MARK: Échecs d'écriture
    
    @Test(.permissionsEnforced) func unEchecDEcritureEstSignaleEtLeChangementAnnule() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        try sb.lock(sb.root)
        
        store.hikes.append(makeHike("A"))
        
        #expect(store.errorMessage != nil)
        #expect(store.writeFailed)
        #expect(store.hikes.isEmpty)
    }
    
    @Test(.permissionsEnforced) func apresUnEchecLesModificationsSontRefusees() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        try sb.lock(sb.root)
        store.hikes.append(makeHike("A"))
        store.errorMessage = nil
        try sb.unlock(sb.root)
        
        store.hikes.append(makeHike("B"))
        
        #expect(store.hikes.isEmpty)
        #expect(store.errorMessage != nil)
    }
    
    @Test(.permissionsEnforced) func reessayerDebloqueQuandLeProblemeEstResolu() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        try sb.lock(sb.root)
        store.hikes.append(makeHike("A"))
        try sb.unlock(sb.root)
        
        store.retrySaving()
        store.hikes.append(makeHike("B"))
        
        #expect(!store.writeFailed)
        #expect(store.hikes.map(\.name) == ["B"])
    }
    
    @Test(.permissionsEnforced) func reessayerEchoueTantQueLeProblemePersiste() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        try sb.lock(sb.root)
        store.hikes.append(makeHike("A"))
        
        store.retrySaving()
        
        #expect(store.writeFailed)
    }
    
    @Test(.permissionsEnforced) func unLancementSansDroitDEcritureGardeLaListe() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        sb.makeStore().hikes.append(makeHike("A"))
        try sb.lock(sb.root)
        
        let store = sb.makeStore()
        
        #expect(store.hikes.map(\.name) == ["A"])
        #expect(store.errorMessage == nil)
        #expect(store.writeFailed == false)
    }
    
    // MARK: Suppression
    
    @Test(.permissionsEnforced) func uneSuppressionEstRefuseeQuandLEnregistrementEchoue() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let a = makeHike("A")
        store.hikes.append(a)
        try sb.lock(sb.root)
        
        #expect(store.delete(a, trashFiles: false) == false)
        
        #expect(store.hikes.count == 1)
        #expect(store.writeFailed)
        #expect(store.errorMessage != nil)
    }
    
    @Test(.permissionsEnforced) func uneSuppressionEstRefuseeQuandLEnregistrementEstDejaBloque() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        let a = makeHike("A")
        store.hikes.append(a)
        try sb.lock(sb.root)
        store.hikes.append(makeHike("B"))
        store.errorMessage = nil
        
        #expect(store.delete(a, trashFiles: false) == false)
        
        #expect(store.hikes.map(\.name) == ["A"])
        #expect(store.errorMessage != nil)
    }
    
    @Test(.permissionsEnforced) func uneSuppressionAvecCorbeilleEstRefuseeSiLeDossierNEstPasDeplacable() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        var h = makeHike("A")
        h.photoFolder = "A"
        store.hikes.append(h)
        let photo = store.folder(for: h).appendingPathComponent("photo.jpg")
        try sb.write("1", to: photo)
        try sb.lock(sb.mediaDir)
        
        #expect(store.delete(h, trashFiles: true) == false)
        
        #expect(store.hikes.count == 1)
        #expect(FileManager.default.fileExists(atPath: photo.path))
        #expect(store.errorMessage != nil)
    }
    
    @Test func uneSuppressionSansCorbeilleRetireLaRandonneeEtGardeLesFichiers() throws {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        var h = makeHike("A")
        h.photoFolder = "A"
        store.hikes.append(h)
        let photo = store.folder(for: h).appendingPathComponent("photo.jpg")
        try sb.write("1", to: photo)
        
        #expect(store.delete(h, trashFiles: false))
        #expect(store.hikes.isEmpty)
        #expect(FileManager.default.fileExists(atPath: photo.path))
    }
    
    @Test func unNomDeDossierRelatifNeSortJamaisDuDossierDesMedias() {
        let sb = Sandbox(); defer { sb.cleanUp() }
        let store = sb.makeStore()
        for name in [".", ".."] {
            var h = makeHike("Test")
            h.photoFolder = name
            let parent = store.folder(for: h).deletingLastPathComponent().standardizedFileURL.path
            #expect(parent == store.mediaRoot.standardizedFileURL.path)
        }
    }
}
