import SwiftUI

/// 配置文件页（对应旧客户端第三个标签：面板 /ql/config 目录）
struct ConfigFilesView: View {
    @EnvironmentObject var app: AppState
    @State private var files: [String] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        Group {
            if loading && files.isEmpty {
                LoadingRow()
            } else if files.isEmpty {
                EmptyHint(icon: "doc.text", text: "面板没有可访问的配置文件")
            } else {
                List {
                    ForEach(files, id: \.self) { name in
                        NavigationLink(destination: ConfigDetailView(name: name)) {
                            HStack(spacing: 10) {
                                Image(systemName: "doc.text")
                                    .foregroundColor(QLTheme.primary)
                                Text(name)
                                    .font(.system(size: 15))
                                    .foregroundColor(QLTheme.title)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(QLTheme.hint)
                            }
                            .padding(.vertical, 11)
                            .padding(.horizontal, 12)
                            .background(QLTheme.cardBackground)
                            .cornerRadius(10)
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: 15, bottom: 6, trailing: 15))
                        .listRowBackground(Color.white)
                        .listRowSeparatorTint(QLTheme.separator)
                    }
                }
                .listStyle(.plain)
                .background(QLTheme.pageBackground)
            }
        }
        .background(QLTheme.pageBackground)
        .navigationTitle("配置文件")
        .navigationBarTitleDisplayMode(.inline)
        .refreshable { await load() }
        .task { await load() }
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
                    .font(.system(size: 13, design: .monospaced))
                    .frame(minHeight: 420)
                    .padding(10)
                    .background(QLTheme.cardBackground)
                    .cornerRadius(10)
                    .disabled(loading)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .navigationTitle(name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await save() }
                } label: {
                    if saving { ProgressView() } else { Text("保存").bold() }
                }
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
