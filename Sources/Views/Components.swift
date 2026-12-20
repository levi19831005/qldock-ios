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
                .font(.system(size: QLTheme.fs(13)))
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
                        .font(.system(size: QLTheme.fs(13)))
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
                            .font(.system(size: QLTheme.fs(11)))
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
                Color.dyn(0xF9F9F9, 0x1C1C1E).opacity(0.94)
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
                .renderingMode(.template)
                .resizable()
                .frame(width: 22, height: 22)
                .scaledToFit()
                .foregroundColor(active ? QLTheme.primary : QLTheme.tabInactive)
        } else {
            Image(systemName: item.symbol)
                .font(.system(size: QLTheme.fs(19), weight: .medium))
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
                    .font(.system(size: QLTheme.fs(16)))
                    .foregroundColor(QLTheme.primary)
                    .frame(width: 24)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.system(size: QLTheme.fs(15)))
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
                        .font(.system(size: QLTheme.fs(12), weight: .semibold))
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
                .font(.system(size: QLTheme.fs(17), weight: .semibold))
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
            .font(.system(size: QLTheme.fs(15), weight: .semibold))
            .foregroundColor(QLTheme.title)
    }
}

// MARK: - 复刻旧客户端「白色主题」列表页组件

/// 顶部栏按钮（文字或图标）
struct QLHeaderButton: Identifiable {
    let id = UUID()
    var text: String? = nil
    var symbol: String? = nil
    var action: () -> Void = {}
}

/// 顶部栏：左文字/图标按钮 + 居中标题 + 右侧若干按钮（#F1F1F1 平铺背景，含状态栏区域）
struct QLFlatHeader: View {
    let title: String
    var leftText: String? = nil
    var leftSymbol: String? = nil
    var onLeft: (() -> Void)? = nil
    var buttons: [QLHeaderButton] = []

    var body: some View {
        ZStack {
            Text(title)
                .font(.system(size: QLTheme.fs(16), weight: .semibold))
                .foregroundColor(QLTheme.listHeaderTitle)
                .lineLimit(1)
                .padding(.horizontal, 96)
            HStack(spacing: 0) {
                if let ls = leftSymbol {
                    Button { onLeft?() } label: {
                        Image(systemName: ls)
                            .font(.system(size: QLTheme.fs(19), weight: .semibold))
                            .foregroundColor(QLTheme.accent)
                            .frame(width: 44, height: 44)
                            .padding(.horizontal, 4)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else if let lt = leftText {
                    Button { onLeft?() } label: {
                        Text(lt)
                            .font(.system(size: QLTheme.fs(16)))
                            .foregroundColor(QLTheme.accent)
                            .frame(height: 44)
                            .padding(.horizontal, 15)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                Spacer(minLength: 0)
                ForEach(buttons) { b in
                    Button { b.action() } label: {
                        Group {
                            if let t = b.text {
                                Text(t)
                                    .font(.system(size: QLTheme.fs(16)))
                                    .foregroundColor(QLTheme.accent)
                            } else if let s = b.symbol {
                                Image(systemName: s)
                                    .font(.system(size: QLTheme.fs(21), weight: .medium))
                                    .foregroundColor(QLTheme.accent)
                            }
                        }
                        .frame(height: 44)
                        .padding(.horizontal, 12)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(height: 44)
        .frame(maxWidth: .infinity)
        .background(QLTheme.listHeader.ignoresSafeArea(edges: .top))
    }
}

/// 搜索区：55pt 高，上下 10、左右 15 边距，白色圆角 10 输入框，空态居中「搜索」
struct QLSearchCell: View {
    @Binding var text: String

    var body: some View {
        ZStack {
            TextField("", text: $text)
                .font(.system(size: QLTheme.fs(16)))
                .foregroundColor(QLTheme.title)
                .multilineTextAlignment(text.isEmpty ? .center : .leading)
                .autocapitalization(.none)
                .disableAutocorrection(true)
                .padding(.horizontal, text.isEmpty ? 0 : 28)
            if text.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: QLTheme.fs(14), weight: .medium))
                        .foregroundColor(QLTheme.desc)
                    Text("搜索")
                        .font(.system(size: QLTheme.fs(14)))
                        .foregroundColor(QLTheme.desc)
                }
                .allowsHitTesting(false)
            } else {
                HStack {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: QLTheme.fs(14), weight: .medium))
                        .foregroundColor(QLTheme.desc)
                    Spacer()
                    Button { text = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: QLTheme.fs(16)))
                            .foregroundColor(QLTheme.desc)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 8)
            }
        }
        .frame(height: 35)
        .background(QLTheme.cardBackground)
        .cornerRadius(10)
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(QLTheme.listHeader)
    }
}

/// 分段控件：轨道 #F0F0F0 圆角 8，滑块白色圆角 6，文字 14pt
struct QLSegmentedControl: View {
    let items: [String]
    @Binding var selection: Int

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width / CGFloat(max(1, items.count))
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(QLTheme.segmentTrack)
                RoundedRectangle(cornerRadius: 6)
                    .fill(QLTheme.segmentThumb)
                    .frame(width: max(0, w - 4), height: 31)
                    .offset(x: 2 + CGFloat(selection) * w)
                    .animation(.easeInOut(duration: 0.25), value: selection)
                HStack(spacing: 0) {
                    ForEach(items.indices, id: \.self) { i in
                        Text(items[i])
                            .font(.system(size: QLTheme.fs(14)))
                            .foregroundColor(QLTheme.title)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .frame(width: w, height: 35)
                            .contentShape(Rectangle())
                            .onTapGesture { selection = i }
                    }
                }
            }
        }
        .frame(height: 35)
        .padding(.horizontal, 15)
        .padding(.vertical, 10)
        .background(QLTheme.listBackground)
    }
}

