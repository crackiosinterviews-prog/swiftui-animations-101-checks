import UIKit
import SwiftUI

@UIApplicationMain
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        struct Probe: View {
            @State var isOn = false
            var body: some View {
                Circle().animation(.default, value: isOn)
            }
        }
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.rootViewController = UIHostingController(rootView: Probe())
        window.makeKeyAndVisible()
        self.window = window
        return true
    }
}
