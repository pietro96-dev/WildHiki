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

    init(files: [URL], index: Binding<Int?>) {
        _items = State(initialValue: files)
        _index = index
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
        .confirmationDialog("Mettre ce fichier à la corbeille ?",
                            isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Mettre à la corbeille", role: .destructive, action: deleteCurrent)
            Button("Annuler", role: .cancel) {}
        } message: {
            Text(url?.lastPathComponent ?? "")
        }
        .frame(width: viewerSize.width, height: viewerSize.height)
        .onAppear(perform: loadCurrent)
        .onChange(of: index) { loadCurrent() }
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
        .overlay(alignment: .leading) { navButton("chevron.left.circle.fill", -1, .leftArrow) }
        .overlay(alignment: .trailing) { navButton("chevron.right.circle.fill", 1, .rightArrow) }
        .overlay(alignment: .top) { topBar }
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
                DeleteButton { confirmDelete = true }
                    .keyboardShortcut(.delete, modifiers: .command)
                Spacer()
                Button { index = nil } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                        Text("Fermer").font(.system(size: 13, weight: .medium))
                    }
                    .padding(.horizontal, 14).padding(.vertical, 7)
                    .background(.ultraThinMaterial, in: Capsule())
                    .overlay(Capsule().strokeBorder(Color.white.opacity(0.25), lineWidth: 0.5))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 1)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .help("Fermer (Échap)")
            }
        }
        .padding(14)
    }

    private func navButton(_ icon: String, _ delta: Int, _ key: KeyEquivalent) -> some View {
        Button {
            guard !items.isEmpty else { return }
            index = (current + delta + items.count) % items.count
        } label: {
            Image(systemName: icon).font(.system(size: 36)).foregroundStyle(.white.opacity(0.8))
        }
        .buttonStyle(.plain)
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

nonisolated private func downsampledImage(at url: URL, maxPixel: CGFloat) -> NSImage? {
    let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
    guard let source = CGImageSourceCreateWithURL(url as CFURL, sourceOptions as CFDictionary) else {
        return nil
    }
    let options: [CFString: Any] = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceCreateThumbnailWithTransform: true,
        kCGImageSourceShouldCacheImmediately: true,
        kCGImageSourceThumbnailMaxPixelSize: maxPixel
    ]
    guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
        return nil
    }
    return NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
}

struct DeleteButton: View {
    var action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: "trash")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.red.opacity(hovering ? 1 : 0.85)))
                .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .help("Mettre à la corbeille (⌘⌫)")
    }
}
