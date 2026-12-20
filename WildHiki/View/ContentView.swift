import SwiftUI
import UniformTypeIdentifiers

enum SortOption: String, CaseIterable, Identifiable {
    case dateDesc, dateAsc, distance, ascent, duration, name
    var id: String { rawValue }
    var label: String {
        switch self {
        case .dateDesc: return "Date (récentes d'abord)"
        case .dateAsc: return "Date (anciennes d'abord)"
        case .distance: return "Distance"
        case .ascent: return "Dénivelé +"
        case .duration: return "Durée"
        case .name: return "Nom"
        }
    }
}

enum StatusFilter: String, CaseIterable, Identifiable {
    case all, done, planned
    var id: String { rawValue }
    var label: String {
        switch self {
        case .all: return "Toutes"
        case .done: return "Faites"
        case .planned: return "Prévues"
        }
    }
}

struct HikeGroup: Identifiable {
    let id: String
    let title: String
    let hikes: [Hike]
}

struct ContentView: View {
    @EnvironmentObject var store: HikeStore
    @State private var selection: Hike.ID?
    @State private var editing: Hike?
    @State private var search = ""
    @State private var sort: SortOption = .dateDesc
    @State private var statusFilter: StatusFilter = .all
    @State private var difficultyFilter: String?
    @State private var cantonFilter: String?
    @State private var showStats = false
    @State private var hikeToDelete: Hike?
    @State private var backupMessage: String?
    @FocusState private var searchFocused: Bool
    @State private var snapshotToRestore: SnapshotInfo?
    @State private var zipPlan: ZipRestorePlan?
    @State private var isExportingPDF = false
    @State private var showMap = false

    // MARK: Données filtrées

    private var allCantons: [String] { Set(store.hikes.flatMap(\.cantons)).sorted() }

    private var isFiltered: Bool {
        difficultyFilter != nil || cantonFilter != nil
    }

    private func matches(_ h: Hike) -> Bool {
        if !search.isEmpty {
            let inName = h.name.localizedCaseInsensitiveContains(search)
            let inCanton = h.canton.localizedCaseInsensitiveContains(search)
            if !inName && !inCanton { return false }
        }
        switch statusFilter {
        case .all: break
        case .done: if h.isPlanned { return false }
        case .planned: if !h.isPlanned { return false }
        }
        if let d = difficultyFilter {
            let parts = h.difficulty.split(separator: "/").map(String.init)
            if !parts.contains(d) { return false }
        }
        if let c = cantonFilter, !h.cantons.contains(c) { return false }
        return true
    }

    private var filtered: [Hike] { store.hikes.filter(matches) }

    private func sorted(_ list: [Hike]) -> [Hike] {
        switch sort {
        case .dateDesc: return list.sorted { $0.date > $1.date }
        case .dateAsc: return list.sorted { $0.date < $1.date }
        case .distance: return list.sorted { $0.distanceKm > $1.distanceKm }
        case .ascent: return list.sorted { $0.ascent > $1.ascent }
        case .duration: return list.sorted { $0.durationMinutes > $1.durationMinutes }
        case .name: return list.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        }
    }

    private var groups: [HikeGroup] {
        var result: [HikeGroup] = []
        let planned = filtered.filter { $0.isPlanned }.sorted { $0.date < $1.date }
        if !planned.isEmpty {
            result.append(HikeGroup(id: "planned", title: "Prévues", hikes: planned))
        }

        let done = filtered.filter { !$0.isPlanned }
        if sort == .dateDesc || sort == .dateAsc {
            let cal = Calendar.current
            let dict = Dictionary(grouping: done) { cal.component(.year, from: $0.date) }
            var years = dict.keys.sorted()
            if sort == .dateDesc { years.reverse() }
            for y in years {
                result.append(HikeGroup(id: "\(y)", title: String(y), hikes: sorted(dict[y] ?? [])))
            }
        } else if !done.isEmpty {
            result.append(HikeGroup(id: "all", title: "Triées par \(sort.label.lowercased())",
                                    hikes: sorted(done)))
        }
        return result
    }

