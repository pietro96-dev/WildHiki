import SwiftUI
import AVKit
import ImageIO

struct MediaViewer: View {
    @State private var items: [URL]
    @Binding var index: Int?
    @State private var player: AVPlayer?
    @State private var image: NSImage?
    @State private var dateText = ""
    @State private var confirmDelete = false
    @State private var zoom: CGFloat = 1
    @State private var committedZoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var committedOffset: CGSize = .zero
    @State private var loadTask: Task<Void, Never>?
    @State private var shownURL: URL?
    @State private var cache: [URL: NSImage] = [:]
    let isCover: (URL) -> Bool
    let onToggleCover: (URL) -> Void
    @State private var showInfo = false
    @State private var infoRows: [InfoRow] = []
    @State private var infoTask: Task<Void, Never>?

    init(files: [URL], index: Binding<Int?>,
         isCover: @escaping (URL) -> Bool,
         onToggleCover: @escaping (URL) -> Void) {
        _items = State(initialValue: files)
        _index = index
        self.isCover = isCover
        self.onToggleCover = onToggleCover
    }

    private var current: Int { min(max(index ?? 0, 0), max(items.count - 1, 0)) }
    private var url: URL? { items.indices.contains(current) ? items[current] : nil }
    private var isVideo: Bool {
        guard let url else { return false }
        return videoExtensions.contains(url.pathExtension.lowercased())
    }

    private var viewerSize: CGSize {
        let f = NSScreen.main?.visibleFrame.size ?? CGSize(width: 1400, height: 900)
        return CGSize(width: max(900, f.width * 0.85), height: max(650, f.height * 0.88))
    }

