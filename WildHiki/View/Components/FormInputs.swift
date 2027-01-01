import SwiftUI

struct DecimalField: View {
    @Binding var value: Double
    var maxDecimals = 2
    @State private var text = ""
    @FocusState private var focused: Bool
    
    var body: some View {
        TextField("0", text: $text)
            .focused($focused)
            .onAppear { text = format(value) }
            .onChange(of: text) { _, new in
                if let v = Self.parse(new), v != value { value = v }
            }
            .onChange(of: value) { _, new in
                if !focused { text = format(new) }
            }
            .onChange(of: focused) { _, isFocused in
                if !isFocused {
                    if let v = Self.parse(text) { value = rounded(v) }
                    text = format(value)
                }
            }
    }
    
    static func parse(_ s: String) -> Double? {
        let cleaned = s.replacingOccurrences(of: ",", with: ".")
            .filter { "0123456789.-".contains($0) }
        if cleaned.isEmpty { return 0 }
        guard cleaned.filter({ $0 == "." }).count <= 1 else { return nil }
        return Double(cleaned).map { abs($0) }
    }
    
    private func rounded(_ v: Double) -> Double {
        let factor = pow(10, Double(maxDecimals))
        return (v * factor).rounded() / factor
    }
    
    private func format(_ v: Double) -> String {
        v.formatted(.number.grouping(.never)
            .precision(.fractionLength(0...maxDecimals)).locale(appLocale))
    }
}

struct EditTile<Content: View>: View {
    let icon: String
    let label: String
    var color: Color = HoverTheme.color
    @ViewBuilder var content: Content
    
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(color)
                .frame(width: 40, height: 40)
                .background(color.opacity(0.15), in: RoundedRectangle(cornerRadius: 10))
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.caption).foregroundStyle(.secondary)
                content
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 12))
        .hoverBorder(cornerRadius: 12)
    }
}

struct DateField: View {
    @Binding var date: Date
    @State private var show = false
    
    var body: some View {
        Button { show = true } label: {
            HStack {
                Text(date.longText)
                Spacer()
                Image(systemName: "calendar").foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
            .hoverBorder(cornerRadius: 6)
        }
        .buttonStyle(.plain)
        .popover(isPresented: $show) {
            DatePicker("", selection: $date, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .environment(\.locale, appLocale)
                .padding()
        }
    }
}
