import Foundation
import Observation

/// What the island is showing. `IslandController` is the only writer.
@MainActor
@Observable
final class IslandModel {
    enum Presentation: Equatable {
        /// Same size as the notch, so it is invisible but still clickable.
        case closed
        /// Briefly wider, to confirm that something was copied.
        case confirmation(ClipItem.Kind)
        case open
    }

    var presentation: Presentation = .closed
    var geometry: NotchGeometry

    init(geometry: NotchGeometry) {
        self.geometry = geometry
    }
}

/// Everything the island can ask the app to do.
@MainActor
struct IslandActions {
    var open: () -> Void
    var close: () -> Void
    var copy: (ClipItem, _ plainTextOnly: Bool) -> Void
    var delete: (ClipItem) -> Void
    var clear: () -> Void
    var showSettings: () -> Void
}
