import SwiftUI

struct ViewerIconButton: View {
    let icon: String
    let help: String
    var hoverColor: Color = .white
    var activeColor: Color? = nil
    var size: CGFloat = 30
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(hovering ? hoverColor : (activeColor ?? Color.white.opacity(0.85)))
                .frame(width: size, height: size)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.2), lineWidth: 0.5))
                .shadow(color: hovering ? hoverColor.opacity(0.7) : .clear, radius: 3)
                .scaleEffect(hovering ? 1.08 : 1)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .animation(.easeOut(duration: 0.15), value: hovering)
        .help(help)
    }
}
