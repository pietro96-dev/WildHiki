import SwiftUI
import MapKit
import UniformTypeIdentifiers

struct HikeFormView: View {
    @EnvironmentObject var store: HikeStore
    @State var hike: Hike
    var onSave: (Hike) -> Bool
    @Environment(\.dismiss) private var dismiss
    @State private var showDifficultyPicker = false
    @State private var suggestion: RouteData?
    @State private var showWarnings = false
    
    @State private var media: [URL] = []
    @State private var addedURLs: [URL] = []
    @State private var toTrash: [URL] = []
    @State private var dropTargeted = false
    @State private var mediaNotice: String?
    @State private var gpxNotice: String?
    @State private var originalFolder = ""
    @State private var saveError: String?
    @State private var initialHike: Hike?
    @State private var confirmDiscard = false
    
    private var hours: Binding<Int> {
        Binding(get: { hike.durationMinutes / 60 },
                set: { hike.durationMinutes = max($0, 0) * 60 + hike.durationMinutes % 60 })
    }
    private var minutes: Binding<Int> {
        Binding(get: { hike.durationMinutes % 60 },
                set: { hike.durationMinutes = (hike.durationMinutes / 60) * 60 + min(max($0, 0), 59) })
    }
    
    private var trimmedName: String {
        hike.name.trimmingCharacters(in: .whitespacesAndNewlines)
    }
    
    var body: some View {
        VStack(spacing: 0) {
            titleBar
            Divider()
            ScrollView {
                VStack(spacing: 16) {
                    gpxCard
                    routeCard
                    effortCard
                    conditionsCard
                    animalsCard
                    filesCard
                    remarkCard
                }
                .padding(20)
            }
            Divider()
            buttonBar
        }
        .frame(width: 560, height: 720)
        .focusEffectDisabled()
        .task(id: hike.gpxFile) { await loadSuggestion() }
        .onAppear {
            initialHike = hike
            originalFolder = hike.photoFolder
            refreshMedia()
        }
        .onChange(of: hike.photoFolder) { _, new in
            let safe = Hike.safeFolderName(new)
            if safe != new && new != originalFolder { hike.photoFolder = safe }
            refreshMedia()
        }
        .alert("Vérifie avant d'enregistrer", isPresented: $showWarnings) {
            Button("Enregistrer quand même") { save() }
            Button("Corriger", role: .cancel) {}
        } message: {
            Text(warnings.map { "• \($0)" }.joined(separator: "\n"))
        }
        .alert("Enregistrement impossible",
               isPresented: Binding(get: { saveError != nil }, set: { if !$0 { saveError = nil } })) {
            Button("OK") {}
        } message: {
            Text(saveError ?? "")
        }
        .confirmationDialog("Abandonner les modifications ?",
                            isPresented: $confirmDiscard,
                            titleVisibility: .visible) {
            Button("Abandonner", role: .destructive) { discard() }
            Button("Continuer à modifier", role: .cancel) {}
        } message: {
            Text(addedURLs.isEmpty
                 ? "Les changements saisis ne seront pas enregistrés."
                 : "Les changements ne seront pas enregistrés et les photos et vidéos ajoutées pendant cette session seront mises à la Corbeille.")
        }
    }
    
    // MARK: En-tête et boutons
    
    private var titleBar: some View {
        HStack {
            Image(systemName: "mountain.2.fill").font(.title2).foregroundStyle(.tint)
            Text(trimmedName.isEmpty ? "Nouvelle randonnée" : trimmedName)
                .font(.title2.bold()).lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 20).padding(.vertical, 14)
    }
    
