import AppKit
import SwiftUI

/// Owns the island window: where it sits, how big it is and when it opens or closes.
@MainActor
final class IslandController {
    private let store: ClipStore
    private let preferences: Preferences
    private let copyClip: (ClipItem, Bool) -> Bool
    private let deleteClip: (ClipItem) -> Void
    private let clearClips: () -> Void
    private let showSettings: () -> Void

    private var model: IslandModel?
    private var panel: IslandPanel?
    private var target: IslandModel.Presentation = .closed
    private var transition: Task<Void, Never>?
    private var confirmationTimeout: Task<Void, Never>?
    private var clickMonitors: [Any] = []
    private lazy var escapeKey = EscapeHotKey { [weak self] in self?.close() }

    init(
        store: ClipStore,
        preferences: Preferences,
        copyClip: @escaping (ClipItem, Bool) -> Bool,
        deleteClip: @escaping (ClipItem) -> Void,
        clearClips: @escaping () -> Void,
        showSettings: @escaping () -> Void
    ) {
        self.store = store
        self.preferences = preferences
        self.copyClip = copyClip
        self.deleteClip = deleteClip
        self.clearClips = clearClips
        self.showSettings = showSettings
    }

    // MARK: - Presentation

    /// Call at launch and whenever displays change.
    func updateGeometry() {
        close()
        guard let geometry = NotchGeometry.current() else {
            panel?.orderOut(nil)
            return
        }
        let panel = panel ?? makePanel(geometry: geometry)
        model?.geometry = geometry
        transition?.cancel()
        model?.presentation = .closed
        panel.setFrame(geometry.windowFrame(for: .closed), display: true)
        panel.orderFrontRegardless()
    }

    func open() {
        guard target != .open, panel?.isVisible == true else { return }
        confirmationTimeout?.cancel()
        present(.open)
        escapeKey.enable()
        startWatchingClicks()
    }

    func close() {
        guard target != .closed else { return }
        confirmationTimeout?.cancel()
        escapeKey.disable()
        stopWatchingClicks()
        present(.closed)
    }

    /// Widens the notch for a moment. Does nothing while the history is open.
    func confirmCopy(of kind: ClipItem.Kind) {
        guard preferences.showsCopyAnimation, target != .open, panel?.isVisible == true else { return }
        present(.confirmation(kind))
        confirmationTimeout?.cancel()
        confirmationTimeout = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1.3))
            guard !Task.isCancelled else { return }
            self?.close()
        }
    }

    /// The window grows before the island animates into it and shrinks only
    /// afterwards, so it never covers more of the screen than it has to.
    private func present(_ presentation: IslandModel.Presentation) {
        guard let panel, let model else { return }
        target = presentation
        let targetFrame = model.geometry.windowFrame(for: presentation)
        panel.setFrame(panel.frame.union(targetFrame), display: true)
        panel.contentView?.layoutSubtreeIfNeeded()

        transition?.cancel()
        transition = Task {
            guard !Task.isCancelled else { return }
            withAnimation(Self.animation) { model.presentation = presentation }
            try? await Task.sleep(for: .seconds(IslandMetrics.animationDuration + 0.15))
            guard !Task.isCancelled else { return }
            panel.setFrame(targetFrame, display: true)
        }
    }

    private static var animation: Animation {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            ? .linear(duration: 0.1)
            : .smooth(duration: IslandMetrics.animationDuration)
    }

    // MARK: - Setup

    private func makePanel(geometry: NotchGeometry) -> IslandPanel {
        let model = IslandModel(geometry: geometry)
        let actions = IslandActions(
            open: { [weak self] in self?.open() },
            close: { [weak self] in self?.close() },
            copy: { [weak self] item, plainTextOnly in
                guard let self, self.copyClip(item, plainTextOnly) else { return }
                self.close()
                self.confirmCopy(of: item.kind)
            },
            delete: { [weak self] in self?.deleteClip($0) },
            clear: { [weak self] in self?.clearClips() },
            showSettings: { [weak self] in
                self?.close()
                self?.showSettings()
            }
        )
        let view = IslandView(model: model, store: store, preferences: preferences, actions: actions)
        let panel = IslandPanel(contentView: IslandHostingView(rootView: view))
        self.model = model
        self.panel = panel
        return panel
    }

    // MARK: - Clicks outside

    /// Watching mouse clicks, unlike key presses, needs no special permission.
    private func startWatchingClicks() {
        stopWatchingClicks()
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        // Clicks in other apps.
        if let monitor = NSEvent.addGlobalMonitorForEvents(matching: clicks, handler: { [weak self] _ in
            MainActor.assumeIsolated { self?.close() }
        }) {
            clickMonitors.append(monitor)
        }
        // Clicks in NotchClip's own settings window.
        if let monitor = NSEvent.addLocalMonitorForEvents(matching: clicks, handler: { [weak self] event in
            MainActor.assumeIsolated {
                if let self, let window = event.window, window !== self.panel { self.close() }
            }
            return event
        }) {
            clickMonitors.append(monitor)
        }
    }

    private func stopWatchingClicks() {
        clickMonitors.forEach(NSEvent.removeMonitor)
        clickMonitors.removeAll()
    }
}
