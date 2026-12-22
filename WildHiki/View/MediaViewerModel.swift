import SwiftUI
import AVKit
import Observation

@MainActor
@Observable
final class MediaViewerModel {
    var items: [URL]
    var player: AVPlayer?
    var image: NSImage?
    var shownURL: URL?
    var dateText = ""
    var zoom: CGFloat = 1
    var committedZoom: CGFloat = 1
    var offset: CGSize = .zero
    var committedOffset: CGSize = .zero
    var showInfo = false
    var infoRows: [InfoRow] = []

    @ObservationIgnored private let cache = ImageCache()
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var infoTask: Task<Void, Never>?

    init(files: [URL]) {
        items = files
    }

    func isVideo(_ url: URL) -> Bool {
        videoExtensions.contains(url.pathExtension.lowercased())
    }

    // MARK: Chargement

    func load(at current: Int) {
        loadTask?.cancel()
        resetZoom()
        player?.pause()
        player = nil
        dateText = ""
        guard items.indices.contains(current) else { image = nil; return }
        let url = items[current]

        let d = HikeStore.captureDate(of: url)
        if d.timeIntervalSince1970 > 0 {
            dateText = d.shortDateTimeText
        }
        if isVideo(url) {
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
            prefetchNeighbors(around: current)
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
                prefetchNeighbors(around: current)
            }
        }
    }

    private func prefetchNeighbors(around current: Int) {
        guard items.count > 1, items.indices.contains(current) else { return }
        let neighbors = [-1, 1]
            .map { items[(current + $0 + items.count) % items.count] }
            .filter { !isVideo($0) }
        for u in neighbors where cache[u] == nil {
            Task {
                let img = await Task.detached(priority: .utility) {
                    downsampledImage(at: u, maxPixel: 4096)
                }.value
                if let img { cache[u] = img }
            }
        }
    }

    // MARK: Informations

    func toggleInfo() {
        withAnimation(.easeOut(duration: 0.15)) { showInfo.toggle() }
    }

    func loadInfo(at current: Int) {
        infoTask?.cancel()
        guard showInfo, items.indices.contains(current) else { return }
        let url = items[current]
        let video = isVideo(url)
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

    // MARK: Zoom et lecture

    func resetZoom() {
        zoom = 1
        committedZoom = 1
        offset = .zero
        committedOffset = .zero
    }

    func zoomBy(_ factor: CGFloat) {
        withAnimation(.easeInOut(duration: 0.15)) {
            zoom = min(8, max(1, zoom * factor))
            committedZoom = zoom
            if zoom <= 1.01 { resetZoom() }
        }
    }

    func toggleDoubleTapZoom() {
        withAnimation(.easeInOut(duration: 0.2)) {
            if zoom > 1 {
                resetZoom()
            } else {
                zoom = 2.5
                committedZoom = 2.5
            }
        }
    }

    func togglePlayback() {
        guard let player else { return }
        if player.timeControlStatus == .playing { player.pause() } else { player.play() }
    }

    // MARK: Suppression et fermeture

    /// Met le fichier à la corbeille et renvoie le nouvel index (nil s'il ne reste rien).
    func trashItem(at current: Int) -> Int? {
        guard items.indices.contains(current) else { return nil }
        player?.pause()
        try? FileManager.default.trashItem(at: items[current], resultingItemURL: nil)
        items.remove(at: current)
        return items.isEmpty ? nil : min(current, items.count - 1)
    }

    func stop() {
        player?.pause()
        loadTask?.cancel()
        infoTask?.cancel()
        cache.removeAll()
    }
}
