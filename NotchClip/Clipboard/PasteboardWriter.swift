import AppKit

/// Turns a clip back into something macOS can paste or drop.
enum PasteboardWriter {
    static func copy(_ content: ClipContent, plainTextOnly: Bool, to pasteboard: NSPasteboard) -> Bool {
        pasteboard.clearContents()
        return pasteboard.writeObjects(objects(for: content, plainTextOnly: plainTextOnly))
    }

    /// - Parameter imageURL: Pass this when dragging, so an image can be dropped in Finder.
    static func objects(
        for content: ClipContent,
        plainTextOnly: Bool = false,
        imageURL: URL? = nil
    ) -> [any NSPasteboardWriting] {
        let item = NSPasteboardItem()
        switch content {
        case .text(let string), .link(let string):
            item.setString(string, forType: .string)
        case .richText(let plain, let rtf, let html):
            if !plainTextOnly {
                if let rtf { item.setData(rtf, forType: .rtf) }
                if let html { item.setData(html, forType: .html) }
            }
            item.setString(plain, forType: .string)
        case .image(let png):
            if let imageURL { item.setString(imageURL.absoluteString, forType: .fileURL) }
            item.setData(png, forType: .png)
            // Some older apps only accept TIFF.
            if let tiff = NSImage(data: png)?.tiffRepresentation { item.setData(tiff, forType: .tiff) }
        case .files(let urls):
            return urls.map { $0 as NSURL }
        }
        return [item]
    }
}
