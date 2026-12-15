import AppKit
import SwiftUI

/// Keeps the menu bar panel hanging from the menu bar.
///
/// When the panel's content gets shorter or taller while the app runs (accounts
/// added or removed, a notice, the login box), the MenuBarExtra window resizes
/// around its bottom edge, so its top drifts away from the menu bar: seen on
/// 15 Dec 2026 after the account list went from nine rows to one. This moves
/// the window back up under the menu bar after every resize and when it opens.
struct PinToMenuBar: NSViewRepresentable {
    func makeNSView(context: Context) -> PinView { PinView() }
    func updateNSView(_ view: PinView, context: Context) { view.pin() }

    final class PinView: NSView {
        private var observers: [NSObjectProtocol] = []

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            guard let window else { return }
            for name in [NSWindow.didResizeNotification, NSWindow.didBecomeKeyNotification] {
                observers.append(NotificationCenter.default.addObserver(
                    forName: name, object: window, queue: .main) { [weak self] _ in self?.pin() })
            }
            pin()
        }

        func pin() {
            DispatchQueue.main.async { [weak self] in
                guard let window = self?.window, let screen = window.screen ?? NSScreen.main else { return }
                // The bottom of the menu bar: the top of the visible area.
                let top = screen.visibleFrame.maxY
                guard abs(window.frame.maxY - top) > 0.5 else { return }
                window.setFrameTopLeftPoint(NSPoint(x: window.frame.minX, y: top))
            }
        }

        deinit { observers.forEach(NotificationCenter.default.removeObserver) }
    }
}