    // MARK: Vue

    var body: some View {
        splitView
            .alert("Fichier de données illisible",
                   isPresented: recoveryBinding,
                   presenting: store.recovery) { issue in
                if let d = issue.snapshotDate {
                    Button("Restaurer la sauvegarde du \(d)") {
                        let msg = store.restoreLatestSnapshot()
                        Task {
                            try? await Task.sleep(for: .milliseconds(400))
                            backupMessage = msg
                        }
                    }
                }
                Button("Reconstituer depuis GPX et médias") {
                    Task {
                        let msg = await store.reconstructFromFiles()
                        try? await Task.sleep(for: .milliseconds(400))
                        backupMessage = msg
                    }
                }
                Button("Ne rien faire", role: .cancel) {}
            } message: { issue in
                Text(recoveryText(issue))
            }
            .navigationTitle("")
            .background(shortcuts)
            .sheet(item: $editing) { hike in
                HikeFormView(hike: hike) { saved in
                    if let i = store.hikes.firstIndex(where: { $0.id == saved.id }) {
                        store.hikes[i] = saved
                    } else {
                        store.hikes.append(saved)
                        selection = saved.id
                    }
                }
            }
            .sheet(isPresented: $showStats) { StatsView() }
            .sheet(isPresented: $showMap) {
                GlobalMapSheet { id in selection = id }
            }
            .confirmationDialog(
                "Supprimer cette randonnée ?",
                isPresented: deleteDialogBinding,
                titleVisibility: .visible,
                presenting: hikeToDelete
            ) { h in
                Button("Supprimer la randonnée seulement", role: .destructive) {
                    delete(h, trashFiles: false)
                }
                Button("Supprimer et mettre photos, vidéos et GPX à la corbeille", role: .destructive) {
                    delete(h, trashFiles: true)
                }
                Button("Annuler", role: .cancel) {}
            } message: { h in
                Text("« \(h.name) »")
            }
            .alert("Information", isPresented: backupAlertBinding) {
                Button("OK") {}
            } message: {
                Text(backupMessage ?? "")
            }
            .confirmationDialog(
                "Restaurer cette sauvegarde ?",
                isPresented: restoreBinding,
                titleVisibility: .visible,
                presenting: snapshotToRestore
            ) { s in
                Button("Restaurer la sauvegarde du \(s.label)", role: .destructive) {
                    let msg = store.restoreSnapshot(s)
                    Task {
                        try? await Task.sleep(for: .milliseconds(400))
                        backupMessage = msg
                    }
                }
                Button("Annuler", role: .cancel) {}
            } message: { s in
                Text("Tes données actuelles seront remplacées par les \(s.count) randonnée(s) de cette sauvegarde. L'état actuel est gardé dans un fichier à part. Photos et GPX ne sont pas touchés.")
            }
            .alert("Restaurer depuis ce zip ?",
                   isPresented: zipBinding,
                   presenting: zipPlan) { plan in
                Button("Restaurer", role: .destructive) {
                    let msg = store.applyZipRestore(plan)
                    Task {
                        try? await Task.sleep(for: .milliseconds(400))
                        backupMessage = msg
                    }
                }
                Button("Annuler", role: .cancel) { store.discardZipRestore(plan) }
            } message: { plan in
                Text("Le zip contient \(plan.hikes.count) randonnée(s), \(plan.mediaFolders) dossier(s) de médias et \(plan.gpxFiles) fichier(s) GPX.\n\nTa liste de randonnées actuelle sera remplacée par celle du zip (l'état actuel est gardé dans un fichier à part). Les photos, vidéos et GPX du zip sont ajoutés s'ils manquent. Aucun fichier existant n'est écrasé ni supprimé.")
            }
    }
    
