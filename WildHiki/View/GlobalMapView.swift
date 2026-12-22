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
    var hikeID = UUID()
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
    let highlight: Set<UUID>
    let focus: [UUID]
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
        c.highlight = highlight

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
                p.hikeID = l.id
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
            c.fit(map, to: rect, bottomPadding: 50, animated: false)
        }

        if c.style != style { c.applyStyle(style, on: map) }

        if c.appliedHighlight != highlight {
            c.appliedHighlight = highlight
            c.refreshLineStyles(on: map)
        }

        let focusKey = focus.map(\.uuidString).joined()
        if c.focusKey != focusKey {
            c.focusKey = focusKey
            if !focus.isEmpty {
                c.focusOn(focus, lines: lines, clusters: clusters, map: map)
            }
        }

        if c.recenterValue != recenter {
            c.recenterValue = recenter
            c.fit(map, to: c.rect, bottomPadding: 50, animated: true)
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var signature = ""
        var recenterValue = 0
        var rect = MKMapRect.null
        var style: RouteMapStyle?
        var highlight: Set<UUID> = []
        var appliedHighlight: Set<UUID> = []
        var focusKey = ""
        var onSelect: ([UUID]) -> Void = { _ in }

        func fit(_ map: MKMapView, to rect: MKMapRect, bottomPadding: CGFloat, animated: Bool) {
            guard !rect.isNull else { return }
            if rect.size.width < 2000 && rect.size.height < 2000 {
                let center = MKMapPoint(x: rect.midX, y: rect.midY).coordinate
                map.setRegion(MKCoordinateRegion(center: center,
                                                 latitudinalMeters: 6000,
                                                 longitudinalMeters: 6000),
                              animated: animated)
            } else {
                map.setVisibleMapRect(rect,
                                      edgePadding: NSEdgeInsets(top: 50, left: 50,
                                                                bottom: bottomPadding, right: 50),
                                      animated: animated)
            }
        }

        func focusOn(_ ids: [UUID], lines: [HikeLine], clusters: [StartCluster], map: MKMapView) {
            var r = MKMapRect.null
            for l in lines where ids.contains(l.id) && l.coords.count > 1 {
                r = r.union(MKPolyline(coordinates: l.coords, count: l.coords.count).boundingMapRect)
            }
            for cl in clusters where cl.hikeIDs.contains(where: { ids.contains($0) }) {
                let pt = MKMapPoint(cl.coord)
                r = r.union(MKMapRect(x: pt.x, y: pt.y, width: 0, height: 0))
            }
            fit(map, to: r, bottomPadding: 190, animated: true)
        }

        func applyStyle(_ style: RouteMapStyle, on map: MKMapView) {
            self.style = style
            style.apply(to: map)
        }

        private func styleLine(_ r: MKPolylineRenderer, for line: HikePolyline) {
            let isHighlighted = highlight.contains(line.hikeID)
            let dimmed = !highlight.isEmpty && !isHighlighted
            r.strokeColor = Cotation.nsColor(forLevel: line.level)
                .withAlphaComponent(dimmed ? 0.25 : 0.9)
            r.lineWidth = isHighlighted ? 5 : 3
            r.lineDashPattern = line.planned ? [6, 5] : nil
        }

        func refreshLineStyles(on map: MKMapView) {
            for case let line as HikePolyline in map.overlays {
                guard let r = map.renderer(for: line) as? MKPolylineRenderer else { continue }
                styleLine(r, for: line)
                r.setNeedsDisplay()
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tile = overlay as? MKTileOverlay { return MKTileOverlayRenderer(tileOverlay: tile) }
            guard let line = overlay as? HikePolyline else { return MKOverlayRenderer(overlay: overlay) }
            let r = MKPolylineRenderer(polyline: line)
            styleLine(r, for: line)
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
    @State private var hoveredID: UUID?
    
    enum Status: String, CaseIterable {
        case all = "Toutes"
        case done = "Faites"
        case planned = "Prévues"
    }

    @State private var status: Status = .all
    @State private var showLegend = false

    private var years: [Int] {
        Set(store.hikes.map { Calendar.current.component(.year, from: $0.date) }).sorted(by: >)
    }
    
    private var periodOptions: [Int?] { [nil] + years.map { Optional($0) } }

    private var visible: [Hike] {
        store.hikes.filter { h in
            if let y = year, Calendar.current.component(.year, from: h.date) != y { return false }
            switch status {
            case .all: return true
            case .done: return !h.isPlanned
            case .planned: return h.isPlanned
            }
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
    
    private var highlightIDs: Set<UUID> {
        if let hoveredID { return [hoveredID] }
        return Set(selectedIDs)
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
                    GlobalMapView(lines: ln, clusters: cl, style: mapStyle, recenter: recenter,
                                  highlight: highlightIDs, focus: selectedIDs) { ids in
                        selectedIDs = ids
                    }
                    if located == 0 {
                        emptyState.frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    if !selectedIDs.isEmpty { selectionCard }
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if showLegend && !loading { legendCard }
            }
        }
        .frame(width: 1100, height: 680)
        .background {
            Button("") { toggleLegend() }
                .keyboardShortcut("i", modifiers: [])
                .opacity(0)
                .allowsHitTesting(false)
                .frame(width: 0, height: 0)
        }
        .task { await loadTracks() }
        .onChange(of: year) { selectedIDs = [] }
        .onChange(of: status) { selectedIDs = [] }
        .onChange(of: selectedIDs) { hoveredID = nil }
    }

    private func toggleLegend() {
        withAnimation(.easeOut(duration: 0.15)) { showLegend.toggle() }
    }

    private func header(summary: String) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Label("Carte", systemImage: "map").font(.title2.bold())
                Text(summary).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 12)
            HoverMenu(options: periodOptions, selection: $year, icon: "calendar") { y in
                y.map { String($0) } ?? "Toutes les années"
            }
            .help("Choisir la période")
            HoverSegmentedControl(options: Status.allCases, selection: $status) { $0.rawValue }
                .frame(width: 180)
                .help("Afficher les randonnées faites, prévues, ou toutes")
            HoverSegmentedControl(options: RouteMapStyle.allCases, selection: $mapStyle) { $0.rawValue }
                .frame(width: 250)
            ViewerIconButton(icon: "scope", help: "Recentrer sur toutes les randonnées",
                             hoverColor: .primary, onLight: true) {
                recenter += 1
            }
            ViewerIconButton(icon: showLegend ? "info.circle.fill" : "info.circle",
                             help: showLegend ? "Masquer la légende (I)" : "Afficher la légende (I)",
                             hoverColor: .primary, onLight: true) {
                toggleLegend()
            }
            ViewerIconButton(icon: "xmark", help: "Fermer (Échap)",
                             hoverColor: .primary, onLight: true) {
                dismiss()
            }
            .keyboardShortcut(.cancelAction)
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
                ViewerIconButton(icon: "xmark", help: "Fermer",
                                 hoverColor: .primary, size: 26, onLight: true) {
                    selectedIDs = []
                }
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
                            Text("\(h.date.shortText) · \(h.distanceText)")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "chevron.right")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                    .hoverHighlight()
                    .padding(.horizontal, -5)
                }
                .buttonStyle(.plain)
                .onHover { hoveredID = $0 ? h.id : nil }
            }
        }
        .padding(12)
        .frame(width: 340)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
        .padding(12)
    }
    
    private func legendRow<Symbol: View>(_ text: String,
                                         @ViewBuilder symbol: () -> Symbol) -> some View {
        HStack(spacing: 10) {
            symbol().frame(width: 26, alignment: .center)
            Text(text).font(.callout)
        }
    }

    private var legendCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Légende").font(.headline)

            VStack(alignment: .leading, spacing: 6) {
                Text("Difficulté des repères et des tracés")
                    .font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 4) {
                    ForEach(Cotation.basic, id: \.self) { label in
                        Text(label)
                            .font(.caption2.bold())
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Cotation.color(for: label), in: Capsule())
                            .foregroundStyle(Cotation.textColor(for: label))
                    }
                }
            }

            legendRow("Plusieurs randonnées au même départ") {
                Text("3")
                    .font(.caption2.bold())
                    .foregroundStyle(.white)
                    .frame(width: 18, height: 18)
                    .background(Color(nsColor: .systemPurple), in: Circle())
            }
            legendRow("Randonnée faite") {
                Capsule().fill(Color.secondary).frame(width: 22, height: 3)
            }
            legendRow("Randonnée prévue") {
                Path { p in
                    p.move(to: .zero)
                    p.addLine(to: CGPoint(x: 22, y: 0))
                }
                .stroke(Color.secondary, style: StrokeStyle(lineWidth: 3, dash: [6, 5]))
                .frame(width: 22, height: 3)
            }
        }
        .padding(14)
        .frame(width: 290, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
        .padding(12)
        .transition(.opacity)
    }

    private var emptyState: some View {
        let none = visible.isEmpty
        return VStack(spacing: 8) {
            Image(systemName: none ? "calendar.badge.exclamationmark" : "mappin.slash")
                .font(.largeTitle)
                .foregroundStyle(.secondary)
            Text(none ? "Aucune randonnée pour cette sélection" : "Aucune randonnée avec position")
                .font(.headline)
            Text(none
                 ? "Change la période ou le filtre Faites / Prévues."
                 : "Les \(visible.count) randonnée(s) de cette sélection n'ont ni fichier GPX lisible, ni coordonnées de départ reconnues.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(24)
        .frame(maxWidth: 380)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
        .shadow(color: .black.opacity(0.15), radius: 8, y: 2)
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
