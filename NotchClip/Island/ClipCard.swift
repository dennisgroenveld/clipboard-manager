import AppKit
import SwiftUI

struct ClipCard: View {
    let item: ClipItem
    let store: ClipStore
    let actions: IslandActions

    @State private var isHovered = false
    @State private var thumbnail: NSImage?
    @State private var isMissing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            preview
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
            footer
        }
        .padding(10)
        .frame(width: IslandMetrics.cardSize.width, height: IslandMetrics.cardSize.height)
        .background(
            Color.white.opacity(isHovered ? 0.18 : 0.10),
            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
        )
        .overlay {
            ClipInteraction(
                canCopyPlain: item.kind == .richText,
                dragImage: thumbnail,
                onCopy: { actions.copy(item, $0) },
                onDelete: { actions.delete(item) },
                onDropped: actions.close,
                makeDragObjects: dragObjects
            )
        }
        .overlay(alignment: .topTrailing) {
            if isHovered { deleteButton }
        }
        .onHover { isHovered = $0 }
        .task(id: item.id) { await loadDetails() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(item.kind.label): \(item.preview)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { actions.copy(item, false) }
        .accessibilityAction(named: "Delete") { actions.delete(item) }
    }

    @ViewBuilder
    private var preview: some View {
        switch item.kind {
        case .text, .richText:
            Text(item.preview)
                .font(.system(size: 11))
                .foregroundStyle(.white)
        case .link:
            VStack(alignment: .leading, spacing: 4) {
                Text(URL(string: item.preview)?.host ?? "Link")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(item.preview)
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
            }
        case .image:
            if let thumbnail {
                Image(nsImage: thumbnail)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        case .files:
            VStack(spacing: 6) {
                if let thumbnail {
                    Image(nsImage: thumbnail)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 48, height: 48)
                }
                Text(item.preview)
                    .font(.system(size: 11))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .multilineTextAlignment(.center)
                if isMissing {
                    Text("Not found").font(.system(size: 10)).foregroundStyle(.orange)
                } else if item.fileURLs.count > 1 {
                    Text("+\(item.fileURLs.count - 1) more").font(.system(size: 10)).foregroundStyle(.secondary)
                }
            }
            .opacity(isMissing ? 0.6 : 1)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            Image(systemName: item.kind.symbolName)
            Text(item.sourceApp ?? item.kind.label).lineLimit(1)
            Spacer(minLength: 4)
            Text(item.copiedAt, format: .relative(presentation: .numeric, unitsStyle: .narrow))
                .lineLimit(1)
                .layoutPriority(1)
        }
        .font(.system(size: 9))
        .foregroundStyle(.secondary)
    }

    private var deleteButton: some View {
        Button { actions.delete(item) } label: {
            Image(systemName: "xmark.circle.fill")
                .font(.system(size: 16))
                .symbolRenderingMode(.palette)
                .foregroundStyle(.white, .gray)
                .padding(6)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func dragObjects() -> [any NSPasteboardWriting] {
        guard let content = try? store.content(of: item) else { return [] }
        if case .files(let urls) = content, !FileAccess.request(for: urls) {
            NSSound.beep()
            return []
        }
        let imageURL = item.kind == .image ? store.imageURL(for: item) : nil
        return PasteboardWriter.objects(for: content, imageURL: imageURL)
    }

    private func loadDetails() async {
        switch item.kind {
        case .image:
            thumbnail = await Thumbnail.load(store.imageURL(for: item))
        case .files:
            guard let url = item.fileURLs.first else { return }
            thumbnail = NSWorkspace.shared.icon(forFile: url.path)
            // Off the main thread, because a network drive can be slow to answer.
            let urls = item.fileURLs
            isMissing = await Task.detached {
                !urls.allSatisfy { FileManager.default.fileExists(atPath: $0.path) }
            }.value
        case .text, .link, .richText:
            break
        }
    }
}