    private var shortcuts: some View {
        Group {
            Button("Nouvelle randonnée") {
                if editing == nil { editing = Hike() }
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("Rechercher") { searchFocused = true }
                .keyboardShortcut("f", modifiers: .command)

            Button("Modifier la randonnée") {
                if editing == nil, let h = store.hikes.first(where: { $0.id == selection }) {
                    editing = h
                }
            }
            .keyboardShortcut("e", modifiers: .command)
            
            Button("Supprimer la randonnée") {
                if editing == nil, !searchFocused,
                   let h = store.hikes.first(where: { $0.id == selection }) {
                    hikeToDelete = h
                }
            }
            .keyboardShortcut(.delete, modifiers: .command)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
    }

    private var deleteDialogBinding: Binding<Bool> {
        Binding(get: { hikeToDelete != nil }, set: { if !$0 { hikeToDelete = nil } })
    }

    private var backupAlertBinding: Binding<Bool> {
        Binding(get: { backupMessage != nil }, set: { if !$0 { backupMessage = nil } })
    }
    
    private var restoreBinding: Binding<Bool> {
        Binding(get: { snapshotToRestore != nil }, set: { if !$0 { snapshotToRestore = nil } })
    }
    
    private var zipBinding: Binding<Bool> {
        Binding(get: { zipPlan != nil }, set: { if !$0 { zipPlan = nil } })
    }
    
    private var recoveryBinding: Binding<Bool> {
        Binding(get: { store.recovery != nil }, set: { if !$0 { store.recovery = nil } })
    }

    private func recoveryText(_ issue: RecoveryIssue) -> String {
        var t = "randos.json ne peut pas être lu. Il n'a pas été modifié et rien ne sera écrasé sans ton accord.\n\n"
        if let d = issue.snapshotDate {
            t += "Dernière sauvegarde valide : \(d) (\(issue.snapshotCount) randonnées). Elle contient toutes les infos.\n\n"
        } else {
            t += "Aucune sauvegarde valide n'a été trouvée.\n\n"
        }
        t += "La reconstitution ne retrouve que le nom, la date, le dossier photos et les valeurs du GPX. Météo, canton, cotation et remarques seront à refaire."
        return t
    }

    private var splitView: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detailView
        }
    }

    @ViewBuilder
    private var detailView: some View {
        if let hike = store.hikes.first(where: { $0.id == selection }) {
            HikeDetailView(hike: hike) { editing = hike }
                .id(hike.id)
                .toolbar {
                    ToolbarItemGroup {
                        Button { editing = hike } label: {
                            Label("Modifier", systemImage: "pencil")
                        }
                        .labelStyle(.titleAndIcon)
                        .help("Modifier cette randonnée (⌘E)")
                        
                        Button { exportPDF(hike) } label: {
                            Label("Exporter en PDF", systemImage: "doc.richtext")
                        }
                        .disabled(isExportingPDF)
                        .help("Exporter cette randonnée en PDF")

                        Button { hikeToDelete = hike } label: {
                            Label("Supprimer", systemImage: "trash")
                        }
                        .help("Supprimer cette randonnée (⌘⌫)")
                    }
                }
        } else {
            ContentUnavailableView(
                "Aucune randonnée sélectionnée",
                systemImage: "figure.hiking",
                description: Text("Choisis une randonnée dans la liste pour voir sa fiche.")
            )
        }
    }

