import SwiftUI

@main
struct Ep01ShowcaseApp: App {
    init() {
        Ep01ShowcaseRegistration.bootstrap()
    }

    var body: some Scene {
        WindowGroup {
            ShowcaseRootView()
                .preferredColorScheme(.dark)
        }
    }
}

struct ShowcaseRootView: View {
    var body: some View {
        Group {
            if let id = ShowcaseLaunch.sceneID, let scene = ShowcaseRegistry.view(for: id) {
                scene
            } else {
                List(ShowcaseRegistry.registeredIDs, id: \.self) { id in
                    Text(id).font(ShowcaseTheme.mono(14))
                }
                .scrollContentBackground(.hidden)
                .background(ShowcaseTheme.background)
            }
        }
    }
}