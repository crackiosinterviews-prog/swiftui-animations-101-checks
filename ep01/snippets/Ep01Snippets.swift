// Ep 1 research snippets: withAnimation vs .animation(_:value:) + UIKit equivalents.
// Verified on real Apple SDK via Ep01Verify iOS app + GitHub Actions macOS runner.
import SwiftUI
import UIKit

// ---------- A. REEL DEMO (SwiftUI): same state, two ways ----------
struct DotExplicit: View {                       // explicit: the state change carries the animation
    @State private var isOn = false
    var body: some View {
        VStack(spacing: 24) {
            Circle()
                .fill(.blue)
                .frame(width: 44, height: 44)
                .scaleEffect(isOn ? 1.6 : 1)
                .offset(x: isOn ? 120 : -120)
            Badge(isOn: isOn)                    // also changes with isOn: ALSO animates
            Button("Tap") {
                withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
                    isOn.toggle()
                }
            }
            .accessibilityIdentifier("DotExplicit.Tap")
        }
        .autoDemoPulse(mode: .twoLane) {
            withAnimation(.spring(duration: 0.5, bounce: 0.3)) {
                isOn.toggle()
            }
        }
    }
}

struct DotImplicit: View {                       // implicit: the view declares what it animates
    @State private var isOn = false
    var body: some View {
        VStack(spacing: 24) {
            Circle()
                .fill(.blue)
                .frame(width: 44, height: 44)
                .scaleEffect(isOn ? 1.6 : 1)
                .offset(x: isOn ? 120 : -120)
                .animation(.spring(duration: 0.5, bounce: 0.3), value: isOn)
            Badge(isOn: isOn)                    // no modifier on it: snaps
            Button("Tap") { isOn.toggle() }
            .accessibilityIdentifier("DotImplicit.Tap")
        }
        .autoDemoPulse(mode: .twoLane) {
            isOn.toggle()
        }
    }
}

struct Badge: View {
    let isOn: Bool
    var body: some View {
        Text("ON").opacity(isOn ? 1 : 0.2)
    }
}

// ---------- B. REEL CODE CARDS ----------
func cardExplicit(isOn: inout Bool) {
    withAnimation(.bouncy) {
        isOn.toggle()
    }
}

struct CardImplicit: View {
    var isOn: Bool
    var body: some View {
        Circle()
            .offset(x: isOn ? 120 : 0)
            .animation(.bouncy, value: isOn)
    }
}

func cardUIKit(dot: UIView) {
    UIView.animate(
        springDuration: 0.5,
        bounce: 0.3
    ) {
        dot.center.x = 240
    }
}

@available(iOS 18.0, *)
func cardBridge(dot: UIView) {
    UIView.animate(.bouncy) {
        dot.center.x = 240
    }
}

// ---------- C. GOTCHA 1: .animation(value:) is not a fence ----------
struct LeakyDot: View {
    @State private var isOn = false
    @State private var big = false               // unrelated state
    var body: some View {
        VStack {
            Circle()
                .fill(.orange)
                .frame(width: 44, height: 44)
                .scaleEffect(big ? 1.6 : 1)      // inherits the spring when both change in one update
                .offset(x: isOn ? 120 : 0)
                .animation(.bouncy, value: isOn)
            Button("Both") { isOn.toggle(); big.toggle() }
            .accessibilityIdentifier("LeakyDot.Both")
        }
        .autoDemoPulse(mode: .gotcha) {
            isOn.toggle()
            big.toggle()
        }
    }
}

// animation(_:body:) applies its Animation only to modifiers inside `body`; it does not
// start an animation by itself — the state change still needs a Transaction.animation (e.g. withAnimation).
struct ScopedDot: View {
    @State private var isOn = false
    @State private var big = false
    var body: some View {
        VStack {
            Circle()
                .fill(.green)
                .frame(width: 44, height: 44)
                .scaleEffect(big ? 1.6 : 1)      // snaps (outside body)
                .animation(.bouncy) {
                    $0.offset(x: isOn ? 120 : 0) // only offset uses .bouncy from the transaction
                }
            Button("Both") {
                withAnimation(.bouncy) {
                    isOn.toggle()
                    big.toggle()
                }
            }
            .accessibilityIdentifier("ScopedDot.Both")
        }
        .autoDemoPulse(mode: .gotcha) {
            withAnimation(.bouncy) {
                isOn.toggle()
                big.toggle()
            }
        }
    }
}

