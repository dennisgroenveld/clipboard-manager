import CryptoKit
import Foundation

/// The full payload of a clip, as read from or written to the clipboard.
enum ClipContent: Equatable, Sendable {
    case text(String)
    case link(String)
    case richText(plain: String, rtf: Data?, html: Data?)
    /// Always PNG; other formats are converted on capture.
    case image(png: Data)
    case files([URL])

    /// Text becomes a link only when the whole string is a single web address.
    static func plain(_ string: String) -> ClipContent {
        isWebAddress(string) ? .link(string.trimmingCharacters(in: .whitespacesAndNewlines)) : .text(string)
    }

    static func isWebAddress(_ string: String) -> Bool {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count <= 4_096,
              trimmed.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https",
              let host = url.host, !host.isEmpty
        else { return false }
        return true
    }

    var kind: ClipItem.Kind {
        switch self {
        case .text: .text
        case .link: .link
        case .richText: .richText
        case .image: .image
        case .files: .files
        }
    }

    /// Identifies identical content, so a repeated copy moves a clip to the front.
    var fingerprint: String {
        var hasher = SHA256()
        // Length prefixes keep adjacent fields from running into each other.
        func add(_ data: Data?) {
            hasher.update(data: Data("\(data?.count ?? -1):".utf8))
            if let data { hasher.update(data: data) }
        }
        add(Data(kind.rawValue.utf8))
        switch self {
        case .text(let string), .link(let string):
            add(Data(string.utf8))
        case .richText(let plain, let rtf, let html):
            add(Data(plain.utf8))
            add(rtf)
            add(html)
        case .image(let png):
            add(png)
        case .files(let urls):
            urls.forEach { add(Data($0.absoluteString.utf8)) }
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    /// Short text for the card. Full text stays in the payload on disk.
    var preview: String {
        switch self {
        case .text(let string), .link(let string), .richText(let string, _, _):
            String(string.trimmingCharacters(in: .whitespacesAndNewlines).prefix(400))
        case .image:
            ""
        case .files(let urls):
            urls.first?.lastPathComponent ?? ""
        }
    }
}
