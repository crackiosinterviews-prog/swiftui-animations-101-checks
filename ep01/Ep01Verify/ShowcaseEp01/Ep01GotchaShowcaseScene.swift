import SwiftUI

/// T11 / T11b / T11c from `ScopedBodyMatrix` — plain toggle, no `withAnimation`.
struct Ep01GotchaShowcaseScene: ShowcaseScene {
    static let sceneID = "gotcha"
    static let title = "Modifier order vs scoped body"

    @State private var isOn = false
    @State private var big = false

    var body: some View {
        ShowcaseSceneShell(
            codeLabel: ".bouncy value:  ·  body",
            codeLabelSize: 12,
            subtitle: "Plain @State toggle — both flags flip together"
        ) {
            VStack(spacing: 14) {
                leakLane(caption: "Above .animation: animates too") {
                    Circle().fill(.orange).frame(width: 44, height: 44)
                        .scaleEffect(big ? 1.6 : 1).offset(x: isOn ? 60 : -60)
                        .animation(.bouncy, value: isOn)
                }
                leakLane(caption: "Below .animation: scale snaps") {
                    Circle().fill(.green).frame(width: 44, height: 44)
                        .offset(x: isOn ? 60 : -60).animation(.bouncy, value: isOn)
                        .scaleEffect(big ? 1.6 : 1, anchor: .center)
                }
                leakLane(
                    caption: "scale snaps, opacity animates",
                    brightCard: true
                ) {
                    Circle().fill(.blue).frame(width: 44, height: 44)
                        .scaleEffect(big ? 1.6 : 1, anchor: .center)
                        .animation(.bouncy) { $0.opacity(isOn ? 1 : 0.25) }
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
        brightCard: Bool = false,
        @ViewBuilder dot: () -> C
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(caption)
                .font(ShowcaseTheme.rounded(17, weight: .semibold))
                .foregroundStyle(ShowcaseTheme.labelPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Group {
                if brightCard {
                    dot()
                        .frame(maxWidth: .infinity, minHeight: 88)
                        .padding(20)
                        .background(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(Color(red: 0.18, green: 0.22, blue: 0.38))
                                .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .stroke(Color.white.opacity(0.14), lineWidth: 1)
                        )
                } else {
                    ShowcaseTheme.cardChrome {
                        ZStack {
                            Color.clear.frame(maxWidth: .infinity, minHeight: 88)
                            dot()
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }
}