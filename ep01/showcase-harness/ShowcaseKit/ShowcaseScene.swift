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
            .frame(width: 0, height: 0)
            .onAppear {
                guard !armed else { return }
                armed = true
                DispatchQueue.main.asyncAfter(deadline: .now() + hold) {
                    pulse(0)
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

public struct ShowcaseSceneShell<Content: View>: View {
    let codeLabel: String
    let subtitle: String
    @ViewBuilder var content: Content

    public init(codeLabel: String, subtitle: String, @ViewBuilder content: () -> Content) {
        self.codeLabel = codeLabel
        self.subtitle = subtitle
        self.content = content()
    }

    public var body: some View {
        ZStack {
            ShowcaseTheme.sceneBackground
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(codeLabel)
                        .font(ShowcaseTheme.mono(15))
                        .foregroundStyle(ShowcaseTheme.accent)
                    Text(subtitle)
                        .font(ShowcaseTheme.rounded(15))
                        .foregroundStyle(ShowcaseTheme.labelSecondary)
                }
                .padding(.horizontal, 4)
                content
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 28)
            .padding(.bottom, 36)
        }
    }
}