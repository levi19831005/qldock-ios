import SwiftUI

struct RootView: View {
    @EnvironmentObject var app: AppState
    @StateObject private var theme = ThemeStore.shared

    var body: some View {
        Group {
            if app.isBootstrapping {
                VStack(spacing: 14) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: QLTheme.fs(48)))
                        .foregroundColor(QLTheme.primary)
                    Text("青龙")
                        .font(.title2.bold())
                        .foregroundColor(QLTheme.title)
                    ProgressView()
                }
            } else if app.isLoggedIn {
                MainTabView()
            } else {
                LoginView()
            }
        }
        .id(theme.themeRevision)
        .environment(\.sizeCategory, theme.sizeCategory)
        .task { await app.bootstrap() }
    }
}

/// 底部标签：仪表盘 / 定时任务 / 环境变量 / 配置文件 / 我的
/// 前四个图标取自旧版青龙客户端 3.0.0，仪表盘为新增图标。
struct MainTabView: View {
    @State private var selection = 0

    private let items: [QLTabItem] = [
        QLTabItem(title: "仪表盘",
                  activeIcon: "icon_dashboard_checked", inactiveIcon: "icon_dashboard",
                  symbol: "chart.bar.xaxis"),
        QLTabItem(title: "定时任务",
                  activeIcon: "icon_cron_checked", inactiveIcon: "icon_cron",
                  symbol: "clock"),
        QLTabItem(title: "环境变量",
                  activeIcon: "icon_env_checked", inactiveIcon: "icon_env",
                  symbol: "list.bullet.rectangle"),
        QLTabItem(title: "配置文件",
                  activeIcon: "icon_file_checked", inactiveIcon: "icon_file",
                  symbol: "doc.text"),
        QLTabItem(title: "我的",
                  activeIcon: "icon_other_checked", inactiveIcon: "icon_other",
                  symbol: "person.crop.circle")
    ]

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                switch selection {
                case 0:
                    NavigationView { DashboardView() }
                        .navigationViewStyle(StackNavigationViewStyle())
                case 1:
                    NavigationView { CronListView() }
                        .navigationViewStyle(StackNavigationViewStyle())
                case 2:
                    NavigationView { EnvListView() }
                        .navigationViewStyle(StackNavigationViewStyle())
                case 3:
                    NavigationView { ConfigFilesView() }
                        .navigationViewStyle(StackNavigationViewStyle())
                default:
                    NavigationView { OtherView() }
                        .navigationViewStyle(StackNavigationViewStyle())
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

            QLTabBar(selection: $selection, items: items)
        }
        .background(QLTheme.pageBackground)
    }
}