    private var buttonBar: some View {
        HStack {
            if trimmedName.isEmpty {
                Label("Le nom est obligatoire", systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(.orange)
            } else if isFutureDone {
                Label("Date dans le futur : choisis « Prévue » ou change la date",
                      systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(.orange)
                    .lineLimit(2)
            }
            Spacer()
            Button("Annuler") { cancel() }
            .buttonStyle(.hover)
            .keyboardShortcut(.cancelAction)
            Button("Enregistrer") {
                if warnings.isEmpty { save() } else { showWarnings = true }
            }
            .keyboardShortcut(.defaultAction)
            .buttonStyle(.hoverProminent)
            .disabled(trimmedName.isEmpty || isFutureDone)
        }
        .padding(14)
    }
    
    // MARK: Cartes
    
    private var gpxCard: some View {
        card("Fichier GPX", icon: "doc.text") {
            HStack {
                Text(hike.gpxFile.isEmpty ? "Aucun fichier choisi" : hike.gpxFile)
                    .lineLimit(1).truncationMode(.middle)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Button("Choisir…") { pickGPX() }
                    .buttonStyle(.hover)
                    .disabled(store.isReadOnly)
                if !hike.gpxFile.isEmpty {
                    Button("Retirer") { hike.gpxFile = "" }
                        .buttonStyle(.hover)
                }
            }
            if hike.gpxFile.isEmpty {
                Text("Choisis un GPX pour remplir en un clic le départ, l'arrivée, la distance, le dénivelé et la durée.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let n = gpxNotice {
                Text(n).font(.caption).foregroundStyle(.orange)
            }
            if suggestionDiffers, let s = suggestion { suggestionBanner(s) }
        }
    }
    
    private func suggestionBanner(_ s: RouteData) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: "wand.and.stars")
                    .foregroundStyle(HoverTheme.color)
                VStack(alignment: .leading, spacing: 1) {
                    Text("Valeurs détectées dans le GPX").font(.subheadline.bold())
                    Text(s.durationMinutes == nil
                         ? "Appliquer remplace les valeurs saisies ci-dessous."
                         : "Appliquer remplace les valeurs saisies. La durée est le temps total du GPX, pauses comprises.")
                    .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Appliquer") { applySuggestion() }
                    .buttonStyle(.hoverProminent)
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 6)],
                      alignment: .leading, spacing: 6) {
                ForEach(Array(suggestionItems(s).enumerated()), id: \.offset) { _, item in
                    Label(item.text, systemImage: item.icon)
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(HoverTheme.color.opacity(0.12), in: Capsule())
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(HoverTheme.color.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(HoverTheme.color.opacity(0.25)))
    }
    
    private func suggestionItems(_ s: RouteData) -> [(icon: String, text: String)] {
        var items: [(icon: String, text: String)] = [
            ("point.topleft.down.to.point.bottomright.curvepath",
             "\(numberText(roundedKm(s), maxDecimals: 2)) km")
        ]
        if !s.profile.isEmpty {
            items.append(("arrow.up.right", "+\(numberText(s.ascent, maxDecimals: 1)) m"))
            items.append(("arrow.down.right", "−\(numberText(s.descent, maxDecimals: 1)) m"))
        }
        if let m = s.durationMinutes { items.append(("clock", durationString(m))) }
        items.append(("mappin.and.ellipse", "Départ et arrivée"))
        return items
    }
    
    private var routeCard: some View {
        card("Itinéraire", icon: "map") {
            field("Sommet") { TextField("Nom du sommet / itinéraire", text: $hike.name).formField() }
            field("Date") { DateField(date: $hike.date) }
            field("Statut") {
                HoverSegmentedControl(options: [false, true], selection: $hike.isPlanned) {
                    $0 ? "Prévue" : "Faite"
                }
                .frame(width: 200)
            }
            field("Canton") { TextField("Ex. Vaud", text: $hike.canton).formField() }
            field("Départ") { TextField("lat, lon", text: $hike.start).formField() }
            coordinateHelp(hike.start, isStart: true)
            field("Arrivée") { TextField("lat, lon", text: $hike.end).formField() }
            coordinateHelp(hike.end, isStart: false)
        }
    }
    
    private var effortCard: some View {
        card("Effort", icon: "figure.hiking") {
            HStack(spacing: 8) {
                difficultyButton
                Text("Échelle CAS").font(.caption).foregroundStyle(.secondary)
                Spacer()
            }
            
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                EditTile(icon: "point.topleft.down.to.point.bottomright.curvepath", label: "Distance", color: .blue) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        DecimalField(value: $hike.distanceKm, maxDecimals: 2)
                            .textFieldStyle(.plain).font(.title3.bold()).frame(minWidth: 40)
                        Text("km").foregroundStyle(.secondary)
                    }
                }
                EditTile(icon: "clock", label: "Durée", color: .gray) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        TextField("0", value: hours, format: .number.grouping(.never))
                            .textFieldStyle(.plain).font(.title3.bold())
                            .multilineTextAlignment(.trailing).frame(width: 34)
                        Text("h").foregroundStyle(.secondary)
                        TextField("0", value: minutes, format: .number.grouping(.never))
                            .textFieldStyle(.plain).font(.title3.bold())
                            .multilineTextAlignment(.trailing).frame(width: 34)
                        Text("min").foregroundStyle(.secondary)
                    }
                }
                EditTile(icon: "arrow.up.right", label: "Dénivelé +") {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        DecimalField(value: $hike.ascent, maxDecimals: 1)
                            .textFieldStyle(.plain).font(.title3.bold()).frame(minWidth: 40)
                        Text("m").foregroundStyle(.secondary)
                    }
                }
                EditTile(icon: "arrow.down.right", label: "Dénivelé −", color: .orange) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        DecimalField(value: $hike.descent, maxDecimals: 1)
                            .textFieldStyle(.plain).font(.title3.bold()).frame(minWidth: 40)
                        Text("m").foregroundStyle(.secondary)
                    }
                }
            }
            Text("Tu peux écrire un point ou une virgule : les deux fonctionnent.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    
    private var difficultyButton: some View {
        Button { showDifficultyPicker = true } label: {
            HStack(spacing: 6) {
                Text(hike.difficulty).font(.headline)
                Image(systemName: "chevron.up.chevron.down").font(.caption)
            }
            .padding(.horizontal, 12).padding(.vertical, 4)
            .background(Cotation.color(for: hike.difficulty), in: Capsule())
            .foregroundStyle(Cotation.textColor(for: hike.difficulty))
        }
        .buttonStyle(.plain)
        .hoverScale()
        .popover(isPresented: $showDifficultyPicker, arrowEdge: .bottom) {
            VStack(spacing: 6) {
                ForEach(Cotation.all, id: \.self) { d in
                    Button {
                        hike.difficulty = d
                        showDifficultyPicker = false
                    } label: {
                        Text(d).font(.headline)
                            .frame(width: 80)
                            .padding(.vertical, 4)
                            .background(Cotation.color(for: d), in: Capsule())
                            .foregroundStyle(Cotation.textColor(for: d))
                    }
                    .buttonStyle(.plain)
                    .hoverScale()
                }
            }
            .padding(12)
        }
    }
    
    private var conditionsCard: some View {
        card("Conditions", icon: "cloud.sun") {
            field("Météo") { TextField("Ex. 20°C / soleil", text: $hike.weather).formField() }
            field("") {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 92), spacing: 6)],
                          alignment: .leading, spacing: 6) {
                    ForEach(Weather.chips, id: \.word) { chip in
                        Button { addWeather(chip.word) } label: {
                            Label(chip.word, systemImage: chip.icon)
                                .font(.caption).lineLimit(1)
                        }
                        .buttonStyle(.hover)
                    }
                }
            }
            field("Avec") { TextField("seul, avec …", text: $hike.companions).formField() }
            if !companionSuggestions.isEmpty {
                field("") {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 6)],
                              alignment: .leading, spacing: 6) {
                        ForEach(companionSuggestions, id: \.self) { name in
                            Button { hike.companions = name } label: {
                                Text(name).font(.caption).lineLimit(1)
                                    .foregroundStyle(hike.companions == name ? HoverTheme.color : Color.primary)
                            }
                            .buttonStyle(.hover)
                        }
                    }
                }
            }
        }
    }
    
    private var animalsCard: some View {
        card("Animaux", icon: "pawprint") {
            field("Marmottes") {
                HoverSegmentedControl(options: [false, true], selection: $hike.marmots) {
                    $0 ? "Observées" : "Non vues"
                }
                .frame(width: 200)
            }
        }
    }
    
    private var filesCard: some View {
        card("Photos et sources", icon: "folder") {
            field("Dossier photos") {
                TextField("", text: $hike.photoFolder,
                          prompt: Text(Hike.suggestedFolder(date: hike.date, name: hike.name)))
                .formField()
            }
            field("") {
                Text("Nom du dossier uniquement (pas un chemin). Les caractères / et : sont remplacés par un tiret -. Il est créé dans MesRandos/Medias. Laisse vide pour utiliser le nom proposé.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            mediaZone
            field("Topo / source") { TextField("Lien ou référence", text: $hike.topoSource).formField() }
        }
    }
    
    private var canAddMedia: Bool {
        !hike.name.trimmingCharacters(in: .whitespaces).isEmpty || !hike.photoFolder.isEmpty
    }
    
    private var mediaZone: some View {
        let coverName = (!hike.coverFile.isEmpty && media.contains { $0.lastPathComponent == hike.coverFile })
        ? hike.coverFile
        : media.first?.lastPathComponent
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Photos et vidéos").font(.subheadline.bold())
                Text("(\(media.count))").foregroundStyle(.secondary)
                Spacer()
                Button("Ajouter…") { pickMedia() }
                    .buttonStyle(.hover)
                    .disabled(!canAddMedia || store.isReadOnly)
            }
            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(dropTargeted ? Color.accentColor.opacity(0.08) : Color.clear)
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(dropTargeted ? Color.accentColor : Color.gray.opacity(0.4),
                                  style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                if media.isEmpty {
                    VStack(spacing: 6) {
                        Image(systemName: "square.and.arrow.down.on.square").font(.title2)
                        Text(canAddMedia ? "Glisse ici tes photos et vidéos"
                             : "Renseigne d'abord le nom de la randonnée")
                        .font(.caption)
                    }
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 18)
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 84), spacing: 8)],
                              alignment: .leading, spacing: 8) {
                        ForEach(media, id: \.self) { url in
                            mediaTile(url, coverName: coverName)
                        }
                    }
                              .padding(8)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 70)
            .dropDestination(for: URL.self) { urls, _ in
                guard canAddMedia, !store.isReadOnly else { return false }
                addMedia(urls)
                return true
            } isTargeted: { dropTargeted = $0 }
            if let n = mediaNotice {
                Text(n).font(.caption).foregroundStyle(.orange)
            }
            if !toTrash.isEmpty {
                Text("\(toTrash.count) fichier(s) seront mis à la Corbeille à l'enregistrement.")
                    .font(.caption).foregroundStyle(.orange)
            }
            Text("Étoile = photo de couverture (liste et PDF). Croix = retirer le fichier (effectif à l'enregistrement).")
                .font(.caption).foregroundStyle(.secondary)
        }
    }
    
    private func mediaTile(_ url: URL, coverName: String?) -> some View {
        let name = url.lastPathComponent
        let isImage = imageExtensions.contains(url.pathExtension.lowercased())
        let isCover = isImage && coverName == name
        return FormMediaThumb(url: url)
            .frame(width: 84, height: 84)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .topTrailing) {
                Button { requestRemove(url) } label: {
                    Image(systemName: "xmark.circle.fill")
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(.white, .black.opacity(0.6))
                }
                .buttonStyle(.plain)
                .padding(3)
                .help("Retirer ce fichier")
            }
            .overlay(alignment: .bottomLeading) {
                if isImage {
                    Button {
                        hike.coverFile = (hike.coverFile == name) ? "" : name
                    } label: {
                        Image(systemName: isCover ? "star.fill" : "star")
                            .font(.caption)
                            .foregroundStyle(isCover ? Color.yellow : Color.white)
                            .padding(4)
                            .background(.black.opacity(0.5), in: Circle())
                    }
                    .buttonStyle(.plain)
                    .padding(3)
                    .help(isCover ? "Photo de couverture" : "Utiliser comme photo de couverture")
                }
            }
            .help(name)
    }
    
    @FocusState private var remarkFocused: Bool
    
    private var remarkCard: some View {
        card("Remarque", icon: "text.bubble") {
            HStack {
                Button { addBullet() } label: {
                    Label("Liste à puces", systemImage: "list.bullet")
                }
                .buttonStyle(.hover)
                Spacer()
                Text("Entrée = nouvelle ligne").font(.caption).foregroundStyle(.secondary)
            }
            TextEditor(text: $hike.remark)
                .font(.body)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 120)
                .padding(6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                .focused($remarkFocused)
                .onChange(of: hike.remark) { old, new in continueBullet(old, new) }
                .overlay(RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(remarkFocused ? HoverTheme.color : Color.clear, lineWidth: 1.5))
        }
    }
    
    // MARK: Briques
    
    private func card<Content: View>(_ title: String, icon: String,
                                     @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(HoverTheme.color)
                    .frame(width: 30, height: 30)
                    .background(HoverTheme.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
                Text(title).font(.headline)
            }
            content()
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.08)))
    }
    
    private func field<Content: View>(_ label: String,
                                      @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label).foregroundStyle(.secondary)
                .frame(width: 110, alignment: .leading)
            content()
        }
    }
    
    @ViewBuilder
    private func coordinateHelp(_ text: String, isStart: Bool) -> some View {
        if !text.trimmingCharacters(in: .whitespaces).isEmpty, coordinate(from: text) == nil {
            field("") {
                Text("Coordonnées non reconnues. Format attendu : latitude, longitude, par exemple 46.901500, 6.784891. Les décimales s'écrivent avec un point ou une virgule."
                     + (isStart ? " Sans fichier GPX, la randonnée n'apparaît pas sur la carte globale." : ""))
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }
    
    // MARK: Logique
    
    private var isFutureDone: Bool {
        !hike.isPlanned && Calendar.current.startOfDay(for: hike.date) > Date()
    }
    
    private var warnings: [String] {
        var w: [String] = []
        if !hike.isPlanned {
            if hike.durationMinutes == 0 { w.append("La durée est à 0 h 00.") }
            if hike.distanceKm == 0 { w.append("La distance est à 0 km.") }
        }
        return w
    }
    
    private func save() {
        if store.writeFailed { store.retrySaving() }
        if hike.photoFolder.isEmpty {
            hike.photoFolder = Hike.suggestedFolder(date: hike.date, name: hike.name)
        }
        hike.name = trimmedName
        guard !store.isReadOnly, store.checkTrashable(toTrash), onSave(hike) else {
            reportSaveError()
            return
        }
        for url in toTrash { store.removeMedia(url) }
        dismiss()
    }
    
    private func reportSaveError() {
        let message = store.errorMessage
        ?? "Les données ne sont pas chargées : l'enregistrement est impossible."
        store.errorMessage = nil
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            saveError = message
        }
    }
    
    private var companionSuggestions: [String] {
        let all = store.hikes.map(\.companions).filter { !$0.isEmpty }
        let counts = Dictionary(grouping: all, by: { $0 }).mapValues { $0.count }
        return counts.sorted {
            $0.value != $1.value
            ? $0.value > $1.value
            : $0.key.localizedStandardCompare($1.key) == .orderedAscending
        }
        .prefix(6).map { $0.key }
    }
    
    private func refreshMedia() {
        let hidden = Set(toTrash.map { $0.standardizedFileURL.path })
        media = store.mediaFiles(for: hike)
            .filter { !hidden.contains($0.standardizedFileURL.path) }
    }
    
    private func pickMedia() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = false
        panel.allowedContentTypes = [.image, .movie]
        if panel.runModal() == .OK { addMedia(panel.urls) }
    }
    
    private func addMedia(_ urls: [URL]) {
        guard canAddMedia else { return }
        if hike.photoFolder.isEmpty {
            hike.photoFolder = Hike.suggestedFolder(date: hike.date, name: hike.name)
        }
        let copied = store.importMedia(urls, into: hike)
        addedURLs += copied
        if let message = store.errorMessage {
            mediaNotice = message
            store.errorMessage = nil
        } else {
            mediaNotice = copied.isEmpty ? "Aucune photo ou vidéo n'a été ajoutée." : nil
        }
        refreshMedia()
    }
    
    private func requestRemove(_ url: URL) {
        let path = url.standardizedFileURL.path
        if addedURLs.contains(where: { $0.standardizedFileURL.path == path }) {
            removeNow(url)
        } else {
            toTrash.append(url)
            if hike.coverFile == url.lastPathComponent { hike.coverFile = "" }
            refreshMedia()
        }
    }
    
    private func removeNow(_ url: URL) {
        guard store.removeMedia(url) else {
            mediaNotice = store.errorMessage
            store.errorMessage = nil
            return
        }
        let path = url.standardizedFileURL.path
        addedURLs.removeAll { $0.standardizedFileURL.path == path }
        if hike.coverFile == url.lastPathComponent { hike.coverFile = "" }
        refreshMedia()
    }
    
    private func addWeather(_ word: String) {
        let t = hike.weather.trimmingCharacters(in: .whitespaces)
        if t.isEmpty {
            hike.weather = word
        } else if !t.localizedCaseInsensitiveContains(word) {
            hike.weather = t + "/" + word
        }
    }
    
    private func loadSuggestion() async {
        guard let url = store.gpxURL(for: hike) else { suggestion = nil; return }
        let result = await Task.detached(priority: .userInitiated) {
            GPXLoader.load(from: url)
        }.value
        suggestion = result.error == nil ? result : nil
    }
    
    private func roundedKm(_ s: RouteData) -> Double { (s.totalKm * 100).rounded() / 100 }
    
    private func applySuggestion() {
        guard let s = suggestion, let first = s.coords.first, let last = s.coords.last else { return }
        hike.start = coordText(first)
        hike.end = coordText(last)
        hike.distanceKm = roundedKm(s)
        if !s.profile.isEmpty {
            hike.ascent = s.ascent
            hike.descent = s.descent
        }
        if let m = s.durationMinutes { hike.durationMinutes = m }
    }
    
    private var suggestionDiffers: Bool {
        guard let s = suggestion, let first = s.coords.first, let last = s.coords.last else { return false }
        if abs(hike.distanceKm - roundedKm(s)) > 0.005 { return true }
        if hike.start != coordText(first) || hike.end != coordText(last) { return true }
        if !s.profile.isEmpty,
           abs(hike.ascent - s.ascent) > 0.05 || abs(hike.descent - s.descent) > 0.05 { return true }
        if let m = s.durationMinutes, m != hike.durationMinutes { return true }
        return false
    }
    
    private func suggestionSummary(_ s: RouteData) -> String {
        var parts = ["\(numberText(roundedKm(s), maxDecimals: 2)) km"]
        if !s.profile.isEmpty {
            let up = numberText(s.ascent, maxDecimals: 1)
            let down = numberText(s.descent, maxDecimals: 1)
            parts.append("+\(up) m / −\(down) m")
        }
        if let m = s.durationMinutes { parts.append(durationString(m)) }
        parts.append("départ et arrivée")
        return parts.joined(separator: " · ")
    }
    
    private func pickGPX() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if let gpx = UTType(filenameExtension: "gpx") {
            panel.allowedContentTypes = [gpx]
        }
        if panel.runModal() == .OK, let url = panel.url {
            if let name = store.importGPX(url) {
                hike.gpxFile = name
                gpxNotice = nil
            } else {
                gpxNotice = store.errorMessage ?? "Impossible de copier ce fichier GPX."
                store.errorMessage = nil
            }
        }
    }
    
    private func addBullet() {
        if hike.remark.isEmpty || hike.remark.hasSuffix("\n") {
            hike.remark += "• "
        } else {
            hike.remark += "\n• "
        }
    }
    
    private func continueBullet(_ old: String, _ new: String) {
        guard new.count > old.count else { return }
        if new.hasSuffix("\n") {
            let body = new.dropLast()
            let lastLine = body.split(separator: "\n", omittingEmptySubsequences: false).last.map(String.init) ?? ""
            if lastLine == "• " {
                hike.remark = String(body.dropLast(2))
            } else if lastLine.hasPrefix("• ") {
                hike.remark = new + "• "
            }
        } else if new.hasSuffix("- ") {
            let lastLine = new.split(separator: "\n", omittingEmptySubsequences: false).last.map(String.init) ?? ""
            if lastLine == "- " { hike.remark = String(new.dropLast(2)) + "• " }
        }
    }
    
    private var hasChanges: Bool {
        guard let initialHike else { return false }
        return hike != initialHike || !addedURLs.isEmpty || !toTrash.isEmpty
    }
    
    private func cancel() {
        if hasChanges { confirmDiscard = true } else { discard() }
    }
    
    private func discard() {
        for url in addedURLs { store.removeMedia(url) }
        dismiss()
    }
}

