import AppKit

/// Turns the current clipboard contents into a clip.
enum PasteboardReader {
    enum Capture: Sendable {
        case content(ClipContent)
        /// Needs converting to PNG, which is slow enough to do off the main thread.
        case tiff(Data)
    }

    static func read(_ pasteboard: NSPasteboard) -> Capture? {
        let fileOptions: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: fileOptions) as? [URL], !urls.isEmpty {
            return .content(.files(urls))
        }

        let string = pasteboard.string(forType: .string) ?? ""
        let hasText = !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty

        // Spreadsheets and documents offer a picture alongside their text, so text
        // wins. Browsers offer an image's address alongside it, so there the image wins.
        if !hasText || ClipContent.isWebAddress(string) {
            if let png = pasteboard.data(forType: .png) { return .content(.image(png: png)) }
            if let tiff = pasteboard.data(forType: .tiff) { return .tiff(tiff) }
        }
        guard hasText else { return nil }
        if ClipContent.isWebAddress(string) { return .content(.plain(string)) }

        let rtf = pasteboard.data(forType: .rtf)
        let html = pasteboard.data(forType: .html)
        if rtf != nil || html != nil {
            return .content(.richText(plain: string, rtf: rtf, html: html))
        }
        return .content(.plain(string))
    }

    static func png(fromTIFF data: Data) -> Data? {
        NSBitmapImageRep(data: data)?.representation(using: .png, properties: [:])
    }
}
