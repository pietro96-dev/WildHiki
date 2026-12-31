import SwiftUI
import QuickLookThumbnailing

struct PhotoTile: View {
    let url: URL
    @State private var image: NSImage?
    @State private var isHovering = false
    
    private var isVideo: Bool {
        videoExtensions.contains(url.pathExtension.lowercased())
    }
    
    var body: some View {
        Color.gray.opacity(0.15)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(isHovering ? 1.08 : 1)
                }
            }
            .overlay {
                if isVideo {
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 34))
                        .foregroundStyle(.white)
                        .shadow(radius: 3)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .overlay(
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(Color.primary.opacity(0.08))
            )
            .contentShape(Rectangle())
            .onHover { isHovering = $0 }
            .animation(.easeOut(duration: 0.2), value: isHovering)
            .pointerStyle(.link)
            .task(id: url) {
                image = nil
                let req = QLThumbnailGenerator.Request(
                    fileAt: url, size: CGSize(width: 600, height: 600),
                    scale: NSScreen.main?.backingScaleFactor ?? 2,
                    representationTypes: .thumbnail)
                if let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: req) {
                    image = rep.nsImage
                }
            }
    }
}