/// Variant A: plain toggle — no incoming transaction → body-scoped animation has nothing to drive motion.
struct ScopedDotPlainButton: View {
    @State private var isOn = false
    @State private var big = false
    var body: some View {
        VStack(spacing: 8) {
            Text("plain button").font(.caption2)
            Circle()
                .fill(.green)
                .frame(width: 44, height: 44)
                .scaleEffect(big ? 1.6 : 1)
                .animation(.bouncy) {
                    $0.offset(x: isOn ? 120 : 0)
                }
            Button("Both") { isOn.toggle(); big.toggle() }
        }
        .autoDemoPulse(mode: .scopedPlain) {
            isOn.toggle()
            big.toggle()
        }
    }
}

/// Variant B: withAnimation on the button — offset springs inside body; scale snaps.
struct ScopedDotWithAnimationButton: View {
    @State private var isOn = false
    @State private var big = false
    var body: some View {
        VStack(spacing: 8) {
            Text("withAnimation(.linear 1s)").font(.caption2)
            Circle()
                .fill(.green)
                .frame(width: 44, height: 44)
                .scaleEffect(big ? 1.6 : 1)
                .animation(.linear(duration: 1)) {
                    $0.offset(x: isOn ? 120 : 0)
                }
            Button("Both") {
                withAnimation(.linear(duration: 1)) {
                    isOn.toggle()
                    big.toggle()
                }
            }
        }
        .autoDemoPulse(mode: .scopedWithAnimation) {
            withAnimation(.linear(duration: 1)) {
                isOn.toggle()
                big.toggle()
            }
        }
    }
}

/// Variant C: animation(_:value:) after body-scoped — value form re-scopes / overrides for its chain.
struct ScopedDotValueAfterBody: View {
    @State private var isOn = false
    @State private var big = false
    var body: some View {
        VStack(spacing: 8) {
            Text("body + .animation(value:)").font(.caption2)
            Circle()
                .fill(.green)
                .frame(width: 44, height: 44)
                .scaleEffect(big ? 1.6 : 1)
                .animation(.bouncy) {
                    $0.offset(x: isOn ? 120 : 0)
                }
                .animation(.bouncy, value: isOn)
            Button("Both") { isOn.toggle(); big.toggle() }
        }
        .autoDemoPulse(mode: .scopedValueAfter) {
            isOn.toggle()
            big.toggle()
        }
    }
}

// ---------- D. GOTCHA 2: Binding.animation ----------
struct BindingGotcha: View {
    @State private var show = false
    var body: some View {
        VStack {
            Toggle("Show", isOn: $show.animation(.smooth))   // writes THROUGH this binding animate
            Button("Set directly") { show = true }            // plain write: no animation from the binding
            if show { Text("Hello") }
        }
    }
}

// ---------- E. GOTCHA 3: withAnimation completion (iOS 17) ----------
struct CompletionGotcha: View {
    @State private var moved = false
    @State private var done = false
    var body: some View {
        Circle()
            .offset(x: moved ? 120 : 0)
            .onTapGesture {
                withAnimation(.smooth) {
                    moved.toggle()
                } completion: {
                    done = true                  // runs exactly once
                }
            }
        Circle()
            .onTapGesture {
                withAnimation(.smooth, completionCriteria: .removed) {
                    moved.toggle()
                } completion: {
                    done = true
                }
            }
    }
}

