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
    @FocusState private var listFocused: Bool
    @State private var pdfHike: Hike?
    @State private var busyMessage: String?
    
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
            .overlay {
                if let busyMessage {
                    ZStack {
                        Color.black.opacity(0.15)
                        VStack(spacing: 12) {
                            ProgressView()
                            Text(busyMessage)
                                .font(.callout)
                        }
                        .padding(24)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                    }
                    .transition(.opacity)
                }
            }
            .animation(.easeInOut(duration: 0.2), value: busyMessage)
            .alert("Fichier de données illisible",
                   isPresented: $store.recovery.isPresent(),
                   presenting: store.recovery) { issue in
                if let d = issue.snapshotDate {
                    Button("Restaurer la sauvegarde du \(d)") {
                        runRestore("Restauration en cours…") { store.restoreLatestSnapshot() }
                    }
                }
                Button("Reconstituer depuis GPX et médias") {
                    Task {
                        busyMessage = "Reconstitution en cours…"
                        let message = await store.reconstructFromFiles()
                        busyMessage = nil
                        announce(message)
                    }
                }
                Button("Ne rien faire", role: .cancel) {}
            } message: { issue in
                Text(recoveryText(issue))
            }
            .navigationTitle("")
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                if store.dailySnapshot() { store.refreshSnapshots() }
            }
            .background(shortcuts)
            .sheet(item: $editing) { hike in
                HikeFormView(hike: hike) { saved in
                    if let i = store.hikes.firstIndex(where: { $0.id == saved.id }) {
                        store.hikes[i] = saved
                    } else {
                        store.hikes.append(saved)
                        if !store.isReadOnly { select(saved.id) }
                    }
                    return !store.isReadOnly
                }
            }
            .sheet(isPresented: $showStats) { StatsView() }
            .sheet(item: $pdfHike) { hike in
                PDFPhotoPicker(hike: hike,
                               images: HikePDF.photoCandidates(for: hike, store: store)) { chosen in
                    Task {
                        try? await Task.sleep(for: .milliseconds(300))
                        exportPDF(hike, photos: chosen)
                    }
                }
            }
            .sheet(isPresented: $showMap) {
                GlobalMapSheet { id in select(id) }
            }
            .confirmationDialog(
                "Supprimer cette randonnée ?",
                isPresented: $hikeToDelete.isPresent(),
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
            .alert("Information", isPresented: $backupMessage.isPresent()) {
                Button("OK") {}
            } message: {
                Text(backupMessage ?? "")
            }
            .alert("Action impossible", isPresented: $store.errorMessage.isPresent()) {
                Button("OK") {}
            } message: {
                Text(store.errorMessage ?? "")
            }
            .confirmationDialog(
                "Restaurer cette sauvegarde ?",
                isPresented: $snapshotToRestore.isPresent(),
                titleVisibility: .visible,
                presenting: snapshotToRestore
            ) { s in
                Button("Restaurer la sauvegarde du \(s.label)", role: .destructive) {
                    runRestore("Restauration en cours…") { store.restoreSnapshot(s) }
                }
                Button("Annuler", role: .cancel) {}
            } message: { s in
                Text("Tes données actuelles seront remplacées par les \(s.count) randonnée(s) de cette sauvegarde. L'état actuel est gardé dans un fichier à part. Photos et GPX ne sont pas touchés.")
            }
            .alert("Restaurer depuis ce zip ?",
                   isPresented: $zipPlan.isPresent(),
                   presenting: zipPlan) { plan in
                Button("Restaurer", role: .destructive) {
                    runRestore("Restauration en cours…") { store.applyZipRestore(plan) }
                }
                Button("Annuler", role: .cancel) { store.discardZipRestore(plan) }
            } message: { plan in
                Text("Le zip contient \(plan.hikes.count) randonnée(s), \(plan.mediaFolders) dossier(s) de médias et \(plan.gpxFiles) fichier(s) GPX.\n\nTa liste de randonnées actuelle sera remplacée par celle du zip (l'état actuel est gardé dans un fichier à part). Les photos, vidéos et GPX du zip sont ajoutés s'ils manquent. Aucun fichier existant n'est écrasé ni supprimé.")
            }
    }
    
    private var shortcuts: some View {
        Group {
            Button("Nouvelle randonnée") {
                if editing == nil { startNew() }
            }
            .keyboardShortcut("n", modifiers: .command)
            .disabled(isBusy)
            
            Button("Rechercher") { searchFocused = true }
                .keyboardShortcut("f", modifiers: .command)
            
            Button("Modifier la randonnée") {
                if editing == nil, let h = store.hikes.first(where: { $0.id == selection }) {
                    startEdit(h)
                }
            }
            .keyboardShortcut("e", modifiers: .command)
            .disabled(isBusy)
            
            Button("Supprimer la randonnée") {
                if editing == nil, !searchFocused,
                   let h = store.hikes.first(where: { $0.id == selection }) {
                    askDelete(h)
                }
            }
            .keyboardShortcut(.delete, modifiers: .command)
            .disabled(isBusy)
        }
        .opacity(0)
        .frame(width: 0, height: 0)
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
    
    private func runRestore(_ text: String, _ work: @escaping () -> String) {
        busyMessage = text
        Task {
            try? await Task.sleep(for: .milliseconds(500))
            let result = work()
            busyMessage = nil
            announce(result)
        }
    }
    
    private func announce(_ message: String) {
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            backupMessage = message
        }
    }
    
    private func delete(_ hike: Hike, trashFiles: Bool) {
        guard store.delete(hike, trashFiles: trashFiles) else { return }
        if selection == hike.id { selection = nil }
    }
    
    private var splitView: some View {
        NavigationSplitView {
            sidebar
        } detail: {
            detailView
                .frame(minWidth: 380)
        }
    }
    
    @ViewBuilder
    private var detailView: some View {
        if let hike = store.hikes.first(where: { $0.id == selection }) {
            HikeDetailView(hike: hike)
                .id(hike.id)
                .toolbar {
                    ToolbarItemGroup {
                        Button { startEdit(hike) } label: {
                            Label("Modifier", systemImage: "pencil")
                        }
                        .labelStyle(.titleAndIcon)
                        .help("Modifier cette randonnée (⌘E)")
                        
                        Button { startPDF(hike) } label: {
                            Label("Exporter en PDF", systemImage: "doc.richtext")
                        }
                        .disabled(isExportingPDF || isBusy)
                        .help("Exporter cette randonnée en PDF")
                    }
                    
                    ToolbarSpacer(.fixed)
                    
                    ToolbarItem {
                        Button { askDelete(hike) } label: {
                            Label("Supprimer", systemImage: "trash")
                                .hoverTint(.red)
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
        ScrollViewReader { proxy in
            List {
                ForEach(groups) { group in
                    Section(group.title) {
                        ForEach(group.hikes) { hike in
                            Button {
                                selection = hike.id
                                listFocused = true
                            } label: {
                                HikeRow(hike: hike, isSelected: selection == hike.id)
                            }
                            .buttonStyle(.plain)
                            .id(hike.id)
                            .listRowBackground(Color.clear)
                            .listRowInsets(EdgeInsets(top: 1, leading: 8, bottom: 1, trailing: 8))
                            .contextMenu {
                                Button("Modifier cette randonnée") { startEdit(hike) }
                                Button("Supprimer…", role: .destructive) { askDelete(hike) }
                            }
                        }
                    }
                }
            }
            .listStyle(.sidebar)
            .focusable()
            .focused($listFocused)
            .focusEffectDisabled()
            .onMoveCommand { direction in
                switch direction {
                case .up: moveSelection(by: -1)
                case .down: moveSelection(by: 1)
                default: break
                }
            }
            .onChange(of: selection) { _, newValue in
                if let newValue { proxy.scrollTo(newValue) }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            VStack(spacing: 0) {
                if store.isReadOnly { lockBanner }
                filterBar
                statusPicker
                searchRow
            }
        }
        .overlay { emptyOverlay }
        .navigationSplitViewColumnWidth(340)
        .background(SidebarCollapseFix())
        .toolbar {
            ToolbarItem {
                Button { startNew() } label: {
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
                Button("Nouvelle randonnée") { startNew() }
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
            Text(store.writeFailed
                 ? "Enregistrement impossible : modifications bloquées."
                 : "Données non chargées : rien n'est enregistré.")
            .font(.caption)
            Spacer()
            if store.writeFailed {
                Button("Réessayer") { store.retrySaving() }.font(.caption)
            } else {
                Button("Réparer…") { store.showRecoveryAlert() }.font(.caption)
            }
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
            Button("Exporter une sauvegarde complète (zip)…", action: exportBackup)
            Button("Restaurer depuis un zip…", action: chooseZipForRestore)
            Divider()
            Menu("Restaurer une copie automatique") {
                if store.snapshots.isEmpty {
                    Text("Aucune copie automatique")
                }
                ForEach(store.snapshots) { s in
                    Button("\(s.label) · \(s.count) randonnée(s)") { if store.canRestore() { snapshotToRestore = s } }
                }
            }
            Divider()
            Button("Ouvrir le dossier des données") {
                NSWorkspace.shared.open(store.root)
            }
            Divider()
            Text(store.snapshots.first.map { "Dernière copie automatique : \($0.label)" }
                 ?? "Aucune copie automatique")
        } label: {
            Image(systemName: "externaldrive")
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .disabled(isBusy)
        .hoverHighlight()
        .help("Sauvegardes et dossier des données")
    }
    
    private var isBusy: Bool { busyMessage != nil }
    
    // MARK: Actions
    
    private func clearFilters() {
        search = ""
        statusFilter = .all
        difficultyFilter = nil
        cantonFilter = nil
    }
    
    private func select(_ id: Hike.ID) {
        if !filtered.contains(where: { $0.id == id }) { clearFilters() }
        selection = id
    }
    
    private func moveSelection(by step: Int) {
        let list = groups.flatMap(\.hikes)
        guard !list.isEmpty else { return }
        guard let current = list.firstIndex(where: { $0.id == selection }) else {
            selection = (step > 0 ? list.first : list.last)?.id
            return
        }
        let next = min(max(current + step, 0), list.count - 1)
        selection = list[next].id
    }
    
    private func chooseZipForRestore() {
        guard store.canRestore() else { return }
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.zip]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choisis une sauvegarde complète de WildHiki (.zip)"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        busyMessage = "Lecture de la sauvegarde…"
        Task {
            defer { busyMessage = nil }
            do {
                zipPlan = try await store.prepareZipRestore(url)
            } catch {
                backupMessage = "Restauration impossible : \(error.localizedDescription)"
            }
        }
    }
    
    private func startPDF(_ hike: Hike) {
        if HikePDF.photoCandidates(for: hike, store: store).isEmpty {
            exportPDF(hike, photos: [])
        } else {
            pdfHike = hike
        }
    }
    
    private func exportPDF(_ hike: Hike, photos: [URL]) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let base = Hike.suggestedFolder(date: hike.date, name: hike.name)
            .replacingOccurrences(of: "/", with: "-")
            .replacingOccurrences(of: ":", with: "-")
        panel.nameFieldStringValue = "\(base).pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        
        isExportingPDF = true
        Task {
            let outcome = await HikePDF.export(hike: hike, store: store, to: url, photos: photos)
            isExportingPDF = false
            if let error = outcome.error {
                backupMessage = "Export PDF impossible : \(error)"
            } else {
                NSWorkspace.shared.activateFileViewerSelecting([url])
                if !outcome.warnings.isEmpty {
                    backupMessage = "PDF créé, avec une réserve :\n\n" + outcome.warnings.joined(separator: "\n")
                }
            }
        }
    }
    
    private func exportBackup() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "MesRandos-sauvegarde-\(Date().fileDayText).zip"
        panel.allowedContentTypes = [.zip]
        guard panel.runModal() == .OK, let dest = panel.url else { return }
        
        let src = store.root
        guard !dest.standardizedFileURL.path.hasPrefix(src.standardizedFileURL.path + "/") else {
            backupMessage = "Choisis un emplacement en dehors du dossier MesRandos : la sauvegarde ne peut pas être enregistrée à l'intérieur d'elle-même."
            return
        }
        busyMessage = "Création de la sauvegarde…"
        Task {
            let result = await Task.detached(priority: .userInitiated) {
                Result { try HikeStore.makeZip(of: src, to: dest) }
            }.value
            busyMessage = nil
            switch result {
            case .success:
                backupMessage = "Sauvegarde créée : \(dest.lastPathComponent)"
            case .failure(let error):
                backupMessage = "Échec de la sauvegarde : \(error.localizedDescription)"
            }
        }
    }
    
    private func startNew() {
        guard !isBusy, store.canModify() else { return }
        editing = Hike()
    }
    
    private func startEdit(_ hike: Hike) {
        guard !isBusy, store.canModify() else { return }
        editing = hike
    }
    
    private func askDelete(_ hike: Hike) {
        guard !isBusy, store.canModify() else { return }
        hikeToDelete = hike
    }
}

extension Binding {
    func isPresent<Wrapped>() -> Binding<Bool> where Value == Wrapped? {
        Binding<Bool>(get: { wrappedValue != nil }, set: { if !$0 { wrappedValue = nil } })
    }
}
