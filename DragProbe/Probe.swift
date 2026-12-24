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
        func files(_ u: URL) -> () -> [any NSPasteboardWriting] { { PasteboardWriter.objects(for: .files([viaJSON(u)])) } }
        let cases: [(String, () -> [any NSPasteboardWriting])] = [
            ("warmup", files(shared.appending(path: "w.txt"))),
            ("text", { PasteboardWriter.objects(for: .text("hello text")) }),
            ("shared-app", files(shared.appending(path: "a.txt"))),
            ("downloads-app", files(dl.appending(path: "b.txt"))),
            ("documents-app", files(docs.appending(path: "c.txt"))),
            ("shared-item", { [item(shared.appending(path: "d.txt"))] }),
            ("downloads-item", { [item(dl.appending(path: "e.txt"))] }),
            ("image-card", { PasteboardWriter.objects(for: .image(png: try! Data(contentsOf: shared.appending(path: "i.png"))), imageURL: shared.appending(path: "i.png")) }),
        ]
        for (n, c) in cases.enumerated() {
            dropped = false
            let view = ClipInteractionView(configuration: ClipInteraction(canCopyPlain: false, dragImage: icon, onCopy: { _ in print("  clicked") }, onDelete: {}, onDropped: { dropped = true }, makeDragObjects: { print("  drag started"); return c.1() }))
            let panel = IslandPanel(contentView: view)
            let f = NSScreen.main!.frame
            panel.backgroundColor = .black
            panel.setFrame(CGRect(x: f.midX - 100, y: f.maxY - 150, width: 200, height: 150), display: true)
            panel.orderFrontRegardless()
            try? await Task.sleep(for: .seconds(0.4))
            try? "\(f.midX) 80 \(80 + Double(n) * 95) \(f.height - 220)".write(toFile: "/tmp/go", atomically: true, encoding: .utf8)
            try? await Task.sleep(for: .seconds(4))
            print("RESULT \(c.0): accepted=\(dropped)")
            panel.orderOut(nil)
        }
        for u in [shared.appending(path: "a.txt"), dl.appending(path: "b.txt")] {
            let t0 = Date()
            let r = await Task.detached { FileManager.default.isReadableFile(atPath: u.path) ? "readable" : "not readable" }.value
            print("ACCESS \(u.path): \(r) \(Date().timeIntervalSince(t0))")
        }
        Task.detached { do { _ = try Data(contentsOf: dl.appending(path: "b.txt")); print("READ downloads ok") } catch { print("READ downloads failed \(error)") } }
        try? await Task.sleep(for: .seconds(4))
    }
}
