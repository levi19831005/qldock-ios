import Foundation
import SwiftUI
import UIKit

/// 青龙助手配色（对齐旧版青龙客户端 3.0.0 / 上游 ayoulx/qinglong-app）
/// 主色跟随「自定义颜色主题」，其余颜色为动态色（浅色/暗色自动切换）
enum QLTheme {
    // MARK: 主题色（可自定义）
    static var accent: Color { Color(hex: ThemeStore.shared.accentHex) }
    static var accentUI: UIColor { UIColor(hex: ThemeStore.shared.accentHex) }
    static var primary: Color { accent }
    static var primaryDark: Color { Color(uiColor: accentUI.darker(0.28)) }

    // AppBar 渐变（由主色推导，默认主色时接近 #5DD16F → #099657）
    static var appBarTop: UIColor { accentUI.lighter(0.28) }
    static var appBarBottom: UIColor { accentUI.darker(0.20) }
    static var appBarGradient: LinearGradient {
        LinearGradient(colors: [Color(uiColor: appBarTop), Color(uiColor: appBarBottom)],
                       startPoint: .top, endPoint: .bottom)
    }

    // MARK: 底栏
    static let tabInactive = Color.dyn(0xBABABA, 0x6B6B6B)
    static var tabActive: Color { accent }

    // MARK: 通用页面 / 卡片
    static let pageBackground = Color.dyn(0xF5F5F5, 0x000000)
    static let cardBackground = Color.dyn(0xFFFFFF, 0x1C1C1E)
    static let separator = Color.dyn(0xE5E5E5, 0x333333)
    static let separatorDark = Color(hex: 0x333333)

    // MARK: 文字
    static let title = Color.dyn(0x1A1A1A, 0xFFFFFF)
    static let desc = Color.dyn(0xB3B3B3, 0x9A9A9A)
    static let hint = Color.dyn(0xBBBBBB, 0x6E6E6E)

    // MARK: 复刻旧客户端「白色主题」列表页
    /// 列表页底色（白色主题为纯白）
    static let listBackground = Color.dyn(0xFFFFFF, 0x000000)
    /// 顶部栏 + 搜索区底色（白色主题 #F1F1F1）
    static let listHeader = Color.dyn(0xF1F1F1, 0x111111)
    /// 顶部栏标题（白色主题 #333333）
    static let listHeaderTitle = Color.dyn(0x333333, 0xFFFFFF)
    /// 分段控件轨道
    static let segmentTrack = Color.dyn(0xF0F0F0, 0x2C2C2E)
    /// 分段控件选中滑块
    static let segmentThumb = Color.dyn(0xFFFFFF, 0x48484A)
    /// 置顶任务行底色（旧客户端 pinColor = #F1F1F1）
    static let pinnedRow = Color.dyn(0xF1F1F1, 0x202020)
    /// 列表分割线
    static let rowDivider = Color.dyn(0xE0E0E0, 0x2C2C2E)
    /// 状态标签：已禁用
    static let badgeRed = Color(hex: 0xFB5858)

    // MARK: 状态色
    static let danger = Color(hex: 0xEA4D3E)
    static let warning = Color(hex: 0xF19A39)
    static let success = Color(hex: 0x5D5E70)
    static let purple = Color(hex: 0xA356D6)

    /// 字号缩放（字体大小设置）
    static func fs(_ base: CGFloat) -> CGFloat { base * ThemeStore.shared.textScale }

    /// 导航栏渐变图（浅色主题）
    static func navBarGradientImage() -> UIImage {
        let size = CGSize(width: 4, height: 88)
        let top = appBarTop
        let bottom = appBarBottom
        let base = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            cg.drawLinearGradient(
                CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                           colors: [top.cgColor, bottom.cgColor] as CFArray,
                           locations: [0, 1])!,
                start: .zero,
                end: CGPoint(x: 0, y: size.height),
                options: []
            )
        }
        return base.resizableImage(withCapInsets: .zero, resizingMode: .stretch)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: 1.0
        )
    }

    /// 动态色：浅色 / 暗色
    static func dyn(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(uiColor: UIColor { trait in
            trait.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255.0,
            green: CGFloat((hex >> 8) & 0xFF) / 255.0,
            blue: CGFloat(hex & 0xFF) / 255.0,
            alpha: 1.0
        )
    }
}

/// 资源图标加载（工程用 swiftc 直接编译，图标以松散 PNG 形式打进 .app 根目录）
enum QLImage {
    static func load(_ name: String) -> UIImage? {
        if let path = Bundle.main.path(forResource: name, ofType: "png") {
            return UIImage(contentsOfFile: path)
        }
        return UIImage(named: name)
    }
}

/// 标签栏图标：优先用 PNG 资源，缺失时回退到 SF Symbol
struct QLIcon: View {
    let name: String
    let fallback: String
    var size: CGFloat = 22
    var tint: Color? = nil

    @ViewBuilder
    var body: some View {
        if let image = QLImage.load(name) {
            Image(uiImage: image)
                .renderingMode(.template)
                .resizable()
                .frame(width: size, height: size)
                .scaledToFit()
                .foregroundColor(tint ?? QLTheme.primary)
        } else {
            Image(systemName: fallback)
                .font(.system(size: size * 0.85, weight: .medium))
                .foregroundColor(tint ?? QLTheme.primary)
        }
    }
}

/// 卡片容器：白底 + 圆角，模仿旧客户端「设置卡片」样式
struct QLCard<Content: View>: View {
    var padding: CGFloat = 0
    var radius: CGFloat = 10
    private let content: Content

    init(padding: CGFloat = 0, radius: CGFloat = 10, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.radius = radius
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .background(QLTheme.cardBackground)
            .cornerRadius(radius)
    }
}

/// 分组标题（绿色小字，模仿旧客户端分组标题）
struct QLGroupTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: QLTheme.fs(13), weight: .semibold))
            .foregroundColor(QLTheme.primary)
            .padding(.leading, 16)
            .padding(.top, 14)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
