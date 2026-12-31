import SwiftUI
import QuickLookThumbnailing

struct HikeHeroHeader: View {
    @EnvironmentObject var store: HikeStore
    let hike: Hike
    var onMarkDone: () -> Void
    
    @State private var image: NSImage?
    
    var body: some View {
        let coverURL = store.coverURL(for: hike)
        
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                if !hike.difficulty.isEmpty {
                    Text(hike.difficulty)
                        .font(.headline)
                        .padding(.horizontal, 12).padding(.vertical, 4)
                        .background(Cotation.color(for: hike.difficulty), in: Capsule())
                        .foregroundStyle(Cotation.textColor(for: hike.difficulty))
                }
                if hike.isPlanned {
                    Label("Prévue", systemImage: "calendar.badge.clock")
                        .font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.regularMaterial, in: Capsule())
                }
            }
            
            Text(hike.name)
                .font(.largeTitle.bold())
                .lineLimit(2)
                .foregroundStyle(.white)
                .shadow(radius: 3)
            
            Text([hike.date.longText, hike.canton].filter { !$0.isEmpty }.joined(separator: " · "))
                .foregroundStyle(.white.opacity(0.9))
                .shadow(radius: 2)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 200, alignment: .bottomLeading)
        .background { backdrop }
        .overlay(alignment: .topTrailing) {
            if hike.isPlanned {
                Button(action: onMarkDone) {
                    Label("Marquer comme faite", systemImage: "checkmark.circle")
                }
                .buttonStyle(.borderedProminent)
                .tint(HoverTheme.color)
                .padding(14)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
        .task(id: coverURL) { await loadImage(coverURL) }
    }
    
    private var backdrop: some View {
        ZStack {
            if let image {
                Image(nsImage: image).resizable().scaledToFill()
            } else {
                LinearGradient(
                    colors: [HoverTheme.color, HoverTheme.color.opacity(0.55)],
                    startPoint: .topLeading, endPoint: .bottomTrailing)
            }
            LinearGradient(
                colors: [.clear, .black.opacity(0.65)],
                startPoint: .center, endPoint: .bottom)
        }
    }
    
    private func loadImage(_ url: URL?) async {
        image = nil
        guard let url else { return }
        let req = QLThumbnailGenerator.Request(
            fileAt: url, size: CGSize(width: 1200, height: 700),
            scale: NSScreen.main?.backingScaleFactor ?? 2,
            representationTypes: .thumbnail)
        if let rep = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: req) {
            image = rep.nsImage
        }
    }
}
