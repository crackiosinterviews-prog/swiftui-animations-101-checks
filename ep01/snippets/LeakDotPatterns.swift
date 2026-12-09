import SwiftUI

/// T11–T11c leak demos: opacity is the animated channel (avoids offset × scale jump on T11b).
enum LeakDotPatterns {
    static let dimOpacity: CGFloat = 0.25

    @ViewBuilder
    static func t11(isOn: Bool, big: Bool, size: CGFloat = 30) -> some View {
        Circle().fill(.orange).frame(width: size, height: size)
            .scaleEffect(big ? 1.6 : 1)
            .opacity(isOn ? 1 : dimOpacity)
            .animation(.bouncy, value: isOn)
    }

    @ViewBuilder
    static func t11b(isOn: Bool, big: Bool, size: CGFloat = 30) -> some View {
        Circle().fill(.green).frame(width: size, height: size)
            .opacity(isOn ? 1 : dimOpacity)
            .animation(.bouncy, value: isOn)
            .scaleEffect(big ? 1.6 : 1)
    }

    @ViewBuilder
    static func t11c(isOn: Bool, big: Bool, size: CGFloat = 30) -> some View {
        Circle().fill(.blue).frame(width: size, height: size)
            .scaleEffect(big ? 1.6 : 1)
            .animation(.bouncy) { $0.opacity(isOn ? 1 : dimOpacity) }
    }
}