// MARK: - Vues annexes

struct FormMediaThumb: View {
    let url: URL
    var size: CGFloat = 84
    @State private var image: NSImage?
    
    var body: some View {
        ZStack {
            Color.gray.opacity(0.15)
            if let image {
                Image(nsImage: image).resizable().scaledToFill()
            } else if videoExtensions.contains(url.pathExtension.lowercased()) {
                Image(systemName: "film").font(.title2).foregroundStyle(.secondary)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(width: size, height: size)
        .clipped()
        .task(id: url) {
            let u = url
            let cg = await Task.detached(priority: .utility) { Self.makeThumb(u) }.value
            if let cg { image = NSImage(cgImage: cg, size: .zero) }
        }
    }
    
    nonisolated private static func makeThumb(_ url: URL) -> CGImage? {
        guard imageExtensions.contains(url.pathExtension.lowercased()),
              let src = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let opts: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 320
        ]
        return CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary)
    }
}

struct DecimalField: View {
    @Binding var value: Double
    var maxDecimals = 2
    @State private var text = ""
    @FocusState private var focused: Bool
    
    var body: some View {
        TextField("0", text: $text)
            .focused($focused)
            .onAppear { text = format(value) }
            .onChange(of: text) { _, new in
                if let v = parse(new), v != value { value = v }
            }
            .onChange(of: value) { _, new in
                if !focused { text = format(new) }
            }
            .onChange(of: focused) { _, isFocused in
                if !isFocused {
                    if let v = parse(text) { value = rounded(v) }
                    text = format(value)
                }
            }
    }
    
