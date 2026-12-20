import SwiftUI
import UIKit
import Combine

/// 主题模式：白色主题（默认）/ 黑色主题 / 跟随系统
enum QLThemeMode: Int, CaseIterable {
    case white = 0
    case dark = 1
    case system = 2

    var title: String {
        switch self {
        case .white: return "白色主题"
        case .dark: return "黑色主题"
        case .system: return "跟随系统"
        }
    }

    var icon: String {
        switch self {
        case .white: return "sun.max.fill"
        case .dark: return "moon.fill"
        case .system: return "circle.lefthalf.filled"
        }
    }
}

/// 全局外观设置：主题模式、自定义主色、字体大小
final class ThemeStore: ObservableObject {
    static let shared = ThemeStore()

    @Published var mode: QLThemeMode {
        didSet { persist(); refresh(rebuild: true) }
    }
    /// 主色（自定义颜色主题），默认青龙绿 #20B54F
    @Published var accentHex: UInt32 {
        didSet { persist(); refresh(rebuild: true) }
    }
    /// 字体缩放 0.6 ~ 1.4
    @Published var textScale: CGFloat {
        didSet { persist(); refresh(rebuild: false) }
    }
    /// 主题/主色变化时递增，驱动根视图重建
    @Published private(set) var themeRevision: Int = 0
    /// 字号变化时递增
    @Published private(set) var textRevision: Int = 0

    private let defaults = UserDefaults.standard
    private let kMode = "ql.theme.mode"
    private let kAccent = "ql.theme.accent"
    private let kTextScale = "ql.theme.textScale"

    static let defaultAccent: UInt32 = 0x20B54F

    private init() {
        let raw = defaults.object(forKey: kMode) as? Int ?? QLThemeMode.white.rawValue
        mode = QLThemeMode(rawValue: raw) ?? .white
        if let hex = defaults.object(forKey: kAccent) as? NSNumber {
            accentHex = UInt32(truncatingIfNeeded: hex.intValue)
        } else {
            accentHex = ThemeStore.defaultAccent
        }
        if let s = defaults.object(forKey: kTextScale) as? NSNumber {
            textScale = max(0.6, min(1.4, CGFloat(truncating: s)))
        } else {
            textScale = 1.0
        }
    }

    private func persist() {
        defaults.set(mode.rawValue, forKey: kMode)
        defaults.set(Int(accentHex), forKey: kAccent)
        defaults.set(Double(textScale), forKey: kTextScale)
    }

    /// 应用窗口外观 + 导航栏外观，并触发界面重建
    func refresh(rebuild: Bool) {
        applyWindowStyle()
        QLAppearance.apply()
        DispatchQueue.main.async { [weak self] in
            guard let self = self else { return }
            if rebuild {
                self.themeRevision &+= 1
            } else {
                self.textRevision &+= 1
            }
        }
    }

    func applyWindowStyle() {
        let style: UIUserInterfaceStyle
        switch mode {
        case .white: style = .light
        case .dark: style = .dark
        case .system: style = .unspecified
        }
        for scene in UIApplication.shared.connectedScenes {
            guard let ws = scene as? UIWindowScene else { continue }
            for w in ws.windows {
                w.overrideUserInterfaceStyle = style
            }
        }
    }

    /// 当前是否暗色（用于 SwiftUI 层少量需要判断的地方）
    var isDark: Bool {
        switch mode {
        case .dark: return true
        case .white: return false
        case .system:
            return UITraitCollection.current.userInterfaceStyle == .dark
        }
    }

    /// 清空本地数据时恢复默认外观
    func resetToDefaults() {
        mode = .white
        accentHex = ThemeStore.defaultAccent
        textScale = 1.0
    }

    /// 字体大小 → SwiftUI sizeCategory（让语义字体一起缩放）
    var sizeCategory: ContentSizeCategory {
        switch textScale {
        case ..<0.7: return .extraSmall
        case ..<0.85: return .small
        case ..<0.95: return .medium
        case ..<1.08: return .large
        case ..<1.2: return .extraLarge
        case ..<1.32: return .extraExtraLarge
        default: return .extraExtraExtraLarge
        }
    }
}

extension UIColor {
    func blend(with other: UIColor, _ t: CGFloat) -> UIColor {
        var r1: CGFloat = 0, g1: CGFloat = 0, b1: CGFloat = 0, a1: CGFloat = 0
        var r2: CGFloat = 0, g2: CGFloat = 0, b2: CGFloat = 0, a2: CGFloat = 0
        getRed(&r1, green: &g1, blue: &b1, alpha: &a1)
        other.getRed(&r2, green: &g2, blue: &b2, alpha: &a2)
        let k = max(0, min(1, t))
        return UIColor(red: r1 + (r2 - r1) * k,
                       green: g1 + (g2 - g1) * k,
                       blue: b1 + (b2 - b1) * k,
                       alpha: a1)
    }

    func lighter(_ t: CGFloat) -> UIColor { blend(with: .white, t) }
    func darker(_ t: CGFloat) -> UIColor { blend(with: .black, t) }
}

/// 全局导航栏外观：浅色/白色主题为绿色渐变，黑色主题为深色平铺
enum QLAppearance {
    static func apply() {
        let appearance = UINavigationBarAppearance()
        appearance.configureWithOpaqueBackground()
        appearance.shadowColor = .clear

        let dark = ThemeStore.shared.mode == .dark
        let titleColor: UIColor = dark ? .white : .white
        if dark {
            appearance.backgroundImage = nil
            appearance.backgroundColor = UIColor(hex: 0x111111)
        } else {
            appearance.backgroundImage = QLTheme.navBarGradientImage()
            appearance.backgroundColor = QLTheme.appBarBottom
        }
        appearance.titleTextAttributes = [
            .foregroundColor: titleColor,
            .font: UIFont.systemFont(ofSize: 16, weight: .semibold)
        ]
        appearance.largeTitleTextAttributes = [
            .foregroundColor: titleColor,
            .font: UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        appearance.backButtonAppearance = UIBarButtonItemAppearance(style: .plain)
        appearance.backButtonAppearance.normal.titleTextAttributes = [.foregroundColor: titleColor]

        let proxy = UINavigationBar.appearance()
        proxy.standardAppearance = appearance
        proxy.scrollEdgeAppearance = appearance
        proxy.compactAppearance = appearance
        proxy.tintColor = dark ? .white : .white
    }
}
