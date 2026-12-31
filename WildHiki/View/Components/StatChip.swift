import SwiftUI

struct StatChip: View {
    let icon: String
    let value: String
    var color: Color = HoverTheme.color
    
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(color)
                .frame(width: 22, height: 22)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 6))
            Text(value)
                .font(.callout.weight(.semibold))
                .monospacedDigit()
        }
    }
}