    private func parse(_ s: String) -> Double? {
        let cleaned = s.replacingOccurrences(of: ",", with: ".")
            .filter { "0123456789.-".contains($0) }
        if cleaned.isEmpty { return 0 }
        guard cleaned.filter({ $0 == "." }).count <= 1 else { return nil }
        return Double(cleaned)
    }
    
    private func rounded(_ v: Double) -> Double {
        let factor = pow(10, Double(maxDecimals))
        return (v * factor).rounded() / factor
    }
    
    private func format(_ v: Double) -> String {
        v.formatted(.number.grouping(.never)
            .precision(.fractionLength(0...maxDecimals)).locale(appLocale))
    }
}

struct EditTile<Content: View>: View {
    let icon: String
    let label: String
    var color: Color = HoverTheme.color
    @ViewBuilder var content: Content
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption).foregroundStyle(.secondary)
                content
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
        .hoverBorder(cornerRadius: 12)
    }
}

struct DateField: View {
    @Binding var date: Date
    @State private var show = false
    
    var body: some View {
        Button { show = true } label: {
            HStack {
                Text(date.longText)
                Spacer()
                Image(systemName: "calendar").foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
            .hoverBorder(cornerRadius: 6)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $show) {
            DatePicker("", selection: $date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .environment(\.locale, appLocale)
                .padding()
        }
    }
}
