import SwiftUI

@main
struct FormKitDemoApp: App {
    private let scene = ScreenshotScene.current

    var body: some Scene {
        WindowGroup {
            RootView(scene: scene)
                .tint(Theme.accent)
        }
    }
}

enum DemoTab: Hashable {
    case signUp
    case checkout
}

/// Two forms in tabs: the sign-up form (made for iPhone) and the checkout (two columns on iPad).
struct RootView: View {
    let scene: ScreenshotScene?
    @State private var tab: DemoTab

    init(scene: ScreenshotScene?) {
        self.scene = scene
        _tab = State(initialValue: scene?.tab ?? .signUp)
    }

    var body: some View {
        TabView(selection: $tab) {
            SignUpScreen(scene: scene?.tab == .signUp ? scene : nil)
                .tabItem { Label("Sign Up", systemImage: "person.crop.circle.badge.plus") }
                .tag(DemoTab.signUp)
            CheckoutScreen(scene: scene?.tab == .checkout ? scene : nil)
                .tabItem { Label("Checkout", systemImage: "cart") }
                .tag(DemoTab.checkout)
        }
    }
}
