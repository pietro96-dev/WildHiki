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
}
