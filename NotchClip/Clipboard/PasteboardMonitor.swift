import AppKit

/// Watches the clipboard. macOS sends no change notification, so this polls the
/// change counter, which is cheap and does not read any contents.
@MainActor
final class PasteboardMonitor {
    var isPaused = false {
        // Whatever was copied during the pause must stay out of the history.
        didSet { if oldValue { ignoreCurrentContents() } }
    }

    private let pasteboard = NSPasteboard.general
    private let onCapture: (ClipContent, _ sourceApp: String?, Date) -> Void
    private var lastChangeCount: Int
    private var emptyReads = 0
    private var timer: Timer?

    init(onCapture: @escaping (ClipContent, String?, Date) -> Void) {
        self.onCapture = onCapture
        lastChangeCount = pasteboard.changeCount
    }

    func start() {
        let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.poll() }
        }
        timer.tolerance = 0.1
        // Common modes keep it running while menus are open or during a drag.
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    /// Call after NotchClip writes to the clipboard, so it ignores its own change.
    func ignoreCurrentContents() {
        lastChangeCount = pasteboard.changeCount
        emptyReads = 0
    }

    private func poll() {
        let changeCount = pasteboard.changeCount
        guard changeCount != lastChangeCount else { return }
        guard !isPaused else { return ignoreCurrentContents() }

        guard let capture = PasteboardReader.read(pasteboard) else {
            // The other app may have cleared the clipboard but not filled it yet.
            emptyReads += 1
            if emptyReads >= 3 { ignoreCurrentContents() }
            return
        }
        lastChangeCount = changeCount
        emptyReads = 0

        let sourceApp = NSWorkspace.shared.frontmostApplication?.localizedName
        let date = Date()
        switch capture {
        case .content(let content):
            onCapture(content, sourceApp, date)
        case .tiff(let data):
            Task {
                let png = await Task.detached { PasteboardReader.png(fromTIFF: data) }.value
                if let png { onCapture(.image(png: png), sourceApp, date) }
            }
        }
    }
}
