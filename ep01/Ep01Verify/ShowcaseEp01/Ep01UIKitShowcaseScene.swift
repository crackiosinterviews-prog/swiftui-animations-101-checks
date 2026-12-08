import SwiftUI
import UIKit

struct Ep01UIKitShowcaseScene: ShowcaseScene {
    static let sceneID = "uikit"
    static let title = "UIKit springDuration + SwiftUI match"

    var body: some View {
        ShowcaseSceneShell(
            codeLabel: "UIView.animate(springDuration: 0.5, bounce: 0.3)",
            subtitle: "Same motion as SwiftUI lane · transform translate + scale"
        ) {
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("SwiftUI")
                        .font(ShowcaseTheme.mono(12))
                        .foregroundStyle(ShowcaseTheme.accent)
                    SwiftUIMatchLane()
                }
                .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 8) {
                    Text("UIKit")
                        .font(ShowcaseTheme.mono(12))
                        .foregroundStyle(ShowcaseTheme.accentSecondary)
                    UIKitMatchLane()
                        .frame(height: 200)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct SwiftUIMatchLane: View {
    @State private var moved = false

    var body: some View {
        ShowcaseTheme.cardChrome {
            Circle()
                .fill(ShowcaseTheme.accent)
                .frame(width: 52, height: 52)
                .scaleEffect(moved ? 1.6 : 1)
                .offset(x: moved ? 56 : -56)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .overlay {
                    ShowcaseDirector {
                        withAnimation(Ep01AnimationConstants.reelSpring) {
                            moved.toggle()
                        }
                    }
                }
        }
    }
}

private struct UIKitMatchLane: UIViewRepresentable {
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> UIView {
        let container = UIView()
        container.backgroundColor = .clear
        let card = UIView()
        card.backgroundColor = UIColor(white: 0.12, alpha: 1)
        card.layer.cornerRadius = 24
        card.translatesAutoresizingMaskIntoConstraints = false
        container.addSubview(card)

        let controller = ShowcaseDotViewController()
        controller.view.backgroundColor = .clear
        context.coordinator.controller = controller
        controller.attach(in: card)

        NSLayoutConstraint.activate([
            card.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            card.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            card.topAnchor.constraint(equalTo: container.topAnchor),
            card.bottomAnchor.constraint(equalTo: container.bottomAnchor),
        ])
        context.coordinator.startDirector()
        return container
    }

    func updateUIView(_ uiView: UIView, context: Context) {}

    final class Coordinator {
        var controller: ShowcaseDotViewController?
        private var timer: Timer?

        func startDirector() {
            let hold = ShowcaseLaunch.holdSeconds
            let cycle = ShowcaseLaunch.cycleSeconds
            let reps = ShowcaseLaunch.repetitions
            var count = 0
            DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
                self.pulse(&count, reps: reps, cycle: cycle)
            }
        }

        private func pulse(_ count: inout Int, reps: Int, cycle: TimeInterval) {
            guard count < reps else { return }
            controller?.modernSpring()
            count += 1
            DispatchQueue.main.asyncAfter(deadline: .now() + cycle) {
                self.pulse(&count, reps: reps, cycle: cycle)
            }
        }
    }
}

/// Subclass of verified `DotViewController` — same `modernSpring()` / `layoutDot`.
final class ShowcaseDotViewController: DotViewController {
    func attach(in card: UIView) {
        loadViewIfNeeded()
        view.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(view)
        NSLayoutConstraint.activate([
            view.leadingAnchor.constraint(equalTo: card.leadingAnchor),
            view.trailingAnchor.constraint(equalTo: card.trailingAnchor),
            view.topAnchor.constraint(equalTo: card.topAnchor),
            view.bottomAnchor.constraint(equalTo: card.bottomAnchor),
        ])
        dot.backgroundColor = UIColor(red: 0.35, green: 0.78, blue: 1, alpha: 1)
        view.setNeedsLayout()
        view.layoutIfNeeded()
        layoutDotForCard(atMoved: false)
    }

    func layoutDotForCard(atMoved moved: Bool) {
        let midX = view.bounds.midX
        let midY = view.bounds.midY
        dot.center = CGPoint(x: midX, y: midY)
        dot.transform = moved
            ? CGAffineTransform(translationX: 56, y: 0).scaledBy(x: 1.6, y: 1.6)
            : .identity
    }

    override func modernSpring() {
        moved.toggle()
        UIView.animate(springDuration: 0.5, bounce: 0.3) {
            self.layoutDotForCard(atMoved: self.moved)
        }
    }
}