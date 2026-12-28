import SwiftUI
import QuickLookThumbnailing
import MapKit

struct HikeDetailView: View {
    @EnvironmentObject var store: HikeStore
    let hike: Hike

    @State private var files: [URL] = []
    @State private var viewerIndex: Int?
    @State private var route: [CLLocationCoordinate2D] = []
    @State private var profile: [ProfilePoint] = []
    @State private var kmMarks: [KmMark] = []
    @State private var hoverPoint: ProfilePoint?
    @State private var routeStatus = ""
    @State private var recenter = 0
    @State private var autoCover: String?
    @State private var reloadTask: Task<Void, Never>?
    @State private var showMapSheet = false
    @State private var isWide = true
    
    @AppStorage("mapStyle") private var mapStyle: RouteMapStyle = .swisstopo
    @AppStorage("thumbSize") private var thumbSize: Double = 130
    @AppStorage("mediaSort") private var mediaSort: MediaSort = .date
    @AppStorage("showKm") private var showKm = true
    @State private var copiedKey: String?

    private var columns: [GridItem] {
        [GridItem(.adaptive(minimum: thumbSize, maximum: thumbSize + 30), spacing: 2)]
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HikeHeroHeader(hike: hike) {
                    var h = hike
                    h.isPlanned = false
                    store.update(h)
                }

                if isWide {
                    HStack(alignment: .top, spacing: 24) {
                        infoGrid
                            .frame(maxWidth: .infinity, alignment: .leading)
                        VStack(spacing: 16) {
                            mapView
                                .frame(width: 340, height: 280)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            remarkBox
                        }
                        .frame(width: 340)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 16) {
                        infoGrid
                        mapView
                            .frame(maxWidth: .infinity)
                            .frame(height: 280)
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        remarkBox
                    }
                }

                profileSection

                Divider()

                mediaSection
            }
            .padding()
        }
        .dropDestination(for: URL.self) { urls, _ in
            store.importMedia(urls, into: hike); reload(); return true
        }
        .onGeometryChange(for: Bool.self) { $0.size.width >= 780 } action: { isWide = $0 }
        .onAppear(perform: reload)
        .onChange(of: mediaSort) { reload() }
        .onChange(of: hike) { reload() }
        .task(id: hike.gpxFile) { await loadRoute() }
        .sheet(isPresented: Binding(get: { viewerIndex != nil }, set: { if !$0 { viewerIndex = nil } }),
               onDismiss: reload) {
            MediaViewer(files: files, index: $viewerIndex,
                        isCover: { hike.coverFile == $0.lastPathComponent },
                        onToggleCover: { toggleCover($0) })
        }
        .sheet(isPresented: $showMapSheet) {
            HikeMapSheet(hike: hike, route: route, profile: profile, kmMarks: kmMarks)
        }
    }

    // MARK: Profil d'altitude

    @ViewBuilder
    private var profileSection: some View {
        if profile.count > 1 {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Image(systemName: "chart.xyaxis.line")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(HoverTheme.color)
                        .frame(width: 30, height: 30)
                        .background(HoverTheme.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                    Text("Profil d'altitude").font(.title3.bold())
                }
                ElevationProfileView(points: profile, hover: $hoverPoint)
                    .frame(height: 190)
            }
            .padding(14)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
        }
    }
    
    // MARK: Médias

    private var mediaSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Photos et vidéos (\(files.count))").font(.title3.bold())
                Spacer()
                Button("Ajouter…", action: addMedia)
                    .buttonStyle(.hover)
                Button("Ouvrir le dossier") {
                    let url = store.folder(for: hike)
                    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(url)
                }
                .buttonStyle(.hover)
                Button { reload() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.hover)
                    .help("Recharger les photos")
            }

            if !files.isEmpty {
                HStack(spacing: 10) {
                    Text("Trier par").font(.caption)
                    HoverSegmentedControl(options: MediaSort.allCases, selection: $mediaSort) { $0.shortLabel }
                        .frame(width: 130)
                        .help("Nom du fichier ou date de prise de vue")
                    Spacer()
                    Image(systemName: "photo").imageScale(.small)
                    HoverSlider(value: $thumbSize, range: 90...240)
                        .frame(width: 140)
                    Image(systemName: "photo").imageScale(.large)
                }
                .foregroundStyle(.secondary)
            }

            if files.isEmpty {
                Text("Aucun média. Ajoute des fichiers ou glisse-les ici.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 120)
                    .background(RoundedRectangle(cornerRadius: 8).strokeBorder(style: StrokeStyle(dash: [5])))
            } else {
                LazyVGrid(columns: columns, spacing: 2) {
                    ForEach(Array(files.enumerated()), id: \.element) { i, url in
                        mediaCell(i, url)
                    }
                }
            }
        }
    }

    private func isCover(_ url: URL) -> Bool {
        let name = url.lastPathComponent
        if !hike.coverFile.isEmpty, files.contains(where: { $0.lastPathComponent == hike.coverFile }) {
            return name == hike.coverFile
        }
        return name == autoCover
    }
    
    private func toggleCover(_ url: URL) {
        let name = url.lastPathComponent
        var h = hike
        h.coverFile = (hike.coverFile == name) ? "" : name
        store.update(h)
    }

    private func mediaCell(_ i: Int, _ url: URL) -> some View {
        let name = url.lastPathComponent
        let isImage = imageExtensions.contains(url.pathExtension.lowercased())
        return PhotoTile(url: url)
            .overlay(alignment: .topTrailing) {
                if isImage && isCover(url) {
                    Image(systemName: "star.circle.fill")
                        .foregroundStyle(.yellow)
                        .padding(5)
                        .shadow(radius: 2)
                        .help("Photo de couverture")
                }
            }
            .onTapGesture { viewerIndex = i }
            .contextMenu {
                if isImage {
                    Button(hike.coverFile == name ? "Revenir à la couverture automatique"
                                                  : "Définir comme photo de couverture") {
                        var h = hike
                        h.coverFile = (hike.coverFile == name) ? "" : name
                        store.update(h)
                    }
                    Divider()
                }
                Button("Mettre à la corbeille", role: .destructive) {
                    try? FileManager.default.trashItem(at: url, resultingItemURL: nil)
                    if hike.coverFile == name {
                        var h = hike
                        h.coverFile = ""
                        store.update(h)
                    }
                    reload()
                }
            }
    }

    private func reload() {
        reloadTask?.cancel()
        let quick = store.mediaFiles(for: hike)
        autoCover = quick.first?.lastPathComponent

        let keepCurrent = mediaSort == .date && !files.isEmpty
            && Set(files).isSubset(of: Set(quick))
        if !keepCurrent { files = quick }

        guard mediaSort == .date else { return }
        reloadTask = Task {
            let sorted = await store.sortedByDate(quick)
            if !Task.isCancelled && sorted != files { files = sorted }
        }
    }

    private func addMedia() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        if panel.runModal() == .OK {
            store.importMedia(panel.urls, into: hike); reload()
        }
    }

    // MARK: Remarque

    @ViewBuilder
    private var remarkBox: some View {
        if !hike.remark.isEmpty {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "text.bubble").foregroundStyle(.orange)
                Text(hike.remark).textSelection(.enabled)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        }
    }

    // MARK: Carte

    @ViewBuilder
    private var mapView: some View {
        if route.count > 1 {
            RouteMapView(coordinates: route,
                         kmMarks: showKm ? kmMarks : [],
                         style: mapStyle,
                         recenter: recenter,
                         highlight: hoverPoint?.coord,
                         lineColor: Cotation.nsColor(forLevel: hike.topLevel))
                .overlay(alignment: .topLeading) {
                    HoverSegmentedControl(options: RouteMapStyle.allCases, selection: $mapStyle) { $0.rawValue }
                        .frame(width: 240)
                        .padding(4)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 9))
                        .padding(8)
                }
                .overlay(alignment: .topTrailing) {
                    VStack(spacing: 8) {
                        mapButton("arrow.up.left.and.arrow.down.right", help: "Agrandir la carte") {
                            showMapSheet = true
                        }
                        mapButton("scope", help: "Recentrer sur l'itinéraire") { recenter += 1 }
                        mapButton(showKm ? "ruler.fill" : "ruler", help: "Afficher ou masquer les repères kilométriques") {
                            showKm.toggle()
                        }
                        mapButton("mappin.and.ellipse", help: "Afficher le départ dans Plans") {
                            openStartInMaps(directions: false)
                        }
                        mapButton("figure.walk", help: "Itinéraire à pied jusqu'au départ (Plans)") {
                            openStartInMaps(directions: true)
                        }
                    }
                    .padding(8)
                    .padding(.top, 36)
                }
                .overlay(alignment: .bottomTrailing) {
                    if mapStyle != .plan {
                        Text("© swisstopo")
                            .font(.system(size: 9))
                            .padding(.horizontal, 5).padding(.vertical, 2)
                            .background(.regularMaterial, in: Capsule())
                            .padding(6)
                    }
                }
        } else {
            ZStack {
                Color.gray.opacity(0.15)
                Text(routeStatus.isEmpty ? "Chargement…" : routeStatus)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding()
            }
        }
    }

    private func mapButton(_ icon: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .frame(width: 32, height: 32)
                .background(.regularMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .help(help)
    }

    private func openStartInMaps(directions: Bool) {
        guard let c = route.first else { return }
        let item = MKMapItem(location: CLLocation(latitude: c.latitude, longitude: c.longitude),
                             address: nil)
        item.name = "\(hike.name) — départ"
        if directions {
            item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking])
        } else {
            item.openInMaps()
        }
    }

    private func loadRoute() async {
        route = []; profile = []; kmMarks = []; hoverPoint = nil
        guard !hike.gpxFile.isEmpty else { routeStatus = "Aucun fichier GPX"; return }
        guard let url = store.gpxURL(for: hike) else {
            routeStatus = "Introuvable : \(hike.gpxFile)"; return
        }
        let result = await Task.detached(priority: .userInitiated) {
            GPXLoader.load(from: url)
        }.value
        route = result.coords
        profile = result.profile
        kmMarks = result.kmMarks
        routeStatus = result.error ?? ""
    }

    // MARK: Infos

    private var infoGrid: some View {
        VStack(alignment: .leading, spacing: 16) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                StatTile(icon: "point.topleft.down.to.point.bottomright.curvepath",
                         label: "Distance", value: hike.distanceText, color: .blue)
                StatTile(icon: "clock", label: "Durée", value: hike.durationText, color: .gray)
                StatTile(icon: "arrow.up.right", label: "Dénivelé +", value: hike.ascentText)
                StatTile(icon: "arrow.down.right", label: "Dénivelé −", value: hike.descentText, color: .orange)
            }

            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 14) {
                    detail(hike.weatherIcon, "Météo", hike.weather, iconColor: hike.weatherColor)
                    detail("person.2", "Avec", hike.companions, iconColor: .indigo)
                    if !hike.isPlanned {
                        infoRow(hike.marmots ? "pawprint.fill" : "pawprint",
                                hike.marmots ? .brown : .gray, "Marmottes") {
                            marmotBadge
                        }
                    }
                    if hike.start == hike.end {
                        coordinateRow("mappin.and.ellipse", "Départ et arrivée", hike.start)
                    } else {
                        coordinateRow("figure.walk.departure", "Départ", hike.start)
                        coordinateRow("figure.walk.arrival", "Arrivée", hike.end)
                    }
                    if let url = URL(string: hike.topoSource), url.scheme?.hasPrefix("http") == true {
                        infoRow("link", .blue, "Topo") {
                            HStack(spacing: 8) {
                                Link(url.host() ?? "Ouvrir le topo", destination: url)
                                    .lineLimit(1)
                                    .help(hike.topoSource)
                                Spacer(minLength: 8)
                                copyButton(hike.topoSource, key: "Topo", help: "Copier le lien du topo")
                            }
                        }
                    } else if !hike.topoSource.isEmpty {
                        detail("link", "Topo", hike.topoSource, iconColor: .blue)
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))

                if !hike.gpxFile.isEmpty {
                    Label(hike.gpxFile, systemImage: "doc.text")
                        .font(.caption)
                        .foregroundStyle(HoverTheme.color)
                        .textSelection(.enabled)
                }
            }
        }
    }
    
    private func parseCoordinate(_ text: String) -> CLLocationCoordinate2D? {
        let cleaned = text
            .replacingOccurrences(of: "(", with: " ")
            .replacingOccurrences(of: ")", with: " ")
            .replacingOccurrences(of: ";", with: " ")
        var parts = cleaned.split(whereSeparator: \.isWhitespace)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: ",")) }
            .filter { !$0.isEmpty }
        if parts.count == 1 {
            parts = parts[0].split(separator: ",").map(String.init)
        }
        guard parts.count == 2 else { return nil }
        let numbers = parts.map { $0.replacingOccurrences(of: ",", with: ".") }
        guard numbers.allSatisfy({ $0.contains(".") }),
              let lat = Double(numbers[0]), let lon = Double(numbers[1]),
              abs(lat) <= 90, abs(lon) <= 180 else { return nil }
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    private func openInMaps(_ c: CLLocationCoordinate2D, name: String) {
        let item = MKMapItem(location: CLLocation(latitude: c.latitude, longitude: c.longitude),
                             address: nil)
        item.name = "\(hike.name) — \(name.lowercased())"
        item.openInMaps()
    }

    private func copy(_ text: String, key: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        withAnimation(.easeOut(duration: 0.15)) { copiedKey = key }
        Task {
            try? await Task.sleep(for: .seconds(1.5))
            if copiedKey == key {
                withAnimation(.easeIn(duration: 0.25)) { copiedKey = nil }
            }
        }
    }
    
    private func copyButton(_ value: String, key: String, help: String) -> some View {
        HStack(spacing: 8) {
            if copiedKey == key {
                Text("Copié")
                    .font(.caption)
                    .foregroundStyle(HoverTheme.color)
                    .transition(.opacity)
            }
            Button { copy(value, key: key) } label: {
                Image(systemName: copiedKey == key ? "checkmark" : "doc.on.doc")
                    .foregroundStyle(copiedKey == key ? HoverTheme.color : Color.primary)
            }
            .buttonStyle(.borderless)
            .hoverHighlight()
            .help(help)
        }
    }
    
    private var marmotBadge: some View {
        Label(hike.marmots ? "Observées" : "Non vues",
              systemImage: hike.marmots ? "checkmark.circle.fill" : "xmark.circle.fill")
            .font(.callout.weight(.semibold))
            .foregroundStyle(hike.marmots ? HoverTheme.color : Color.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background((hike.marmots ? HoverTheme.color : Color.gray).opacity(0.15), in: Capsule())
            .fixedSize()
    }

    private func infoRow<Content: View>(_ icon: String, _ color: Color, _ label: String,
                                        @ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 30, height: 30)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.caption).foregroundStyle(.secondary)
                content().frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detail(_ icon: String, _ label: String, _ value: String,
                        iconColor: Color = .secondary) -> some View {
        infoRow(icon, iconColor, label) {
            Text(value.isEmpty ? "—" : value).textSelection(.enabled)
        }
    }

    private func coordinateRow(_ icon: String, _ label: String, _ value: String) -> some View {
        infoRow(icon, HoverTheme.color, label) {
            HStack(spacing: 8) {
                Text(value.isEmpty ? "—" : value.trimmingCharacters(in: CharacterSet(charactersIn: "()")))
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: 8)
                if let c = parseCoordinate(value) {
                    Button { openInMaps(c, name: label) } label: { Image(systemName: "map") }
                        .buttonStyle(.borderless)
                        .hoverHighlight()
                        .help("Afficher dans Plans")
                    copyButton(value, key: label, help: "Copier les coordonnées")
                }
            }
        }
    }
}

struct ThumbnailView: View {
    let url: URL
    var size: CGFloat = 130
    @State private var image: NSImage?

    var body: some View {
        ZStack {
            Color.gray.opacity(0.15)
            if let image { Image(nsImage: image).resizable().scaledToFill() }
            if videoExtensions.contains(url.pathExtension.lowercased()) {
                Image(systemName: "play.circle.fill")
                    .font(.system(size: max(16, size * 0.3)))
                    .foregroundStyle(.white).shadow(radius: 3)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .contentShape(Rectangle())
        .task(id: url) {
            image = nil
            let req = QLThumbnailGenerator.Request(
                fileAt: url, size: CGSize(width: 480, height: 480),
                scale: NSScreen.main?.backingScaleFactor ?? 2,
                representationTypes: .thumbnail)
            if let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: req) {
                image = rep.nsImage
            }
        }
    }
}
