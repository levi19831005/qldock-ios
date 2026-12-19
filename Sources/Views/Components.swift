import SwiftUI

struct StatusBadge: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .foregroundColor(color)
            .clipShape(Capsule())
    }
}

struct ErrorBanner: View {
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundColor(QLTheme.warning)
            Text(text)
                .font(.footnote)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
    }
}

struct InfoRow: View {
    let title: String
    let value: String

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(title)
                .foregroundColor(.secondary)
                .frame(width: 84, alignment: .leading)
            Text(value.isEmpty ? "—" : value)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .font(.subheadline)
    }
}

struct LoadingRow: View {
    var body: some View {
        HStack {
            Spacer()
            ProgressView()
            Spacer()
        }
        .padding(.vertical, 12)
    }
}

struct EmptyHint: View {
    let icon: String
    let text: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.largeTitle)
                .foregroundColor(QLTheme.desc)
            Text(text)
                .font(.footnote)
                .foregroundColor(QLTheme.desc)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 20)
    }
}

/// 搜索框（圆角白底 + 放大镜图标，仿旧客户端搜索控件）
struct QLSearchBar: View {
    @Binding var text: String
    var placeholder: String = "搜索"

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13))
                .foregroundColor(QLTheme.desc)
            TextField(placeholder, text: $text)
                .font(.subheadline)
                .foregroundColor(QLTheme.title)
                .autocapitalization(.none)
                .disableAutocorrection(true)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundColor(QLTheme.desc)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(QLTheme.cardBackground)
        .cornerRadius(18)
    }
}

/// 列表分隔线
struct QLDivider: View {
    var inset: CGFloat = 15

    var body: some View {
        Rectangle()
            .fill(QLTheme.separator)
            .frame(height: 0.5)
            .padding(.leading, inset)
    }
}

/// 底部导航栏（仿 Flutter BottomNavigationBar2：毛玻璃 + 图标 + 文字）
struct QLTabBar: View {
    @Binding var selection: Int
    let items: [QLTabItem]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                let active = selection == index
                Button {
                    if selection != index { selection = index }
                } label: {
                    VStack(spacing: 3) {
                        QLTabIcon(item: item, active: active)
                        Text(item.title)
                            .font(.system(size: 11))
                            .foregroundColor(active ? QLTheme.primary : QLTheme.tabInactive)
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 6)
        .padding(.bottom, 2)
        .background(
            ZStack {
                Color(hex: 0xF9F9F9).opacity(0.92)
                Rectangle()
                    .fill(QLTheme.separator)
                    .frame(height: 0.5)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
            .ignoresSafeArea(edges: .bottom)
        )
    }
}

struct QLTabItem {
    let title: String
    /// 选中态 PNG 资源名
    let activeIcon: String?
    /// 未选中态 PNG 资源名
    let inactiveIcon: String?
    /// 回退的 SF Symbol
    let symbol: String
}

struct QLTabIcon: View {
    let item: QLTabItem
    let active: Bool

    var body: some View {
        if let name = active ? item.activeIcon : item.inactiveIcon, let image = QLImage.load(name) {
            Image(uiImage: image)
                .resizable()
                .frame(width: 22, height: 22)
                .scaledToFit()
        } else {
            Image(systemName: item.symbol)
                .font(.system(size: 19, weight: .medium))
                .foregroundColor(active ? QLTheme.primary : QLTheme.tabInactive)
        }
    }
}

/// 设置卡片里的条目行
struct QLMenuRow: View {
    let icon: String
    let title: String
    var subtitle: String? = nil
    var showChevron: Bool = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundColor(QLTheme.primary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: 15))
                        .foregroundColor(QLTheme.title)
                    if let subtitle = subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.caption)
                            .foregroundColor(QLTheme.desc)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                if showChevron {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundColor(QLTheme.hint)
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// 统计小格（仪表盘卡片内）
struct QLStatCell: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.system(size: 17, weight: .semibold))
                .foregroundColor(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title)
                .font(.caption2)
                .foregroundColor(QLTheme.desc)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }
}

/// 卡片区块标题
struct QLCardTitle: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 15, weight: .semibold))
            .foregroundColor(QLTheme.title)
    }
}
