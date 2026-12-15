import SwiftUI
import UIKit

// MARK: - Shared release spring
//
// The wobble in the old "Throw & keep" mode came from two things fighting on release:
//   1. the rendered x was clamp(base + drag): a non-linear clamp over two values that
//      were animating with different springs (resetTransaction 0.62/0.18 vs withAnimation),
//   2. so the drag reset and the base spring did not superpose into one curve.
// Fix: render base + drag with NO clamp, clamp only the landing target, and use the
// *same* spring for the GestureState reset and for the base. Two identical springs that
// start together add up to one smooth spring from (base + drag) to target.
let release = Animation.spring(duration: 0.6, bounce: 0.2)
let trackLimit: CGFloat = 120

/// Match UIKit lane deceleration when `predictedEndTranslation` ≈ translation (common in XCUITest flicks).
func projectedCarry(translation: CGFloat, predicted: CGFloat, velocity: CGFloat) -> CGFloat {
    if abs(predicted - translation) > 2 { return predicted }
    if abs(velocity) > 50 {
        let rate = UIScrollView.DecelerationRate.normal.rawValue
        return translation + (velocity / 1000) * rate / (1 - rate)
    }
    return translation
}

// MARK: - Director mode (launch arguments)
//
//   -Scene hook       one card, Throw & keep, landing ring hidden (for the guess)
//   -Scene snapback   GestureState only: the card flies home
//   -Scene teleport   @State = translation only: second drag starts from zero
//   -Scene keep       the fix: base + live drag, predict, clamp, spring
//   -Scene compare    UIKit lane on top, SwiftUI lane below
//   -ShowTarget 0|1   force the predicted-landing ring off/on
//   -Director 1       hide the mode picker and Reset button (clean frame for recording)
enum DirectorScene: String {
    case hook, snapback, teleport, keep, compare

    static var launch: DirectorScene {
        DirectorScene(rawValue: UserDefaults.standard.string(forKey: "Scene") ?? "") ?? .keep
    }
}

enum ReleaseMode: String, CaseIterable, Identifiable {
    case snapBack = "Snap back"
    case teleport = "Teleport"
    case keepLanding = "Throw & keep"
    var id: String { rawValue }
}

private let ice = Color(red: 0.72, green: 0.94, blue: 1.0)
private let amber = Color(red: 0.95, green: 0.66, blue: 0.23)

// MARK: - Root

struct ContentView: View {
    private let scene = DirectorScene.launch
    private let director = UserDefaults.standard.bool(forKey: "Director")

    var body: some View {
        ZStack {
            Color(red: 0.025, green: 0.055, blue: 0.09).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                header
                if scene == .compare {
                    CompareLanes()
                } else {
                    GestureLab(initialMode: initialMode, director: director,
                               showTarget: showTarget)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 22)
            .padding(.top, 18)
        }
        .preferredColorScheme(.dark)
    }

    private var initialMode: ReleaseMode {
        switch scene {
        case .snapback: return .snapBack
        case .teleport: return .teleport
        default: return .keepLanding
        }
    }

    private var showTarget: Bool {
        if UserDefaults.standard.object(forKey: "ShowTarget") != nil {
            return UserDefaults.standard.bool(forKey: "ShowTarget")
        }
        return scene != .hook
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Circle().fill(ice).frame(width: 7, height: 7)
                    .shadow(color: ice.opacity(0.9), radius: 8)
                Text("SWIFTUI ANIMATIONS 101")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .tracking(1.3)
                    .foregroundStyle(ice.opacity(0.75))
                Spacer()
                Text("EP 06")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundStyle(ice)
            }
            Text(scene == .compare ? "UIKit vs SwiftUI" : "Gesture Springs")
                .font(.system(size: 32, weight: .black, design: .rounded))
                .foregroundStyle(.white)
            Text(scene == .compare ? "Same flick. Both carry the throw."
                                   : "The finger moves it. A spring lands it.")
                .font(.system(size: 14, weight: .medium, design: .rounded))
                .foregroundStyle(.white.opacity(0.66))
        }
    }
}

