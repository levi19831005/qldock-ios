import SwiftUI

/// 配置文件页（复刻旧客户端白色主题「配置文件」页）
struct ConfigFilesView: View {
    @EnvironmentObject var app: AppState
    @State private var files: [String] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var showAdd = false
    @State private var detailName: String?

    var body: some View {
        VStack(spacing: 0) {
            QLFlatHeader(title: "配置文件", buttons: [QLHeaderButton(symbol: "plus", action: { showAdd = true })])
            content
        }
        .background(QLTheme.listBackground.ignoresSafeArea())
        .navigationBarHidden(true)
        .background(
            NavigationLink(isActive: Binding(get: { detailName != nil },
                                             set: { if !$0 { detailName = nil } })) {
                if let name = detailName {
                    ConfigDetailView(name: name)
                } else {
                    EmptyView()
                }
            } label: { EmptyView() }
            .hidden()
        )
        .sheet(isPresented: $showAdd) {
            NavigationView {
                ConfigAddView(onDone: { Task { await load() } })
            }
            .environmentObject(app)
        }
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if let errorText = errorText, files.isEmpty {
            ErrorBanner(text: errorText)
                .padding(.horizontal, 15)
                .padding(.top, 10)
            Spacer()
        } else if loading && files.isEmpty {
            Spacer()
            ProgressView()
            Spacer()
        } else if files.isEmpty {
            Spacer()
            EmptyHint(icon: "doc.text", text: "面板没有可访问的配置文件")
            Spacer()
        } else {
            List {
                ForEach(files, id: \.self) { name in
                    Button {
                        detailName = name
                    } label: {
                        HStack(spacing: 0) {
                            Text(name)
                                .font(.system(size: QLTheme.fs(17)))
                                .foregroundColor(QLTheme.title)
                                .lineLimit(1)
                            Spacer(minLength: 10)
                            if let img = QLImage.load("icon_right") {
                                Image(uiImage: img)
                                    .resizable()
                                    .frame(width: 18, height: 18)
                            } else {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: QLTheme.fs(13), weight: .semibold))
                                    .foregroundColor(QLTheme.hint)
                            }
                        }
                        .padding(.horizontal, 15)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 15)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(QLTheme.listBackground)
                    .listRowSeparator(.hidden)
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(QLTheme.rowDivider)
                            .frame(height: 0.5)
                            .padding(.leading, 15)
                    }
                }
            }
            .listStyle(.plain)
            .background(QLTheme.listBackground)
        }
    }

    @MainActor
    private func load() async {
        guard app.isLoggedIn else { return }
        loading = true
        errorText = nil
        do {
            files = try await app.api.fetchConfigFiles()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }
}

/// 新建配置文件
struct ConfigAddView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let onDone: () -> Void

    @State private var name = ""
    @State private var content = ""
    @State private var saving = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                QLCard {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("文件名（如 my_config.sh）").font(.caption).foregroundColor(QLTheme.desc)
                            TextField("", text: $name)
                                .font(.system(size: QLTheme.fs(15)))
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                        }
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            Text("文件内容").font(.caption).foregroundColor(QLTheme.desc)
                            TextEditor(text: $content)
                                .font(.system(size: QLTheme.fs(13), design: .monospaced))
                                .frame(minHeight: 220)
                        }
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
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        if saving { ProgressView() } else { Text("保存").bold() }
                        Spacer()
                    }
                    .padding(.vertical, 12)
                    .background(QLTheme.primary)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .disabled(saving || name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("新建配置文件")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }.foregroundColor(.white)
            }
        }
    }

    @MainActor
    private func save() async {
        saving = true
        errorText = nil
        do {
            try await app.api.saveConfig(name: name.trimmingCharacters(in: .whitespaces), content: content)
            onDone()
            dismiss()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        saving = false
    }
}

struct ConfigDetailView: View {
    @EnvironmentObject var app: AppState
    let name: String
    @State private var content = ""
    @State private var original = ""
    @State private var loading = false
    @State private var saving = false
    @State private var errorText: String?

    private var changed: Bool { content != original }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                if let errorText = errorText {
                    ErrorBanner(text: errorText).padding(12)
                        .background(QLTheme.cardBackground)
                        .cornerRadius(10)
                }
                TextEditor(text: $content)
                    .font(.system(size: QLTheme.fs(13), design: .monospaced))
                    .frame(minHeight: 420)
                    .padding(10)
                    .background(QLTheme.cardBackground)
                    .cornerRadius(10)
                    .disabled(loading)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationBarHidden(false)
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await save() }
                } label: {
                    if saving { ProgressView() } else { Text("保存").bold() }
                }
                .foregroundColor(.white)
                .disabled(saving || !changed)
            }
        }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        loading = true
        errorText = nil
        do {
            content = try await app.api.fetchConfigContent(path: name)
            original = content
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }

    @MainActor
    private func save() async {
        saving = true
        errorText = nil
        do {
            try await app.api.saveConfig(name: name, content: content)
            original = content
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        saving = false
    }
}
