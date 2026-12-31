import SwiftUI

enum HoverTheme {
    static let color = Color("AccentColor")
    static let hoverFill = Color.primary.opacity(0.08)
}

struct HoverHighlight: ViewModifier {
    @State private var isHovering = false
    
    func body(content: Content) -> some View {
        content
            .padding(5)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(isHovering ? HoverTheme.hoverFill : Color.clear)
            )
            .contentShape(RoundedRectangle(cornerRadius: 6))
            .onHover { isHovering = $0 }
            .animation(.easeInOut(duration: 0.12), value: isHovering)
    }
}

struct HoverBorder: ViewModifier {
    var cornerRadius: CGFloat = 8
    var isActive = false
    @State private var isHovering = false
    
    private var highlighted: Bool { isHovering || isActive }
    
    func body(content: Content) -> some View {
        content
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(
                        highlighted ? HoverTheme.color : Color.gray.opacity(0.25),
                        lineWidth: highlighted ? 1.5 : 1
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: cornerRadius))
            .onHover { isHovering = $0 }
    }
}

extension View {
    func hoverBorder(cornerRadius: CGFloat = 8, isActive: Bool = false) -> some View {
        modifier(HoverBorder(cornerRadius: cornerRadius, isActive: isActive))
    }
    
    func hoverHighlight() -> some View {
        modifier(HoverHighlight())
    }
}

struct HoverTint: ViewModifier {
    var color: Color
    @State private var hovering = false
    
    func body(content: Content) -> some View {
        content
            .foregroundStyle(hovering ? color : Color.primary)
            .shadow(color: hovering ? color.opacity(0.3) : .clear, radius: 1)
            .scaleEffect(hovering ? 1.08 : 1)
            .onHover { hovering = $0 }
            .animation(.easeOut(duration: 0.15), value: hovering)
    }
}

extension View {
    func hoverTint(_ color: Color) -> some View { modifier(HoverTint(color: color)) }
}

struct HoverScale: ViewModifier {
    var factor: CGFloat = 1.06
    @State private var hovering = false
    
    func body(content: Content) -> some View {
        content
            .scaleEffect(hovering ? factor : 1)
            .onHover { hovering = $0 }
            .animation(.easeInOut(duration: 0.12), value: hovering)
    }
}

extension View {
    func hoverScale(_ factor: CGFloat = 1.06) -> some View { modifier(HoverScale(factor: factor)) }
}
