import SwiftUI

struct HoverSlider: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    
    @State private var knobHovered = false
    @State private var isDragging = false
    
    private let knobWidth: CGFloat = 26
    private let knobHeight: CGFloat = 16
    private let trackHeight: CGFloat = 4
    
    private var active: Bool { knobHovered || isDragging }
    
    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width - knobWidth, 1)
            let span = range.upperBound - range.lowerBound
            let fraction = (value - range.lowerBound) / span
            let x = CGFloat(fraction) * width
            
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.gray.opacity(0.25))
                    .frame(height: trackHeight)
                Capsule()
                    .fill(HoverTheme.color)
                    .frame(width: x + knobWidth / 2, height: trackHeight)
                Color.clear
                    .frame(width: knobWidth, height: knobHeight)
                    .glassEffect(.regular, in: Capsule())
                    .overlay(Capsule().fill(Color.white.opacity(0.65)))
                    .overlay(Capsule().strokeBorder(Color.black.opacity(0.12), lineWidth: 0.5))
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                    .scaleEffect(active ? 1.12 : 1)
                    .offset(x: x)
                    .onHover { knobHovered = $0 }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        isDragging = true
                        let f = min(max((g.location.x - knobWidth / 2) / width, 0), 1)
                        value = range.lowerBound + Double(f) * span
                    }
                    .onEnded { _ in isDragging = false }
            )
        }
        .frame(height: 22)
        .animation(.easeOut(duration: 0.12), value: active)
        .accessibilityRepresentation { Slider(value: $value, in: range) }
    }
}