    private var sidebar: some View {
        List(selection: $selection) {
            ForEach(groups) { group in
                Section(group.title) {
                    ForEach(group.hikes) { hike in
                        HikeRow(hike: hike)
                            .tag(hike.id)
                            .contextMenu {
                                Button("Modifier cette randonnée") { editing = hike }
                                Button("Supprimer…", role: .destructive) { hikeToDelete = hike }
                            }
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                if store.savingBlocked { lockBanner }
                filterBar
                statusPicker
                searchRow
            }
        }
        .overlay { emptyOverlay }
        .navigationSplitViewColumnWidth(min: 300, ideal: 340)
        .toolbar {
            ToolbarItem {
                Button { editing = Hike() } label: {
                    Label("Nouvelle randonnée", systemImage: "plus")
                }
                .labelStyle(.titleAndIcon)
                .help("Créer une nouvelle randonnée")
            }
        }
    }

    @ViewBuilder
    private var emptyOverlay: some View {
        if store.hikes.isEmpty {
            ContentUnavailableView {
                Label("Aucune randonnée", systemImage: "mountain.2")
            } description: {
                Text("Ajoute ta première sortie, faite ou prévue.")
            } actions: {
                Button("Nouvelle randonnée") { editing = Hike() }
                    .buttonStyle(.borderedProminent)
            }
        } else if filtered.isEmpty {
            if search.isEmpty {
                ContentUnavailableView(
                    "Aucun résultat",
                    systemImage: "line.3.horizontal.decrease.circle",
                    description: Text("Aucune randonnée ne correspond aux filtres.")
                )
            } else {
                ContentUnavailableView.search(text: search)
            }
        }
    }
    
    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Rechercher", text: $search)
                .textFieldStyle(.plain)
                .focused($searchFocused)
            if !search.isEmpty {
                Button { search = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 8))
        .hoverBorder(isActive: searchFocused)
    }
    
    private var searchRow: some View {
        HStack(spacing: 8) {
            searchField
            Button { showMap = true } label: {
                Image(systemName: "map")
            }
            .buttonStyle(.borderless)
            .hoverHighlight()
            .help("Carte de toutes les randonnées")
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }
    
    private var lockBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            Text("Données non chargées : rien n'est enregistré.").font(.caption)
            Spacer()
            Button("Réparer…") { store.showRecoveryAlert() }.font(.caption)
        }
        .padding(.horizontal, 12).padding(.vertical, 6)
        .background(Color.orange.opacity(0.15))
    }
    
    private var statusPicker: some View {
        HoverSegmentedControl(options: StatusFilter.allCases, selection: $statusFilter) { $0.label }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
    }

    private var filterBar: some View {
        HStack(spacing: 8) {
            Menu {
                Picker("Trier par", selection: $sort) {
                    ForEach(SortOption.allCases) { Text($0.label).tag($0) }
                }
                Picker("Difficulté", selection: $difficultyFilter) {
                    Text("Toutes").tag(String?.none)
                    ForEach(Cotation.basic, id: \.self) { level in
                        Text(level).tag(Optional(level))
                    }
                }
                Picker("Canton", selection: $cantonFilter) {
                    Text("Tous").tag(String?.none)
                    ForEach(allCantons, id: \.self) { canton in
                        Text(canton).tag(Optional(canton))
                    }
                }
                Divider()
                Button("Réinitialiser les filtres") {
                    statusFilter = .all
                    difficultyFilter = nil
                    cantonFilter = nil
                }
                .disabled(!isFiltered)
            } label: {
                Label("Trier et filtrer",
                      systemImage: isFiltered ? "line.3.horizontal.decrease.circle.fill"
                                              : "line.3.horizontal.decrease.circle")
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .hoverHighlight()

            Spacer()

            Text("\(filtered.count) / \(store.hikes.count)")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            Button { showStats = true } label: {
                Image(systemName: "chart.bar.xaxis")
            }
            .buttonStyle(.borderless)
            .help("Bilan : statistiques de tes randonnées")
            .hoverHighlight()

            backupMenu
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
    }
    
    private var backupMenu: some View {
        Menu {
            Button("Créer une sauvegarde maintenant") {
                backupMessage = store.snapshotNow()
            }
            Menu("Restaurer une sauvegarde") {
                if store.snapshots.isEmpty {
                    Text("Aucune sauvegarde")
                }
                ForEach(store.snapshots) { s in
                    Button("\(s.label) · \(s.count) randonnée(s)") { snapshotToRestore = s }
                }
            }
            Button("Restaurer depuis un zip…", action: chooseZipForRestore)
            Divider()
            Button("Exporter une sauvegarde complète (zip)…", action: exportBackup)
            Button("Ouvrir le dossier des données") {
                NSWorkspace.shared.open(store.root)
            }
            Divider()
            Text(store.snapshots.first.map { "Dernière sauvegarde : \($0.label)" }
                    ?? "Aucune sauvegarde automatique")
        } label: {
            Image(systemName: "externaldrive")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .hoverHighlight()
        .help("Sauvegardes et dossier des données")
    }

    // MARK: Actions

    private func delete(_ hike: Hike, trashFiles: Bool) {
        if selection == hike.id { selection = nil }
        store.delete(hike, trashFiles: trashFiles)
    }
    
    private func chooseZipForRestore() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.zip]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choisis une sauvegarde complète de WildHiki (.zip)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        Task {
            do {
                zipPlan = try await store.prepareZipRestore(url)
            } catch {
                backupMessage = "Restauration impossible : \(error.localizedDescription)"
            }
        }
    }
    
    private func exportPDF(_ hike: Hike) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let base = Hike.suggestedFolder(date: hike.date, name: hike.name)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        panel.nameFieldStringValue = "\(base).pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }

        isExportingPDF = true
        Task {
            let error = await HikePDF.export(hike: hike, store: store, to: url)
            isExportingPDF = false
            if let error {
                backupMessage = "Export PDF impossible : \(error)"
            } else {
                NSWorkspace.shared.activateFileViewerSelecting([url])
            }
        }
    }

