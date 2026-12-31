import SwiftUI

struct HoverButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverButtonBody(configuration: configuration)
    }
}

private struct HoverButtonBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false
    
    private var hoverLayer: Color {
        if configuration.isPressed { return Color.primary.opacity(0.2) }
        return (isHovering && isEnabled) ? HoverTheme.hoverFill : Color.clear
    }
    
    var body: some View {
        configuration.label
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(hoverLayer))
            .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.15)))
            .contentShape(RoundedRectangle(cornerRadius: 6))
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { isHovering = $0 }
            .animation(.easeInOut(duration: 0.12), value: isHovering)
    }
}

extension ButtonStyle where Self == HoverButtonStyle {
    static var hover: HoverButtonStyle { HoverButtonStyle() }
}

struct HoverProminentButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        HoverProminentBody(configuration: configuration)
    }
}

private struct HoverProminentBody: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @State private var isHovering = false
    
    private var shade: Color {
        if configuration.isPressed { return Color.black.opacity(0.25) }
        return (isHovering && isEnabled) ? Color.black.opacity(0.12) : Color.clear
    }
    
    var body: some View {
        configuration.label
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 6).fill(HoverTheme.color))
            .overlay(RoundedRectangle(cornerRadius: 6).fill(shade))
            .contentShape(RoundedRectangle(cornerRadius: 6))
            .opacity(isEnabled ? 1 : 0.4)
            .onHover { isHovering = $0 }
            .animation(.easeInOut(duration: 0.12), value: isHovering)
    }
}

extension ButtonStyle where Self == HoverProminentButtonStyle {
    static var hoverProminent: HoverProminentButtonStyle { HoverProminentButtonStyle() }
}
