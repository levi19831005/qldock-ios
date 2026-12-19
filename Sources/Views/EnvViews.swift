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
        VStack(spacing: 0) {
            searchBar
            if let errorText = errorText {
                ErrorBanner(text: errorText)
                    .padding(.horizontal, 15)
                    .padding(.top, 8)
            }
            listBody
        }
        .background(QLTheme.pageBackground)
        .navigationTitle("环境变量")
        .navigationBarTitleDisplayMode(.inline)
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

    private var searchBar: some View {
        HStack {
            QLSearchBar(text: $search, placeholder: "搜索变量名或备注")
        }
        .padding(.horizontal, 15)
        .padding(.vertical, 8)
        .background(QLTheme.pageBackground)
        .onChange(of: search) { newValue in
            Task {
                try? await Task.sleep(nanoseconds: 350_000_000)
                if newValue == search { await load(search: newValue) }
            }
        }
    }

    @ViewBuilder
    private var listBody: some View {
        if loading && envs.isEmpty {
            LoadingRow()
        } else if envs.isEmpty {
            EmptyHint(icon: "list.bullet.rectangle",
                      text: search.isEmpty ? "还没有环境变量，点右上角 + 新增" : "没有匹配的变量")
        } else {
            List {
                ForEach(envs) { env in
                    Button {
                        editorRoute = EnvRoute(env: env)
                    } label: {
                        EnvRow(env: env)
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets(top: 6, leading: 15, bottom: 6, trailing: 15))
                    .listRowBackground(Color.white)
                    .listRowSeparatorTint(QLTheme.separator)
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
                        .tint(QLTheme.purple)
                    }
                }
                if !envs.isEmpty {
                    Text("共 \(envs.count) 条变量")
                        .font(.caption)
                        .foregroundColor(QLTheme.desc)
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                }
            }
            .listStyle(.plain)
            .background(QLTheme.pageBackground)
        }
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
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(QLTheme.title)
                    .lineLimit(1)
                Spacer(minLength: 4)
                StatusBadge(text: env.enabled ? "已启用" : "已禁用",
                           color: env.enabled ? QLTheme.primary : QLTheme.tabInactive)
            }
            Text(env.value.replacingOccurrences(of: "\n", with: " "))
                .font(.caption)
                .foregroundColor(QLTheme.desc)
                .lineLimit(2)
            if !env.remarks.isEmpty {
                Text(env.remarks)
                    .font(.caption2)
                    .foregroundColor(QLTheme.hint)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(QLTheme.cardBackground)
        .cornerRadius(10)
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
        ScrollView {
            VStack(spacing: 12) {
                QLCard {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("变量名（如 JD_COOKIE）").font(.caption).foregroundColor(QLTheme.desc)
                            TextField("", text: $name)
                                .font(.system(size: 15))
                                .autocapitalization(.allCharacters)
                                .disableAutocorrection(true)
                        }
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            Text("变量值").font(.caption).foregroundColor(QLTheme.desc)
                            TextEditor(text: $value)
                                .font(.system(size: 13, design: .monospaced))
                                .frame(minHeight: 140)
                        }
                        Divider()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("备注（可留空）").font(.caption).foregroundColor(QLTheme.desc)
                            TextField("", text: $remarks)
                                .font(.system(size: 15))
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
                .disabled(saving || name.isEmpty || value.isEmpty)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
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