    private func exportBackup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "MesRandos-sauvegarde-\(Date().fileDayText).zip"
        panel.allowedContentTypes = [.zip]
        guard panel.runModal() == .OK, let dest = panel.url else { return }

        let src = store.root
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try HikeStore.makeZip(of: src, to: dest) }
            }.value
            switch result {
            case .success:
                backupMessage = "Sauvegarde créée : \(dest.lastPathComponent)"
            case .failure(let error):
                backupMessage = "Échec de la sauvegarde : \(error.localizedDescription)"
            }
        }
    }
}

// MARK: - Ligne de liste

struct HikeRow: View {
    @Environment(\.backgroundProminence) private var backgroundProminence
    private func iconStyle(_ color: Color) -> AnyShapeStyle {
        backgroundProminence == .increased ? AnyShapeStyle(.secondary) : AnyShapeStyle(color)
    }
    
    let hike: Hike

    var body: some View {
        HStack(spacing: 10) {
            CoverView(hike: hike)

            VStack(alignment: .leading, spacing: 3) {
                Text(hike.name).font(.headline).lineLimit(2)
                HStack(spacing: 6) {
                    Text("\(hike.date.shortText) · \(hike.canton)")
                        .font(.caption).foregroundStyle(.secondary)
                    if hike.isPlanned {
                        Text("Prévue")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Color.blue.opacity(0.15), in: Capsule())
                            .foregroundStyle(.blue)
                    }
                }
                HStack(spacing: 10) {
                    Group {
                        if hike.weather.isEmpty {
                            Color.clear
                        } else {
                            Image(systemName: hike.weatherIcon)
                                .foregroundStyle(iconStyle(hike.weatherColor))
                        }
                    }
                    .frame(width: 18)

                    Label {
                        Text(hike.distanceText)
                    } icon: {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                            .foregroundStyle(iconStyle(.blue))
                    }
                    .frame(minWidth: 84, alignment: .leading)

                    Label {
                        Text(hike.ascentText)
                    } icon: {
                        Image(systemName: "arrow.up.right")
                            .foregroundStyle(iconStyle(HoverTheme.color))
                    }
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Vignette

struct CoverView: View {
    @EnvironmentObject var store: HikeStore
    let hike: Hike

    var body: some View {
        Group {
            if let url = store.coverURL(for: hike) {
                ThumbnailView(url: url, size: 56)
            } else {
                ZStack {
                    Color.gray.opacity(0.15)
                    Image(systemName: "mountain.2.fill").foregroundStyle(.secondary)
                }
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
        }
        .overlay(alignment: .bottomLeading) {
            if !hike.difficulty.isEmpty {
                Text(hike.difficulty)
                    .font(.system(size: 10, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.horizontal, 5).padding(.vertical, 2)
                    .background(Cotation.color(for: hike.difficulty), in: Capsule())
                    .foregroundStyle(Cotation.textColor(for: hike.difficulty))
                    .padding(3)
            }
        }
    }
}
