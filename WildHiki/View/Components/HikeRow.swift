import SwiftUI

// MARK: - Ligne de liste
struct HikeRow: View {
    let hike: Hike
    var isSelected = false
    @State private var hovering = false
    
    private var primaryText: Color { isSelected ? .white : .primary }
    private var secondaryText: Color { isSelected ? .white.opacity(0.85) : .secondary }
    private func iconColor(_ color: Color) -> Color { isSelected ? .white : color }
    
    var body: some View {
        HStack(spacing: 10) {
            CoverView(hike: hike)
            
            VStack(alignment: .leading, spacing: 3) {
                Text(hike.name)
                    .font(.headline)
                    .foregroundStyle(primaryText)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Text([hike.date.shortText, hike.canton].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(.caption)
                        .foregroundStyle(secondaryText)
                    if hike.isPlanned { plannedBadge }
                }
                HStack(spacing: 10) {
                    Group {
                        if hike.weather.isEmpty {
                            Color.clear
                        } else {
                            Image(systemName: hike.weatherIcon)
                                .foregroundStyle(iconColor(hike.weatherColor))
                        }
                    }
                    .frame(width: 18)
                    
                    Label {
                        Text(hike.distanceText)
                    } icon: {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                            .foregroundStyle(iconColor(.blue))
                    }
                    .frame(minWidth: 84, alignment: .leading)
                    
                    Label {
                        Text(hike.ascentText)
                    } icon: {
                        Image(systemName: "arrow.up.right")
                            .foregroundStyle(iconColor(HoverTheme.color))
                    }
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(secondaryText)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 5)
        .padding(.horizontal, 6)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous).fill(background)
        )
        .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .onHover { hovering = $0 }
        .animation(.easeInOut(duration: 0.12), value: hovering)
        .animation(.easeInOut(duration: 0.12), value: isSelected)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
    
    private var background: Color {
        if isSelected { return HoverTheme.color }
        return hovering ? HoverTheme.hoverFill : .clear
    }
    
    private var plannedBadge: some View {
        Text("Prévue")
            .font(.caption2.bold())
            .padding(.horizontal, 6).padding(.vertical, 1)
            .background((isSelected ? Color.white : Color.blue).opacity(isSelected ? 0.25 : 0.15),
                        in: Capsule())
            .foregroundStyle(isSelected ? Color.white : Color.blue)
    }
}

// MARK: - Vignette

struct CoverView: View {
    @EnvironmentObject var store: HikeStore
    let hike: Hike
    @State private var url: URL?
    @State private var resolved = false
    
    private struct Key: Hashable {
        let folder: String
        let cover: String
        let name: String
        let date: Date
    }
    
    private var key: Key {
        Key(folder: hike.photoFolder, cover: hike.coverFile, name: hike.name, date: hike.date)
    }
    
    var body: some View {
        Group {
            if let url {
                ThumbnailView(url: url, size: 56)
            } else {
                ZStack {
                    Color.gray.opacity(0.15)
                    if resolved {
                        Image(systemName: "mountain.2.fill").foregroundStyle(.secondary)
                    }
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
        .task(id: key) {
            url = store.coverURL(for: hike)
            resolved = true
        }
    }
}
