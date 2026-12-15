import SwiftUI

/// Shared visual language for premium simulator reels.
public enum ShowcaseTheme {
    public static let background = Color(red: 0.043, green: 0.043, blue: 0.059) // #0B0B0F
    public static let accent = Color(red: 0.35, green: 0.78, blue: 1.0)
    public static let accentSecondary = Color(red: 1.0, green: 0.36, blue: 0.48)
    public static let cardFill = Color(red: 0.12, green: 0.12, blue: 0.16)
    public static let cardStroke = Color.white.opacity(0.08)
    public static let labelPrimary = Color.white.opacity(0.92)
    public static let labelSecondary = Color.white.opacity(0.55)

    public static let spring = Animation.spring(duration: 0.5, bounce: 0.3)

    public static func rounded(_ size: CGFloat, weight: Font.Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }

    public static func mono(_ size: CGFloat, weight: Font.Weight = .medium) -> Font {
        .system(size: size, weight: weight, design: .monospaced)
    }

    public static var sceneBackground: some View {
        LinearGradient(
            colors: [
                background,
                Color(red: 0.07, green: 0.07, blue: 0.11),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
    }

    public static func cardChrome<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(20)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(cardFill)
                    .shadow(color: .black.opacity(0.45), radius: 24, y: 12)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(cardStroke, lineWidth: 1)
            )
    }
}