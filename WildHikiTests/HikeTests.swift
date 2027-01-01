import Testing
import Foundation
@testable import WildHiki
import CoreLocation

@MainActor
struct HikeTests {
    
    @Test func lesCantonsIgnorentLesSegmentsVides() {
        var h = Hike()
        
        h.canton = "Vaud/ "
        #expect(h.cantons == ["Vaud"])
        
        h.canton = "Vaud / Valais"
        #expect(h.cantons == ["Vaud", "Valais"])
        
        h.canton = " / "
        #expect(h.cantons.isEmpty)
    }
    
    @Test func laRechercheCouvreNomCantonAccompagnantsEtRemarque() {
        var h = Hike()
        h.name = "Col du Sanetsch"
        h.canton = "Valais"
        h.companions = "Julie et Marc"
        h.remark = "Neige tardive"
        
        #expect(h.matches(search: "sanetsch"))
        #expect(h.matches(search: "valais"))
        #expect(h.matches(search: "julie"))
        #expect(h.matches(search: "neige"))
        #expect(!h.matches(search: "Grimsel"))
    }
    
    @Test func laRechercheIgnoreMajusculesEtAccents() {
        var h = Hike()
        h.remark = "Été magnifique"
        #expect(h.matches(search: "ete"))
        #expect(h.matches(search: "MAGNIFIQUE"))
    }
    
    @Test func uneRechercheVideAfficheTout() {
        #expect(Hike().matches(search: ""))
        #expect(Hike().matches(search: "   "))
    }
    
    @Test func marmotteAfficheLesRandonneesAvecMarmottes() {
        var h = Hike()
        h.name = "Lac Noir"
        h.marmots = true
        
        #expect(h.matches(search: "marmotte"))
        #expect(h.matches(search: "Marmottes"))
        #expect(h.matches(search: "marmot"))
        
        h.marmots = false
        #expect(!h.matches(search: "marmotte"))
        
        h.marmots = true
        h.isPlanned = true
        #expect(!h.matches(search: "marmotte"))
    }
    
    @Test func marmotteNeCorrespondPasAuxRecherchesTropCourtes() {
        var h = Hike()
        h.marmots = true
        #expect(!h.matches(search: "m"))
        #expect(!h.matches(search: "mar"))
    }
    
    @Test func lesCoordonneesAcceptentLesNombresEntiers() {
        let a = coordinate(from: "46, 7")
        #expect(a?.latitude == 46)
        #expect(a?.longitude == 7)
        
        let b = coordinate(from: "(46.5, 7)")
        #expect(b?.latitude == 46.5)
        #expect(b?.longitude == 7)
        
        let c = coordinate(from: "46.5,7")
        #expect(c?.latitude == 46.5)
        #expect(c?.longitude == 7)
    }
    
    @Test func lesCoordonneesAvecVirguleDecimaleRestentReconnues() {
        let a = coordinate(from: "46,330880, 7,290696")
        #expect(a?.latitude == 46.33088)
        #expect(a?.longitude == 7.290696)
    }
    
    @Test func unSeulNombreNEstPasUnCouple() {
        #expect(coordinate(from: "46,9") == nil)
        #expect(coordinate(from: "46,9015") == nil)
        #expect(coordinate(from: "46.9015") == nil)
        #expect(coordinate(from: "abc, 7") == nil)
        #expect(coordinate(from: "46.5, 200") == nil)
    }
    
    @Test func lesChampsNumeriquesEnregistrentLaValeurAbsolue() {
        #expect(DecimalField.parse("-5.24") == 5.24)
        #expect(DecimalField.parse("-5,24") == 5.24)
        #expect(DecimalField.parse("5.24") == 5.24)
        #expect(DecimalField.parse("") == 0)
        #expect(DecimalField.parse("1.2.3") == nil)
    }
    
    @Test func lAffichageDesCoordonneesRetireLesParentheses() {
        #expect(coordinateDisplayText("(46.001361, 7.343110)") == "46.001361, 7.343110")
        #expect(coordinateDisplayText("46.9, 6.7") == "46.9, 6.7")
    }
    
    @Test func lAnneeEstCelleDeLaDate() {
        var h = Hike()
        h.date = ISO8601DateFormatter().date(from: "2026-06-15T12:00:00Z")!
        #expect(h.year == 2026)
    }
    
    @Test func demainEstDansLeFuturMaisPasAujourdHui() {
        var h = Hike()
        h.date = Calendar.current.date(byAdding: .day, value: 1, to: Date())!
        #expect(h.isInFuture)
        h.date = Date()
        #expect(!h.isInFuture)
    }
    
    @Test func lePremierEnregistrementFigeLeDossierDesPhotos() {
        var h = Hike()
        h.name = "Col"
        h.pinPhotoFolder()
        let folder = Hike.suggestedFolder(date: h.date, name: "Col")
        #expect(h.photoFolder == folder)
        h.name = "Autre"
        h.pinPhotoFolder()
        #expect(h.photoFolder == folder)
    }
    
    @Test func laCouvertureSeBasculeParNomDeFichier() {
        var h = Hike()
        h.toggleCover("a.jpg")
        #expect(h.coverFile == "a.jpg")
        h.toggleCover("b.jpg")
        #expect(h.coverFile == "b.jpg")
        h.toggleCover("b.jpg")
        #expect(h.coverFile == "")
    }
    
    @Test func laDateEtLeCantonSontSepares() {
        var h = Hike()
        h.canton = "Valais"
        #expect(h.dateAndCanton().hasSuffix(" · Valais"))
        h.canton = ""
        #expect(!h.dateAndCanton().contains("·"))
    }
    
    @Test func leFiltreDeStatutSelectionneLesRandonnees() {
        var planned = Hike()
        planned.isPlanned = true
        let done = Hike()
        #expect(StatusFilter.all.includes(planned) && StatusFilter.all.includes(done))
        #expect(StatusFilter.done.includes(done) && !StatusFilter.done.includes(planned))
        #expect(StatusFilter.planned.includes(planned) && !StatusFilter.planned.includes(done))
    }
    
    @Test func unTiretEtUnEspaceDebutentUneListeAPuces() {
        #expect(BulletList.continued(from: "", to: "- ") == "• ")
        #expect(BulletList.continued(from: "Début\n", to: "Début\n- ") == "Début\n• ")
    }
    
    @Test func entreeApresUnePuceCreeUneNouvellePuce() {
        #expect(BulletList.continued(from: "• un", to: "• un\n") == "• un\n• ")
    }
    
    @Test func entreeSurUnePuceVideTermineLaListe() {
        #expect(BulletList.continued(from: "• un\n• ", to: "• un\n• \n") == "• un\n")
    }
    
    @Test func lesSuppressionsEtLesLignesSansPuceNeChangentRien() {
        #expect(BulletList.continued(from: "• un\n• ", to: "• un\n•") == nil)
        #expect(BulletList.continued(from: "abc", to: "abc\n") == nil)
    }
    
    @Test func lAjoutDUnePuceVaALaLigne() {
        #expect(BulletList.adding(to: "") == "• ")
        #expect(BulletList.adding(to: "Texte") == "Texte\n• ")
        #expect(BulletList.adding(to: "Texte\n") == "Texte\n• ")
    }
}
