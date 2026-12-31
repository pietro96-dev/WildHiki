import SwiftUI

struct HoverSegmentedControl<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    let label: (Option) -> String
    
    @State private var hovered: Option?
    
    var body: some View {
        HStack(spacing: 2) {
            ForEach(options, id: \.self) { option in
                let isSelected = option == selection
                Button { selection = option } label: {
                    Text(label(option))
                        .font(.callout)
                        .fontWeight(isSelected ? .semibold : .regular)
                        .foregroundStyle(isSelected ? Color.white : Color.primary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(fill(isSelected: isSelected, isHovered: hovered == option))
                        )
                        .contentShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    if hovering {
                        hovered = option
                    } else if hovered == option {
                        hovered = nil
                    }
                }
            }
        }
        .padding(2)
        .background(Color.gray.opacity(0.15), in: RoundedRectangle(cornerRadius: 8))
        .animation(.easeInOut(duration: 0.12), value: hovered)
    }
    
    private func fill(isSelected: Bool, isHovered: Bool) -> Color {
        if isSelected { return HoverTheme.color }
        return isHovered ? HoverTheme.hoverFill : .clear
    }
}
