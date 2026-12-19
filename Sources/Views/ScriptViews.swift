import SwiftUI

struct ScriptListView: View {
    @EnvironmentObject var app: AppState
    let path: String
    let title: String

    @State private var items: [ScriptFile] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var showNew = false

    var body: some View {
        List {
            if let errorText = errorText {
                Section { ErrorBanner(text: errorText) }
            }

            Section(footer: Text(path.isEmpty ? "根目录：脚本默认目录" : "当前目录：\(path)")) {
                if loading && items.isEmpty {
                    LoadingRow()
                } else if items.isEmpty {
                    EmptyHint(icon: "doc.text", text: "这个目录是空的")
                } else {
                    ForEach(items) { item in
                        if item.isDir {
                            NavigationLink(destination: ScriptListView(path: item.path, title: item.name)) {
                                HStack(spacing: 8) {
                                    Image(systemName: "folder.fill").foregroundColor(.yellow)
                                    Text(item.name).font(.subheadline)
                                }
                            }
                        } else {
                            NavigationLink(destination: ScriptEditorView(directory: path, file: item)) {
                                HStack(spacing: 8) {
                                    Image(systemName: "doc.text").foregroundColor(.blue)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(item.name).font(.subheadline).lineLimit(1)
                                        if !item.mtime.isEmpty {
                                            Text(formatTime(item.mtime))
                                                .font(.caption2)
                                                .foregroundColor(.secondary)
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showNew = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showNew) {
            NavigationView {
                ScriptEditorView(directory: path, file: nil)
            }
            .environmentObject(app)
        }
        .refreshable { await load() }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard app.isLoggedIn else { return }
        loading = true
        errorText = nil
        do {
            items = try await app.api.fetchScripts(path: path)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }
}

struct ScriptEditorView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let directory: String
    let file: ScriptFile?

    @State private var filename = ""
    @State private var content = ""
    @State private var loading = false
    @State private var saving = false
    @State private var errorText: String?
    @State private var loaded = false

    private var isNew: Bool { file == nil }

    var body: some View {
        VStack(spacing: 0) {
            if let errorText = errorText {
                ErrorBanner(text: errorText)
                    .padding(.horizontal)
                    .padding(.top, 8)
            }

            if loading {
                Spacer()
                ProgressView()
                Spacer()
            } else {
                if isNew {
                    HStack(spacing: 8) {
                        Text("文件名").foregroundColor(.secondary)
                        TextField("如 demo.js", text: $filename)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                    }
                    .font(.subheadline)
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                    Divider()
                }
                TextEditor(text: $content)
                    .font(.system(size: 13, design: .monospaced))
                    .disableAutocorrection(true)
                    .autocapitalization(.none)
                    .padding(.horizontal, 6)
            }
        }
        .navigationTitle(isNew ? "新建脚本" : (file?.name ?? "脚本"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await save() }
                } label: {
                    if saving { ProgressView() } else { Text("保存") }
                }
                .disabled(saving || loading || (isNew ? filename.isEmpty : false))
            }
        }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard !loaded else { return }
        loaded = true
        guard let file = file else { return }
        loading = true
        errorText = nil
        do {
            content = try await app.api.fetchScriptContent(directory: directory, filename: file.name, fullPath: file.path)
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
        let name = isNew ? filename.trimmingCharacters(in: .whitespaces) : (file?.name ?? "")
        do {
            try await app.api.saveScript(directory: directory, filename: name, content: content)
            dismiss()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        saving = false
    }
}
