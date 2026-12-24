import Foundation

enum FileAccess {
    /// Checks that every file can be read, letting macOS ask for permission if it needs to.
    ///
    /// Finder only receives a dragged file if NotchClip may read it. For protected
    /// places, such as the desktop or iCloud Drive, macOS otherwise leaves the file
    /// out of the drag without an error or a prompt. Opening the file does prompt,
    /// and waits for the answer.
    static func request(for urls: [URL]) -> Bool {
        urls.allSatisfy { url in
            let descriptor = open(url.path, O_RDONLY | O_NONBLOCK | O_CLOEXEC)
            guard descriptor >= 0 else { return false }
            close(descriptor)
            return true
        }
    }
}
