import SwiftUI
import Combine

enum AutoDemoMode: String {
    case twoLane = "two_lane"
    case gotcha = "gotcha"
    case uikit = "uikit"
}

enum AutoDemo {
    static var mode: AutoDemoMode? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-AutoDemo"), index + 1 < args.count else {
            return nil
        }
        return AutoDemoMode(rawValue: args[index + 1])
    }

    static var isActive: Bool { mode != nil }

    /// Seconds between automatic toggles while recording.
    static let interval: TimeInterval = 2.5
}

private struct AutoDemoPulseModifier: ViewModifier {
    let mode: AutoDemoMode
    let action: () -> Void
    @State private var timer = Timer.publish(every: AutoDemo.interval, on: .main, in: .common).autoconnect()

    func body(content: Content) -> some View {
        content
            .onReceive(timer) { _ in
                guard AutoDemo.mode == mode else { return }
                action()
            }
    }
}

extension View {
    func autoDemoPulse(mode: AutoDemoMode, action: @escaping () -> Void) -> some View {
        modifier(AutoDemoPulseModifier(mode: mode, action: action))
    }
}