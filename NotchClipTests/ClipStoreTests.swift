import Foundation
import XCTest
@testable import NotchClip

@MainActor
final class ClipStoreTests: XCTestCase {
    private func withDirectory(_ body: (URL) throws -> Void) throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try body(directory)
    }

    private func payloadCount(in directory: URL) throws -> Int {
        try FileManager.default.contentsOfDirectory(atPath: directory.appendingPathComponent("items").path).count
    }

    func testEveryKindSurvivesARestart() throws {
        try withDirectory { directory in
            let contents: [ClipContent] = [
                .text("Plain é 👋"),
                .link("https://example.com"),
                .richText(plain: "Bold", rtf: Data("rtf".utf8), html: Data("<b>Bold</b>".utf8)),
                .richText(plain: "Bold", rtf: nil, html: Data("<b>Bold</b>".utf8)),
                .image(png: Data([1, 2, 3])),
                .files([URL(fileURLWithPath: "/tmp/a b.txt"), URL(fileURLWithPath: "/tmp/c.txt")]),
            ]
            let store = try ClipStore(directory: directory)
            for content in contents { try store.add(content, sourceApp: "Test") }

            let reopened = try ClipStore(directory: directory)
            XCTAssertEqual(reopened.items, store.items)
            XCTAssertEqual(try reopened.items.map(reopened.content(of:)), contents.reversed())
        }
    }

    func testRepeatedCopyMovesToFront() throws {
        try withDirectory { directory in
            let store = try ClipStore(directory: directory)
            let first = try store.add(.text("a"), sourceApp: nil)
            try store.add(.text("b"), sourceApp: nil)
            try store.add(.text("a"), sourceApp: nil)
            XCTAssertEqual(store.items.map(\.preview), ["a", "b"])
            XCTAssertEqual(store.items.first?.id, first.id)
        }
    }

    func testReusedClipMovesToFront() throws {
        try withDirectory { directory in
            let store = try ClipStore(directory: directory)
            let first = try store.add(.text("a"), sourceApp: nil)
            try store.add(.text("b"), sourceApp: nil)
            try store.markUsed(first)
            XCTAssertEqual(store.items.map(\.preview), ["a", "b"])
        }
    }

    func testItemLimitDropsOldestAndItsPayload() throws {
        try withDirectory { directory in
            let store = try ClipStore(directory: directory, limits: HistoryLimits(maxItems: 2, maxDays: 7))
            for text in ["a", "b", "c"] { try store.add(.text(text), sourceApp: nil) }
            XCTAssertEqual(store.items.map(\.preview), ["c", "b"])
            XCTAssertEqual(try payloadCount(in: directory), 2)

            try store.apply(HistoryLimits(maxItems: 1, maxDays: 7))
            XCTAssertEqual(store.items.map(\.preview), ["c"])
            XCTAssertEqual(try payloadCount(in: directory), 1)
        }
    }

    func testOldClipsExpire() throws {
        try withDirectory { directory in
            let now = Date()
            let store = try ClipStore(directory: directory)
            try store.add(.text("old"), sourceApp: nil, at: now.addingTimeInterval(-6 * 86_400))
            try store.add(.text("new"), sourceApp: nil, at: now)
            try store.prune(now: now)
            XCTAssertEqual(store.items.count, 2)
            try store.prune(now: now.addingTimeInterval(2 * 86_400))
            XCTAssertEqual(store.items.map(\.preview), ["new"])
        }
    }

    func testDeleteAndClearRemovePayloads() throws {
        try withDirectory { directory in
            let store = try ClipStore(directory: directory)
            let first = try store.add(.text("a"), sourceApp: nil)
            try store.add(.text("b"), sourceApp: nil)
            try store.delete(first)
            XCTAssertEqual(store.items.map(\.preview), ["b"])
            XCTAssertEqual(try payloadCount(in: directory), 1)
            try store.clear()
            XCTAssertTrue(store.items.isEmpty)
            XCTAssertEqual(try payloadCount(in: directory), 0)
            XCTAssertTrue(try ClipStore(directory: directory).items.isEmpty)
        }
    }

    func testDamagedIndexStartsAfresh() throws {
        try withDirectory { directory in
            let store = try ClipStore(directory: directory)
            try store.add(.text("a"), sourceApp: nil)
            try Data("not json".utf8).write(to: directory.appendingPathComponent("index.json"))
            let reopened = try ClipStore(directory: directory)
            XCTAssertTrue(reopened.items.isEmpty)
            XCTAssertEqual(try payloadCount(in: directory), 0)
        }
    }

    func testHistoryFolderIsPrivate() throws {
        try withDirectory { directory in
            _ = try ClipStore(directory: directory)
            let attributes = try FileManager.default.attributesOfItem(atPath: directory.path)
            XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o700)
        }
    }
}
