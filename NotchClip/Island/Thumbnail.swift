import AppKit
import ImageIO

/// Small previews, decoded in the background and cached while memory allows.
@MainActor
enum Thumbnail {
    private static let cache = NSCache<NSURL, NSImage>()

    static func load(_ url: URL) async -> NSImage? {
        if let cached = cache.object(forKey: url as NSURL) { return cached }
        guard let image = await Task.detached(operation: { decode(url) }).value else { return nil }
        let thumbnail = NSImage(cgImage: image, size: .zero)
        cache.setObject(thumbnail, forKey: url as NSURL)
        return thumbnail
    }

    private nonisolated static func decode(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 320,
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
