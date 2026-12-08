import SwiftUI
import UIKit

struct Ep01UIKitShowcaseScene: ShowcaseScene {
    static let sceneID = "uikit"
    static let title = "UIKit vs SwiftUI spring"

    @State private var springMoved = false
    @State private var snapMoved = false

    var body: some View {
        ShowcaseSceneShell(
            codeLabel: "springDuration 0.5 · bounce 0.3",
            subtitle: "60pt dot · matched card size"
        ) {
            VStack(spacing: 14) {
                HStack(alignment: .top, spacing: 10) {
                    springColumn(title: "UIKit") {
                        UIKitSpringMatchLane(moved: springMoved)
                    }
                    springColumn(title: "SwiftUI") {
                        SwiftUISpringMatchLane(moved: springMoved)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Outside the block")
                        .font(ShowcaseTheme.rounded(17, weight: .semibold))
                        .foregroundStyle(ShowcaseTheme.labelPrimary)
                    UIKitSnapOnlyLane(moved: snapMoved)
                }
            }
            .overlay {
                ShowcaseDirector {
                    withAnimation(Ep01AnimationConstants.reelSpring) {
                        springMoved.toggle()
                    }
                    snapMoved.toggle()
                }
            }
        }
    }

    private func springColumn<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(ShowcaseTheme.rounded(16, weight: .bold))
                .foregroundStyle(ShowcaseTheme.labelPrimary)
            content()
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SwiftUISpringMatchLane: View {
    let moved: Bool

    var body: some View {
        ShowcaseMotionCard {
            Circle()
                .fill(ShowcaseTheme.accent)
                .frame(width: Ep01AnimationConstants.matchDotSize, height: Ep01AnimationConstants.matchDotSize)
                .scaleEffect(moved ? Ep01AnimationConstants.matchScaleOn : 1)
                .offset(x: moved ? Ep01AnimationConstants.matchTravelX : -Ep01AnimationConstants.matchTravelX)
        }
    }
}

private struct UIKitSpringMatchLane: UIViewRepresentable {
    let moved: Bool

    func makeUIView(context: Context) -> ShowcaseMotionCardView {
        ShowcaseMotionCardView()
    }

    func updateUIView(_ uiView: ShowcaseMotionCardView, context: Context) {
        if context.coordinator.lastMoved == nil {
            context.coordinator.lastMoved = moved
            uiView.setMoved(moved, animated: false)
            return
        }
        guard context.coordinator.lastMoved != moved else { return }
        context.coordinator.lastMoved = moved
        uiView.setMoved(moved, animated: true)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator {
        var lastMoved: Bool?
    }
}

private struct UIKitSnapOnlyLane: UIViewRepresentable {
    let moved: Bool

    func makeUIView(context: Context) -> ShowcaseMotionCardView {
        ShowcaseMotionCardView()
    }

    func updateUIView(_ uiView: ShowcaseMotionCardView, context: Context) {
        uiView.setMoved(moved, animated: false)
    }
}

private final class ShowcaseMotionCardView: UIView {
    let dot = UIView()
    private(set) var moved = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor(white: 0.12, alpha: 1)
        layer.cornerRadius = 24
        dot.backgroundColor = UIColor(red: 0.35, green: 0.78, blue: 1, alpha: 1)
        dot.layer.cornerRadius = Ep01AnimationConstants.matchDotSize / 2
        dot.bounds = CGRect(
            x: 0, y: 0,
            width: Ep01AnimationConstants.matchDotSize,
            height: Ep01AnimationConstants.matchDotSize
        )
        addSubview(dot)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutDot(moved: moved)
    }

    func setMoved(_ moved: Bool, animated: Bool) {
        guard self.moved != moved || animated else {
            layoutDot(moved: moved)
            return
        }
        self.moved = moved
        if animated {
            UIView.animate(springDuration: 0.5, bounce: 0.3) {
                self.layoutDot(moved: moved)
            }
        } else {
            layoutDot(moved: moved)
        }
    }

    private func layoutDot(moved: Bool) {
        let midY = bounds.midY
        let centerX = bounds.midX
        dot.center = CGPoint(x: centerX, y: midY)
        dot.transform = moved
            ? CGAffineTransform(
                translationX: Ep01AnimationConstants.matchTravelX,
                y: 0
            ).scaledBy(x: Ep01AnimationConstants.matchScaleOn, y: Ep01AnimationConstants.matchScaleOn)
            : .identity
    }
}

private struct ShowcaseMotionCard<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ShowcaseTheme.cardChrome {
            ZStack {
                Color.clear.frame(maxWidth: .infinity, minHeight: Ep01AnimationConstants.matchCardMinHeight)
                content
            }
        }
        .frame(maxWidth: .infinity)
    }
}