// Ep 1 SDK TEST MATRIX (v2). Real-SDK observations for animation(_:body:) hypotheses.
//
// H1 (plain toggle + `.animation(_:body:)`): built-in offset, transformEffect, padding,
// and `transaction(_:body:)` **snap**; opacity, scaleEffect, shadow, and custom
// GeometryEffect (`projectionOffset`) **animate** (bouncy/smooth as configured).
// T0 control uses `.animation(_, value:)` — offset animates. T5/T10 add root transactions.
//
// Per-cell H1 expectation:
// T0 animate offset (value) | T1 bouncy opacity | T2 bouncy scale | T3 smooth shadow
// T4 snap offset | T5 root linear 2s vs scoped (discriminate) | T6 bouncy projectionOffset
// T7a bouncy rotation | T7b snap transformEffect | T7c snap padding | T7d snaps (layout)
// SDK5: default `withAnimation` ~0.5s bounce 0 vs explicit `.spring(0.55,1)` reference lane
// T8a/T8b snap offset | T9a snap transaction body offset | T9b offset w/ transaction(value:) animates
// T10 dot bouncy + badge linear 2s | T11–T11c leak fixtures | T12a–T12c value gotchas
import Combine
import SwiftUI

enum MatrixLaunch {
    static var cell: MatrixCellID? { MatrixCellID.fromLaunch() }

    static var autoFlip: Bool {
        ProcessInfo.processInfo.arguments.contains("-MatrixAuto")
    }

    static var waitForRecord: Bool {
        ProcessInfo.processInfo.arguments.contains("-MatrixWaitForRecord")
    }

    static var recordGoPath: String {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-MatrixRecordGo"), i + 1 < args.count {
            return args[i + 1]
        }
        return "/tmp/matrix_record_go"
    }

    static var holdSeconds: TimeInterval {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-MatrixHold"), i + 1 < args.count,
           let value = Double(args[i + 1]) {
            return value
        }
        return 1.5
    }

    /// Seconds before matrix recording inserts delayed views (T12c first appearance).
    static var appearDelaySeconds: TimeInterval {
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-MatrixAppearDelay"), i + 1 < args.count,
           let value = Double(args[i + 1]) {
            return value
        }
        return 4
    }

    static func whenGoFileExists(path: String, perform: @escaping () -> Void) {
        func poll() {
            if FileManager.default.fileExists(atPath: path) {
                perform()
            } else {
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: poll)
            }
        }
        poll()
    }
}

extension View {
    /// Toggles during `-MatrixCell` + `-MatrixAuto` simulator captures.
    func matrixAutoFlip(action: @escaping () -> Void) -> some View {
        modifier(MatrixAutoFlipModifier(action: action))
    }
}

private struct MatrixAutoFlipModifier: ViewModifier {
    let action: () -> Void
    @State private var timer = Timer.publish(every: AutoDemo.interval, on: .main, in: .common).autoconnect()
    @State private var primed = false

    func body(content: Content) -> some View {
        content
            .onAppear {
                guard MatrixLaunch.autoFlip else { return }
                let arm = {
                    DispatchQueue.main.asyncAfter(deadline: .now() + MatrixLaunch.holdSeconds) {
                        primed = true
                        action()
                    }
                }
                if MatrixLaunch.waitForRecord {
                    MatrixLaunch.whenGoFileExists(path: MatrixLaunch.recordGoPath, perform: arm)
                } else {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1, execute: arm)
                }
            }
            .onReceive(timer) { _ in
                guard MatrixLaunch.autoFlip, primed else { return }
                action()
            }
    }
}

enum Flip { case plain, explicitLinear2s }

struct MatrixCell<Content: View>: View {
    let id: String
    var flip: Flip = .plain
    @ViewBuilder var content: (_ on: Bool) -> Content
    @State private var on = false

    var body: some View {
        VStack(spacing: 12) {
            Text(id)
                .font(.caption.monospaced())
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            content(on)
                .frame(maxWidth: .infinity, minHeight: 100)
            Button("flip \(id)") { performFlip() }
            .accessibilityIdentifier("flip.\(flipButtonID)")
        }
        .padding()
        .matrixAutoFlip { performFlip() }
    }