// MARK: - SwiftUI lab (exactly the code shown in the reel)

struct GestureLab: View {
    let director: Bool
    let showTarget: Bool

    @State private var mode: ReleaseMode
    // S7: the reset uses the same spring as the base.
    @GestureState(resetTransaction: Transaction(animation: release))
    private var drag = CGSize.zero
    @State private var base: CGFloat = 0          // saved landing (keep mode)
    @State private var lastTranslation: CGFloat = 0 // teleport bug only
    @State private var landing: CGFloat = 0
    @State private var finger: CGPoint?

    init(initialMode: ReleaseMode, director: Bool, showTarget: Bool) {
        _mode = State(initialValue: initialMode)
        self.director = director
        self.showTarget = showTarget
    }

    /// What the card renders. No clamp here: the clamp lives on the landing target.
    private var x: CGFloat {
        switch mode {
        case .snapBack:    return drag.width                 // S1
        case .teleport:    return lastTranslation            // @State = translation
        case .keepLanding: return base + drag.width          // S2 / S7
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if !director { picker }
            stage
            HStack(spacing: 9) {
                pill("BASE", mode == .teleport ? lastTranslation : base, id: "gesture.base.value")
                pill("DRAG", drag.width, id: "gesture.drag.value")
                pill("X", x, id: "gesture.x.value")
                Spacer(minLength: 0)
                Text(modeCaption)
                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                    .foregroundStyle(mode == .keepLanding ? ice : amber)
                    .accessibilityIdentifier("gesture.mode.caption")
            }
            if !director {
                Button("Reset") {
                    withAnimation(release) { base = 0; landing = 0; lastTranslation = 0 }
                }
                .font(.system(size: 12, weight: .bold, design: .rounded))
                .foregroundStyle(ice)
                .accessibilityIdentifier("gesture.reset")
            }
        }
    }

    private var modeCaption: String {
        switch mode {
        case .snapBack: return "GESTURESTATE ONLY"
        case .teleport: return "STATE = TRANSLATION"
        case .keepLanding: return "BASE + LIVE DRAG"
        }
    }

    private var picker: some View {
        HStack(spacing: 8) {
            ForEach(ReleaseMode.allCases) { option in
                Button {
                    mode = option
                    base = 0; landing = 0; lastTranslation = 0
                } label: {
                    Text(option.rawValue)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundStyle(mode == option ? Color.black : Color.white.opacity(0.72))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 11)
                        .background(Capsule().fill(mode == option ? ice : Color.white.opacity(0.07)))
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("mode.\(option == .snapBack ? "snapBack" : option == .teleport ? "teleport" : "throwKeep")")
            }
        }
    }

