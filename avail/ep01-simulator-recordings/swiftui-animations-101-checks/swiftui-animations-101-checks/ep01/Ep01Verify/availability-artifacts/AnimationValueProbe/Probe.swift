import SwiftUI
@available(iOS 13.0, *)
public struct AnimationValueProbe: View {
    @State private var flag = false
    public init() {}
    public var body: some View {
        Circle().animation(.default, value: flag)
    }
}
