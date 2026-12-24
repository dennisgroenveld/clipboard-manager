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
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        Task { @MainActor in await run(); exit(0) }
        app.run()
    }

    @MainActor static func run() async {
        print("AX trusted:", AXIsProcessTrusted(), "post access:", CGPreflightPostEventAccess(), "screen:", NSScreen.main!.frame)
        let png = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 40, pixelsHigh: 40, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!.representation(using: .png, properties: [:])!
        let dl = home.appending(path: "Downloads"), tmp = URL(filePath: "/Users/Shared/probe"), sup = home.appending(path: "Library/Application Support/Probe")
        let img = sup.appending(path: "Image.png")
        try? FileManager.default.createDirectory(at: sup, withIntermediateDirectories: true); try! png.write(to: img)
        func writer(_ c: ClipContent, _ i: URL? = nil) -> [any NSPasteboardWriting] { PasteboardWriter.objects(for: c, imageURL: i) }
        let icon = NSWorkspace.shared.icon(forFile: "/etc/hosts")
        let cases: [(String, NSImage?, [any NSPasteboardWriting])] = [
            ("text", nil, writer(.text("hello text"))),
            ("app-files-downloads+icon", icon, writer(.files([viaJSON(make(dl, "a.txt"))]))),
            ("app-files-shared+icon", icon, writer(.files([viaJSON(make(tmp, "b.txt"))]))),
            ("app-files-shared-noicon", nil, writer(.files([viaJSON(make(tmp, "c.txt"))]))),
            ("item-downloads+icon", icon, [item(make(dl, "d.txt"))]),
            ("item-shared+icon", icon, [item(make(tmp, "e.txt"))]),
            ("nsurl-direct-shared", icon, [NSURL(fileURLWithPath: make(tmp, "f.txt").path)]),
            ("image-card", nil, writer(.image(png: png), img)),
            ("image-url-only", nil, [item(img)]),
        ]
        for (n, c) in cases.enumerated() {
            let pb = NSPasteboard.withUniqueName(); pb.clearContents(); pb.writeObjects(c.2)
            print("CASE \(c.0): types", pb.pasteboardItems?.map { $0.types.map(\.rawValue) } ?? [], pb.string(forType: .fileURL) ?? "-")
            pb.releaseGlobally()
        }
        for (n, c) in cases.enumerated() {
            dropped = false
            let view = ClipInteractionView(configuration: ClipInteraction(canCopyPlain: false, dragImage: c.1, onCopy: { _ in print("  clicked") }, onDelete: {}, onDropped: { dropped = true }, makeDragObjects: { c.2 }))
            let panel = IslandPanel(contentView: view)
            let f = NSScreen.main!.frame
            panel.backgroundColor = .black
            panel.setFrame(CGRect(x: f.midX - 100, y: f.maxY - 150, width: 200, height: 150), display: true)
            panel.orderFrontRegardless()
            let before = ls()
            let start = CGPoint(x: f.midX, y: 80), end = CGPoint(x: 80 + Double(n) * 95, y: f.height - 220)
            try? await Task.sleep(for: .seconds(0.4))
            await Task.detached {
                post(.mouseMoved, start); usleep(100_000); post(.leftMouseDown, start); usleep(150_000)
                for s in 1...25 { let t = Double(s) / 25; post(.leftMouseDragged, CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)); usleep(25_000) }
                usleep(500_000); post(.leftMouseUp, end)
            }.value
            try? await Task.sleep(for: .seconds(2))
            print("RESULT \(c.0): accepted=\(dropped) new=\(ls().subtracting(before).sorted())")
            panel.orderOut(nil)
        }
    }
}
