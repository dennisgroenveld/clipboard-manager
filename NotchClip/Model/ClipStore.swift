import Foundation
import Observation

/// Clipboard history, newest first, persisted to disk.
///
/// Layout: `index.json` holds the entries and `items/<id>/` holds each payload,
/// so opening the history never loads full-size images or long documents.
@MainActor
@Observable
final class ClipStore {
    private(set) var items: [ClipItem] = []

    @ObservationIgnored private var limits: HistoryLimits
    @ObservationIgnored private let directory: URL
    @ObservationIgnored private let fileManager = FileManager.default

    private var indexURL: URL { directory.appendingPathComponent("index.json") }
    private var itemsURL: URL { directory.appendingPathComponent("items", isDirectory: true) }

    init(directory: URL, limits: HistoryLimits = .standard, now: Date = Date()) throws {
        self.directory = directory
        self.limits = limits

        // Clipboard data can be sensitive: only this user account gets access.
        let ownerOnly: [FileAttributeKey: Any] = [.posixPermissions: 0o700]
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true, attributes: ownerOnly)
        try fileManager.setAttributes(ownerOnly, ofItemAtPath: directory.path)
        try fileManager.createDirectory(at: itemsURL, withIntermediateDirectories: true, attributes: ownerOnly)

        if fileManager.fileExists(atPath: indexURL.path) {
            let data = try Data(contentsOf: indexURL)
            // An unreadable index cannot be matched to its payloads, so start afresh.
            items = (try? JSONDecoder().decode([ClipItem].self, from: data)) ?? []
        }
        try removeOrphanedPayloads()
        try prune(now: now)
    }

    // MARK: - Changes

    @discardableResult
    func add(_ content: ClipContent, sourceApp: String?, at date: Date = Date()) throws -> ClipItem {
        let fingerprint = content.fingerprint
        if let index = items.firstIndex(where: { $0.fingerprint == fingerprint }) {
            items[index].copiedAt = max(items[index].copiedAt, date)
            let item = items[index]
            sortNewestFirst()
            try saveIndex()
            return item
        }

        var fileURLs: [URL] = []
        if case .files(let urls) = content { fileURLs = urls }
        let item = ClipItem(
            id: UUID(),
            kind: content.kind,
            fingerprint: fingerprint,
            preview: content.preview,
            fileURLs: fileURLs,
            sourceApp: sourceApp,
            copiedAt: date
        )
        do {
            try writePayload(content, for: item)
        } catch {
            try? fileManager.removeItem(at: payloadURL(for: item))
            throw error
        }
        items.append(item)
        sortNewestFirst()
        try saveIndex()
        try prune(now: Date())
        return item
    }

    /// Moves a clip to the front after it has been reused.
    func markUsed(_ item: ClipItem, at date: Date = Date()) throws {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        items[index].copiedAt = date
        sortNewestFirst()
        try saveIndex()
    }

    func delete(_ item: ClipItem) throws {
        try remove { $0.id == item.id }
    }

    func clear() throws {
        try remove { _ in true }
    }

    func apply(_ limits: HistoryLimits) throws {
        self.limits = limits
        try prune()
    }

    func prune(now: Date = Date()) throws {
        let cutoff = now.addingTimeInterval(-Double(limits.maxDays) * 86_400)
        let kept = Set(items.prefix(limits.maxItems).filter { $0.copiedAt >= cutoff }.map(\.id))
        guard kept.count < items.count else { return }
        try remove { !kept.contains($0.id) }
    }

    // MARK: - Payloads

    func content(of item: ClipItem) throws -> ClipContent {
        let folder = payloadURL(for: item)
        func text() throws -> String {
            String(decoding: try Data(contentsOf: folder.appendingPathComponent(PayloadFile.text)), as: UTF8.self)
        }
        func optional(_ name: String) throws -> Data? {
            let url = folder.appendingPathComponent(name)
            return fileManager.fileExists(atPath: url.path) ? try Data(contentsOf: url) : nil
        }
        switch item.kind {
        case .text:
            return .text(try text())
        case .link:
            return .link(try text())
        case .richText:
            return .richText(plain: try text(), rtf: try optional(PayloadFile.rtf), html: try optional(PayloadFile.html))
        case .image:
            return .image(png: try Data(contentsOf: imageURL(for: item)))
        case .files:
            return .files(item.fileURLs)
        }
    }

    /// Where an image clip lives on disk, for thumbnails and dragging.
    func imageURL(for item: ClipItem) -> URL {
        payloadURL(for: item).appendingPathComponent(PayloadFile.image)
    }

    // MARK: - Private

    private enum PayloadFile {
        static let text = "content.txt"
        static let rtf = "content.rtf"
        static let html = "content.html"
        static let image = "Image.png"
    }

    private func payloadURL(for item: ClipItem) -> URL {
        itemsURL.appendingPathComponent(item.id.uuidString, isDirectory: true)
    }

    private func sortNewestFirst() {
        items.sort { $0.copiedAt > $1.copiedAt }
    }

    private func saveIndex() throws {
        try JSONEncoder().encode(items).write(to: indexURL, options: .atomic)
    }

    private func writePayload(_ content: ClipContent, for item: ClipItem) throws {
        let folder = payloadURL(for: item)
        try fileManager.createDirectory(at: folder, withIntermediateDirectories: true)
        func write(_ data: Data?, _ name: String) throws {
            try data?.write(to: folder.appendingPathComponent(name))
        }
        switch content {
        case .text(let string), .link(let string):
            try write(Data(string.utf8), PayloadFile.text)
        case .richText(let plain, let rtf, let html):
            try write(Data(plain.utf8), PayloadFile.text)
            try write(rtf, PayloadFile.rtf)
            try write(html, PayloadFile.html)
        case .image(let png):
            try write(png, PayloadFile.image)
        case .files:
            break // The index already holds the references.
        }
    }

    /// Saves the index before deleting payloads: a crash in between leaves an
    /// orphan, which the next launch removes, rather than a broken entry.
    private func remove(where shouldRemove: (ClipItem) -> Bool) throws {
        let removed = items.filter(shouldRemove)
        guard !removed.isEmpty else { return }
        items.removeAll(where: shouldRemove)
        try saveIndex()
        for item in removed {
            let folder = payloadURL(for: item)
            if fileManager.fileExists(atPath: folder.path) {
                try fileManager.removeItem(at: folder)
            }
        }
    }

    private func removeOrphanedPayloads() throws {
        let known = Set(items.map(\.id.uuidString))
        for name in try fileManager.contentsOfDirectory(atPath: itemsURL.path) where !known.contains(name) {
            try fileManager.removeItem(at: itemsURL.appendingPathComponent(name))
        }
    }
}
