import SwiftUI

struct Ep01GotchaShowcaseScene: ShowcaseScene {
    static let sceneID = "gotcha"
    static let title = "Leaky vs scoped animation(body:)"

    var body: some View {
        ShowcaseSceneShell(
            codeLabel: ".animation(value:)  vs  .animation { } + withAnimation",
            subtitle: "Both toggle scale + offset in one update"
        ) {
            HStack(alignment: .top, spacing: 14) {
                gotchaColumn(
                    title: "Leaky",
                    caption: "scale inherits spring",
                    tint: ShowcaseTheme.accentSecondary,
                    content: LeakyPillLane()
                )
                gotchaColumn(
                    title: "Scoped",
                    caption: "scale snaps · offset springs",
                    tint: ShowcaseTheme.accent,
                    content: ScopedPillLane()
                )
            }
        }
    }

    private func gotchaColumn<Content: View>(
        title: String,
        caption: String,
        tint: Color,
        @ViewBuilder content: Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(ShowcaseTheme.rounded(16, weight: .bold))
                .foregroundStyle(tint)
            Text(caption)
                .font(ShowcaseTheme.mono(11))
                .foregroundStyle(ShowcaseTheme.labelSecondary)
            content
        }
        .frame(maxWidth: .infinity)
    }
}

/// Mirrors `LeakyDot` — `.animation(.bouncy, value: isOn)` below scale.
private struct LeakyPillLane: View {
    @State private var isOn = false
    @State private var big = false

    var body: some View {
        GotchaPill(isOn: isOn, big: big, tint: ShowcaseTheme.accentSecondary)
            .scaleEffect(big ? Ep01AnimationConstants.gotchaScaleOn : 1)
            .offset(x: isOn ? Ep01AnimationConstants.gotchaOffsetX : 0)
            .animation(Ep01AnimationConstants.gotchaSpring, value: isOn)
            .overlay {
                ShowcaseDirector {
                    isOn.toggle()
                    big.toggle()
                }
            }
    }
}

/// Mirrors corrected `ScopedDot` — `withAnimation` + `animation { offset }`.
private struct ScopedPillLane: View {
    @State private var isOn = false
    @State private var big = false

    var body: some View {
        GotchaPill(isOn: isOn, big: big, tint: ShowcaseTheme.accent)
            .scaleEffect(big ? Ep01AnimationConstants.gotchaScaleOn : 1)
            .animation(Ep01AnimationConstants.gotchaSpring) {
                $0.offset(x: isOn ? Ep01AnimationConstants.gotchaOffsetX : 0)
            }
            .overlay {
                ShowcaseDirector {
                    withAnimation(Ep01AnimationConstants.gotchaSpring) {
                        isOn.toggle()
                        big.toggle()
                    }
                }
            }
    }
}

private struct GotchaPill: View {
    let isOn: Bool
    let big: Bool
    let tint: Color

    var body: some View {
        ShowcaseTheme.cardChrome {
            VStack(spacing: 14) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(tint.opacity(0.25))
                    .frame(height: 52)
                    .overlay {
                        HStack {
                            Circle()
                                .fill(tint)
                                .frame(width: 36, height: 36)
                                .overlay {
                                    Image(systemName: "bolt.fill")
                                        .foregroundStyle(.white)
                                }
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                    }
                Text(big ? "BOOST" : "idle")
                    .font(ShowcaseTheme.mono(12))
                    .foregroundStyle(ShowcaseTheme.labelSecondary)
            }
        }
    }
}