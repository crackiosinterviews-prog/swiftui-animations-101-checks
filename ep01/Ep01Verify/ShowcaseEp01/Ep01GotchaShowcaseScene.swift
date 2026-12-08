import SwiftUI

/// T11 / T11b / T11c from `ScopedBodyMatrix` — plain toggle, no `withAnimation`.
struct Ep01GotchaShowcaseScene: ShowcaseScene {
    static let sceneID = "gotcha"
    static let title = "Modifier order vs scoped body"

    @State private var isOn = false
    @State private var big = false

    var body: some View {
        ShowcaseSceneShell(
            codeLabel: ".animation(.bouncy, value:)  ·  animation { }",
            subtitle: "Plain @State toggle — both flags flip together"
        ) {
            VStack(spacing: 14) {
                leakLane(
                    caption: "Above .animation: animates too",
                    color: .orange
                ) {
                    Circle().fill(.orange).frame(width: 44, height: 44)
                        .scaleEffect(big ? 1.6 : 1).offset(x: isOn ? 60 : -60)
                        .animation(.bouncy, value: isOn)
                }
                leakLane(
                    caption: "Below .animation: scale snaps",
                    color: .green
                ) {
                    Circle().fill(.green).frame(width: 44, height: 44)
                        .offset(x: isOn ? 60 : -60).animation(.bouncy, value: isOn)
                        .scaleEffect(big ? 1.6 : 1)
                }
                leakLane(
                    caption: "body: opacity animates",
                    color: .blue
                ) {
                    Circle().fill(.blue).frame(width: 44, height: 44)
                        .scaleEffect(big ? 1.6 : 1)
                        .animation(.bouncy) { $0.opacity(isOn ? 1 : 0.2) }
                }
            }
            .overlay {
                ShowcaseDirector {
                    isOn.toggle()
                    big.toggle()
                }
            }
        }
    }

    private func leakLane<C: View>(
        caption: String,
        color: Color,
        @ViewBuilder dot: () -> C
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(caption)
                .font(ShowcaseTheme.rounded(17, weight: .semibold))
                .foregroundStyle(ShowcaseTheme.labelPrimary)
                .fixedSize(horizontal: false, vertical: true)
            ShowcaseTheme.cardChrome {
                ZStack {
                    Color.clear.frame(maxWidth: .infinity, minHeight: 88)
                    dot()
                }
                .frame(maxWidth: .infinity)
            }
        }
        .frame(maxWidth: .infinity)
    }
}