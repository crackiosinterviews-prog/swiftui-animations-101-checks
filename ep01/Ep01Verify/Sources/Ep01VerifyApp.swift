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
            if let cell = MatrixLaunch.cell {
                MatrixRecordingView(cell: cell)
            } else if let mode = AutoDemo.mode {
                recordingRoot(for: mode)
            } else {
                mainMenu
            }
        }
    }

    private var mainMenu: some View {
        NavigationStack {
            menuList
        }
    }

    private var menuList: some View {
        List {
            NavigationLink("Two-lane: withAnimation vs .animation(value:)") {
                TwoLaneDemoView()
            }
            NavigationLink("Gotcha: LeakyDot vs ScopedDot") {
                GotchaDemoView()
            }
            NavigationLink("ScopedDot variants (investigation)") {
                ScopedVariantsMenu()
            }
            NavigationLink("Scoped body matrix (T0–T12)") {
                ScopedBodyMatrix()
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

    @ViewBuilder
    private func recordingRoot(for mode: AutoDemoMode) -> some View {
        switch mode {
        case .twoLane:
            TwoLaneDemoView()
        case .gotcha:
            GotchaDemoView()
        case .scopedPlain:
            ScopedRecordingView(title: "Scoped: plain button") {
                ScopedDotPlainButton()
            }
        case .scopedWithAnimation:
            ScopedRecordingView(title: "Scoped: withAnimation button") {
                ScopedDotWithAnimationButton()
            }
        case .scopedValueAfter:
            ScopedRecordingView(title: "Scoped: body + animation(value:)") {
                ScopedDotValueAfterBody()
            }
        case .uikit:
            UIKitModernSpringDemo()
        }
    }
}

struct ScopedRecordingView<Content: View>: View {
    let title: String
    @ViewBuilder let content: () -> Content
    var body: some View {
        VStack {
            Text(title).font(.caption).padding(.top, 8)
            content()
            Spacer()
        }
    }
}

struct ScopedVariantsMenu: View {
    var body: some View {
        List {
            ScopedDotPlainButton()
            ScopedDotWithAnimationButton()
            ScopedDotValueAfterBody()
            ScopedDot()
        }
        .navigationTitle("Scoped variants")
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
                Text("scale snaps, offset springs").font(.caption2)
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
            Text("DotViewController.modernSpring() — transform translate + scale")
                .font(.caption)
                .multilineTextAlignment(.center)
                .padding(.horizontal)
            DotViewControllerRepresentable()
                .frame(height: 360)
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