import SwiftUI

/// Same APIs as `DotExplicit` / `DotImplicit`, polished Like card UI.
struct Ep01TwoLaneShowcaseScene: ShowcaseScene {
    static let sceneID = "two_lane"
    static let title = "Two-lane: withAnimation vs .animation(value:)"

    var body: some View {
        ShowcaseSceneShell(
            codeLabel: "withAnimation  ·  .animation(value:)",
            subtitle: "One card layout · same spring(duration: 0.5, bounce: 0.3)",
            stageLayout: .standard
        ) {
            Spacer(minLength: 8)
            VStack(spacing: 16) {
                laneLabel("withAnimation { … }", accent: ShowcaseTheme.accent)
                LikeCardExplicitLane()
                laneLabel(".animation(value:)", accent: ShowcaseTheme.accentSecondary)
                LikeCardImplicitLane()
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
            Spacer(minLength: 8)
        }
    }

    private func laneLabel(_ text: String, accent: Color) -> some View {
        Text(text)
            .font(ShowcaseTheme.mono(12))
            .foregroundStyle(accent.opacity(0.95))
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct LikeCardExplicitLane: View {
    @State private var isLiked = false

    var body: some View {
        LikeCardChrome(isLiked: isLiked, numericTransition: true)
            .accessibilityIdentifier("ShowcaseTwoLane.Explicit.Tap")
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(Ep01AnimationConstants.reelSpring) {
                    isLiked.toggle()
                }
            }
            .background {
                ShowcaseDirector {
                    withAnimation(Ep01AnimationConstants.reelSpring) {
                        isLiked.toggle()
                    }
                }
            }
    }
}

private struct LikeCardImplicitLane: View {
    @State private var isLiked = false

    var body: some View {
        LikeCardChrome(isLiked: isLiked, animateHeartOnly: true, numericTransition: false)
            .accessibilityIdentifier("ShowcaseTwoLane.Implicit.Tap")
            .contentShape(Rectangle())
            .onTapGesture { isLiked.toggle() }
            .background {
                ShowcaseDirector {
                    isLiked.toggle()
                }
            }
    }
}

private struct LikeCardChrome: View {
    let isLiked: Bool
    var animateHeartOnly = false
    var numericTransition = false

    var body: some View {
        ShowcaseTheme.cardChrome {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 8) {
                    Text("Design spec")
                        .font(ShowcaseTheme.rounded(17, weight: .bold))
                        .foregroundStyle(ShowcaseTheme.labelPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.85)
                    Spacer(minLength: 8)
                    statusChip
                }
                HStack(alignment: .center, spacing: 12) {
                    heartCluster
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Likes")
                            .font(ShowcaseTheme.rounded(13))
                            .foregroundStyle(ShowcaseTheme.labelSecondary)
                        Group {
                            if numericTransition {
                                Text(isLiked ? "1,281" : "1,280")
                                    .contentTransition(.numericText())
                            } else {
                                Text(isLiked ? "1,281" : "1,280")
                            }
                        }
                        .font(ShowcaseTheme.rounded(28, weight: .bold))
                        .foregroundStyle(ShowcaseTheme.labelPrimary)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var statusChip: some View {
        Text(isLiked ? "Saved" : "Draft")
            .font(ShowcaseTheme.rounded(13, weight: .semibold))
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(ShowcaseTheme.accentSecondary.opacity(isLiked ? 0.35 : 0.12)))
            .foregroundStyle(isLiked ? ShowcaseTheme.accentSecondary : ShowcaseTheme.labelSecondary)
    }

    @ViewBuilder
    private var heartCluster: some View {
        let heart = Image(systemName: isLiked ? "heart.fill" : "heart")
            .font(.system(size: 44, weight: .semibold))
            .foregroundStyle(isLiked ? ShowcaseTheme.accentSecondary : ShowcaseTheme.labelSecondary)
            .scaleEffect(isLiked ? Ep01AnimationConstants.heartScaleOn : 1)
            .offset(y: isLiked ? Ep01AnimationConstants.heartOffsetY : 0)

        Group {
            if animateHeartOnly {
                heart.animation(Ep01AnimationConstants.reelSpring, value: isLiked)
            } else {
                heart
            }
        }
        .frame(width: 68, height: 68, alignment: .center)
        .layoutPriority(1)
    }
}