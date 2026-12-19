import SwiftUI

struct EnvRoute: Identifiable {
    let id = UUID()
    let env: EnvVar?
}

struct EnvListView: View {
    @EnvironmentObject var app: AppState
    @State private var envs: [EnvVar] = []
    @State private var search = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var editorRoute: EnvRoute?

    var body: some View {
        List {
            if let errorText = errorText {
                Section { ErrorBanner(text: errorText) }
            }

            Section(footer: Text(envs.isEmpty ? "" : "共 \(envs.count) 条变量")) {
                if loading && envs.isEmpty {
                    LoadingRow()
                } else if envs.isEmpty {
                    EmptyHint(icon: "list.bullet.rectangle",
                              text: search.isEmpty ? "还没有环境变量，点右上角 + 新增" : "没有匹配的变量")
                } else {
                    ForEach(envs) { env in
                        Button {
                            editorRoute = EnvRoute(env: env)
                        } label: {
                            EnvRow(env: env)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button(role: .destructive) {
                                Task { await delete(env) }
                            } label: {
                                Label("删除", systemImage: "trash")
                            }
                            Button {
                                Task { await toggle(env) }
                            } label: {
                                Label(env.enabled ? "禁用" : "启用",
                                      systemImage: env.enabled ? "pause.circle" : "play.circle")
                            }
                            .tint(env.enabled ? .orange : .green)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $search, prompt: "搜索变量名或备注")
        .onChange(of: search) { newValue in
            Task {
                try? await Task.sleep(nanoseconds: 350_000_000)
                if newValue == search { await load(search: newValue) }
            }
        }
        .navigationTitle("环境变量")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { editorRoute = EnvRoute(env: nil) } label: { Image(systemName: "plus") }
            }
        }
        .sheet(item: $editorRoute, onDismiss: { Task { await load() } }) { route in
            NavigationView {
                EnvEditorView(env: route.env)
            }
            .environmentObject(app)
        }
        .refreshable { await load() }
        .task { await load() }
    }

    @MainActor
    private func load(search: String? = nil) async {
        guard app.isLoggedIn else { return }
        loading = true
        errorText = nil
        do {
            envs = try await app.api.fetchEnvs(search: search ?? self.search)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }

    @MainActor
    private func toggle(_ env: EnvVar) async {
        do {
            try await app.api.envAction(env.enabled ? "disable" : "enable", ids: [env.id])
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func delete(_ env: EnvVar) async {
        do {
            try await app.api.deleteEnvs(ids: [env.id])
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }
}

struct EnvRow: View {
    let env: EnvVar

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Text(env.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                StatusBadge(text: env.enabled ? "已启用" : "已禁用", color: env.enabled ? .green : .gray)
            }
            Text(env.value.replacingOccurrences(of: "\n", with: " "))
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(2)
            if !env.remarks.isEmpty {
                Text(env.remarks)
                    .font(.caption2)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 2)
    }
}

struct EnvEditorView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let env: EnvVar?

    @State private var name = ""
    @State private var value = ""
    @State private var remarks = ""
    @State private var saving = false
    @State private var errorText: String?
    @State private var loaded = false

    var body: some View {
        Form {
            Section(header: Text("变量")) {
                TextField("变量名，如 JD_COOKIE", text: $name)
                    .autocapitalization(.allCharacters)
                    .disableAutocorrection(true)
                VStack(alignment: .leading, spacing: 6) {
                    Text("变量值").font(.caption).foregroundColor(.secondary)
                    TextEditor(text: $value)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 140)
                }
                TextField("备注（可留空）", text: $remarks)
            }

            if let errorText = errorText {
                Section { ErrorBanner(text: errorText) }
            }

            Section {
                Button {
                    Task { await save() }
                } label: {
                    HStack {
                        Spacer()
                        if saving { ProgressView() } else { Text("保存").bold() }
                        Spacer()
                    }
                }
                .disabled(saving || name.isEmpty || value.isEmpty)
            }

            Section(footer: Text("变量值会以明文提交到面板，修改后相关脚本下次运行生效。")) { EmptyView() }
        }
        .navigationTitle(env == nil ? "新增变量" : "编辑变量")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let env = env {
                name = env.name
                value = env.value
                remarks = env.remarks
            }
        }
    }

    @MainActor
    private func save() async {
        saving = true
        errorText = nil
        var e = env ?? EnvVar(id: 0, name: "", value: "", remarks: "")
        e.name = name
        e.value = value
        e.remarks = remarks
        do {
            try await app.api.saveEnv(e)
            dismiss()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        saving = false
    }
}
