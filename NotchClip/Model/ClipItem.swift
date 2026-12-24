import Foundation

/// The lightweight index entry for a clip. The payload is stored separately.
struct ClipItem: Codable, Equatable, Identifiable, Sendable {
    enum Kind: String, Codable, Sendable {
        case text, link, richText, image, files
    }

    let id: UUID
    let kind: Kind
    let fingerprint: String
    let preview: String
    let fileURLs: [URL]
    let sourceApp: String?
    var copiedAt: Date
}

/// Whichever limit is reached first applies.
struct HistoryLimits: Equatable, Sendable {
    var maxItems: Int
    var maxDays: Int

    static let standard = HistoryLimits(maxItems: 100, maxDays: 7)
}
