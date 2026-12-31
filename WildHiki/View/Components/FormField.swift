import SwiftUI

struct FormFieldModifier: ViewModifier {
    @FocusState private var focused: Bool
    @State private var hovering = false
    
    func body(content: Content) -> some View {
        let active = focused || hovering
        content
            .textFieldStyle(.plain)
            .focused($focused)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
            .overlay(
                RoundedRectangle(cornerRadius: 6)
                    .strokeBorder(active ? HoverTheme.color : Color.gray.opacity(0.3),
                                  lineWidth: active ? 1.5 : 1)
            )
            .onHover { hovering = $0 }
            .animation(.easeInOut(duration: 0.12), value: active)
    }
}

extension View {
    func formField() -> some View { modifier(FormFieldModifier()) }
}