    var body: some View {
        VStack(spacing: 0) {
            mediaArea
            strip
        }
        .background(Color.black)
        .background(shortcuts)
        .confirmationDialog("Mettre ce fichier à la corbeille ?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Mettre à la corbeille", role: .destructive, action: deleteCurrent)
            Button("Annuler", role: .cancel) {}
        } message: {
            Text(url?.lastPathComponent ?? "")
        }
        .frame(width: viewerSize.width, height: viewerSize.height)
        .onAppear { loadCurrent(); loadInfo() }
        .onChange(of: index) { loadCurrent(); loadInfo() }
        .onChange(of: showInfo) { loadInfo() }
        .onDisappear {
            player?.pause()
            loadTask?.cancel()
        }
    }

    // MARK: Zone principale

    private var mediaArea: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                mediaContent(size: geo.size)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .overlay(alignment: .leading) { navButton("chevron.left", -1, .leftArrow) }
        .overlay(alignment: .trailing) { navButton("chevron.right", 1, .rightArrow) }
        .overlay(alignment: .top) { topBar }
        .overlay(alignment: .topTrailing) {
            if showInfo { infoPanel }
        }
    }

    @ViewBuilder
    private func mediaContent(size: CGSize) -> some View {
        if isVideo, let url {
            VideoPlayer(player: player)
                .frame(width: size.width, height: size.height)
                .id(url)
        } else if let image {
            ZStack {
                Image(nsImage: image)
                    .resizable().scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .blur(radius: 40).opacity(0.55)
                    .clipped()
                Image(nsImage: image)
                    .resizable().scaledToFit()
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(zoom)
                    .offset(offset)
                    .gesture(magnify)
                    .simultaneousGesture(drag)
                    .onTapGesture(count: 2) {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            if zoom > 1 {
                                resetZoom()
                            } else {
                                zoom = 2.5
                                committedZoom = 2.5
                            }
                        }
                    }
            }
            .id(shownURL)
            .transition(.opacity)
        }
    }

    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { v in zoom = min(8, max(1, committedZoom * v.magnification)) }
            .onEnded { _ in
                committedZoom = zoom
                if zoom <= 1.01 { resetZoom() }
            }
    }

    private var drag: some Gesture {
        DragGesture()
            .onChanged { v in
                guard zoom > 1 else { return }
                offset = CGSize(width: committedOffset.width + v.translation.width,
                                height: committedOffset.height + v.translation.height)
            }
            .onEnded { _ in committedOffset = offset }
    }

    private func resetZoom() {
        zoom = 1
        committedZoom = 1
        offset = .zero
        committedOffset = .zero
    }
    
    private func zoomBy(_ factor: CGFloat) {
        guard !isVideo else { return }
        withAnimation(.easeInOut(duration: 0.15)) {
            zoom = min(8, max(1, zoom * factor))
            committedZoom = zoom
            if zoom <= 1.01 { resetZoom() }
        }
    }

    private func togglePlayback() {
        guard let player else { return }
        if player.timeControlStatus == .playing { player.pause() } else { player.play() }
    }
    
    private func toggleInfo() {
        withAnimation(.easeOut(duration: 0.15)) { showInfo.toggle() }
    }

    private func loadInfo() {
        infoTask?.cancel()
        guard showInfo, let url else { return }
        let video = isVideo
        let date = dateText
        infoTask = Task {
            var rows = await Task.detached {
                await readMetadata(for: url, isVideo: video)
            }.value
            if !date.isEmpty {
                rows.insert(InfoRow(label: "Date", value: date), at: min(1, rows.count))
            }
            if !Task.isCancelled { infoRows = rows }
        }
    }
    
    private var shortcuts: some View {
        Group {
            Button("") { togglePlayback() }.keyboardShortcut(.space, modifiers: [])
            Button("") { zoomBy(1.25) }.keyboardShortcut("+", modifiers: [])
            Button("") { zoomBy(1.25) }.keyboardShortcut("=", modifiers: [])
            Button("") { zoomBy(0.8) }.keyboardShortcut("-", modifiers: [])
            Button("") { toggleInfo() }.keyboardShortcut("i", modifiers: [])
        }
        .opacity(0)
        .allowsHitTesting(false)
        .frame(width: 0, height: 0)
    }

    // MARK: Barre du haut

    private var topBar: some View {
        ZStack {
            VStack(spacing: 2) {
                Text("\(current + 1) / \(items.count) · \(url?.lastPathComponent ?? "")")
                    .font(.callout)
                if !dateText.isEmpty {
                    Text(dateText).font(.caption).opacity(0.8)
                }
            }
            .padding(.horizontal, 14).padding(.vertical, 6)
            .background(.black.opacity(0.55), in: RoundedRectangle(cornerRadius: 14))
            .foregroundStyle(.white)

            HStack {
                ViewerIconButton(icon: "trash", help: "Mettre à la corbeille (⌘⌫)", hoverColor: .red) {
                    confirmDelete = true
                }
                .keyboardShortcut(.delete, modifiers: .command)

                Spacer()

                HStack(spacing: 8) {
                    if !isVideo, let url {
                        let active = isCover(url)
                        ViewerIconButton(
                            icon: active ? "star.fill" : "star",
                            help: active ? "Revenir à la couverture automatique"
                                         : "Définir comme photo de couverture",
                            hoverColor: .yellow,
                            activeColor: active ? .yellow : nil
                        ) {
                            onToggleCover(url)
                        }
                    }

                    ViewerIconButton(
                        icon: showInfo ? "info.circle.fill" : "info.circle",
                        help: showInfo ? "Masquer les informations (I)" : "Afficher les informations du média (I)"
                    ) {
                        toggleInfo()
                    }

                    ViewerIconButton(icon: "xmark", help: "Fermer (Échap)") {
                        index = nil
                    }
                    .keyboardShortcut(.cancelAction)
                }
            }
        }
        .padding(14)
    }
    
    private var infoPanel: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Informations").font(.headline)
            ForEach(infoRows) { row in
                VStack(alignment: .leading, spacing: 1) {
                    Text(row.label).font(.caption).foregroundStyle(.white.opacity(0.6))
                    Text(row.value).font(.callout).textSelection(.enabled)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .frame(width: 280, alignment: .leading)
        .background(Color.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Color.white.opacity(0.15), lineWidth: 0.5))
        .padding(.trailing, 14)
        .padding(.top, 62)
        .transition(.opacity)
    }

    private func navButton(_ icon: String, _ delta: Int, _ key: KeyEquivalent) -> some View {
        ViewerIconButton(
            icon: icon,
            help: delta < 0 ? "Média précédent (←)" : "Média suivant (→)",
            size: 40
        ) {
            guard !items.isEmpty else { return }
            index = (current + delta + items.count) % items.count
        }
        .keyboardShortcut(key, modifiers: [])
        .padding()
    }

    // MARK: Bande de miniatures

    private var strip: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 6) {
                    ForEach(items.indices, id: \.self) { i in
                        ThumbnailView(url: items[i], size: 56)
                            .overlay(
                                RoundedRectangle(cornerRadius: 8)
                                    .strokeBorder(Color.white, lineWidth: i == current ? 2.5 : 0)
                            )
                            .opacity(i == current ? 1 : 0.6)
                            .onTapGesture { index = i }
                            .id(i)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
            }
            .onAppear { proxy.scrollTo(current, anchor: .center) }
            .onChange(of: index) {
                withAnimation { proxy.scrollTo(current, anchor: .center) }
            }
        }
        .frame(height: 76)
        .background(Color.black)
    }

    // MARK: Chargement et suppression

    private func loadCurrent() {
        loadTask?.cancel()
        resetZoom()
        player?.pause()
        player = nil
        dateText = ""
        guard let url else { image = nil; return }

        let d = HikeStore.captureDate(of: url)
        if d.timeIntervalSince1970 > 0 {
            dateText = d.shortDateTimeText
        }
        if isVideo {
            image = nil
            player = AVPlayer(url: url)
            player?.play()
            return
        }
        if let cached = cache[url] {
            withAnimation(.easeInOut(duration: 0.2)) {
                image = cached
                shownURL = url
            }
            prefetchNeighbors()
            return
        }
        loadTask = Task {
            let loaded = await Task.detached(priority: .userInitiated) {
                downsampledImage(at: url, maxPixel: 4096)
            }.value
            if !Task.isCancelled {
                if let loaded { cache[url] = loaded }
                withAnimation(.easeInOut(duration: 0.2)) {
                    image = loaded
                    shownURL = url
                }
                prefetchNeighbors()
            }
        }
    }
    
    private func prefetchNeighbors() {
        guard items.count > 1 else { return }
        let neighbors = [-1, 1]
            .map { items[(current + $0 + items.count) % items.count] }
            .filter { !videoExtensions.contains($0.pathExtension.lowercased()) }
        cache = cache.filter { neighbors.contains($0.key) || $0.key == url }
        for u in neighbors where cache[u] == nil {
            Task {
                let img = await Task.detached(priority: .utility) {
                    downsampledImage(at: u, maxPixel: 4096)
                }.value
                if let img { cache[u] = img }
            }
        }
    }

    private func deleteCurrent() {
        guard let url else { return }
        player?.pause()
        try? FileManager.default.trashItem(at: url, resultingItemURL: nil)
        items.remove(at: current)
        if items.isEmpty {
            index = nil
        } else {
            let newIndex = min(current, items.count - 1)
            let unchanged = (index == newIndex)
            index = newIndex
            if unchanged { loadCurrent() }
        }
    }
}

private struct ViewerPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
