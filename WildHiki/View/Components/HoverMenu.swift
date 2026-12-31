import SwiftUI

struct HoverMenu<Option: Hashable>: View {
    let options: [Option]
    @Binding var selection: Option
    var icon: String? = nil
    let label: (Option) -> String
    
    @State private var isOpen = false
    
    var body: some View {
        Button { isOpen.toggle() } label: {
            HStack(spacing: 8) {
                if let icon { Image(systemName: icon) }
                Text(label(selection))
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
            }
            .foregroundStyle(Color.primary)
        }
        .buttonStyle(.hover)
        .popover(isPresented: $isOpen, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(options, id: \.self) { option in
                    Button {
                        selection = option
                        isOpen = false
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "checkmark")
                                .font(.caption.weight(.semibold))
                                .opacity(option == selection ? 1 : 0)
                            Text(label(option))
                            Spacer(minLength: 0)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .hoverHighlight()
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(6)
            .frame(minWidth: 180)
        }
    }
}
