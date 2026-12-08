import SwiftUI

@main
struct Ep01VerifyApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
    }
}

struct RootView: View {
    var body: some View {
        Group {
            if AutoDemo.mode != nil {
                recordingRoot(for: AutoDemo.mode!)
            } else {
                NavigationStack {
                    List {
                        NavigationLink("Two-lane: withAnimation vs .animation(value:)") {
                            TwoLaneDemoView()
                        }
                        NavigationLink("Gotcha: LeakyDot vs ScopedDot") {
                            GotchaDemoView()
                        }
                        NavigationLink("UIKit: modernSpring") {
                            UIKitModernSpringDemo()
                        }
                        NavigationLink("Other snippets (manual)") {
                            OtherSnippetsView()
                        }
                    }
                    .navigationTitle("Ep 1 Verify")
                }
            }
        }
    }

    @ViewBuilder
    private func recordingRoot(for mode: AutoDemoMode) -> some View {
        switch mode {
        case .twoLane:
            TwoLaneDemoView()
        case .gotcha:
            GotchaDemoView()
        case .uikit:
            UIKitModernSpringDemo()
        }
    }
}

struct TwoLaneDemoView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Top: withAnimation — dot + badge animate")
                    .font(.caption)
                DotExplicit()
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.secondarySystemBackground))
                Text("Bottom: .animation(value:) — dot animates, badge snaps")
                    .font(.caption)
                DotImplicit()
                    .frame(maxWidth: .infinity)
                    .padding()
                    .background(Color(.secondarySystemBackground))
            }
            .padding()
        }
        .accessibilityIdentifier("TwoLaneDemo")
    }
}

struct GotchaDemoView: View {
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack {
                Text("LeakyDot").font(.caption.bold())
                Text("scale inherits spring").font(.caption2)
                LeakyDot()
            }
            .frame(maxWidth: .infinity)
            VStack {
                Text("ScopedDot").font(.caption.bold())
                Text("scale snaps").font(.caption2)
                ScopedDot()
            }
            .frame(maxWidth: .infinity)
        }
        .padding()
        .accessibilityIdentifier("GotchaDemo")
    }
}

struct UIKitModernSpringDemo: View {
    var body: some View {
        VStack(spacing: 16) {
            Text("DotViewController.modernSpring()")
                .font(.caption)
            DotViewControllerRepresentable()
                .frame(height: 320)
        }
        .accessibilityIdentifier("UIKitDemo")
    }
}

struct DotViewControllerRepresentable: UIViewControllerRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIViewController(context: Context) -> DotViewController {
        let controller = DotViewController()
        context.coordinator.startAutoDemoIfNeeded(on: controller)
        return controller
    }

    func updateUIViewController(_ uiViewController: DotViewController, context: Context) {}

    final class Coordinator {
        private var demoTimer: Timer?

        func startAutoDemoIfNeeded(on controller: DotViewController) {
            guard AutoDemo.mode == .uikit else { return }
            let timer = Timer(timeInterval: AutoDemo.interval, repeats: true) { [weak controller] _ in
                controller?.modernSpring()
            }
            RunLoop.main.add(timer, forMode: .common)
            demoTimer = timer
            DispatchQueue.main.async {
                controller.modernSpring()
            }
        }

        deinit {
            demoTimer?.invalidate()
        }
    }
}

struct OtherSnippetsView: View {
    var body: some View {
        List {
            Section("Binding") { BindingGotcha() }
            Section("Completion") { CompletionGotcha().frame(height: 120) }
            Section("Disable") { DisableGotcha() }
            Section("Cards") {
                CardImplicit(isOn: true)
                    .frame(height: 80)
            }
        }
        .navigationTitle("Other")
    }
}