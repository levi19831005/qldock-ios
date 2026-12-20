import SwiftUI
import UniformTypeIdentifiers

/// 脚本导入：本地文件 / 网络地址 / 新建文件夹
/// 面板侧接口：
///  - POST api/scripts（multipart，字段 file + filename + path）→ 上传文件
///  - POST api/scripts（JSON，字段 filename + path + content）→ 写入文本内容
///  - POST api/scripts（JSON，字段 filename + directory）→ 新建目录
struct ScriptRemoteImportView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    let directory: String
    let onDone: () -> Void

    @State private var urlText = ""
    @State private var filename = ""
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                QLCard {
                    VStack(alignment: .leading, spacing: 10) {
                        field("远程地址", placeholder: "https://raw.githubusercontent.com/xxx/yyy/zzz.sh", text: $urlText, keyboard: .URL)
                        Divider()
                        field("保存文件名（留空则自动取地址末尾）", placeholder: "zzz.sh", text: $filename)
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
                    Task { await download() }
                } label: {
                    HStack {
                        Spacer()
                        if loading { ProgressView().tint(.white) } else { Text("下载并保存").bold() }
                        Spacer()
                    }
                    .padding(.vertical, 13)
                    .background(QLTheme.primary)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .disabled(loading || urlText.isEmpty)

                Text("提示：远程地址需返回文件文本内容；同名文件会被覆盖。")
                    .font(.caption)
                    .foregroundColor(QLTheme.desc)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .navigationTitle("网络导入")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }.foregroundColor(.white)
            }
        }
    }

    private func field(_ title: String, placeholder: String, text: Binding<String>, keyboard: UIKeyboardType = .default) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(QLTheme.desc)
            TextField(placeholder, text: text)
                .font(.system(size: QLTheme.fs(15)))
                .keyboardType(keyboard)
                .autocapitalization(.none)
                .disableAutocorrection(true)
        }
    }

    @MainActor
    private func download() async {
        var raw = urlText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty else { return }
        if !raw.lowercased().hasPrefix("http://") && !raw.lowercased().hasPrefix("https://") {
            raw = "https://" + raw
        }
        guard let url = URL(string: raw) else {
            errorText = "请输入合法的远程地址"
            return
        }
        loading = true
        errorText = nil
        do {
            let (data, response) = try await URLSession.shared.data(from: url)
            let http = response as? HTTPURLResponse
            if let http, !(200..<300).contains(http.statusCode) {
                errorText = "下载失败：HTTP \(http.statusCode)"
                loading = false
                return
            }
            guard let content = String(data: data, encoding: .utf8) else {
                errorText = "该地址返回的不是文本文件"
                loading = false
                return
            }
            var name = filename.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.isEmpty {
                name = url.lastPathComponent.isEmpty ? "script.js" : url.lastPathComponent
            }
            try await app.api.saveScript(directory: directory, filename: name, content: content)
            onDone()
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
        loading = false
    }
}

/// 新建文件夹（面板 api/scripts 的 directory 字段）
struct ScriptNewFolderView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss

    let directory: String
    let onDone: () -> Void

    @State private var name = ""
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                QLCard {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("文件夹名称").font(.caption).foregroundColor(QLTheme.desc)
                        TextField("如 my_scripts", text: $name)
                            .font(.system(size: QLTheme.fs(15)))
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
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
                    Task { await create() }
                } label: {
                    HStack {
                        Spacer()
                        if loading { ProgressView().tint(.white) } else { Text("创建").bold() }
                        Spacer()
                    }
                    .padding(.vertical, 13)
                    .background(QLTheme.primary)
                    .foregroundColor(.white)
                    .cornerRadius(10)
                }
                .disabled(loading || name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .navigationTitle("新建文件夹")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }.foregroundColor(.white)
            }
        }
    }

    @MainActor
    private func create() async {
        loading = true
        errorText = nil
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await app.api.createScriptDirectory(directory: directory, name: n)
            onDone()
            dismiss()
        } catch {
            errorText = error.localizedDescription
        }
        loading = false
    }
}

/// 本地文件选择结果读取（安全作用域）
enum LocalFileReader {
    static func read(_ url: URL) throws -> (data: Data, name: String) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        let data = try Data(contentsOf: url)
        return (data, url.lastPathComponent)
    }
}
