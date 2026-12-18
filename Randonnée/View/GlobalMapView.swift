import SwiftUI
import MapKit

// MARK: - Données

struct HikeLine: Identifiable {
    let id: UUID
    let coords: [CLLocationCoordinate2D]
    let level: Int
    let planned: Bool
}

struct StartCluster: Identifiable {
    let id: UUID
    let coord: CLLocationCoordinate2D
    let hikeIDs: [UUID]
    let level: Int
}

final class HikePolyline: MKPolyline {
    var level = 1
    var planned = false
}

final class StartAnnotation: MKPointAnnotation {
    var hikeIDs: [UUID] = []
    var level = 1
}

// MARK: - Carte

struct GlobalMapView: NSViewRepresentable {
    let lines: [HikeLine]
    let clusters: [StartCluster]
    let style: RouteMapStyle
    let recenter: Int
    var onSelectCluster: ([UUID]) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        return map
    }

    func updateNSView(_ map: MKMapView, context: Context) {
        let c = context.coordinator
        c.onSelect = onSelectCluster

        let signature = lines.map { $0.id.uuidString }.joined()
            + "|" + clusters.map { "\($0.id.uuidString)-\($0.hikeIDs.count)" }.joined()

        if c.signature != signature {
            c.signature = signature
            map.removeOverlays(map.overlays.filter { $0 is MKPolyline })
            map.removeAnnotations(map.annotations)

            var rect = MKMapRect.null
            for l in lines where l.coords.count > 1 {
                let p = HikePolyline(coordinates: l.coords, count: l.coords.count)
                p.level = l.level
                p.planned = l.planned
                map.addOverlay(p, level: .aboveLabels)
                rect = rect.union(p.boundingMapRect)
            }
            for cl in clusters {
                let a = StartAnnotation()
                a.coordinate = cl.coord
                a.hikeIDs = cl.hikeIDs
                a.level = cl.level
                map.addAnnotation(a)
                let pt = MKMapPoint(cl.coord)
                rect = rect.union(MKMapRect(x: pt.x, y: pt.y, width: 0, height: 0))
            }
            c.rect = rect
            c.fit(map, animated: false)
        }

        if c.style != style { c.applyStyle(style, on: map) }

        if c.recenterValue != recenter {
            c.recenterValue = recenter
            c.fit(map, animated: true)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var signature = ""
        var recenterValue = 0
        var rect = MKMapRect.null
        var style: RouteMapStyle?
        var onSelect: ([UUID]) -> Void = { _ in }

        func fit(_ map: MKMapView, animated: Bool) {
            guard !rect.isNull else { return }
            if rect.size.width < 2000 && rect.size.height < 2000 {
                let center = MKMapPoint(x: rect.midX, y: rect.midY).coordinate
                map.setRegion(MKCoordinateRegion(center: center,
                                                 latitudinalMeters: 6000,
                                                 longitudinalMeters: 6000),
                              animated: animated)
            } else {
                map.setVisibleMapRect(rect,
                                      edgePadding: NSEdgeInsets(top: 50, left: 50, bottom: 50, right: 50),
                                      animated: animated)
            }
        }

        func applyStyle(_ style: RouteMapStyle, on map: MKMapView) {
            self.style = style
            style.apply(to: map)
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tile = overlay as? MKTileOverlay { return MKTileOverlayRenderer(tileOverlay: tile) }
            guard let line = overlay as? HikePolyline else { return MKOverlayRenderer(overlay: overlay) }
            let r = MKPolylineRenderer(polyline: line)
            r.strokeColor = Cotation.nsColor(forLevel: line.level).withAlphaComponent(0.9)
            r.lineWidth = 3
            if line.planned { r.lineDashPattern = [6, 5] }
            return r
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let a = annotation as? StartAnnotation else { return nil }
            let v = (mapView.dequeueReusableAnnotationView(withIdentifier: "start") as? MKMarkerAnnotationView)
                ?? MKMarkerAnnotationView(annotation: a, reuseIdentifier: "start")
            v.annotation = a
            v.canShowCallout = false
            v.displayPriority = .required
            if a.hikeIDs.count > 1 {
                v.markerTintColor = .systemPurple
                v.glyphImage = nil
                v.glyphText = "\(a.hikeIDs.count)"
            } else {
                v.markerTintColor = Cotation.nsColor(forLevel: a.level)
                v.glyphText = nil
                v.glyphImage = NSImage(systemSymbolName: "figure.walk", accessibilityDescription: nil)
            }
            return v
        }

        func mapView(_ mapView: MKMapView, didSelect view: MKAnnotationView) {
            guard let a = view.annotation as? StartAnnotation else { return }
            onSelect(a.hikeIDs)
            mapView.deselectAnnotation(a, animated: false)
        }
    }
}

// MARK: - Fenêtre

struct GlobalMapSheet: View {
    @EnvironmentObject var store: HikeStore
    @Environment(\.dismiss) private var dismiss
    var onOpen: (UUID) -> Void

