import Testing
import Foundation
@testable import WildHiki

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
}
