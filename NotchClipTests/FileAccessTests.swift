import Foundation
import XCTest
@testable import NotchClip

final class FileAccessTests: XCTestCase {
    private var directory: URL!

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try FileManager.default.removeItem(at: directory)
    }

    func testReadableFilesAndFoldersAreAllowed() throws {
        let file = try makeFile("a.txt")
        XCTAssertTrue(FileAccess.request(for: [file, directory]))
    }

    func testOneUnreadableOrMissingFileIsRefused() throws {
        let readable = try makeFile("a.txt")
        let unreadable = try makeFile("b.txt")
        try FileManager.default.setAttributes([.posixPermissions: 0o000], ofItemAtPath: unreadable.path)
        XCTAssertFalse(FileAccess.request(for: [readable, unreadable]))
        XCTAssertFalse(FileAccess.request(for: [readable, directory.appendingPathComponent("missing.txt")]))
    }

    private func makeFile(_ name: String) throws -> URL {
        let url = directory.appendingPathComponent(name)
        try Data("test".utf8).write(to: url)
        return url
    }
}
