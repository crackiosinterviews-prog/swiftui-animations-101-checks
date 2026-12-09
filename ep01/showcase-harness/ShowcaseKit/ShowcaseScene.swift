import SwiftUI

/// A recordable reel scene. Add one per episode folder and register in `ShowcaseRegistry`.
public protocol ShowcaseScene: View {
    static var sceneID: String { get }
    static var title: String { get }
    init()
}

/// Drives `repetitions` with pre/post holds — timing from launch args.
public struct ShowcaseDirector: View {
    let repetitions: Int
    let cycle: TimeInterval
    let hold: TimeInterval
    let onPulse: () -> Void

    @State private var armed = false

    public init(
        repetitions: Int = ShowcaseLaunch.repetitions,
        cycle: TimeInterval = ShowcaseLaunch.cycleSeconds,
        hold: TimeInterval = ShowcaseLaunch.holdSeconds,
        onPulse: @escaping () -> Void
    ) {
        self.repetitions = repetitions
        self.cycle = cycle
        self.hold = hold
        self.onPulse = onPulse
    }

    public var body: some View {
        Color.clear
            .frame(maxWidth: .infinity, minHeight: 1)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear {
                guard ShowcaseLaunch.autoFlip else { return }
                guard !armed else { return }
                armed = true
                let start = {
                    DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
                        pulse(0)
                    }
                }
                if ShowcaseRecordingGate.waitForSignal {
                    ShowcaseRecordingGate.whenGoFileExists(path: ShowcaseRecordingGate.goFilePath, perform: start)
                } else {
                    start()
                }
            }
    }

    private func pulse(_ index: Int) {
        guard index < repetitions else { return }
        onPulse()
        DispatchQueue.main.asyncAfter(deadline: .now() + cycle) {
            pulse(index + 1)
        }
    }
}

public enum ShowcaseStageLayout {
    case standard
    case centeredHero(scale: CGFloat = 1.28)
}

public struct ShowcaseSceneShell<Content: View>: View {
    let codeLabel: String
    let codeLabelSize: CGFloat
    let subtitle: String
    let stageLayout: ShowcaseStageLayout
    @ViewBuilder var content: Content

    public init(
        codeLabel: String,
        codeLabelSize: CGFloat = 15,
        subtitle: String,
        stageLayout: ShowcaseStageLayout = .standard,
        @ViewBuilder content: () -> Content
    ) {
        self.codeLabel = codeLabel
        self.codeLabelSize = codeLabelSize
        self.subtitle = subtitle
        self.stageLayout = stageLayout
        self.content = content()
    }

    public var body: some View {
        ZStack(alignment: .topTrailing) {
            ShowcaseTheme.sceneBackground
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(codeLabel)
                        .font(ShowcaseTheme.mono(codeLabelSize))
                        .foregroundStyle(ShowcaseTheme.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(subtitle)
                        .font(ShowcaseTheme.rounded(15))
                        .foregroundStyle(ShowcaseTheme.labelSecondary)
                }
                .padding(.horizontal, 4)
                stageContent
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 36)
            if ShowcaseLaunch.isActive {
                ShowcaseRecordingHairline()
                    .padding(4)
            }
        }
    }

    @ViewBuilder
    private var stageContent: some View {
        switch stageLayout {
        case .standard:
            content
            Spacer(minLength: 0)
        case .centeredHero(let scale):
            Spacer(minLength: 0)
            content
                .scaleEffect(scale)
                .frame(maxWidth: .infinity)
            Spacer(minLength: 0)
        }
    }
}

/// Subtle motion so VFR simulator recorders keep emitting frames during lead-in holds.
public struct ShowcaseRecordingHairline: View {
    public init() {}

    public var body: some View {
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