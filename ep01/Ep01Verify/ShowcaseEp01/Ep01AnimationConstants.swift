import SwiftUI

/// Must match verified `ep01/snippets/Ep01Snippets.swift` values.
enum Ep01AnimationConstants {
    static let reelSpring = Animation.spring(duration: 0.5, bounce: 0.3)
    static let gotchaSpring = Animation.bouncy
    static let heartScaleOn: CGFloat = 1.35
    static let heartOffsetY: CGFloat = -10
    static let gotchaScaleOn: CGFloat = 1.6
    static let gotchaOffsetX: CGFloat = 72

    /// UIKit / SwiftUI showcase lanes (kept inside card safe area).
    static let matchDotSize: CGFloat = 60
    static let matchTravelX: CGFloat = 36
    static let matchScaleOn: CGFloat = 1.6
    static let matchCardMinHeight: CGFloat = 100
}