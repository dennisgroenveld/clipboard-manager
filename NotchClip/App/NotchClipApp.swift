import AppKit

/// A plain AppKit entry point: NotchClip has no regular windows or menu bar, so
/// SwiftUI's `App` lifecycle would add nothing.
@main
enum Main {
    @MainActor
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        // NSApplication does not retain its delegate.
        withExtendedLifetime(delegate) { app.run() }
    }
}
