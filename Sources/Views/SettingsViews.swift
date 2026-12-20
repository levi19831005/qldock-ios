import SwiftUI

// MARK: - 系统设置（合并旧客户端「VIP功能 / 通用功能」为一张卡片）

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @StateObject private var theme = ThemeStore.shared
    @State private var confirmLogout = false
    @State private var confirmClear = false

    var body: some View {
        ScrollView {
            VStack(spacing: 15) {
                QLCard {
                    VStack(spacing: 0) {
                        themeRow(.white)
                        QLDivider(inset: 55)
                        themeRow(.dark)
                        QLDivider(inset: 55)
                        themeRow(.system)
                        QLDivider(inset: 55)
                        colorThemeRow
                    }
                }
                .padding(.horizontal, 15)

                Button {
                    confirmLogout = true
                } label: {
                    Text("退出登录")
                        .font(.system(size: QLTheme.fs(16), weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(QLTheme.primary)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 15)

                Button {
                    confirmClear = true
                } label: {
                    Text("退出登录并清空本地数据")
                        .font(.system(size: QLTheme.fs(16), weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(QLTheme.primary)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 15)
            }
            .padding(.vertical, 15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("系统设置")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .alert("退出登录", isPresented: $confirmLogout) {
            Button("取消", role: .cancel) {}
            Button("退出", role: .destructive) { app.logout() }
        } message: {
            Text("将清除本机保存的登录凭据。")
        }
        .alert("退出登录并清空本地数据", isPresented: $confirmClear) {
            Button("取消", role: .cancel) {}
            Button("清空并退出", role: .destructive) { app.logoutAndClearAll() }
        } message: {
            Text("将删除全部服务器配置、登录凭据与本地设置，且无法恢复。")
        }
    }

    private func themeRow(_ mode: QLThemeMode) -> some View {
        Button {
            theme.mode = mode
            // 点击「白色主题」时恢复默认青龙绿（自定义颜色主题只在白色主题之外生效）
            if mode == .white {
                theme.accentHex = ThemeStore.defaultAccent
            }
        } label: {
            HStack(spacing: 15) {
                Image(systemName: mode.icon)
                    .font(.system(size: QLTheme.fs(18)))
                    .foregroundColor(QLTheme.primary)
                    .frame(width: 20)
                Text(mode.title)
                    .font(.system(size: QLTheme.fs(16)))
                    .foregroundColor(QLTheme.title)
                Spacer(minLength: 8)
                if theme.mode == mode {
                    Image(systemName: "checkmark")
                        .font(.system(size: QLTheme.fs(15), weight: .semibold))
                        .foregroundColor(QLTheme.primary)
                }
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var colorThemeRow: some View {
        NavigationLink(destination: ColorThemeView()) {
            HStack(spacing: 15) {
                Image(systemName: "paintpalette.fill")
                    .font(.system(size: QLTheme.fs(18)))
                    .foregroundColor(QLTheme.primary)
                    .frame(width: 20)
                Text("自定义颜色主题")
                    .font(.system(size: QLTheme.fs(16)))
                    .foregroundColor(QLTheme.title)
                Spacer(minLength: 8)
                Circle()
                    .fill(QLTheme.accent)
                    .frame(width: 18, height: 18)
                Image(systemName: "chevron.right")
                    .font(.system(size: QLTheme.fs(12), weight: .semibold))
                    .foregroundColor(QLTheme.hint)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 自定义颜色主题

struct ColorThemeView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var theme = ThemeStore.shared

    @State private var hexText = ""
    @State private var errorText: String?

    private struct ColorPreset: Identifiable {
        let id: UInt32
        let name: String
        let hex: UInt32
    }

    private let presets: [ColorPreset] = [
        ColorPreset(id: 0x20B54F, name: "青龙绿", hex: 0x20B54F),
        ColorPreset(id: 0x07C160, name: "微信绿", hex: 0x07C160),
        ColorPreset(id: 0x2F80ED, name: "天空蓝", hex: 0x2F80ED),
        ColorPreset(id: 0x1E5AA8, name: "深海蓝", hex: 0x1E5AA8),
        ColorPreset(id: 0x7B61FF, name: "薰衣草", hex: 0x7B61FF),
        ColorPreset(id: 0xA356D6, name: "紫罗兰", hex: 0xA356D6),
        ColorPreset(id: 0xFF6B35, name: "落日橙", hex: 0xFF6B35),
        ColorPreset(id: 0xF19A39, name: "琥珀黄", hex: 0xF19A39),
        ColorPreset(id: 0xEA4D3E, name: "珊瑚红", hex: 0xEA4D3E),
        ColorPreset(id: 0xE91E63, name: "樱花粉", hex: 0xE91E63),
        ColorPreset(id: 0x00B8A9, name: "薄荷青", hex: 0x00B8A9),
        ColorPreset(id: 0x5D5E70, name: "石墨灰", hex: 0x5D5E70)
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 15) {
                previewCard

                QLCard {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("预设颜色")
                            .font(.system(size: QLTheme.fs(15), weight: .semibold))
                            .foregroundColor(QLTheme.title)
                        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 4), spacing: 14) {
                            ForEach(presets) { item in
                                Button {
                                    theme.accentHex = item.hex
                                    hexText = String(format: "%06X", item.hex)
                                    errorText = nil
                                } label: {
                                    VStack(spacing: 6) {
                                        ZStack {
                                            Circle()
                                                .fill(Color(hex: item.hex))
                                                .frame(width: 44, height: 44)
                                            if theme.accentHex == item.hex {
                                                Circle()
                                                    .stroke(QLTheme.title, lineWidth: 2)
                                                    .frame(width: 52, height: 52)
                                                Image(systemName: "checkmark")
                                                    .font(.system(size: QLTheme.fs(16), weight: .bold))
                                                    .foregroundColor(.white)
                                            }
                                        }
                                        .frame(width: 54, height: 54)
                                        Text(item.name)
                                            .font(.system(size: QLTheme.fs(12)))
                                            .foregroundColor(QLTheme.title)
                                            .lineLimit(1)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(15)
                }
                .padding(.horizontal, 15)

                QLCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("自定义色值")
                            .font(.system(size: QLTheme.fs(15), weight: .semibold))
                            .foregroundColor(QLTheme.title)
                        HStack(spacing: 10) {
                            Text("#")
                                .foregroundColor(QLTheme.desc)
                            TextField("20B54F", text: $hexText)
                                .font(.system(size: QLTheme.fs(15), design: .monospaced))
                                .autocapitalization(.allCharacters)
                                .disableAutocorrection(true)
                            Button("应用") {
                                applyHex()
                            }
                            .font(.system(size: QLTheme.fs(15), weight: .medium))
                            .foregroundColor(QLTheme.primary)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(QLTheme.pageBackground)
                        .cornerRadius(8)

                        if let errorText = errorText {
                            Text(errorText)
                                .font(.caption)
                                .foregroundColor(QLTheme.danger)
                        }
                    }
                    .padding(15)
                }
                .padding(.horizontal, 15)

                Button {
                    dismiss()
                } label: {
                    Text("完成")
                        .font(.system(size: QLTheme.fs(16), weight: .medium))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 13)
                        .background(QLTheme.primary)
                        .cornerRadius(10)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, 15)
            }
            .padding(.vertical, 15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("自定义颜色主题")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .onAppear {
            hexText = String(format: "%06X", theme.accentHex)
        }
    }

    private var previewCard: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "paintbrush.fill")
                    .font(.system(size: QLTheme.fs(20)))
                    .foregroundColor(.white)
                Text("主题预览")
                    .font(.system(size: QLTheme.fs(16), weight: .semibold))
                    .foregroundColor(.white)
                Spacer()
                Text("1.0")
                    .font(.system(size: QLTheme.fs(13)))
                    .foregroundColor(.white.opacity(0.85))
            }
            .padding(15)
            .background(QLTheme.appBarGradient)
            .cornerRadius(10)

            HStack(spacing: 10) {
                Text("主色")
                    .font(.system(size: QLTheme.fs(14)))
                    .foregroundColor(QLTheme.title)
                Circle()
                    .fill(QLTheme.primary)
                    .frame(width: 22, height: 22)
                Spacer()
                Text("#\(String(format: "%06X", theme.accentHex))")
                    .font(.system(size: QLTheme.fs(13), design: .monospaced))
                    .foregroundColor(QLTheme.desc)
                Text("示例按钮")
                    .font(.system(size: QLTheme.fs(13), weight: .medium))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(QLTheme.primary)
                    .cornerRadius(8)
            }
            .padding(.horizontal, 15)
            .padding(.bottom, 12)
        }
        .background(QLTheme.cardBackground)
        .cornerRadius(10)
        .padding(.horizontal, 15)
    }

    private func applyHex() {
        var s = hexText.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("#") { s.removeFirst() }
        if s.count == 3 {
            s = s.map { "\($0)\($0)" }.joined()
        }
        guard s.count == 6, let v = UInt32(s, radix: 16) else {
            errorText = "请输入 6 位十六进制色值，如 20B54F"
            return
        }
        theme.accentHex = v
        hexText = String(format: "%06X", v)
        errorText = nil
    }
}

// MARK: - 关于软件

struct AboutView: View {
    @EnvironmentObject var app: AppState

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Spacer().frame(height: 30)
                appIcon
                Spacer().frame(height: 15)
                Text("青龙")
                    .font(.system(size: QLTheme.fs(16), weight: .semibold))
                    .foregroundColor(QLTheme.title)
                Spacer().frame(height: 5)
                Text("基于青龙开源项目打造的 iOS 客户端")
                    .font(.system(size: QLTheme.fs(12)))
                    .foregroundColor(QLTheme.desc)
                Spacer().frame(height: 30)

                QLCard {
                    VStack(spacing: 0) {
                        infoRow("版本", appVersion)
                        QLDivider(inset: 15)
                        infoRow("应用", "青龙 · iOS 原生复刻")
                        QLDivider(inset: 15)
                        infoRow("界面", "参照青龙客户端 3.0.0 (ayoulx/qinglong-app)")
                        QLDivider(inset: 15)
                        infoRow("说明", "开源免费，无授权校验；接口按青龙面板 2.x/3.x 官方 API 对接。")
                    }
                }
                .padding(.horizontal, 15)
            }
            .padding(.bottom, 30)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("关于软件")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
    }

    private var appIcon: some View {
        Group {
            if let img = QLImage.load("AppIcon60x60@3x") ?? QLImage.load("AppIcon60x60@2x") {
                Image(uiImage: img)
                    .resizable()
                    .frame(width: 64, height: 64)
                    .cornerRadius(14)
            } else {
                Image(systemName: "app.fill")
                    .font(.system(size: QLTheme.fs(48)))
                    .foregroundColor(QLTheme.primary)
            }
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(title)
                .font(.system(size: QLTheme.fs(15)))
                .foregroundColor(QLTheme.title)
            Spacer(minLength: 8)
            Text(value)
                .font(.system(size: QLTheme.fs(14)))
                .foregroundColor(QLTheme.desc)
                .multilineTextAlignment(.trailing)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 12)
    }
}

// MARK: - 字体大小

struct TextSizeView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @StateObject private var theme = ThemeStore.shared

    @State private var scale: CGFloat = 1.0
    @State private var loaded = false

    var body: some View {
        VStack(spacing: 0) {
            // 预览
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 0) {
                        Text("测试任务")
                            .font(.system(size: 17 * scale))
                            .foregroundColor(QLTheme.title)
                            .lineLimit(1)
                        Spacer()
                        Text("6/12 12:00")
                            .font(.system(size: 12 * scale))
                            .foregroundColor(QLTheme.desc)
                            .lineLimit(1)
                    }
                    Text("10 1-23/3 * * *")
                        .font(.system(size: 14 * scale))
                        .foregroundColor(QLTheme.desc)
                        .lineLimit(1)
                    Text("task test/test.js")
                        .font(.system(size: 14 * scale))
                        .foregroundColor(QLTheme.desc)
                        .lineLimit(1)
                }
                .padding(.horizontal, 15)
                .padding(.vertical, 8)
                .background(QLTheme.cardBackground)
            }
            .padding(.top, 15)

            Spacer()

            // 控制条
            VStack(spacing: 6) {
                HStack {
                    Text("A")
                        .font(.system(size: QLTheme.fs(12)))
                        .foregroundColor(QLTheme.title)
                    Spacer()
                    Button("标准") {
                        scale = 1.0
                    }
                    .font(.system(size: QLTheme.fs(15)))
                    .foregroundColor(QLTheme.primary)
                    Spacer()
                    Text("A")
                        .font(.system(size: QLTheme.fs(22)))
                        .foregroundColor(QLTheme.title)
                }
                .padding(.horizontal, 30)

                Slider(value: $scale, in: 0.6...1.4, step: 0.05)
                    .tint(QLTheme.primary)
                    .padding(.horizontal, 15)
            }
            .padding(.vertical, 10)
            .background(QLTheme.pageBackground)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("设置字体大小")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("保存") {
                    theme.textScale = scale
                    dismiss()
                }
                .font(.system(size: QLTheme.fs(15), weight: .medium))
                .foregroundColor(.white)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            scale = theme.textScale
        }
    }
}
