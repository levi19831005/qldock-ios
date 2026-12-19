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
        NavigationView {
            Form {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "clock.arrow.circlepath")
                            .font(.system(size: 44))
                            .foregroundColor(.blue)
                        Text("青龙助手")
                            .font(.title2.bold())
                        Text("开源免费的青龙面板客户端 · iOS 原生复刻")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }

                Section(header: Text("面板")) {
                    TextField("http://192.168.1.10:5700", text: $address)
                        .keyboardType(.URL)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    TextField("青龙登录账号", text: $username)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    SecureField("青龙登录密码", text: $password)
                    if app.twoFactorRequired {
                        TextField("6 位动态码", text: $code)
                            .keyboardType(.numberPad)
                        Text("该账号已开启两步验证，请输入验证器当前 6 位数字")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    Toggle("记住密码", isOn: $remember)
                    if !app.servers.isEmpty {
                        Button("选择已保存的服务器") { showServers = true }
                    }
                }

                if let err = app.loginError, !err.isEmpty {
                    Section { ErrorBanner(text: err) }
                }

                Section {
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
                                ProgressView()
                            } else {
                                Text(app.twoFactorRequired ? "验证并登录" : "登录").bold()
                            }
                            Spacer()
                        }
                    }
                    .disabled(app.busy || address.isEmpty || username.isEmpty || password.isEmpty
                              || (app.twoFactorRequired && code.isEmpty))
                }

                Section(footer: Text("支持青龙面板 2.x。登录后可在「我的」中切换或添加服务器。")) {
                    EmptyView()
                }
            }
            .navigationTitle("连接青龙面板")
            .navigationBarTitleDisplayMode(.inline)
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
        }
        .onAppear(perform: prefill)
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
                                .font(.subheadline.weight(.medium))
                            Text("\(srv.address) · \(srv.username)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                        }
                    }
                    .foregroundColor(.primary)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("已保存的服务器")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("关闭") { dismiss() }
                }
            }
        }
    }
}