// ---------- F. GOTCHA 4: disabling (Ep 8 owns the deep dive) ----------
struct DisableGotcha: View {
    @State private var isOn = false
    var body: some View {
        VStack {
            Circle()                                           // A: ignore any animation flowing in
                .offset(x: isOn ? 120 : 0)
                .transaction { $0.animation = nil }
            Circle()                                           // B: nil animation for this value
                .offset(x: isOn ? 120 : 0)
                .animation(nil, value: isOn)
            Circle()                                           // C: has an implicit spring...
                .offset(x: isOn ? 120 : 0)
                .animation(.bouncy, value: isOn)
            Button("Animated") {
                withAnimation(.linear(duration: 1)) { isOn.toggle() }   // A and B snap; C: its own spring wins
            }
            Button("Jump") {
                var t = Transaction()
                t.disablesAnimations = true                    // .animation(_:value:) will not insert one
                withTransaction(t) { isOn.toggle() }
            }
        }
    }
}

// ---------- G. UIKit equivalents (full) ----------
class DotViewController: UIViewController {
    let dot = UIView(frame: CGRect(x: 40, y: 200, width: 44, height: 44))
    var moved = false
    var animator: UIViewPropertyAnimator?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        dot.backgroundColor = .systemBlue
        dot.layer.cornerRadius = 22
        dot.layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        view.addSubview(dot)
        layoutDot(atMoved: false)
    }

    /// Keep layout in frame + transform only (avoids center+transform fighting in the same animation block).
    func layoutDot(atMoved moved: Bool) {
        let base = CGPoint(x: 62, y: 222)
        dot.center = base
        if moved {
            dot.transform = CGAffineTransform(translationX: 200, y: 0).scaledBy(x: 1.6, y: 1.6)
        } else {
            dot.transform = .identity
        }
    }

    // classic, curve + duration (explicit, iOS 4+). Default curve: ease in-out.
    func classic() {
        moved.toggle()
        UIView.animate(withDuration: 0.5) {
            self.dot.center.x = self.moved ? 240 : 40
            self.dot.transform = self.moved ? CGAffineTransform(scaleX: 1.6, y: 1.6) : .identity
        }
    }

    // spring, legacy parameters (iOS 7+)
    func legacySpring() {
        moved.toggle()
        UIView.animate(withDuration: 0.6, delay: 0, usingSpringWithDamping: 0.7,
                       initialSpringVelocity: 0, options: [.beginFromCurrentState]) {
            self.dot.center.x = self.moved ? 240 : 40
        } completion: { finished in
            print("finished:", finished)
        }
    }

    // spring, duration + bounce (iOS 17+): same two numbers as SwiftUI .spring(duration:bounce:)
    func modernSpring() {
        moved.toggle()
        UIView.animate(springDuration: 0.5, bounce: 0.3) {
            self.layoutDot(atMoved: self.moved)
        }
    }

    // interruptible / scrubbable (iOS 10+)
    func propertyAnimator() {
        moved.toggle()
        let target = moved ? CGFloat(240) : CGFloat(40)
        let spring = UISpringTimingParameters(duration: 0.5, bounce: 0.3, initialVelocity: .zero) // iOS 17
        let a = UIViewPropertyAnimator(duration: 0.5, timingParameters: spring)
        a.addAnimations { self.dot.center.x = target }
        a.startAnimation()
        animator = a
        // later: a.pauseAnimation(); a.fractionComplete = 0.4; a.isReversed = true; a.continueAnimation(withTimingParameters: nil, durationFactor: 0)
    }

    // no animation (UIKit analogue of disablesAnimations)
    func snap() {
        UIView.performWithoutAnimation { self.dot.center.x = 40 }
    }

    // iOS 18 bridge, with completion (no Bool in this overload)
    @available(iOS 18.0, *)
    func bridge() {
        moved.toggle()
        UIView.animate(.spring(duration: 0.5, bounce: 0.3)) {
            self.dot.center.x = self.moved ? 240 : 40
        } completion: {
            print("done")
        }
    }
}

// iOS 18: reuse the SwiftUI transaction inside a representable
@available(iOS 18.0, *)
struct DotRepresentable: UIViewRepresentable {
    var isOn: Bool
    func makeUIView(context: Context) -> UIView { UIView() }
    func updateUIView(_ uiView: UIView, context: Context) {
        context.animate {
            uiView.center.x = isOn ? 240 : 40
        }
    }
}