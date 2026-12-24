import AppKit

/// Position and size of the physical notch, in screen coordinates.
struct NotchGeometry: Equatable {
    let notch: CGRect
    let screen: CGRect

    /// `nil` when no connected display has a notch, for example with the lid closed.
    @MainActor
    static func current() -> NotchGeometry? {
        for screen in NSScreen.screens where screen.safeAreaInsets.top > 0 {
            guard let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea else { continue }
            let frame = screen.frame
            let height = screen.safeAreaInsets.top
            let notch = CGRect(
                x: frame.minX + left.width,
                y: frame.maxY - height,
                width: frame.width - left.width - right.width,
                height: height
            )
            return NotchGeometry(notch: notch, screen: frame)
        }
        return nil
    }

    func size(for presentation: IslandModel.Presentation) -> CGSize {
        switch presentation {
        case .closed:
            notch.size
        case .confirmation:
            CGSize(width: notch.width + 2 * IslandMetrics.wingWidth, height: notch.height)
        case .open:
            CGSize(
                width: min(IslandMetrics.openWidth, screen.width - 40),
                height: notch.height + IslandMetrics.openContentHeight
            )
        }
    }

    /// Centred on the notch and flush with the top of the screen.
    func windowFrame(for presentation: IslandModel.Presentation) -> CGRect {
        let size = size(for: presentation)
        return CGRect(
            x: notch.midX - size.width / 2,
            y: screen.maxY - size.height,
            width: size.width,
            height: size.height
        )
    }
}

enum IslandMetrics {
    static let wingWidth: CGFloat = 44
    static let openWidth: CGFloat = 720
    static let openContentHeight: CGFloat = 176
    static let cardSize = CGSize(width: 148, height: 148)
    static let animationDuration = 0.35
}
