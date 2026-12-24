import Foundation
import XCTest
@testable import NotchClip

final class ClipContentTests: XCTestCase {
    func testOnlyASingleWebAddressBecomesALink() {
        XCTAssertEqual(ClipContent.plain(" https://example.com/a?b=c\n"), .link("https://example.com/a?b=c"))
        for text in ["see https://example.com", "https://a.com https://b.com", "example.com", "mailto:a@b.c", "https://"] {
            XCTAssertEqual(ClipContent.plain(text), .text(text))
        }
    }

    func testFingerprintDependsOnKindAndFormatting() {
        let plain = ClipContent.text("Hello")
        let rich = ClipContent.richText(plain: "Hello", rtf: Data("a".utf8), html: nil)
        let otherRich = ClipContent.richText(plain: "Hello", rtf: nil, html: Data("a".utf8))
        XCTAssertEqual(plain.fingerprint, ClipContent.text("Hello").fingerprint)
        XCTAssertEqual(Set([plain, rich, otherRich].map(\.fingerprint)).count, 3)
    }

    func testPreviewIsTrimmedAndShortened() {
        XCTAssertEqual(ClipContent.text("  hi \n").preview, "hi")
        XCTAssertEqual(ClipContent.text(String(repeating: "a", count: 1_000)).preview.count, 400)
    }
}