/// 「运行中」标签：绿色细边框 + 小转圈 + 9pt 文字
struct QLRunningBadge: View {
    var body: some View {
        HStack(spacing: 3) {
            ProgressView()
                .progressViewStyle(CircularProgressViewStyle(tint: QLTheme.primary))
                .scaleEffect(0.55)
                .frame(width: 11, height: 11)
            Text("运行中")
                .font(.system(size: QLTheme.fs(9)))
                .foregroundColor(QLTheme.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, 3)
        .frame(height: 16)
        .background(QLTheme.primary.opacity(0.1))
        .overlay(RoundedRectangle(cornerRadius: 2).stroke(QLTheme.primary, lineWidth: 1))
        .cornerRadius(2)
    }
}

/// 「已禁用」标签（#FB5858）
struct QLDisabledBadge: View {
    var body: some View {
        Text("已禁用")
            .font(.system(size: QLTheme.fs(9)))
            .foregroundColor(QLTheme.badgeRed)
            .lineLimit(1)
            .padding(.horizontal, 3)
            .frame(height: 16)
            .background(QLTheme.badgeRed.opacity(0.1))
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(QLTheme.badgeRed, lineWidth: 1))
            .cornerRadius(2)
    }
}

/// 通用细边框状态标签（已启用 / 已禁用 等）
struct QLTag: View {
    let text: String
    let color: Color

    var body: some View {
        Text(text)
            .font(.system(size: QLTheme.fs(9)))
            .foregroundColor(color)
            .lineLimit(1)
            .padding(.horizontal, 3)
            .frame(height: 16)
            .background(color.opacity(0.1))
            .overlay(RoundedRectangle(cornerRadius: 2).stroke(color, lineWidth: 1))
            .cornerRadius(2)
    }
}

/// 编辑模式底部操作条（运行 / 停止 / 启用 / 禁用 / 置顶 / 取消置顶 / 删除）
struct QLEditActionBar: View {
    let actions: [(title: String, icon: String, tint: Color, run: () -> Void)]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 18) {
                ForEach(actions.indices, id: \.self) { i in
                    let item = actions[i]
                    Button { item.run() } label: {
                        VStack(spacing: 3) {
                            Image(systemName: item.icon)
                                .font(.system(size: QLTheme.fs(18)))
                                .foregroundColor(item.tint)
                            Text(item.title)
                                .font(.system(size: QLTheme.fs(14)))
                                .foregroundColor(item.tint)
                        }
                        .frame(minWidth: 44)
                        .padding(.vertical, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 15)
        }
        .frame(height: 58)
        .background(QLTheme.cardBackground.ignoresSafeArea(edges: .bottom))
    }
}
