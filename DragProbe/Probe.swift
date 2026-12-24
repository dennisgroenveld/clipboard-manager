import AppKit
import SwiftUI

@main
enum Probe {
    @MainActor static var dropped = false
    static let home = FileManager.default.homeDirectoryForCurrentUser

    static func ls() -> Set<String> {
        Set((try? FileManager.default.contentsOfDirectory(atPath: home.appending(path: "Desktop").path)) ?? [])
    }
    static func post(_ t: CGEventType, _ p: CGPoint) {
        CGEvent(mouseEventSource: nil, mouseType: t, mouseCursorPosition: p, mouseButton: .left)?.post(tap: .cghidEventTap)
    }
    static func make(_ dir: URL, _ name: String) -> URL {
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let u = dir.appending(path: name)
        try! Data("hello".utf8).write(to: u)
        return u
    }
    static func viaJSON(_ u: URL) -> URL { try! JSONDecoder().decode([URL].self, from: JSONEncoder().encode([u]))[0] }
    static func item(_ u: URL) -> NSPasteboardItem { let i = NSPasteboardItem(); i.setString(u.absoluteString, forType: .fileURL); return i }

    @MainActor static func main() {
        if CommandLine.arguments.contains("--post") { poster(); return }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        setvbuf(stdout, nil, _IOLBF, 0); freopen("/tmp/probe.log", "a", stdout)
        Task { @MainActor in await run(); print("DONE"); exit(0) }
        app.run()
    }

    // Runs from the shell, which may post events; the app under test may not.
    static func poster() {
        for _ in 0..<1200 {
            usleep(50_000)
            guard let t = try? String(contentsOfFile: "/tmp/go", encoding: .utf8) else { continue }
            try? FileManager.default.removeItem(atPath: "/tmp/go")
            let v = t.split(separator: " ").compactMap { Double($0) }
            let start = CGPoint(x: v[0], y: v[1]), end = CGPoint(x: v[2], y: v[3])
            post(.mouseMoved, start); usleep(100_000); post(.leftMouseDown, start); usleep(150_000)
            for s in 1...25 { let t = Double(s) / 25; post(.leftMouseDragged, CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)); usleep(25_000) }
            usleep(500_000); post(.leftMouseUp, end)
        }
    }
    @MainActor static func run() async {
        let dl = home.appending(path: "Downloads"), docs = home.appending(path: "Documents"), shared = URL(filePath: "/Users/Shared/probe")
        let icon = NSWorkspace.shared.icon(forFile: "/etc/hosts")
        var captured: [URL] = []
        if case .content(.files(let urls))? = PasteboardReader.read(.general) { captured = urls }
        print("INFO captured:", captured.map(\.absoluteString))
        func u(_ n: String) -> URL { shared.appending(path: n) }
        _ = (dl, docs)
        let png = try! Data(contentsOf: u("i.png"))
        let c: NSDragOperation = .copy
        let cases: [(String, NSDragOperation?, () -> [any NSPasteboardWriting])] = [
            ("app-text", nil, { PasteboardWriter.objects(for: .text("hello text")) }),
            ("app-image-card", nil, { PasteboardWriter.objects(for: .image(png: png), imageURL: u("i.png")) }),
            ("app-file", nil, { PasteboardWriter.objects(for: .files([viaJSON(u("a.txt"))])) }),
            ("app-finder-copied", nil, { PasteboardWriter.objects(for: .files(captured)) }),
            ("nsurl-copy", c, { [u("b.txt") as NSURL] }),
            ("nsurl-copy+generic", [.copy, .generic], { [u("c.txt") as NSURL] }),
            ("nsurl-copy+link+generic", [.copy, .link, .generic], { [u("d.txt") as NSURL] }),
            ("nsurl-every", .every, { [u("e.txt") as NSURL] }),
            ("item-url-copy", c, { [item(u("f.txt"))] }),
            ("item-url+text-copy", c, { let i = item(u("g.txt")); i.setString(u("g.txt").path, forType: .string); return [i] }),
        ]
        for (n, k) in cases.enumerated() {
            dropped = false
            let make = { () -> [any NSPasteboardWriting] in print("  drag started"); return k.2() }
            let view: NSView = k.1.map { MaskView(mask: $0, make: make, image: icon) }
                ?? ClipInteractionView(configuration: ClipInteraction(canCopyPlain: false, dragImage: icon, onCopy: { _ in print("  clicked") }, onDelete: {}, onDropped: { dropped = true }, makeDragObjects: make))
            let panel = IslandPanel(contentView: view)
            let f = NSScreen.main!.frame
            panel.backgroundColor = .black
            panel.setFrame(CGRect(x: f.midX - 100, y: f.maxY - 150, width: 200, height: 150), display: true)
            panel.orderFrontRegardless()
            try? await Task.sleep(for: .seconds(0.4))
            let row = Double(n / 5), col = Double(n % 5)
            try? "\(f.midX) 80 \(90 + col * 150) \(f.height - 220 - row * 150)".write(toFile: "/tmp/go", atomically: true, encoding: .utf8)
            try? await Task.sleep(for: .seconds(3.5))
            print("RESULT \(k.0): accepted=\(dropped)")
            panel.orderOut(nil)
        }
    }
}

final class MaskView: NSView, NSDraggingSource {
    let mask: NSDragOperation, make: () -> [any NSPasteboardWriting], image: NSImage
    var press: NSEvent?
    init(mask: NSDragOperation, make: @escaping () -> [any NSPasteboardWriting], image: NSImage) {
        self.mask = mask; self.make = make; self.image = image
        super.init(frame: .zero)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { press = event }
    override func mouseDragged(with event: NSEvent) {
        guard let p = press else { return }
        press = nil
        let o = convert(p.locationInWindow, from: nil)
        let items = make().map { w in
            let i = NSDraggingItem(pasteboardWriter: w)
            i.setDraggingFrame(CGRect(x: o.x - 32, y: o.y - 32, width: 64, height: 64), contents: image)
            return i
        }
        beginDraggingSession(with: items, event: p, source: self)
    }
    func draggingSession(_ s: NSDraggingSession, sourceOperationMaskFor c: NSDraggingContext) -> NSDragOperation { mask }
    func draggingSession(_ s: NSDraggingSession, endedAt p: NSPoint, operation: NSDragOperation) {
        print("  operation", operation.rawValue); Probe.dropped = !operation.isEmpty
    }
}
