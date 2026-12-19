import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var app: AppState
    @State private var showAdd = false
    @State private var confirmLogout = false

    var body: some View {
        List {
            Section(header: Text("当前连接")) {
                if let srv = app.currentServer {
                    InfoRow(title: "名称", value: srv.name)
                    InfoRow(title: "地址", value: srv.address)
                    InfoRow(title: "账号", value: srv.username)
                } else {
                    Text("未选择服务器").foregroundColor(.secondary)
                }
                if !app.username.isEmpty {
                    InfoRow(title: "面板用户", value: app.username)
                }
            }

            Section(header: Text("已保存的服务器")) {
                ForEach(app.servers) { srv in
                    Button {
                        Task { await app.switchServer(srv) }
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(srv.name)
                                    .font(.subheadline.weight(.medium))
                                Text("\(srv.address) · \(srv.username)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            if srv.id == app.currentServerID {
                                Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                            }
                        }
                    }
                    .foregroundColor(.primary)
                }
                .onDelete { indexSet in
                    for i in indexSet {
                        if i < app.servers.count { app.deleteServer(app.servers[i]) }
                    }
                }
                Button { showAdd = true } label: {
                    Label("添加服务器", systemImage: "plus.circle")
                }
            }

            Section {
                Button(role: .destructive) {
                    confirmLogout = true
                } label: {
                    Label("退出登录", systemImage: "rectangle.portrait.and.arrow.right")
                }
            }

            Section(header: Text("关于")) {
                InfoRow(title: "应用", value: "青龙助手 iOS 原生复刻")
                InfoRow(title: "版本", value: "1.0.51 (1)")
                InfoRow(title: "接口", value: "青龙面板 api/*，兼容 2.x 各版本")
                InfoRow(title: "说明", value: "界面与功能参照 Android 版 青龙助手 1.0.51（com.qinglongwu.dock）复刻；开源免费，无任何授权校验。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("我的")
        .sheet(isPresented: $showAdd) {
            NavigationView {
                ServerEditView()
            }
            .environmentObject(app)
        }
        .alert(isPresented: $confirmLogout) {
            Alert(title: Text("退出登录"),
                  message: Text("将清除本机保存的登录凭据。"),
                  primaryButton: .destructive(Text("退出")) { app.logout() },
                  secondaryButton: .cancel())
        }
    }
}

struct ServerEditView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var name = ""
    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var remember = true
    @State private var errorText: String?
    @State private var busy = false

    var body: some View {
        Form {
            Section(header: Text("服务器")) {
                TextField("备注名，如 家里的青龙", text: $name)
                TextField("http://192.168.1.10:5700", text: $address)
                    .keyboardType(.URL)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                TextField("账号", text: $username)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                SecureField("密码", text: $password)
                Toggle("记住密码", isOn: $remember)
            }

            if let errorText = errorText {
                Section { ErrorBanner(text: errorText) }
            }

            Section {
                Button {
                    Task { await loginAndSave() }
                } label: {
                    HStack {
                        Spacer()
                        if busy { ProgressView() } else { Text("登录并保存").bold() }
                        Spacer()
                    }
                }
                .disabled(busy || address.isEmpty || username.isEmpty || password.isEmpty)
            }

            Section(footer: Text("该账号若开启两步验证，请退出后在登录页输入 6 位动态码。")) { EmptyView() }
        }
        .navigationTitle("添加服务器")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }
            }
        }
    }

    @MainActor
    private func loginAndSave() async {
        busy = true
        errorText = nil
        let ok = await app.login(address: address, username: username, password: password,
                                 code: nil, remember: remember,
                                 serverName: name.isEmpty ? nil : name)
        busy = false
        if ok {
            dismiss()
        } else if app.twoFactorRequired {
            errorText = "该账号开启了两步验证，请退出后在登录页输入动态码"
        } else {
            errorText = app.loginError ?? "登录失败"
        }
    }
}
