import SwiftUI
import AVKit

struct MediaViewer: View {
    @State private var model: MediaViewerModel
    @EnvironmentObject var store: HikeStore
    @Binding var index: Int?
    @State private var confirmDelete = false
    @State private var trashError: String?
    let isCover: (URL) -> Bool
    let onToggleCover: (URL) -> Void
    
    init(files: [URL], index: Binding<Int?>,
         isCover: @escaping (URL) -> Bool,
         onToggleCover: @escaping (URL) -> Void) {
        _model = State(initialValue: MediaViewerModel(files: files))
        _index = index
        self.isCover = isCover
        self.onToggleCover = onToggleCover
    }
    
    private var items: [URL] { model.items }
    private var current: Int { min(max(index ?? 0, 0), max(items.count - 1, 0)) }
    private var url: URL? { items.indices.contains(current) ? items[current] : nil }
    private var isVideo: Bool {
        guard let url else { return false }
        return model.isVideo(url)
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
        .alert("Corbeille impossible",
               isPresented: Binding(get: { trashError != nil }, set: { if !$0 { trashError = nil } })) {
            Button("OK") {}
        } message: {
            Text(trashError ?? "")
        }
        .frame(width: viewerSize.width, height: viewerSize.height)
        .onAppear { reload() }
        .onChange(of: index) { reload() }
        .onChange(of: model.showInfo) { model.loadInfo(at: current) }
        .onDisappear { model.stop() }
    }
    
    private func reload() {
        model.load(at: current)
        model.loadInfo(at: current)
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
            if model.showInfo { infoPanel }
        }
    }
    
    @ViewBuilder
    private func mediaContent(size: CGSize) -> some View {
        if isVideo, let url {
            VideoPlayer(player: model.player)
                .frame(width: size.width, height: size.height)
                .id(url)
        } else if let image = model.image {
            ZStack {
                Image(nsImage: image)
                    .resizable().scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .blur(radius: 40).opacity(0.55)
                    .clipped()
                Image(nsImage: image)
                    .resizable().scaledToFit()
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(model.zoom)
                    .offset(model.offset)
                    .gesture(magnify)
                    .simultaneousGesture(drag)
                    .onTapGesture(count: 2) { model.toggleDoubleTapZoom() }
            }
            .id(model.shownURL)
            .transition(.opacity)
        }
    }
    
    private var magnify: some Gesture {
        MagnifyGesture()
            .onChanged { v in
                model.zoom = min(8, max(1, model.committedZoom * v.magnification))
            }
            .onEnded { _ in
                model.committedZoom = model.zoom
                if model.zoom <= 1.01 { model.resetZoom() }
            }
    }
    
    private var drag: some Gesture {
        DragGesture()
            .onChanged { v in
                guard model.zoom > 1 else { return }
                model.offset = CGSize(
                    width: model.committedOffset.width + v.translation.width,
                    height: model.committedOffset.height + v.translation.height)
            }
            .onEnded { _ in model.committedOffset = model.offset }
    }
    
    private func zoomBy(_ factor: CGFloat) {
        guard !isVideo else { return }
        model.zoomBy(factor)
    }
    
    private var shortcuts: some View {
        Group {
            Button("") { model.togglePlayback() }.keyboardShortcut(.space, modifiers: [])
            Button("") { zoomBy(1.25) }.keyboardShortcut("+", modifiers: [])
            Button("") { zoomBy(1.25) }.keyboardShortcut("=", modifiers: [])
            Button("") { zoomBy(0.8) }.keyboardShortcut("-", modifiers: [])
            Button("") { model.toggleInfo() }.keyboardShortcut("i", modifiers: [])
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
                if !model.dateText.isEmpty {
                    Text(model.dateText).font(.caption).opacity(0.8)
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
                .disabled(store.isReadOnly)
                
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
                        .disabled(store.isReadOnly)
                    }
                    
                    ViewerIconButton(
                        icon: model.showInfo ? "info.circle.fill" : "info.circle",
                        help: model.showInfo ? "Masquer les informations (I)"
                        : "Afficher les informations du média (I)"
                    ) {
                        model.toggleInfo()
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
            ForEach(model.infoRows) { row in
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
    
    // MARK: Suppression
    
    private func deleteCurrent() {
        guard let file = url else { return }
        let old = index
        model.player?.pause()
        guard store.removeMedia(file) else {
            if isVideo { model.togglePlayback() }
            let message = store.errorMessage
            store.errorMessage = nil
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                trashError = message
            }
            return
        }
        if isCover(file) { onToggleCover(file) }
        let newIndex = model.remove(at: current)
        index = newIndex
        if let newIndex, old == newIndex {
            model.load(at: newIndex)
            model.loadInfo(at: newIndex)
        }
    }
}
