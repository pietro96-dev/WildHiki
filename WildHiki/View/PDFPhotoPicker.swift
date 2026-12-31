import SwiftUI

struct PDFPhotoPicker: View {
    @Environment(\.dismiss) private var dismiss
    let hike: Hike
    let images: [URL]
    let onExport: ([URL]) -> Void
    
    @State private var targetSlot: Int?
    @State private var selected: [URL]
    private let maxCount = 6
    
    init(hike: Hike, images: [URL], onExport: @escaping ([URL]) -> Void) {
        self.hike = hike
        self.images = images
        self.onExport = onExport
        _selected = State(initialValue: HikePDF.defaultPhotos(from: images, cover: hike.coverFile))
    }
    
    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                pagePreview.frame(width: 250)
                Divider()
                photoGrid
            }
            Divider()
            footer
        }
        .frame(width: 860, height: 600)
        .focusEffectDisabled()
    }
    
    // MARK: En-tête et pied
    
    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "photo.on.rectangle.angled")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(HoverTheme.color)
                .frame(width: 30, height: 30)
                .background(HoverTheme.color.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
            VStack(alignment: .leading, spacing: 2) {
                Text("Choisir les photos du PDF").font(.title3.bold())
                Text("Clique sur une photo pour l'ajouter, glisse-la pour choisir sa place. \(maxCount) au maximum.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(16)
    }
    
    private var footer: some View {
        HStack {
            Text("\(selected.count) photo(s) sur \(maxCount) · \(images.count) disponibles")
                .font(.caption).foregroundStyle(.secondary)
            Spacer()
            Button("Annuler") { dismiss() }
                .buttonStyle(.hover)
                .keyboardShortcut(.cancelAction)
            Button("Exporter en PDF…") {
                let chosen = selected
                dismiss()
                onExport(chosen)
            }
            .buttonStyle(.hoverProminent)
            .keyboardShortcut(.defaultAction)
        }
        .padding(14)
    }
    
    // MARK: Aperçu de la page
    
    private var pagePreview: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Page des photos").font(.headline)
            Text("Glisse les photos pour changer l'ordre. Le × la retire.")
                .font(.caption).foregroundStyle(.secondary)
            
            VStack(spacing: 6) {
                ForEach(0..<3, id: \.self) { row in
                    HStack(spacing: 6) {
                        slot(row * 2)
                        slot(row * 2 + 1)
                    }
                }
            }
            .padding(10)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 6))
            .shadow(color: .black.opacity(0.15), radius: 4, y: 2)
            
            Spacer()
            
            HStack {
                Button("Par défaut") {
                    selected = HikePDF.defaultPhotos(from: images, cover: hike.coverFile)
                }
                .buttonStyle(.hover)
                Button("Tout retirer") { selected = [] }
                    .buttonStyle(.hover)
                    .disabled(selected.isEmpty)
            }
        }
        .padding(16)
    }
    
    @ViewBuilder
    private func slot(_ i: Int) -> some View {
        Group {
            if i < selected.count {
                let url = selected[i]
                FormMediaThumb(url: url, size: 96)
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                    .overlay(alignment: .topLeading) { numberBadge(i + 1).padding(4) }
                    .overlay(alignment: .topTrailing) {
                        Button { toggle(url) } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(.black.opacity(0.65), in: Circle())
                        }
                        .buttonStyle(.plain)
                        .hoverScale(1.15)
                        .padding(3)
                        .help("Retirer cette photo")
                    }
                    .draggable(url)
            } else {
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(Color.gray.opacity(0.4), style: StrokeStyle(lineWidth: 1.2, dash: [4]))
                    .overlay(Text("\(i + 1)").font(.title3.bold()).foregroundStyle(.tertiary))
                    .frame(width: 96, height: 96)
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(targetSlot == i ? HoverTheme.color : Color.clear, lineWidth: 3)
        )
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            place(url, at: i)
            return true
        } isTargeted: { over in
            if over {
                targetSlot = i
            } else if targetSlot == i {
                targetSlot = nil
            }
        }
    }
    
    // MARK: Toutes les photos
    
    private var photoGrid: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Toutes les photos (\(images.count))")
                .font(.headline)
                .padding([.top, .horizontal], 16)
                .padding(.bottom, 6)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                    ForEach(images, id: \.self) { tile($0) }
                }
                .padding(16)
            }
        }
        .frame(maxWidth: .infinity)
    }
    
    private func tile(_ url: URL) -> some View {
        let index = selected.firstIndex(of: url)
        let full = selected.count >= maxCount
        let isCover = url.lastPathComponent == hike.coverFile
        return FormMediaThumb(url: url, size: 110)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(index != nil ? HoverTheme.color : Color.clear, lineWidth: 3)
            )
            .overlay(alignment: .topLeading) {
                Group {
                    if let index {
                        numberBadge(index + 1)
                    } else {
                        Image(systemName: "circle")
                            .font(.system(size: 20))
                            .foregroundStyle(.white)
                            .shadow(color: .black.opacity(0.5), radius: 2)
                    }
                }
                .padding(6)
            }
            .overlay(alignment: .bottomLeading) {
                if isCover {
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                        .padding(4)
                        .background(.black.opacity(0.5), in: Circle())
                        .padding(6)
                        .help("Photo de couverture")
                }
            }
            .opacity(index == nil && full ? 0.4 : 1)
            .hoverScale(1.03)
            .draggable(url)
            .onTapGesture { toggle(url) }
            .help(index == nil && full
                  ? "\(maxCount) photos maximum : retires-en une d'abord"
                  : url.lastPathComponent)
    }
    
    private func numberBadge(_ n: Int) -> some View {
        Text("\(n)")
            .font(.caption.bold())
            .foregroundStyle(.white)
            .frame(width: 22, height: 22)
            .background(HoverTheme.color, in: Circle())
    }
    
    private func toggle(_ url: URL) {
        if let i = selected.firstIndex(of: url) {
            selected.remove(at: i)
        } else if selected.count < maxCount {
            selected.append(url)
        }
    }
    
    private func place(_ dropped: URL, at i: Int) {
        guard let url = images.first(where: { $0.standardizedFileURL == dropped.standardizedFileURL })
                else { return }
        if let from = selected.firstIndex(of: url) {
            let to = min(i, selected.count - 1)
            selected.move(fromOffsets: IndexSet(integer: from), toOffset: to > from ? to + 1 : to)
        } else if selected.count < maxCount {
            selected.insert(url, at: min(i, selected.count))
        }
    }
}