    private var flipButtonID: String {
        let trimmed = id.trimmingCharacters(in: .whitespaces)
        if let space = trimmed.firstIndex(of: " ") {
            return String(trimmed[..<space])
        }
        return trimmed
    }

    private func performFlip() {
        switch flip {
        case .plain:
            on.toggle()
        case .explicitLinear2s:
            withAnimation(.linear(duration: 2)) { on.toggle() }
        }
    }

}

private func matrixDot() -> some View {
    Circle().fill(.orange).frame(width: 44, height: 44)
}

/// T7a: rotation visible on a non-symmetric shape.
private func matrixRotatableSquare() -> some View {
    RoundedRectangle(cornerRadius: 8)
        .fill(.orange)
        .frame(width: 44, height: 44)
        .overlay(alignment: .topLeading) {
            Circle().fill(.white).frame(width: 10, height: 10).padding(6)
        }
}

struct ScopedBodyMatrix: View {
    var body: some View {
        List {
            matrixT0_T9
            matrixT10_T12
            LeakCells()
            ValueGotchaCells()
        }
        .navigationTitle("Scoped body matrix")
    }

    @ViewBuilder
    private var matrixT0_T9: some View {
            MatrixCell(id: "T0 control offset + value") { on in
                matrixDot().offset(x: on ? 80 : -80).animation(.bouncy, value: on)
            }
            MatrixCell(id: "T1 body opacity") { on in
                matrixDot().animation(.bouncy) { $0.opacity(on ? 1 : 0.2) }
            }
            MatrixCell(id: "T2 body scaleEffect") { on in
                matrixDot().animation(.bouncy) { $0.scaleEffect(on ? 1.6 : 1) }
            }
            MatrixCell(id: "T3 body shadow") { on in
                matrixDot().animation(.smooth) { $0.shadow(radius: on ? 12 : 2) }
            }
            MatrixCell(id: "T4 body offset") { on in
                matrixDot().animation(.bouncy) { $0.offset(x: on ? 80 : -80) }
            }
            MatrixCell(id: "T5 body offset under withAnimation linear 2s", flip: .explicitLinear2s) { on in
                matrixDot().animation(.bouncy) { $0.offset(x: on ? 80 : -80) }
            }
            MatrixCell(id: "T6 body projectionOffset") { on in
                matrixDot().animation(.bouncy) { $0.projectionOffset(x: on ? 80 : -80) }
            }
            MatrixCell(id: "T7a body rotationEffect") { on in
                matrixRotatableSquare().animation(.bouncy) { $0.rotationEffect(.degrees(on ? 180 : 0)) }
            }
            MatrixCell(id: "T7b body transformEffect") { on in
                matrixDot().animation(.bouncy) {
                    $0.transformEffect(CGAffineTransform(translationX: on ? 80 : -80, y: 0))
                }
            }
            MatrixCell(id: "T7c body padding leading") { on in
                matrixDot()
                    .animation(.bouncy) { $0.padding(.leading, on ? 80 : 0) }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            MatrixCell(id: "T7d body frame width") { on in
                Capsule().fill(.orange).frame(height: 44).animation(.bouncy) {
                    $0.frame(width: on ? 88 : 44)
                }
            }
            MatrixCell(id: "T8a body offset on Text") { on in
                Text("Hello").animation(.bouncy) { $0.offset(x: on ? 80 : -80) }
            }
            MatrixCell(id: "T8b body offset on Rectangle") { on in
                Rectangle().fill(.orange).frame(width: 44, height: 44)
                    .animation(.bouncy) { $0.offset(x: on ? 80 : -80) }
            }
            MatrixCell(id: "T9a transaction body offset") { on in
                matrixDot().transaction { $0.animation = .bouncy } body: {
                    $0.offset(x: on ? 80 : -80)
                }
            }
            MatrixCell(id: "T9b transaction value offset") { on in
                matrixDot()
                    .offset(x: on ? 80 : -80)
                    .transaction(value: on) { $0.animation = .bouncy }
            }
    }

    @ViewBuilder
    private var matrixT10_T12: some View {
            MatrixCell(id: "T10 precedence explicit linear + implicit bouncy", flip: .explicitLinear2s) { on in
                HStack(spacing: 24) {
                    matrixDot().offset(x: on ? 40 : -40).animation(.bouncy, value: on)
                    Text("ON").opacity(on ? 1 : 0.2)
                }
            }
    }
}

struct LeakCells: View {
    @State private var isOn = false
    @State private var big = false

