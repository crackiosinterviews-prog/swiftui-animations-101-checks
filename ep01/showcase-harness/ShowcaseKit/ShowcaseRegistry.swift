import SwiftUI

/// Register scenes here (or via future episode modules) for `-Showcase <sceneID>` routing.
public enum ShowcaseRegistry {
    public typealias Builder = () -> AnyView

    private static var builders: [String: Builder] = [:]

    public static func register<S: ShowcaseScene>(_ sceneType: S.Type) {
        builders[sceneType.sceneID] = { AnyView(sceneType.init()) }
    }

    public static func view(for sceneID: String) -> AnyView? {
        builders[sceneID]?()
    }

    public static var registeredIDs: [String] {
        builders.keys.sorted()
    }
}