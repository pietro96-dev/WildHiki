import SwiftUI
import AppKit

struct SidebarCollapseFix: NSViewRepresentable {
    func makeNSView(context: Context) -> NSView { FixView() }
    func updateNSView(_ nsView: NSView, context: Context) {}
    
    private final class FixView: NSView {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            guard window != nil else { return }
            DispatchQueue.main.async { [weak self] in self?.apply() }
        }
        
        private func apply() {
            let responders = sequence(first: self as NSResponder, next: \.nextResponder)
            guard let controller = responders.first(where: { $0 is NSSplitViewController }) as? NSSplitViewController,
                  let sidebar = controller.splitViewItems.first(where: { $0.behavior == .sidebar }),
                  sidebar.collapseBehavior != .useConstraints else { return }
            sidebar.collapseBehavior = .useConstraints
        }
    }
}