    var body: some View {
        Section("T11 leak + fixes") {
            Text("T11 scaleEffect above .animation(value: isOn)")
                .font(.caption2.monospaced())
            LeakDotPatterns.t11(isOn: isOn, big: big)
            Text("T11b scaleEffect below .animation(value: isOn)")
                .font(.caption2.monospaced())
            LeakDotPatterns.t11b(isOn: isOn, big: big)
            Text("T11c body opacity fix")
                .font(.caption2.monospaced())
            LeakDotPatterns.t11c(isOn: isOn, big: big)
            Button("flip both (plain)") { isOn.toggle(); big.toggle() }
                .accessibilityIdentifier("flip.leak")
        }
    }
}

struct ValueGotchaCells: View {
    struct Badge: Equatable {
        var title: String
        var count: Int
        static func == (l: Badge, r: Badge) -> Bool { l.title == r.title }
    }

    @State private var x = false
    @State private var y = false
    @State private var badge = Badge(title: "A", count: 0)
    @State private var renderTick = 0
    @State private var appeared = false

    var body: some View {
        Section("T12 value gotchas") {
            Text("T12a wrong value watched").font(.caption2.monospaced())
            Circle().fill(.orange).frame(width: 30, height: 30)
                .opacity(y ? 1 : 0.2)
                .animation(.bouncy, value: x)
            Button("flip y only") { y.toggle() }
                .accessibilityIdentifier("flip.wrongValue")
            Text("T12b custom == ignores count").font(.caption2.monospaced())
            Circle().fill(.green).frame(width: 30, height: 30)
                .scaleEffect(1 + CGFloat(badge.count) * 0.3)
                .animation(.bouncy, value: badge)
                .accessibilityLabel("count-\(badge.count)-tick-\(renderTick)")
            Button("count += 1") { badge.count += 1; renderTick += 1 }
                .accessibilityIdentifier("flip.customEq")
            Text("T12c first appearance").font(.caption2.monospaced())
            if appeared {
                Circle().fill(.blue).frame(width: 30, height: 30)
                    .offset(x: 40)
                    .animation(.bouncy, value: appeared)
            }
            Button("show") { appeared = true }
                .accessibilityIdentifier("flip.firstAppear")
        }
    }
}

extension View {
    func projectionOffset(x: CGFloat = 0, y: CGFloat = 0) -> some View {
        modifier(ProjectionOffsetEffect(translation: .init(x: x, y: y)))
    }
}

private struct ProjectionOffsetEffect: GeometryEffect {
    var translation: CGPoint
    var animatableData: CGPoint.AnimatableData {
        get { translation.animatableData }
        set { translation = .init(x: newValue.first, y: newValue.second) }
    }
    func effectValue(size: CGSize) -> ProjectionTransform {
        .init(CGAffineTransform(translationX: translation.x, y: translation.y))
    }
}

// MARK: - Recording surfaces (one cell per launch)

enum MatrixCellID: String, CaseIterable {
    case t0 = "T0"
    case t1 = "T1"
    case t2 = "T2"
    case t3 = "T3"
    case t4 = "T4"
    case t5 = "T5"
    case t6 = "T6"
    case t7a = "T7a"
    case t7b = "T7b"
    case t7c = "T7c"
    case t7d = "T7d"
    case t8a = "T8a"
    case t8b = "T8b"
    case t9a = "T9a"
    case t9b = "T9b"
    case t10 = "T10"
    case t11 = "T11"
    case t11b = "T11b"
    case t11c = "T11c"
    case t12a = "T12a"
    case t12b = "T12b"
    case t12c = "T12c"
    case sdk5Default = "SDK5"
    case sdk6UIKit = "SDK6"
    case sdk9Binding = "SDK9"