    @AppStorage("mapStyle") private var mapStyle: RouteMapStyle = .swisstopo
    @State private var year: Int?
    @State private var tracks: [UUID: [CLLocationCoordinate2D]] = [:]
    @State private var loading = true
    @State private var recenter = 0
    @State private var selectedIDs: [UUID] = []

    private var years: [Int] {
        Set(store.hikes.map { Calendar.current.component(.year, from: $0.date) }).sorted(by: >)
    }

    private var visible: [Hike] {
        store.hikes.filter { h in
            guard let y = year else { return true }
            return Calendar.current.component(.year, from: h.date) == y
        }
    }

    private static func parseCoord(_ s: String) -> CLLocationCoordinate2D? {
        let cleaned = s.trimmingCharacters(in: CharacterSet(charactersIn: "() "))
        let parts = cleaned.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        guard parts.count == 2, let lat = Double(parts[0]), let lon = Double(parts[1]),
              abs(lat) <= 90, abs(lon) <= 180 else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    private func start(of h: Hike) -> CLLocationCoordinate2D? {
        tracks[h.id]?.first ?? Self.parseCoord(h.start)
    }

    private var clusters: [StartCluster] {
        var groups: [(coord: CLLocationCoordinate2D, hikes: [Hike])] = []
        for h in visible {
            guard let c = start(of: h) else { continue }
            let loc = CLLocation(latitude: c.latitude, longitude: c.longitude)
            if let i = groups.firstIndex(where: {
                CLLocation(latitude: $0.coord.latitude, longitude: $0.coord.longitude).distance(from: loc) < 150
            }) {
                groups[i].hikes.append(h)
            } else {
                groups.append((c, [h]))
            }
        }
        return groups.map { g in
            StartCluster(id: g.hikes[0].id, coord: g.coord, hikeIDs: g.hikes.map(\.id),
                         level: g.hikes.map(\.topLevel).max() ?? 1)
        }
    }

    private var lines: [HikeLine] {
        visible.compactMap { h in
            guard let t = tracks[h.id] else { return nil }
            return HikeLine(id: h.id, coords: t, level: h.topLevel, planned: h.isPlanned)
        }
    }

    private var selected: [Hike] {
        visible.filter { selectedIDs.contains($0.id) }.sorted { $0.date > $1.date }
    }

    var body: some View {
        let cl = clusters
        let ln = lines
        let located = cl.reduce(0) { $0 + $1.hikeIDs.count }
        return VStack(spacing: 0) {
            header(summary: "\(visible.count) randonnée(s) · \(cl.count) point(s) de départ"
                   + (visible.count > located ? " · \(visible.count - located) sans position" : ""))
            Divider()
            ZStack(alignment: .bottomLeading) {
                if loading {
                    ProgressView("Lecture des GPX…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    GlobalMapView(lines: ln, clusters: cl, style: mapStyle, recenter: recenter) { ids in
                        selectedIDs = ids
                    }
                    if !selectedIDs.isEmpty { selectionCard }
                }
            }
        }
        .frame(width: 900, height: 680)
        .task { await loadTracks() }
        .onChange(of: year) { selectedIDs = [] }
    }

    private func header(summary: String) -> some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Label("Carte", systemImage: "map").font(.title2.bold())
                Text(summary).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Picker("Période", selection: $year) {
                Text("Toutes les années").tag(Int?.none)
                ForEach(years, id: \.self) { y in
                    Text(String(y)).tag(Optional(y))
                }
            }
            .frame(width: 200)
            Picker("", selection: $mapStyle) {
                ForEach(RouteMapStyle.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Button { recenter += 1 } label: { Image(systemName: "scope") }
                .help("Recentrer sur toutes les randonnées")
            Button("Fermer") { dismiss() }.keyboardShortcut(.cancelAction)
        }
        .padding(16)
    }

    private var selectionCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(selected.count > 1 ? "\(selected.count) randonnées au même départ"
                                        : "Départ de la randonnée")
                    .font(.headline)
                Spacer()
                Button { selectedIDs = [] } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
            ForEach(selected) { h in
                Button {
                    onOpen(h.id)
                    dismiss()
                } label: {
                    HStack(spacing: 10) {
                        Text(h.difficulty)
                            .font(.caption.bold())
                            .padding(.horizontal, 8).padding(.vertical, 2)
                            .background(Cotation.color(for: h.difficulty), in: Capsule())
                            .foregroundStyle(Cotation.textColor(for: h.difficulty))
                        VStack(alignment: .leading, spacing: 1) {
                            Text(h.name).lineLimit(1)
                            Text("\(h.date.shortText) · \(h.distanceText) · \(h.ascentText)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right").foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .frame(width: 340)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
        .padding(12)
    }

    private func loadTracks() async {
        let items: [(UUID, URL)] = store.hikes.compactMap { h in
            store.gpxURL(for: h).map { (h.id, $0) }
        }
        var out: [UUID: [CLLocationCoordinate2D]] = [:]
        for (id, url) in items {
            if let pts = await TrackCache.shared.coords(for: url) { out[id] = pts }
        }
        tracks = out
        loading = false
    }
}
