import SwiftUI

/// T10 precedence — root linear vs implicit bouncy on dot.
struct Ep01ExplicitImplicitShowcaseScene: ShowcaseScene {
    static let sceneID = "explicit_vs_implicit"
    static let title = "Explicit vs implicit animation"

    @State private var on = false

    var body: some View {
        ShowcaseSceneShell(
            codeLabel: "withAnimation(.linear(duration: 2))",
            subtitle: ".animation(.bouncy, value:) on dot only",
            stageLayout: .centeredHero(scale: 1.3)
        ) {
            ShowcaseTheme.cardChrome {
                HStack(spacing: 20) {
                    VStack(spacing: 12) {
                        Text("implicit wins here")
                            .font(ShowcaseTheme.rounded(17, weight: .semibold))
                            .foregroundStyle(ShowcaseTheme.labelPrimary)
                            .multilineTextAlignment(.center)
                        Circle()
                            .fill(ShowcaseTheme.accent)
                            .frame(width: 44, height: 44)
                            .offset(x: on ? 36 : -36)
                            .animation(.bouncy, value: on)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: 12) {
                        Text("explicit applies")
                            .font(ShowcaseTheme.rounded(17, weight: .semibold))
                            .foregroundStyle(ShowcaseTheme.labelPrimary)
                            .multilineTextAlignment(.center)
                        Text("ON")
                            .font(ShowcaseTheme.rounded(32, weight: .bold))
                            .foregroundStyle(ShowcaseTheme.labelPrimary)
                            .opacity(on ? 1 : 0.2)
                    }
                    .frame(maxWidth: .infinity)
                }
                .frame(maxWidth: .infinity, minHeight: 120)
            }
            .overlay {
                ShowcaseDirector {
                    withAnimation(.linear(duration: 2)) {
                        on.toggle()
                    }
                }
            }
        }
    }
}