    static func fromLaunch() -> MatrixCellID? {
        let args = ProcessInfo.processInfo.arguments
        func resolve(_ token: String) -> MatrixCellID? {
            MatrixCellID(rawValue: token) ?? MatrixCellID(rawValue: token.uppercased())
        }
        if let i = args.firstIndex(of: "-MatrixCell"), i + 1 < args.count {
            return resolve(args[i + 1])
        }
        if let i = args.firstIndex(of: "-AutoDemo"), i + 1 < args.count {
            let raw = args[i + 1]
            if raw.hasPrefix("matrix_") {
                return resolve(String(raw.dropFirst(7)))
            }
        }
        return nil
    }

    var recordingBasename: String { rawValue.lowercased() }
}

/// 1×1 px alternating 0/0/0 and 1/1/1 so VFR sim recorders keep emitting frames during holds.
private struct MatrixVFRHairline: View {
    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: false)) { timeline in
            let tick = Int(timeline.date.timeIntervalSinceReferenceDate * 60.0) % 2 == 0
            Rectangle()
                .fill(
                    tick
                        ? Color(red: 0, green: 0, blue: 0)
                        : Color(red: 1.0 / 255.0, green: 1.0 / 255.0, blue: 1.0 / 255.0)
                )
                .frame(width: 1, height: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct MatrixRecordingView: View {
    let cell: MatrixCellID

    var body: some View {
        ZStack(alignment: .topTrailing) {
            ScrollView {
                VStack {
                    cellView
                        .frame(maxWidth: .infinity, minHeight: 220)
                        .padding(.horizontal, 32)
                        .padding(.vertical, 16)
                }
            }
            if MatrixLaunch.autoFlip {
                MatrixVFRHairline().padding(4)
            }
        }
    }

    @ViewBuilder
    private var cellView: some View {
        switch cell {
        case .t0:
            MatrixCell(id: "T0") { on in
                matrixDot().offset(x: on ? 80 : -80).animation(.bouncy, value: on)
            }
        case .t1:
            MatrixCell(id: "T1") { on in matrixDot().animation(.bouncy) { $0.opacity(on ? 1 : 0.2) } }
        case .t2:
            MatrixCell(id: "T2") { on in matrixDot().animation(.bouncy) { $0.scaleEffect(on ? 1.6 : 1) } }
        case .t3:
            MatrixCell(id: "T3") { on in matrixDot().animation(.smooth) { $0.shadow(radius: on ? 12 : 2) } }
        case .t4:
            MatrixCell(id: "T4") { on in matrixDot().animation(.bouncy) { $0.offset(x: on ? 80 : -80) } }
        case .t5:
            MatrixCell(id: "T5", flip: .explicitLinear2s) { on in
                matrixDot().animation(.bouncy) { $0.offset(x: on ? 80 : -80) }
            }
        case .t6:
            MatrixCell(id: "T6") { on in matrixDot().animation(.bouncy) { $0.projectionOffset(x: on ? 80 : -80) } }
        case .t7a:
            MatrixCell(id: "T7a") { on in
                matrixRotatableSquare().animation(.bouncy) { $0.rotationEffect(.degrees(on ? 180 : 0)) }
            }
        case .t7b:
            MatrixCell(id: "T7b") { on in
                matrixDot().animation(.bouncy) { $0.transformEffect(CGAffineTransform(translationX: on ? 80 : -80, y: 0)) }
            }
        case .t7c:
            MatrixCell(id: "T7c") { on in
                matrixDot().animation(.bouncy) { $0.padding(.leading, on ? 80 : 0) }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .t7d:
            MatrixCell(id: "T7d") { on in
                Capsule().fill(.orange).frame(height: 44).animation(.bouncy) {
                    $0.frame(width: on ? 88 : 44)
                }
            }
        case .t8a:
            MatrixCell(id: "T8a") { on in Text("Hello").animation(.bouncy) { $0.offset(x: on ? 80 : -80) } }
        case .t8b:
            MatrixCell(id: "T8b") { on in
                Rectangle().fill(.orange).frame(width: 44, height: 44)
                    .animation(.bouncy) { $0.offset(x: on ? 80 : -80) }
            }
        case .t9a:
            MatrixCell(id: "T9a") { on in
                matrixDot().transaction { $0.animation = .bouncy } body: { $0.offset(x: on ? 80 : -80) }
            }
        case .t9b:
            MatrixCell(id: "T9b") { on in
                matrixDot().offset(x: on ? 80 : -80).transaction(value: on) { $0.animation = .bouncy }
            }
        case .t10:
            MatrixCell(id: "T10", flip: .explicitLinear2s) { on in
                HStack(spacing: 24) {
                    matrixDot().offset(x: on ? 40 : -40).animation(.bouncy, value: on)
                    Text("ON").opacity(on ? 1 : 0.2)
                }
            }
        case .t11, .t11b, .t11c:
            LeakMatrixRecordingCell(which: cell)
        case .t12a, .t12b, .t12c:
            ValueMatrixRecordingCell(which: cell)
        case .sdk5Default:
            SdkDefaultAnimationCell()
        case .sdk6UIKit:
            SdkUIKitSnapAnimateCell()
        case .sdk9Binding:
            BindingGotchaRecording()
        }
    }
}

private struct LeakMatrixRecordingCell: View {
    let which: MatrixCellID
    @State private var isOn = false
    @State private var big = false

    var body: some View {
        VStack(spacing: 16) {
            Text(which.rawValue).font(.caption.monospaced())
            ZStack {
                Color.clear.frame(maxWidth: .infinity, minHeight: 148)
                switch which {
                case .t11:
                    LeakDotPatterns.t11(isOn: isOn, big: big, size: 44)
                case .t11b:
                    LeakDotPatterns.t11b(isOn: isOn, big: big, size: 44)
                case .t11c:
                    LeakDotPatterns.t11c(isOn: isOn, big: big, size: 44)
                default:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity)
            Button("flip both") { isOn.toggle(); big.toggle() }
                .accessibilityIdentifier("flip.\(which.rawValue)")
        }
        .frame(maxWidth: .infinity)
        .matrixAutoFlip {
            isOn.toggle()
            big.toggle()
        }
    }
}

private struct ValueMatrixRecordingCell: View {
    let which: MatrixCellID
    @State private var x = false
    @State private var y = false
    @State private var badge = ValueGotchaCells.Badge(title: "A", count: 0)
    @State private var renderTick = 0
    @State private var showAfterDelay = false

    var body: some View {
        VStack(spacing: 16) {
            Text(which.rawValue).font(.caption.monospaced())
            ZStack {
                Color.clear.frame(maxWidth: .infinity, minHeight: 148)
                switch which {
                case .t12a:
                    Circle().fill(.orange).frame(width: 44, height: 44)
                        .opacity(y ? 1 : 0.2).animation(.bouncy, value: x)
                case .t12b:
                    Circle().fill(.green).frame(width: 44, height: 44)
                        .scaleEffect(1 + CGFloat(badge.count) * 0.3)
                        .animation(.bouncy, value: badge)
                        .accessibilityLabel("tick-\(renderTick)")
                case .t12c:
                    if showAfterDelay {
                        Circle().fill(.blue).frame(width: 44, height: 44)
                            .offset(x: 48)
                            .animation(.bouncy, value: showAfterDelay)
                    }
                default:
                    EmptyView()
                }
            }
            .frame(maxWidth: .infinity)
            switch which {
            case .t12a:
                Button("flip y") { y.toggle() }.accessibilityIdentifier("flip.T12a")
            case .t12b:
                Button("count") {
                    badge.count += 1
                    renderTick += 1
                }
                .accessibilityIdentifier("flip.T12b")
            case .t12c:
                EmptyView()
            default:
                EmptyView()
            }
        }
        .frame(maxWidth: .infinity)
        .onAppear {
            guard which == .t12c else { return }
            let delay = MatrixLaunch.appearDelaySeconds
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                showAfterDelay = true
            }
        }
        .matrixAutoFlip {
            switch which {
            case .t12a: y.toggle()
            case .t12b:
                badge.count += 1
                renderTick += 1
            case .t12c:
                break
            default: break
            }
        }
    }
}

private struct BindingGotchaRecording: View {
    @State private var show = false
    @State private var useDirectSet = false
    var body: some View {
        VStack(spacing: 12) {
            Text("SDK9 Binding.animation").font(.caption.monospaced())
            Toggle("Show", isOn: $show.animation(.smooth))
            Button("Set directly") { show = true }
                .accessibilityIdentifier("binding.setDirectly")
            if show { Text("Hello").transition(.opacity) }
        }
        .matrixAutoFlip {
            if useDirectSet {
                if show {
                    show = false
                } else {
                    show = true
                }
            } else {
                withAnimation(.smooth) { show.toggle() }
            }
            useDirectSet.toggle()
        }
    }
}

/// SDK5: left = default `withAnimation` (system spring ~0.5s, bounce 0); right = explicit damped spring for comparison.
struct SdkDefaultAnimationCell: View {
    @State private var onDefault = false
    @State private var onExplicit = false
    var body: some View {
        HStack(spacing: 32) {
            VStack {
                Text("withAnimation { }").font(.caption2.monospaced())
                matrixDot().offset(x: onDefault ? 60 : -60)
            }
            VStack {
                Text("explicit .spring(0.55,1)").font(.caption2.monospaced())
                matrixDot().offset(x: onExplicit ? 60 : -60)
            }
        }
        .matrixAutoFlip {
            let nextDefault = !onDefault
            let nextExplicit = !onExplicit
            withAnimation { onDefault = nextDefault }
            withAnimation(.spring(response: 0.55, dampingFraction: 1)) { onExplicit = nextExplicit }
        }
    }
}

struct SdkUIKitSnapAnimateCell: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> SdkUIKitMatrixViewController { SdkUIKitMatrixViewController() }
    func updateUIViewController(_ uiViewController: SdkUIKitMatrixViewController, context: Context) {}
}

/// SDK-6: property change outside `UIView.animate` snaps; inside block springs move + scale.
final class SdkUIKitMatrixViewController: UIViewController {
    let dot = UIView()
    var moved = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        dot.backgroundColor = .systemBlue
        dot.bounds = CGRect(x: 0, y: 0, width: 60, height: 60)
        dot.frame = dot.bounds
        dot.layer.cornerRadius = 30
        dot.layer.anchorPoint = CGPoint(x: 0.5, y: 0.5)
        view.addSubview(dot)
        layoutDot(moved: false)

        let label = UILabel()
        label.text = "snap (no block) vs animate block"
        label.font = .preferredFont(forTextStyle: .caption1)
        label.numberOfLines = 0
        label.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(label)
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            label.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            label.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
        ])

        guard MatrixLaunch.autoFlip else { return }
        let flipInterval: TimeInterval = 2.5
        let flipCount = 6
        let schedule: () -> Void = { [weak self] in
            guard let self else { return }
            for index in 0..<flipCount {
                let delay = MatrixLaunch.holdSeconds + flipInterval * Double(index)
                DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                    self.moved.toggle()
                    let snap = index % 2 == 0
                    if snap {
                        self.layoutDot(moved: self.moved)
                    } else {
                        UIView.animate(springDuration: 0.5, bounce: 0.3) {
                            self.layoutDot(moved: self.moved)
                        }
                    }
                }
            }
        }
        if MatrixLaunch.waitForRecord {
            MatrixLaunch.whenGoFileExists(path: MatrixLaunch.recordGoPath, perform: schedule)
        } else {
            schedule()
        }
    }

    private func layoutDot(moved: Bool) {
        dot.center = CGPoint(x: 80, y: 200)
        dot.transform = moved
            ? CGAffineTransform(translationX: 120, y: 0).scaledBy(x: 1.6, y: 1.6)
            : .identity
    }
}