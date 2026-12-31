import SwiftUI
import MapKit

struct HikeMapSheet: View {
    @Environment(\.dismiss) private var dismiss
    let hike: Hike
    let route: [CLLocationCoordinate2D]
    let profile: [ProfilePoint]
    let kmMarks: [KmMark]
    
    @AppStorage("mapStyle") private var mapStyle: RouteMapStyle = .swisstopo
    @AppStorage("showKm") private var showKm = true
    @State private var recenter = 0
    @State private var hoverPoint: ProfilePoint?
    
    private var summit: ProfilePoint? { profile.max(by: { $0.ele < $1.ele }) }
    
    private var summitLabel: String? {
        guard let s = summit else { return nil }
        var text = metersText(s.ele)
        if let t = s.time { text += " · " + t.formatted(date: .omitted, time: .shortened) }
        return text
    }
    
    private func label(for p: ProfilePoint) -> String {
        var text = "\(numberText(p.km, maxDecimals: 1)) km · \(metersText(p.ele))"
        if let t = p.time { text += " · " + t.formatted(date: .omitted, time: .shortened) }
        return text
    }
    
    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            RouteMapView(coordinates: route,
                         kmMarks: showKm ? kmMarks : [],
                         style: mapStyle,
                         recenter: recenter,
                         highlight: hoverPoint?.coord,
                         highlightLabel: hoverPoint.map { label(for: $0) },
                         lineColor: Cotation.nsColor(forLevel: hike.topLevel),
                         emphasized: true,
                         summit: summit,
                         summitLabel: summitLabel,
                         profile: profile,
                         onHover: { hoverPoint = $0 })
            if profile.count > 1 { profileCard }
        }
        .frame(width: 1100, height: 780)
    }
    
    private var header: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 6) {
                Label(hike.name, systemImage: "map")
                    .font(.title2.bold())
                    .lineLimit(1)
                HStack(spacing: 14) {
                    StatChip(icon: "point.topleft.down.to.point.bottomright.curvepath",
                             value: hike.distanceText, color: .blue)
                    StatChip(icon: "arrow.up.right", value: hike.ascentText)
                    StatChip(icon: "arrow.down.right", value: hike.descentText, color: .orange)
                    StatChip(icon: "clock", value: hike.durationText, color: .gray)
                }
            }
            Spacer(minLength: 12)
            HoverSegmentedControl(options: RouteMapStyle.allCases, selection: $mapStyle) { $0.rawValue }
                .frame(width: 250)
            ViewerIconButton(icon: "scope", help: "Recentrer sur l'itinéraire",
                             hoverColor: .primary, onLight: true) {
                recenter += 1
            }
            ViewerIconButton(icon: showKm ? "ruler.fill" : "ruler",
                             help: "Afficher ou masquer les repères kilométriques",
                             hoverColor: .primary, onLight: true) {
                showKm.toggle()
            }
            ViewerIconButton(icon: "xmark", help: "Fermer (Échap)",
                             hoverColor: .primary, onLight: true) {
                dismiss()
            }
                             .keyboardShortcut(.cancelAction)
        }
        .padding(16)
    }
    
    private var profileCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(systemName: "chart.xyaxis.line")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(HoverTheme.color)
                    .frame(width: 30, height: 30)
                    .background(HoverTheme.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                Text("Profil d'altitude").font(.headline)
            }
            ElevationProfileView(points: profile, hover: $hoverPoint)
                .frame(height: 140)
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
        .padding(14)
    }
}
