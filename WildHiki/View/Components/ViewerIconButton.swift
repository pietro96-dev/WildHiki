import SwiftUI

struct ViewerIconButton: View {
    let icon: String
    let help: String
    var hoverColor: Color = .white
    var activeColor: Color? = nil
    var size: CGFloat = 30
    var onLight = false
    let action: () -> Void
    @State private var hovering = false
    @Environment(\.isEnabled) private var isEnabled
    
    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(hovering ? hoverColor : (activeColor ?? (onLight ? Color.primary.opacity(0.7) : Color.white.opacity(0.85))))
                .frame(width: size, height: size)
                .background {
                    if onLight {
                        Circle().fill(Color.gray.opacity(0.15))
                    } else {
                        Circle().fill(.ultraThinMaterial)
                    }
                }
                .overlay(Circle().strokeBorder(onLight ? Color.primary.opacity(0.1) : Color.white.opacity(0.2), lineWidth: 0.5))
                .shadow(color: hovering ? hoverColor.opacity(0.7) : .clear, radius: 3)
                .scaleEffect(hovering ? 1.08 : 1)
        }
        .buttonStyle(ViewerPressStyle())
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .help(help)
        .opacity(isEnabled ? 1 : 0.4)
    }
}

struct ViewerPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.9 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}
