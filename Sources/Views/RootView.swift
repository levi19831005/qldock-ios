import SwiftUI

struct RootView: View {
    @EnvironmentObject var app: AppState

    var body: some View {
        Group {
            if app.isBootstrapping {
                VStack(spacing: 14) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 48))
                        .foregroundColor(.blue)
                    Text("青龙助手")
                        .font(.title2.bold())
                    ProgressView()
                }
            } else if app.isLoggedIn {
                MainTabView()
            } else {
                LoginView()
            }
        }
        .task { await app.bootstrap() }
    }
}

struct MainTabView: View {
    var body: some View {
        TabView {
            NavigationView { DashboardView() }
                .navigationViewStyle(StackNavigationViewStyle())
                .tabItem { Label("仪表盘", systemImage: "chart.bar.fill") }

            NavigationView { CronListView() }
                .navigationViewStyle(StackNavigationViewStyle())
                .tabItem { Label("任务", systemImage: "clock.fill") }

            NavigationView { EnvListView() }
                .navigationViewStyle(StackNavigationViewStyle())
                .tabItem { Label("变量", systemImage: "list.bullet.rectangle") }

            NavigationView { ScriptListView(path: "", title: "脚本") }
                .navigationViewStyle(StackNavigationViewStyle())
                .tabItem { Label("脚本", systemImage: "doc.text.fill") }

            NavigationView { SettingsView() }
                .navigationViewStyle(StackNavigationViewStyle())
                .tabItem { Label("我的", systemImage: "gearshape.fill") }
        }
    }
}
