import SwiftUI
import MapKit

enum RouteMapStyle: String, CaseIterable, Identifiable {
    case plan = "Plan"
    case swisstopo = "swisstopo"
    case sentiers = "Sentiers"
    var id: String { rawValue }
}

extension RouteMapStyle {
    /// Remplace les tuiles actuelles de la carte par celles de ce style.
    func apply(to map: MKMapView) {
        map.removeOverlays(map.overlays.filter { $0 is MKTileOverlay })
        for layer in tileLayers {
            map.addOverlay(layer, level: .aboveRoads)
        }
    }
    
    private var tileLayers: [MKTileOverlay] {
        switch self {
        case .plan:
            return []
        case .swisstopo:
            return [Self.tile("ch.swisstopo.pixelkarte-farbe", "jpeg", replace: true)]
        case .sentiers:
            return [Self.tile("ch.swisstopo.pixelkarte-grau", "jpeg", replace: true),
                    Self.tile("ch.swisstopo.swisstlm3d-wanderwege", "png", replace: false)]
        }
    }
    
    private static func tile(_ layer: String, _ ext: String, replace: Bool) -> MKTileOverlay {
        let t = MKTileOverlay(urlTemplate:
                                "https://wmts.geo.admin.ch/1.0.0/\(layer)/default/current/3857/{z}/{x}/{y}.\(ext)")
        t.canReplaceMapContent = replace
        t.maximumZ = 18
        return t
    }
}
