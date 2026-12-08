import SwiftUI
import Combine

enum AutoDemoMode: String, CaseIterable {
    case twoLane = "two_lane"
    case gotcha = "gotcha"
    case scopedPlain = "scoped_plain"
    case scopedWithAnimation = "scoped_with_animation"
    case scopedValueAfter = "scoped_value_after"
    case uikit = "uikit"
}

enum AutoDemo {
    static var mode: AutoDemoMode? {
        let args = ProcessInfo.processInfo.arguments
        guard let index = args.firstIndex(of: "-AutoDemo"), index + 1 < args.count else {
            return nil
        }
        let raw = args[index + 1]
        guard !raw.hasPrefix("matrix_") else { return nil }
        return AutoDemoMode(rawValue: raw)
    }

    static var isActive: Bool {
        mode != nil || ProcessInfo.processInfo.arguments.contains("-MatrixCell")
    }

    /// Seconds between automatic toggles while recording (spring ~0.5s).
    static let interval: TimeInterval = 3.5
}

enum MatrixLaunch {
    static var cell: MatrixCellID? { MatrixCellID.fromLaunch() }

    static var autoFlip: Bool {
        ProcessInfo.processInfo.arguments.contains("-MatrixAuto")
    }

    static var isRecording: Bool { cell != nil }
}

private struct AutoDemoPulseModifier: ViewModifier {
    let modes: Set<AutoDemoMode>
    let action: () -> Void
    @State private var timer = Timer.publish(every: AutoDemo.interval, on: .main, in: .common).autoconnect()

    func body(content: Content) -> some View {
        content
            .onReceive(timer) { _ in
                guard let current = AutoDemo.mode, modes.contains(current) else { return }
                action()
            }
    }
}

extension View {
    func autoDemoPulse(modes: Set<AutoDemoMode>, action: @escaping () -> Void) -> some View {
        modifier(AutoDemoPulseModifier(modes: modes, action: action))
    }

    func autoDemoPulse(mode: AutoDemoMode, action: @escaping () -> Void) -> some View {
        autoDemoPulse(modes: [mode], action: action)
    }

    /// Toggles during `-MatrixCell` + `-MatrixAuto` simulator captures.
    func matrixAutoFlip(action: @escaping () -> Void) -> some View {
        modifier(MatrixAutoFlipModifier(action: action))
    }
}

private struct MatrixAutoFlipModifier: ViewModifier {
    let action: () -> Void
    @State private var timer = Timer.publish(every: AutoDemo.interval, on: .main, in: .common).autoconnect()
    @State private var primed = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard MatrixLaunch.autoFlip else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    primed = true
                    action()
                }
            }
            .onReceive(timer) { _ in
                guard MatrixLaunch.autoFlip, primed else { return }
                action()
            }
    }
}