import SwiftUI
struct AnimationValueProbe: View {
    @State private var isOn = false
    var body: some View {
        Circle()
            .offset(x: isOn ? 20 : 0)
            .animation(.default, value: isOn)
    }
}
