import Foundation

/// CI recording: app loads the scene, then waits for a sentinel file before the hold + pulses begin.
public enum ShowcaseRecordingGate {
    public static var waitForSignal: Bool {
        ProcessInfo.processInfo.arguments.contains("-ShowcaseWaitForRecord")
    }

    public static var goFilePath: String {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-ShowcaseRecordGo"), i + 1 < args.count {
            return args[i + 1]
        }
        return "/tmp/showcase_record_go"
    }

    static func whenGoFileExists(path: String, perform: @escaping () -> Void) {
        func poll() {
            if FileManager.default.fileExists(atPath: path) {
                perform()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: poll)
            }
        }
        poll()
    }
}