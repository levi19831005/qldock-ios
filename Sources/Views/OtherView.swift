import SwiftUI

/// 「我的」页：账号信息 + 仪表盘入口 + 各类功能入口（仿旧客户端「我的」卡片布局）
struct OtherView: View {
    @EnvironmentObject var app: AppState
    @State private var showAdd = false
    @State private var showAvatarPicker = false
    @State private var showNameEditor = false
    @State private var pickedImage: UIImage?
    @State private var editingServer: ServerConfig?
    @State private var deletingServer: ServerConfig?

    private var displayName: String {
        if !app.nickname.isEmpty { return app.nickname }
        return app.username.isEmpty ? "未登录" : app.username
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                accountCard
                featureGrid
                serverCard
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("我的")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showAdd) {
            NavigationView {
                ServerEditView()
            }
            .environmentObject(app)
        }
        .sheet(isPresented: $showAvatarPicker) {
            ImagePicker(image: $pickedImage)
        }
        .sheet(isPresented: $showNameEditor) {
            NavigationView {
                NicknameEditView()
            }
            .environmentObject(app)
        }
        .sheet(item: $editingServer) { srv in
            NavigationView {
                ServerEditView(editing: srv)
            }
            .environmentObject(app)
        }
        .alert(item: $deletingServer) { srv in
            Alert(title: Text("删除服务器"),
                  message: Text("确定删除「\(srv.name)」吗？本机保存的登录凭据会一并删除。"),
                  primaryButton: .destructive(Text("删除")) { app.deleteServer(srv) },
                  secondaryButton: .cancel(Text("取消")))
        }
        .onChange(of: pickedImage) { img in
            if let img = img {
                app.saveAvatar(img)
                pickedImage = nil
            }
        }
    }

    private var accountCard: some View {
        QLCard {
            HStack(spacing: 12) {
                Button {
                    showAvatarPicker = true
                } label: {
                    ZStack(alignment: .bottomTrailing) {
                        if let img = app.avatarImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 56, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                        } else {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.system(size: QLTheme.fs(48)))
                                .foregroundColor(QLTheme.primary)
                                .frame(width: 56, height: 56)
                        }
                        Image(systemName: "camera.circle.fill")
                            .font(.system(size: 17))
                            .foregroundColor(QLTheme.primary)
                            .background(Circle().fill(QLTheme.cardBackground))
                            .offset(x: 4, y: 4)
                    }
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 3) {
                    Button {
                        showNameEditor = true
                    } label: {
                        HStack(spacing: 5) {
                            Text(displayName)
                                .font(.system(size: QLTheme.fs(17), weight: .semibold))
                                .foregroundColor(QLTheme.title)
                                .lineLimit(1)
                            Image(systemName: "pencil")
                                .font(.system(size: QLTheme.fs(12)))
                                .foregroundColor(QLTheme.desc)
                        }
                    }
                    .buttonStyle(.plain)
                    Text(app.currentServer?.address ?? "未连接面板")
                        .font(.caption)
                        .foregroundColor(QLTheme.desc)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
            }
            .padding(15)
        }
    }

    private var featureGrid: some View {
        VStack(spacing: 12) {
            let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
            LazyVGrid(columns: columns, spacing: 12) {
                NavigationLink(destination: ScriptListView(path: "", title: "脚本管理")) {
                    gridCell(icon: "doc.text.fill", title: "脚本管理")
                }
                .buttonStyle(.plain)

                NavigationLink(destination: DependencyListView()) {
                    gridCell(icon: "shippingbox.fill", title: "依赖管理")
                }
                .buttonStyle(.plain)

                NavigationLink(destination: SubscriptionListView()) {
                    gridCell(icon: "arrow.down.circle.fill", title: "订阅管理")
                }
                .buttonStyle(.plain)

                NavigationLink(destination: LogListView()) {
                    gridCell(icon: "list.clipboard.fill", title: "任务日志")
                }
                .buttonStyle(.plain)

                NavigationLink(destination: LoginLogView()) {
                    gridCell(icon: "person.badge.clock.fill", title: "登录日志")
                }
                .buttonStyle(.plain)

                NavigationLink(destination: TextSizeView()) {
                    gridCell(icon: "textformat.size", title: "字体大小")
                }
                .buttonStyle(.plain)

                NavigationLink(destination: SettingsView()) {
                    gridCell(icon: "gearshape.fill", title: "系统设置")
                }
                .buttonStyle(.plain)

                NavigationLink(destination: AboutView()) {
                    gridCell(icon: "info.circle.fill", title: "关于软件")
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func gridCell(icon: String, title: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: QLTheme.fs(26)))
                .foregroundColor(QLTheme.primary)
            Text(title)
                .font(.system(size: QLTheme.fs(15)))
                .foregroundColor(QLTheme.title)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(QLTheme.cardBackground)
        .cornerRadius(10)
    }

    private var serverCard: some View {
        QLCard {
            VStack(spacing: 0) {
                Text("多账号设置")
                    .font(.system(size: QLTheme.fs(15), weight: .semibold))
                    .foregroundColor(QLTheme.title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 15)
                    .padding(.top, 15)
                    .padding(.bottom, 10)

                ForEach(app.servers) { srv in
                    HStack(spacing: 0) {
                        Button {
                            Task { await app.switchServer(srv) }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                HStack(spacing: 6) {
                                    Text(srv.name)
                                        .font(.system(size: QLTheme.fs(15)))
                                        .foregroundColor(QLTheme.title)
                                        .lineLimit(1)
                                    if srv.id == app.currentServerID {
                                        Image(systemName: "checkmark.circle.fill")
                                            .font(.system(size: QLTheme.fs(13)))
                                            .foregroundColor(QLTheme.primary)
                                    }
                                }
                                Text("\(srv.address) · \(srv.username)")
                                    .font(.caption)
                                    .foregroundColor(QLTheme.desc)
                                    .lineLimit(1)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            editingServer = srv
                        } label: {
                            Image(systemName: "square.and.pencil")
                                .font(.system(size: QLTheme.fs(16)))
                                .foregroundColor(QLTheme.primary)
                                .frame(width: 36, height: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            deletingServer = srv
                        } label: {
                            Image(systemName: "trash")
                                .font(.system(size: QLTheme.fs(16)))
                                .foregroundColor(QLTheme.danger)
                                .frame(width: 36, height: 40)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 8)
                    QLDivider(inset: 15)
                }

                Button {
                    showAdd = true
                } label: {
                    HStack {
                        Image(systemName: "plus.circle")
                            .foregroundColor(QLTheme.primary)
                            .frame(width: 24)
                        Text("添加服务器")
                            .font(.system(size: QLTheme.fs(15)))
                            .foregroundColor(QLTheme.title)
                        Spacer()
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

struct ServerEditView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    /// 传入表示编辑已有服务器；nil 表示新增
    var editing: ServerConfig? = nil

    @State private var name = ""
    @State private var address = ""
    @State private var username = ""
    @State private var password = ""
    @State private var remember = true
    @State private var errorText: String?
    @State private var busy = false
    @State private var loaded = false

    private var isEditing: Bool { editing != nil }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                QLCard {
                    VStack(alignment: .leading, spacing: 10) {
                        field("备注名，如 家里的青龙", text: $name)
                        Divider()
                        field("http://192.168.1.10:5700", text: $address)
                            .keyboardType(.URL)
                        Divider()
                        field("账号", text: $username)
                        Divider()
                        SecureField(isEditing ? "新密码（留空表示不修改）" : "密码", text: $password)
                        Toggle("记住密码", isOn: $remember)
                            .tint(QLTheme.primary)
                    }
                    .padding(15)
                }

                if let errorText = errorText {
                    ErrorBanner(text: errorText)
                        .padding(12)
                        .background(QLTheme.cardBackground)
                        .cornerRadius(10)
                }

                Button {
                    Task { await loginAndSave() }
                } label: {
                    HStack {
                        Spacer()
                        if busy { ProgressView() } else { Text(isEditing ? "保存" : "登录并保存").bold() }
                        Spacer()
                    }
                    .padding(.vertical, 12)
                    .background(QLTheme.primary)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .disabled(busy || address.isEmpty || username.isEmpty || (!isEditing && password.isEmpty))
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .navigationTitle(isEditing ? "编辑服务器" : "添加服务器")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }.foregroundColor(.white)
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let srv = editing {
                name = srv.name
                address = srv.address
                username = srv.username
                password = ""
                remember = app.savedPassword(for: srv.id) != nil
            }
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(QLTheme.desc)
            TextField("", text: text)
                .font(.system(size: QLTheme.fs(15)))
                .autocapitalization(.none)
                .disableAutocorrection(true)
        }
    }

    @MainActor
    private func loginAndSave() async {
        busy = true
        errorText = nil
        if let srv = editing {
            let ok = await app.updateServer(srv, name: name, address: address,
                                            username: username, password: password)
            busy = false
            if ok {
                dismiss()
            } else {
                errorText = app.loginError ?? "保存失败"
            }
            return
        }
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

