import SwiftUI
import ImageIO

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
