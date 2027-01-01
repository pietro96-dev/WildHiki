import SwiftUI

enum BulletList {
    static func continued(from old: String, to new: String) -> String? {
        guard new.count > old.count else { return nil }
        if new.hasSuffix("\n") {
            let body = new.dropLast()
            let lastLine = body.split(separator: "\n", omittingEmptySubsequences: false)
                .last.map(String.init) ?? ""
            if lastLine == "• " { return String(body.dropLast(2)) }
            if lastLine.hasPrefix("• ") { return new + "• " }
        } else if new.hasSuffix("- ") {
            let lastLine = new.split(separator: "\n", omittingEmptySubsequences: false)
                .last.map(String.init) ?? ""
            if lastLine == "- " { return String(new.dropLast(2)) + "• " }
        }
        return nil
    }
    
    static func adding(to text: String) -> String {
        if text.isEmpty || text.hasSuffix("\n") { return text + "• " }
        return text + "\n• "
    }
}

struct RemarkEditor: View {
    @Binding var text: String
    @FocusState private var focused: Bool
    
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button { text = BulletList.adding(to: text) } label: {
                    Label("Liste à puces", systemImage: "list.bullet")
                }
                .buttonStyle(.hover)
                Spacer()
                Text("Entrée = nouvelle ligne").font(.caption).foregroundStyle(.secondary)
            }
            TextEditor(text: $text)
                .font(.body)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 120)
                .padding(6)
                .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 8))
                .focused($focused)
                .onChange(of: text) { old, new in
                    if let continued = BulletList.continued(from: old, to: new) { text = continued }
                }
                .overlay(RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(focused ? HoverTheme.color : Color.clear, lineWidth: 1.5))
        }
    }
}
