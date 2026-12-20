import SwiftUI

// MARK: - Ligne de liste
struct HikeRow: View {
    @Environment(\.backgroundProminence) private var backgroundProminence
    private func iconStyle(_ color: Color) -> AnyShapeStyle {
        backgroundProminence == .increased ? AnyShapeStyle(.secondary) : AnyShapeStyle(color)
    }
    
    let hike: Hike

    var body: some View {
        HStack(spacing: 10) {
            CoverView(hike: hike)

            VStack(alignment: .leading, spacing: 3) {
                Text(hike.name).font(.headline).lineLimit(2)
                HStack(spacing: 6) {
                    Text("\(hike.date.shortText) · \(hike.canton)")
                        .font(.caption).foregroundStyle(.secondary)
                    if hike.isPlanned {
                        Text("Prévue")
                            .font(.caption2.bold())
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Color.blue.opacity(0.15), in: Capsule())
                            .foregroundStyle(.blue)
                    }
                }
                HStack(spacing: 10) {
                    Group {
                        if hike.weather.isEmpty {
                            Color.clear
                        } else {
                            Image(systemName: hike.weatherIcon)
                                .foregroundStyle(iconStyle(hike.weatherColor))
                        }
                    }
                    .frame(width: 18)

                    Label {
                        Text(hike.distanceText)
                    } icon: {
                        Image(systemName: "point.topleft.down.to.point.bottomright.curvepath")
                            .foregroundStyle(iconStyle(.blue))
                    }
                    .frame(minWidth: 84, alignment: .leading)

                    Label {
                        Text(hike.ascentText)
                    } icon: {
                        Image(systemName: "arrow.up.right")
                            .foregroundStyle(iconStyle(HoverTheme.color))
                    }
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Vignette

struct CoverView: View {
    @EnvironmentObject var store: HikeStore
    let hike: Hike

    var body: some View {
        Group {
            if let url = store.coverURL(for: hike) {
                ThumbnailView(url: url, size: 56)
            } else {
                ZStack {
                    Color.gray.opacity(0.15)
                    Image(systemName: "mountain.2.fill").foregroundStyle(.secondary)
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
    }
}

