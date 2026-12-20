import UIKit
import SwiftUI

@objc(AppDelegate)
final class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        let store = ThemeStore.shared
        store.applyWindowStyle()
        QLAppearance.apply()

        let state = AppState()
        let window = UIWindow(frame: UIScreen.main.bounds)
        window.backgroundColor = UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(hex: 0x000000) : UIColor(hex: 0xF5F5F5)
        }
        window.rootViewController = UIHostingController(rootView: RootView().environmentObject(state))
        window.makeKeyAndVisible()
        window.overrideUserInterfaceStyle = style(for: store.mode)
        self.window = window
        return true
    }

    func applicationDidBecomeActive(_ application: UIApplication) {
        // 跟随系统时，系统外观变化后重新刷新导航栏外观
        if ThemeStore.shared.mode == .system {
            ThemeStore.shared.applyWindowStyle()
            QLAppearance.apply()
        }
    }

    private func style(for mode: QLThemeMode) -> UIUserInterfaceStyle {
        switch mode {
        case .white: return .light
        case .dark: return .dark
        case .system: return .unspecified
        }
    }
}