    private var stage: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 25)
                .fill(Color(red: 0.05, green: 0.13, blue: 0.20))
                .overlay(RoundedRectangle(cornerRadius: 25).strokeBorder(ice.opacity(0.17)))

            // Track: the bounds the landing is clamped to (+/- trackLimit).
            Capsule()
                .fill(ice.opacity(0.10))
                .frame(width: trackLimit * 2 + 112, height: 116)
            HStack {
                Rectangle().fill(ice.opacity(0.5)).frame(width: 2, height: 132)
                Spacer()
                Rectangle().fill(ice.opacity(0.5)).frame(width: 2, height: 132)
            }
            .frame(width: trackLimit * 2 + 112)
            .allowsHitTesting(false)

            Circle()
                .stroke(ice.opacity(0.7), lineWidth: 2)
                .frame(width: 30, height: 30)
                .offset(x: landing)
                .opacity(showTarget && mode == .keepLanding ? 0.9 : 0)
                .accessibilityIdentifier("gesture.target")

            card
                .offset(x: x)
                .rotationEffect(.degrees(Double(x / trackLimit) * 3))
                .contentShape(RoundedRectangle(cornerRadius: 17))
                .gesture(dragGesture)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Drag card")
                .accessibilityIdentifier("gesture.card")

            // On-screen touch dot so the finger is visible in simctl recordings.
            if let finger {
                Circle()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: 34, height: 34)
                    .overlay(Circle().stroke(ice, lineWidth: 3))
                    .shadow(color: ice, radius: 10)
                    .position(finger)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }
        }
        .coordinateSpace(name: "stage")
        .frame(height: 300)
        .clipShape(RoundedRectangle(cornerRadius: 25))
    }

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 1, coordinateSpace: .named("stage"))
            .updating($drag) { v, state, transaction in      // S6
                state = v.translation
                transaction.isContinuous = true
                transaction.tracksVelocity = true             // iOS 17
            }
            .onChanged { v in
                finger = v.location
                if mode == .teleport { lastTranslation = v.translation.width }
            }
            .onEnded { v in
                withAnimation(.easeOut(duration: 0.25)) { finger = nil }
                switch mode {
                case .snapBack:
                    break                                     // GestureState resets: snap home
                case .teleport:
                    break                                     // keeps last translation, forgets base
                case .keepLanding:
                    settle(v)
                }
            }
    }

    /// S3 / S7: predict, clamp to the track, spring the base with the same animation as the reset.
    private func settle(_ v: DragGesture.Value) {
        let carry = projectedCarry(
            translation: v.translation.width,
            predicted: v.predictedEndTranslation.width,
            velocity: v.velocity.width)
        let p = base + carry
        let target = min(max(p, -trackLimit), trackLimit)
        landing = target
        withAnimation(release) {
            base = target
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SWIFTUI")
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .tracking(1.6)
                .foregroundStyle(ice)
            Spacer(minLength: 0)
            Text("Drag → land")
                .font(.system(size: 17, weight: .black, design: .rounded))
                .foregroundStyle(.white)
        }
        .padding(12)
        .frame(width: 112, height: 96, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 17)
            .fill(LinearGradient(colors: [Color(red: 0.10, green: 0.24, blue: 0.34),
                                          Color(red: 0.04, green: 0.11, blue: 0.18)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius: 17).strokeBorder(ice.opacity(0.75), lineWidth: 1.4))
        .shadow(color: ice.opacity(0.18), radius: 18, y: 8)
    }

    private func pill(_ title: String, _ value: CGFloat, id: String) -> some View {
        HStack(spacing: 5) {
            Text(title).foregroundStyle(ice.opacity(0.58))
            Text("\(Int(value.rounded()))")
                .foregroundStyle(.white)
                .accessibilityIdentifier(id)
                .accessibilityValue("\(Int(value.rounded()))")
        }
        .font(.system(size: 10, weight: .bold, design: .monospaced))
        .padding(.horizontal, 9)
        .padding(.vertical, 7)
        .background(Color.white.opacity(0.06), in: Capsule())
    }
}

// MARK: - UIKit vs SwiftUI lanes (real side-by-side footage for W7)

