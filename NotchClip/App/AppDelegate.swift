import AppKit
import OSLog
import SwiftUI

/// Connects the clipboard monitor, the history and the island.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let preferences = Preferences()
    private let logger = Logger(subsystem: "io.github.dennisgroenveld.NotchClip", category: "app")

    private var store: ClipStore?
    private var monitor: PasteboardMonitor?
    private var island: IslandController?
    private var settingsWindow: NSWindow?
    private var pruneTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Unit tests run inside the app and must not touch the real history.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }

        do {
            let directory = URL.applicationSupportDirectory.appending(path: "NotchClip", directoryHint: .isDirectory)
            start(with: try ClipStore(directory: directory, limits: preferences.limits))
        } catch {
            logger.error("Could not open history: \(error.localizedDescription)")
            NSApp.activate()
            NSAlert(error: error).runModal()
            NSApp.terminate(nil)
        }
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        island?.updateGeometry()
    }

    /// Opening the app again shows Settings, the only way in when no notch is available.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    private func start(with store: ClipStore) {
        let island = IslandController(
            store: store,
            preferences: preferences,
            copyClip: { [weak self] in self?.copy($0, plainTextOnly: $1) ?? false },
            deleteClip: { [weak self] item in self?.attempt("delete a clip") { try store.delete(item) } },
            clearClips: { [weak self] in self?.attempt("clear history") { try store.clear() } },
            showSettings: { [weak self] in self?.showSettings() }
        )
        let monitor = PasteboardMonitor { [weak self] content, sourceApp, date in
            self?.attempt("save a clip") {
                try store.add(content, sourceApp: sourceApp, at: date)
                island.confirmCopy(of: content.kind)
            }
        }
        self.store = store
        self.island = island
        self.monitor = monitor

        preferences.onLimitsChange = { [weak self] limits in
            self?.attempt("apply limits") { try store.apply(limits) }
        }
        preferences.onPauseChange = { [weak monitor] in monitor?.isPaused = $0 }

        // Expire old clips even when nothing new is copied.
        pruneTimer = Timer.scheduledTimer(withTimeInterval: 3_600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.attempt("expire clips") { try store.prune() } }
        }

        island.updateGeometry()
        monitor.start()
        if NotchGeometry.current() == nil { showSettings() }
    }

    /// Puts a clip back on the clipboard. Returns whether it worked.
    private func copy(_ item: ClipItem, plainTextOnly: Bool) -> Bool {
        guard let store, let monitor else { return false }
        let filesExist = item.fileURLs.allSatisfy { FileManager.default.fileExists(atPath: $0.path) }
        guard filesExist, let content = try? store.content(of: item) else {
            NSSound.beep()
            return false
        }
        let copied = PasteboardWriter.copy(content, plainTextOnly: plainTextOnly, to: .general)
        monitor.ignoreCurrentContents()
        guard copied else {
            NSSound.beep()
            return false
        }
        attempt("reorder history") { try store.markUsed(item) }
        return true
    }

    private func attempt(_ description: String, _ work: () throws -> Void) {
        do {
            try work()
        } catch {
            logger.error("Could not \(description): \(error.localizedDescription)")
        }
    }

    private func showSettings() {
        let window = settingsWindow ?? makeSettingsWindow()
        settingsWindow = window
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
    }

    private func makeSettingsWindow() -> NSWindow {
        let window = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(preferences: preferences)))
        window.title = "NotchClip Settings"
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.center()
        return window
    }
}
