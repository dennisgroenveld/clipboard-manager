import AppKit
import SwiftUI

/// Click, drag and right-click handling for a card.
///
/// Uses AppKit because SwiftUI's `onDrag` cannot drag several files or guarantee
/// a copy. Without that guarantee, Finder could move the original file.
struct ClipInteraction: NSViewRepresentable {
    let canCopyPlain: Bool
    let dragImage: NSImage?
    let onCopy: (_ plainTextOnly: Bool) -> Void
    let onDelete: () -> Void
    let onDropped: () -> Void
    let makeDragObjects: () -> [any NSPasteboardWriting]

    func makeNSView(context: Context) -> ClipInteractionView {
        ClipInteractionView(configuration: self)
    }

    func updateNSView(_ view: ClipInteractionView, context: Context) {
        view.configuration = self
    }
}

final class ClipInteractionView: NSView, NSDraggingSource {
    var configuration: ClipInteraction
    private var pressEvent: NSEvent?

    init(configuration: ClipInteraction) {
        self.configuration = configuration
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    // MARK: - Click

    override func mouseDown(with event: NSEvent) {
        if event.modifierFlags.contains(.control), let menu = menu(for: event) {
            NSMenu.popUpContextMenu(menu, with: event, for: self)
        } else {
            pressEvent = event
        }
    }

    override func mouseUp(with event: NSEvent) {
        guard pressEvent != nil else { return }
        pressEvent = nil
        guard bounds.contains(convert(event.locationInWindow, from: nil)) else { return }
        configuration.onCopy(event.modifierFlags.contains(.option))
    }

    // MARK: - Drag

    override func mouseDragged(with event: NSEvent) {
        guard let pressEvent else { return }
        let start = pressEvent.locationInWindow
        let distance = hypot(event.locationInWindow.x - start.x, event.locationInWindow.y - start.y)
        guard distance > 4 else { return }
        self.pressEvent = nil

        let origin = convert(start, from: nil)
        let items = configuration.makeDragObjects().enumerated().map { index, object in
            let item = NSDraggingItem(pasteboardWriter: object)
            let image = configuration.dragImage
                ?? NSImage(systemSymbolName: "doc.text", accessibilityDescription: nil)
            let offset = CGFloat(index) * 4
            item.setDraggingFrame(
                dragFrame(for: image, around: CGPoint(x: origin.x + offset, y: origin.y - offset)),
                contents: image
            )
            return item
        }
        // A permission prompt may have come up, and the button been released to answer it.
        guard !items.isEmpty, NSEvent.pressedMouseButtons & 1 != 0 else { return }
        beginDraggingSession(with: items, event: pressEvent, source: self)
    }

    private func dragFrame(for image: NSImage?, around point: CGPoint) -> CGRect {
        let size = image?.size ?? .zero
        let scale = 64 / max(size.width, size.height, 1)
        let width = max(size.width * scale, 1)
        let height = max(size.height * scale, 1)
        return CGRect(x: point.x - width / 2, y: point.y - height / 2, width: width, height: height)
    }

    func draggingSession(
        _ session: NSDraggingSession,
        sourceOperationMaskFor context: NSDraggingContext
    ) -> NSDragOperation {
        .copy
    }

    func draggingSession(
        _ session: NSDraggingSession,
        endedAt screenPoint: NSPoint,
        operation: NSDragOperation
    ) {
        if !operation.isEmpty { configuration.onDropped() }
    }

    // MARK: - Right-click

    override func menu(for event: NSEvent) -> NSMenu? {
        let menu = NSMenu()
        menu.addItem(menuItem("Copy", #selector(copyClip)))
        if configuration.canCopyPlain {
            menu.addItem(menuItem("Copy as Plain Text", #selector(copyClipAsPlainText)))
        }
        menu.addItem(.separator())
        menu.addItem(menuItem("Delete", #selector(deleteClip)))
        return menu
    }

    private func menuItem(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func copyClip() { configuration.onCopy(false) }
    @objc private func copyClipAsPlainText() { configuration.onCopy(true) }
    @objc private func deleteClip() { configuration.onDelete() }

    // MARK: - Scroll

    /// Lets an ordinary mouse wheel, which only scrolls vertically, move the cards sideways.
    override func scrollWheel(with event: NSEvent) {
        guard !event.hasPreciseScrollingDeltas, event.scrollingDeltaX == 0,
              let scrollView = enclosingScrollView, let document = scrollView.documentView
        else { return super.scrollWheel(with: event) }
        let clipView = scrollView.contentView
        let furthest = max(0, document.frame.width - clipView.bounds.width)
        let x = min(max(clipView.bounds.origin.x - event.scrollingDeltaY * 24, 0), furthest)
        clipView.scroll(to: CGPoint(x: x, y: clipView.bounds.origin.y))
        scrollView.reflectScrolledClipView(clipView)
    }
}