struct CompareLanes: View {
    @GestureState(resetTransaction: Transaction(animation: release))
    private var drag = CGSize.zero
    @State private var base: CGFloat = -trackLimit
    @State private var finger: CGPoint?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            laneLabel("UIKIT · UIPanGestureRecognizer + UISpringTimingParameters")
            UIKitLaneRow()
                .clipShape(RoundedRectangle(cornerRadius: 22))
            laneLabel("SWIFTUI · @GestureState + tracksVelocity")
            ZStack {
                RoundedRectangle(cornerRadius: 22).fill(Color(red: 0.05, green: 0.13, blue: 0.20))
                Capsule().fill(ice.opacity(0.10)).frame(width: trackLimit * 2 + 112, height: 110)
                laneCard("SWIFTUI")
                    .offset(x: base + drag.width)
                    .contentShape(RoundedRectangle(cornerRadius: 16))
                    .gesture(
                        DragGesture(minimumDistance: 1, coordinateSpace: .named("lane"))
                            .updating($drag) { v, state, transaction in
                                state = v.translation
                                transaction.isContinuous = true
                                transaction.tracksVelocity = true
                            }
                            .onChanged { finger = $0.location }
                            .onEnded { v in
                                withAnimation(.easeOut(duration: 0.25)) { finger = nil }
                                let carry = projectedCarry(
                                    translation: v.translation.width,
                                    predicted: v.predictedEndTranslation.width,
                                    velocity: v.velocity.width)
                                let p = base + carry
                                withAnimation(release) {
                                    base = min(max(p, -trackLimit), trackLimit)
                                }
                            }
                    )
                    .accessibilityIdentifier("lane.swiftui.card")
                    .accessibilityValue("\(Int(base.rounded()))")
                if let finger {
                    Circle().fill(Color.white.opacity(0.85)).frame(width: 34, height: 34)
                        .overlay(Circle().stroke(ice, lineWidth: 3))
                        .position(finger).allowsHitTesting(false)
                }
            }
            .coordinateSpace(name: "lane")
            .frame(height: 210)
            .clipShape(RoundedRectangle(cornerRadius: 22))
        }
    }

    private func laneLabel(_ s: String) -> some View {
        Text(s)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .foregroundStyle(ice.opacity(0.8))
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}

func laneCard(_ title: String) -> some View {
    VStack(alignment: .leading) {
        Text(title)
            .font(.system(size: 11, weight: .black, design: .monospaced))
            .foregroundStyle(ice)
        Spacer(minLength: 0)
        Text("Flick →").font(.system(size: 16, weight: .black, design: .rounded)).foregroundStyle(.white)
    }
    .padding(12)
    .frame(width: 112, height: 90, alignment: .leading)
    .background(RoundedRectangle(cornerRadius: 16).fill(Color(red: 0.08, green: 0.20, blue: 0.30)))
    .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(ice.opacity(0.75), lineWidth: 1.4))
}

/// Bridges XCUITest/SwiftUI drags into the UIKit spring card (simctl does not reliably hit UIViewRepresentable).
final class UIKitLaneBridge {
    weak var view: ThrowLaneView?
    func drag(translationX: CGFloat, finger: CGPoint) {
        view?.applyExternalDrag(translationX: translationX, finger: finger)
    }
    func end(
        translationX: CGFloat, predictedX: CGFloat, velocityX: CGFloat,
        onRest: @escaping (CGFloat) -> Void
    ) {
        view?.applyExternalEnd(
            translationX: translationX,
            predictedX: predictedX,
            velocityX: velocityX,
            onRest: onRest)
    }
}

private struct UIKitLaneRow: View {
    @GestureState(resetTransaction: Transaction(animation: release))
    private var liveDrag = CGSize.zero
    @State private var restX: CGFloat = -trackLimit
    @State private var finger: CGPoint?
    @State private var bridge = UIKitLaneBridge()

    var body: some View {
        ZStack {
            UIKitThrowLane(bridge: bridge) { restX = $0 }
                .frame(height: 210)
                .accessibilityHidden(true)
            // Real UIKit card draws underneath; XCTest must hit a StaticText (not Other).
            laneCard("UIKIT")
                .opacity(0.02)
                .offset(x: restX + liveDrag.width)
                .allowsHitTesting(false)
            Text("Flick →")
                .font(.system(size: 16, weight: .black, design: .rounded))
                .foregroundStyle(.white)
                .frame(width: 112, height: 90)
                .opacity(0.02)
                .offset(x: restX + liveDrag.width)
                .contentShape(RoundedRectangle(cornerRadius: 16))
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .named("uikitLane"))
                        .onChanged { v in
                            finger = v.location
                            bridge.drag(
                                translationX: v.translation.width,
                                finger: v.location)
                        }
                        .updating($liveDrag) { v, state, transaction in
                            state = v.translation
                            transaction.isContinuous = true
                            transaction.tracksVelocity = true
                            finger = v.location
                            bridge.drag(
                                translationX: v.translation.width,
                                finger: v.location)
                        }
                        .onEnded { v in
                            withAnimation(.easeOut(duration: 0.25)) { finger = nil }
                            bridge.end(
                                translationX: v.translation.width,
                                predictedX: v.predictedEndTranslation.width,
                                velocityX: v.velocity.width
                            ) { restX = $0 }
                        }
                )
                .accessibilityIdentifier("lane.uikit.card")
                .accessibilityValue("\(Int((restX + liveDrag.width).rounded()))")
            if let finger {
                Circle().fill(Color.white.opacity(0.85)).frame(width: 34, height: 34)
                    .overlay(Circle().stroke(ice, lineWidth: 3))
                    .position(finger).allowsHitTesting(false)
            }
        }
        .coordinateSpace(name: "uikitLane")
        .frame(height: 210)
    }
}

