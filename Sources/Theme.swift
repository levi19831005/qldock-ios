import Foundation
import SwiftUI
import UIKit

/// 青龙助手配色（对齐旧版青龙客户端 3.0.0 / 上游 ayoulx/qinglong-app）
enum QLTheme {
    // 主题色
    static let primary = Color(hex: 0x20B54F)
    static let primaryDark = Color(hex: 0x099657)

    // AppBar 渐变
    static let appBarTop = UIColor(hex: 0x5DD16F)
    static let appBarBottom = UIColor(hex: 0x099657)
    static var appBarGradient: LinearGradient {
        LinearGradient(colors: [Color(hex: 0x5DD16F), Color(hex: 0x099657)], startPoint: .top, endPoint: .bottom)
    }

    // 底栏图标
    static let tabInactive = Color(hex: 0xBABABA)
    static let tabActive = Color(hex: 0x33B363)

    // 背景 / 卡片
    static let pageBackground = Color(hex: 0xF5F5F5)
    static let cardBackground = Color.white
    static let separator = Color(hex: 0xE0E0E0)
    static let separatorDark = Color(hex: 0x333333)

    // 文字
    static let title = Color(hex: 0x1A1A1A)
    static let desc = Color(hex: 0xB3B3B3)
    static let hint = Color(hex: 0xBBBBBB)

    // 状态色
    static let danger = Color(hex: 0xEA4D3E)
    static let warning = Color(hex: 0xF19A39)
    static let success = Color(hex: 0x5D5E70)
    static let purple = Color(hex: 0xA356D6)

    /// 导航栏渐变图（Flutter 端 AppBar 用的是同款 #5DD16F → #099657 渐变）
    static func navBarGradientImage() -> UIImage {
        let size = CGSize(width: 4, height: 88)
        let base = UIGraphicsImageRenderer(size: size).image { ctx in
            let cg = ctx.cgContext
            cg.drawLinearGradient(
                CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                           colors: [appBarTop.cgColor, appBarBottom.cgColor] as CFArray,
                           locations: [0, 1])!,
                start: .zero,
                end: CGPoint(x: 0, y: size.height),
                options: []
            )
        }
        return base.resizableImage(withCapInsets: UIEdgeInsets(top: 0, left: 0, bottom: 0, right: 0),
                                    resizingMode: .stretch)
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

    @ViewBuilder
    var body: some View {
        if let image = QLImage.load(name) {
            Image(uiImage: image)
                .resizable()
                .frame(width: size, height: size)
                .scaledToFit()
        } else {
            Image(systemName: fallback)
                .font(.system(size: size * 0.85, weight: .medium))
                .foregroundColor(QLTheme.tabInactive)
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
            .font(.system(size: 13, weight: .semibold))
            .foregroundColor(QLTheme.primary)
            .padding(.leading, 16)
            .padding(.top, 14)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
