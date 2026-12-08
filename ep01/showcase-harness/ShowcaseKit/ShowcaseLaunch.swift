import Foundation

/// Launch-argument configuration shared across reel showcase apps.
public enum ShowcaseLaunch {
    public static var sceneID: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-Showcase"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    public static var isActive: Bool { sceneID != nil }

    public static var holdSeconds: TimeInterval {
        readDouble(flag: "-ShowcaseHold", default: 1.0)
    }

    public static var repetitions: Int {
        let v = readInt(flag: "-ShowcaseReps", default: 3)
        return max(1, v)
    }

    /// Time from start of one interaction to the next (hold + animation window + hold).
    public static var cycleSeconds: TimeInterval {
        readDouble(flag: "-ShowcaseCycle", default: 4.0)
    }

    private static func readDouble(flag: String, default defaultValue: TimeInterval) -> TimeInterval {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count, let v = Double(args[i + 1]) else {
            return defaultValue
        }
        return v
    }

    private static func readInt(flag: String, default defaultValue: Int) -> Int {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: flag), i + 1 < args.count, let v = Int(args[i + 1]) else {
            return defaultValue
        }
        return v
    }
}