import Foundation
import Observation

/// User settings, saved as soon as they change.
@MainActor
@Observable
final class Preferences {
    var limits: HistoryLimits {
        didSet {
            defaults.set(limits.maxItems, forKey: Key.maxItems)
            defaults.set(limits.maxDays, forKey: Key.maxDays)
            onLimitsChange?(limits)
        }
    }

    var showsCopyAnimation: Bool {
        didSet { defaults.set(showsCopyAnimation, forKey: Key.showsCopyAnimation) }
    }

    /// Not saved, so a forgotten pause ends when the app restarts.
    var isPaused = false {
        didSet { onPauseChange?(isPaused) }
    }

    @ObservationIgnored var onLimitsChange: ((HistoryLimits) -> Void)?
    @ObservationIgnored var onPauseChange: ((Bool) -> Void)?
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [
            Key.maxItems: HistoryLimits.standard.maxItems,
            Key.maxDays: HistoryLimits.standard.maxDays,
            Key.showsCopyAnimation: true,
        ])
        limits = HistoryLimits(
            maxItems: max(1, defaults.integer(forKey: Key.maxItems)),
            maxDays: max(1, defaults.integer(forKey: Key.maxDays))
        )
        showsCopyAnimation = defaults.bool(forKey: Key.showsCopyAnimation)
    }

    private enum Key {
        static let maxItems = "maxItems"
        static let maxDays = "maxDays"
        static let showsCopyAnimation = "showsCopyAnimation"
    }
}