/// UIKit lane: exactly the S4/S5 code from the reel.
struct UIKitThrowLane: UIViewRepresentable {
    let bridge: UIKitLaneBridge
    var onRestXChange: (CGFloat) -> Void

    func makeUIView(context: Context) -> ThrowLaneView {
        let view = ThrowLaneView()
        view.onRestXChange = onRestXChange
        bridge.view = view
        return view
    }

    func updateUIView(_ uiView: ThrowLaneView, context: Context) {
        uiView.onRestXChange = onRestXChange
        bridge.view = uiView
    }
}

final class ThrowLaneView: UIView {
  var onRestXChange: ((CGFloat) -> Void)?
  private let card = UIView()
  private let touchDot = UIView()
  private var startCenter = CGPoint.zero
  private var animator: UIViewPropertyAnimator?
  private var restX: CGFloat = -trackLimit
  private var isDraggingCard = false

  override init(frame: CGRect) {
    super.init(frame: frame)
    let ice = UIColor(red: 0.72, green: 0.94, blue: 1, alpha: 1)
    backgroundColor = UIColor(red: 0.05, green: 0.13, blue: 0.20, alpha: 1)
    card.bounds = CGRect(x: 0, y: 0, width: 112, height: 90)
    card.backgroundColor = UIColor(red: 0.08, green: 0.20, blue: 0.30, alpha: 1)
    card.layer.cornerRadius = 16
    card.layer.borderColor = ice.withAlphaComponent(0.75).cgColor
    card.layer.borderWidth = 1.4
    card.isUserInteractionEnabled = false
    isUserInteractionEnabled = false
    accessibilityElementsHidden = true
    isAccessibilityElement = false
    let title = UILabel()
    title.text = "UIKIT"
    title.font = .monospacedSystemFont(ofSize: 11, weight: .black)
    title.textColor = ice
    title.translatesAutoresizingMaskIntoConstraints = false
    title.isAccessibilityElement = false
    let flick = UILabel()
    flick.text = "Flick →"
    flick.font = .systemFont(ofSize: 16, weight: .black)
    flick.textColor = .white
    flick.translatesAutoresizingMaskIntoConstraints = false
    flick.isAccessibilityElement = false
    card.addSubview(title)
    card.addSubview(flick)
    NSLayoutConstraint.activate([
      title.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
      title.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
      flick.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 12),
      flick.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12),
    ])
    addSubview(card)
    touchDot.bounds = CGRect(x: 0, y: 0, width: 34, height: 34)
    touchDot.layer.cornerRadius = 17
    touchDot.backgroundColor = UIColor.white.withAlphaComponent(0.85)
    touchDot.layer.borderColor = ice.cgColor
    touchDot.layer.borderWidth = 3
    touchDot.alpha = 0
    touchDot.isUserInteractionEnabled = false
    addSubview(touchDot)
    onRestXChange?(restX)
  }

  func applyExternalDrag(translationX: CGFloat, finger: CGPoint) {
    if !isDraggingCard {
      isDraggingCard = true
      animator?.stopAnimation(true)
      layoutIfNeeded()
      if startCenter == .zero {
        card.center = CGPoint(x: bounds.midX + restX, y: bounds.midY)
      }
      startCenter = card.center
      touchDot.alpha = 1
    }
    card.center = CGPoint(x: startCenter.x + translationX, y: startCenter.y)
    touchDot.center = finger
  }

  func applyExternalEnd(
    translationX: CGFloat, predictedX: CGFloat, velocityX: CGFloat,
    onRest: @escaping (CGFloat) -> Void
  ) {
    if !isDraggingCard, abs(translationX) < 0.5 { return }
    isDraggingCard = false
    UIView.animate(withDuration: 0.25) { self.touchDot.alpha = 0 }
    let carry = projectedCarry(
      translation: translationX, predicted: predictedX, velocity: velocityX)
    let restAtStart = startCenter.x - bounds.midX
    let x = min(max(restAtStart + carry, -trackLimit), trackLimit)
    let target = CGPoint(x: bounds.midX + x, y: card.center.y)
    let dx = target.x - card.center.x
    let rel = CGVector(
      dx: abs(dx) > 1 ? velocityX / dx : 0,
      dy: 0)
    let spring = UISpringTimingParameters(dampingRatio: 0.8, initialVelocity: rel)
    let animator = UIViewPropertyAnimator(duration: 0.6, timingParameters: spring)
    animator.addAnimations { self.card.center = target }
    animator.startAnimation()
    self.animator = animator
    restX = x
    onRest(restX)
    onRestXChange?(restX)
  }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard animator == nil, !isDraggingCard else { return }
        let center = CGPoint(x: bounds.midX + restX, y: bounds.midY)
        card.center = center
        startCenter = center
    }

  private func finishThrow(velocity v: CGPoint) {
    let rate = UIScrollView.DecelerationRate.normal.rawValue
    let projected = card.center.x + (v.x / 1000) * rate / (1 - rate)
    let x = min(max(projected - bounds.midX, -trackLimit), trackLimit)
    let target = CGPoint(x: bounds.midX + x, y: card.center.y)
    let dx = target.x - card.center.x
    let dy = target.y - card.center.y
    let rel = CGVector(
      dx: abs(dx) > 1 ? v.x / dx : 0,
      dy: abs(dy) > 1 ? v.y / dy : 0)
    let spring = UISpringTimingParameters(dampingRatio: 0.8, initialVelocity: rel)
    let animator = UIViewPropertyAnimator(duration: 0.6, timingParameters: spring)
    animator.addAnimations { self.card.center = target }
    animator.startAnimation()
    self.animator = animator
    restX = x
    onRestXChange?(restX)
  }
}

