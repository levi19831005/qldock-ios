import SwiftUI

struct LoginView: View {
    @EnvironmentObject var app: AppState
    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var code = ""
    @State private var remember = true
    @State private var showServers = false
    @State private var didPrefill = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                header
                loginCard
                if let err = app.loginError, !err.isEmpty {
                    ErrorBanner(text: err)
                        .padding(12)
                        .background(QLTheme.cardBackground)
                        .cornerRadius(10)
                }
                loginButton
                tipCard
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .sheet(isPresented: $showServers) {
            ServerPickerSheet { srv in
                address = srv.address
                username = srv.username
                password = app.savedPassword(for: srv.id) ?? ""
                app.loginError = nil
                app.cancelTwoFactor()
            }
            .environmentObject(app)
        }
        .onAppear(perform: prefill)
    }

    private var header: some View {
        VStack(spacing: 10) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: QLTheme.fs(52)))
                .foregroundColor(QLTheme.primary)
            Text("青龙")
                .font(.system(size: QLTheme.fs(24), weight: .bold))
                .foregroundColor(QLTheme.title)
            Text("开源免费的青龙面板客户端 · iOS 原生复刻")
                .font(.caption)
                .foregroundColor(QLTheme.desc)
        }
        .padding(.vertical, 20)
    }

    private var loginCard: some View {
        QLCard {
            VStack(alignment: .leading, spacing: 12) {
                field("面板地址", placeholder: "http://192.168.1.10:5700", text: $address, keyboard: .URL)
                Divider()
                field("青龙登录账号", placeholder: "", text: $username, keyboard: .default)
                Divider()
                VStack(alignment: .leading, spacing: 4) {
                    Text("青龙登录密码").font(.caption).foregroundColor(QLTheme.desc)
                    SecureField("", text: $password)
                        .font(.system(size: QLTheme.fs(15)))
                }
                if app.twoFactorRequired {
                    Divider()
                    field("6 位动态码", placeholder: "", text: $code, keyboard: .numberPad)
                    Text("该账号已开启两步验证，请输入验证器当前 6 位数字")
                        .font(.caption2)
                        .foregroundColor(QLTheme.desc)
                }
                Divider()
                Toggle("记住密码", isOn: $remember)
                    .tint(QLTheme.primary)
                if !app.servers.isEmpty {
                    Button {
                        showServers = true
                    } label: {
                        HStack {
                            Image(systemName: "list.bullet.rectangle")
                                .foregroundColor(QLTheme.primary)
                                .frame(width: 24)
                            Text("选择已保存的服务器")
                                .font(.system(size: QLTheme.fs(15)))
                                .foregroundColor(QLTheme.title)
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: QLTheme.fs(12), weight: .semibold))
                                .foregroundColor(QLTheme.hint)
                        }
                        .padding(.vertical, 4)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(15)
        }
    }

    private var loginButton: some View {
        Button {
            Task {
                let ok = await app.login(address: address, username: username, password: password,
                                         code: app.twoFactorRequired ? code : nil, remember: remember)
                if ok { code = "" }
            }
        } label: {
            HStack {
                Spacer()
                if app.busy {
                    ProgressView().tint(.white)
                } else {
                    Text(app.twoFactorRequired ? "验证并登录" : "登录").bold()
                }
                Spacer()
            }
            .padding(.vertical, 13)
            .background(QLTheme.primary)
            .foregroundColor(.white)
            .cornerRadius(10)
        }
        .disabled(app.busy || address.isEmpty || username.isEmpty || password.isEmpty
                  || (app.twoFactorRequired && code.isEmpty))
    }

    private var tipCard: some View {
        QLCard {
            Text("支持青龙面板 2.x / 3.x。登录后可在「我的」中切换或添加服务器；仪表盘入口在「我的」页顶部。")
                .font(.caption)
                .foregroundColor(QLTheme.desc)
                .padding(15)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func field(_ title: String, placeholder: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(QLTheme.desc)
            TextField(placeholder, text: text)
                .font(.system(size: QLTheme.fs(15)))
                .keyboardType(keyboard)
                .autocapitalization(.none)
                .disableAutocorrection(true)
        }
    }

    private func prefill() {
        guard !didPrefill else { return }
        didPrefill = true
        if let srv = app.currentServer {
            address = srv.address
            username = srv.username
            password = app.savedPassword(for: srv.id) ?? ""
        }
    }
}

struct ServerPickerSheet: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let onPick: (ServerConfig) -> Void

    var body: some View {
        NavigationView {
            List {
                ForEach(app.servers) { srv in
                    Button {
                        onPick(srv)
                        dismiss()
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(srv.name)
                                .font(.system(size: QLTheme.fs(15), weight: .medium))
                                .foregroundColor(QLTheme.title)
                            Text("\(srv.address) · \(srv.username)")
                                .font(.caption)
                                .foregroundColor(QLTheme.desc)
                                .lineLimit(1)
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .listStyle(.plain)
            .navigationTitle("已保存的服务器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { dismiss() }.foregroundColor(.white)
                }
            }
        }
    }
}
