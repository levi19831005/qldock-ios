import SwiftUI
import UniformTypeIdentifiers

struct ScriptListView: View {
    @EnvironmentObject var app: AppState
    let path: String
    let title: String

    @State private var items: [ScriptFile] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var showAddMenu = false
    @State private var showNew = false
    @State private var showRemote = false
    @State private var showFolder = false
    @State private var showFileImporter = false
    @State private var uploadMessage: String?

    var body: some View {
        Group {
            if let errorText = errorText {
                ErrorBanner(text: errorText)
                    .padding(.horizontal, 15)
                    .padding(.top, 8)
            }
            if loading && items.isEmpty {
                LoadingRow()
            } else if items.isEmpty {
                EmptyHint(icon: "doc.text", text: "这个目录是空的")
            } else {
                List {
                    ForEach(items) { item in
                        if item.isDir {
                            NavigationLink(destination: ScriptListView(path: item.path, title: item.name)) {
                                row(item, isDir: true)
                            }
                            .listRowInsets(EdgeInsets(top: 6, leading: 15, bottom: 6, trailing: 15))
                            .listRowBackground(Color.white)
                            .listRowSeparatorTint(QLTheme.separator)
                        } else {
                            NavigationLink(destination: ScriptEditorView(directory: path, file: item)) {
                                row(item, isDir: false)
                            }
                            .listRowInsets(EdgeInsets(top: 6, leading: 15, bottom: 6, trailing: 15))
                            .listRowBackground(Color.white)
                            .listRowSeparatorTint(QLTheme.separator)
                        }
                    }
                }
                .listStyle(.plain)
                .background(QLTheme.pageBackground)
            }
        }
        .background(QLTheme.pageBackground)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showAddMenu = true } label: { Image(systemName: "plus") }.foregroundColor(.white)
            }
        }
        .confirmationDialog("添加脚本", isPresented: $showAddMenu, titleVisibility: .visible) {
            Button("新建空白脚本") { showNew = true }
            Button("从本地文件导入") { openFileImporterSoon() }
            Button("从网络地址导入") { showRemote = true }
            Button("新建文件夹") { showFolder = true }
            Button("取消", role: .cancel) {}
        }
        .sheet(isPresented: $showNew) {
            NavigationView {
                ScriptEditorView(directory: path, file: nil, onDone: { Task { await load() } }, showsBack: false)
            }
            .environmentObject(app)
        }
        .sheet(isPresented: $showRemote) {
            NavigationView {
                ScriptRemoteImportView(directory: path, onDone: { Task { await load() } })
            }
            .environmentObject(app)
        }
        .sheet(isPresented: $showFolder) {
            NavigationView {
                ScriptNewFolderView(directory: path, onDone: { Task { await load() } })
            }
            .environmentObject(app)
        }
        .fileImporter(isPresented: $showFileImporter,
                      allowedContentTypes: [.item],
                      allowsMultipleSelection: false) { result in
            Task { await handleFileImport(result) }
        }
        .alert("导入结果", isPresented: Binding(get: { uploadMessage != nil },
                                              set: { if !$0 { uploadMessage = nil } })) {
            Button("好", role: .cancel) { uploadMessage = nil }
        } message: {
            Text(uploadMessage ?? "")
        }
        .refreshable { await load() }
        .task { await load() }
    }

    private func row(_ item: ScriptFile, isDir: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isDir ? "folder.fill" : "doc.text")
                .foregroundColor(isDir ? QLTheme.warning : QLTheme.primary)
            VStack(alignment: .leading, spacing: 2) {
                Text(item.name)
                    .font(.system(size: QLTheme.fs(15)))
                    .foregroundColor(QLTheme.title)
                    .lineLimit(1)
                if !item.mtime.isEmpty {
                    Text(item.mtime)
                        .font(.caption2)
                        .foregroundColor(QLTheme.desc)
                } else if !isDir && item.size > 0 {
                    Text(formatBytes(Double(item.size)))
                        .font(.caption2)
                        .foregroundColor(QLTheme.desc)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 11)
        .padding(.horizontal, 12)
        .background(QLTheme.cardBackground)
        .cornerRadius(10)
    }

    /// 关闭弹窗后再弹出文件选择器，避免两个系统弹窗同时出现
    private func openFileImporterSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) {
            showFileImporter = true
        }
    }

    @MainActor
    private func handleFileImport(_ result: Result<[URL], Error>) async {
        do {
            let urls = try result.get()
            guard let url = urls.first else { return }
            let (data, name) = try LocalFileReader.read(url)
            let targetName = name.isEmpty ? "uploaded_script.js" : name
            try await app.api.importScriptFile(directory: path, filename: targetName, data: data)
            uploadMessage = "已导入 \(targetName)"
            await load()
        } catch {
            uploadMessage = "导入失败：\(error.localizedDescription)"
        }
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
    var onDone: () -> Void = {}
    var showsBack: Bool = true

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
                        Text("文件名").foregroundColor(QLTheme.desc)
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
                    .font(.system(size: QLTheme.fs(13), design: .monospaced))
                    .disableAutocorrection(true)
                    .autocapitalization(.none)
                    .padding(.horizontal, 6)
            }
        }
        .background(QLTheme.pageBackground)
        .navigationTitle(isNew ? "新建脚本" : (file?.name ?? "脚本"))
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton(showsBack)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button {
                    Task { await save() }
                } label: {
                    if saving { ProgressView() } else { Text("保存") }
                }
                .foregroundColor(.white)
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
            onDone()
            dismiss()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        saving = false
    }
}