/// Map XCUITest `launchArguments` (e.g. `-Scene hook`) into UserDefaults before SwiftUI loads.
enum LaunchConfig {
    static func apply() {
        if let scene = ProcessInfo.processInfo.environment["Scene"] {
            UserDefaults.standard.set(scene, forKey: "Scene")
        }
        if let director = ProcessInfo.processInfo.environment["Director"] {
            UserDefaults.standard.set(director == "1", forKey: "Director")
        }
        if let show = ProcessInfo.processInfo.environment["ShowTarget"] {
            UserDefaults.standard.set(show == "1", forKey: "ShowTarget")
        }
        applyFromProcessArguments()
    }

    static func applyFromProcessArguments() {
        let args = ProcessInfo.processInfo.arguments
        var i = 0
        while i < args.count {
            switch args[i] {
            case "-Scene" where i + 1 < args.count:
                UserDefaults.standard.set(args[i + 1], forKey: "Scene")
                i += 2
            case "-Director" where i + 1 < args.count:
                UserDefaults.standard.set(args[i + 1] == "1", forKey: "Director")
                i += 2
            case "-ShowTarget" where i + 1 < args.count:
                UserDefaults.standard.set(args[i + 1] == "1", forKey: "ShowTarget")
                i += 2
            default:
                i += 1
            }
        }
    }
}

@main
struct Ep06GestureLabApp: App {
    init() {
        LaunchConfig.apply()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
