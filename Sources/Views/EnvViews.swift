import SwiftUI

struct EnvRoute: Identifiable {
    let id = UUID()
    let env: EnvVar?
}

/// 环境变量列表（复刻旧客户端白色主题「环境变量」页）
struct EnvListView: View {
    @EnvironmentObject var app: AppState
    @State private var all: [EnvVar] = []
    @State private var search = ""
    @State private var tab = 0
    @State private var loading = false
    @State private var errorText: String?
    @State private var editorRoute: EnvRoute?

    // 编辑模式
    @State private var editMode = false
    @State private var selected = Set<Int>()
    @State private var pendingAction: String?
    @State private var hintMessage: String?

    private let tabs = ["全部", "已启用", "已禁用"]

    private var filtered: [EnvVar] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all.filter { e in
            if !q.isEmpty {
                let hit = e.name.lowercased().contains(q)
                    || e.value.lowercased().contains(q)
                    || e.remarks.lowercased().contains(q)
                if !hit { return false }
            }
            switch tab {
            case 1: return e.enabled
            case 2: return !e.enabled
            default: return true
            }
        }
    }

    private var headerTitle: String {
        if editMode && !selected.isEmpty { return "当前选中 \(selected.count) 个变量" }
        return "环境变量"
    }

    private var allSelected: Bool {
        let list = filtered
        return !list.isEmpty && list.allSatisfy { selected.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            QLFlatHeader(
                title: headerTitle,
                leftText: editMode ? "完成" : "编辑",
                onLeft: {
                    editMode.toggle()
                    selected.removeAll()
                },
                buttons: [
                    QLHeaderButton(text: editMode ? (allSelected ? "全不选" : "全选") : nil,
                                   symbol: editMode ? nil : "plus",
                                   action: {
                                       if editMode {
                                           if allSelected {
                                               selected.removeAll()
                                           } else {
                                               selected = Set(filtered.map { $0.id })
                                           }
                                       } else {
                                           editorRoute = EnvRoute(env: nil)
                                       }
                                   })
                ]
            )
            QLSearchCell(text: $search)
            QLSegmentedControl(items: tabs, selection: $tab)
            content
        }
        .background(QLTheme.listBackground.ignoresSafeArea())
        .overlay(alignment: .bottom) {
            if editMode {
                QLEditActionBar(actions: editActions)
            }
        }
        .navigationBarHidden(true)
        .sheet(item: $editorRoute, onDismiss: { Task { await load() } }) { route in
            NavigationView {
                EnvEditorView(env: route.env)
            }
            .environmentObject(app)
        }
        .alert("提示", isPresented: Binding(get: { hintMessage != nil }, set: { if !$0 { hintMessage = nil } })) {
            Button("好", role: .cancel) { hintMessage = nil }
        } message: {
            Text(hintMessage ?? "")
        }
        .confirmationDialog("确认\(pendingAction ?? "")",
                            isPresented: Binding(get: { pendingAction != nil }, set: { if !$0 { pendingAction = nil } }),
                            titleVisibility: .visible) {
            Button("确定") {
                if let action = pendingAction { Task { await executeBatch(action) } }
                pendingAction = nil
            }
            Button("取消", role: .cancel) { pendingAction = nil }
        } message: {
            Text("确认\(pendingAction ?? "")吗")
        }
        .task { await load() }
    }

    @ViewBuilder
    private var content: some View {
        if let errorText = errorText, all.isEmpty {
            ErrorBanner(text: errorText)
                .padding(.horizontal, 15)
                .padding(.top, 10)
            Spacer()
        } else if loading && all.isEmpty {
            Spacer()
            ProgressView()
            Spacer()
        } else if filtered.isEmpty {
            Spacer()
            EmptyHint(icon: "list.bullet.rectangle",
                      text: search.isEmpty ? (tab == 2 ? "没有已禁用的变量" : (tab == 1 ? "没有已启用的变量" : "还没有环境变量，点右上角 + 新增")) : "没有匹配的变量")
            Spacer()
        } else {
            List {
                ForEach(filtered) { env in
                    row(env, index: filtered.firstIndex(where: { $0.id == env.id }) ?? 0)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if !editMode {
                                Button(role: .destructive) {
                                    Task { await delete(env) }
                                } label: { Label("删除", systemImage: "trash") }
                                Button {
                                    Task { await toggle(env) }
                                } label: {
                                    Label(env.enabled ? "禁用" : "启用",
                                          systemImage: env.enabled ? "slash.circle" : "checkmark.circle")
                                }
                                .tint(QLTheme.purple)
                                Button {
                                    editorRoute = EnvRoute(env: env)
                                } label: { Label("编辑", systemImage: "pencil") }
                                    .tint(QLTheme.success)
                            }
                        }
                }
            }
            .listStyle(.plain)
            .background(QLTheme.listBackground)
        }
    }

    private func row(_ env: EnvVar, index: Int) -> some View {
        HStack(spacing: 0) {
            if editMode {
                Button {
                    toggleSelect(env)
                } label: {
                    Image(systemName: selected.contains(env.id) ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: QLTheme.fs(23)))
                        .foregroundColor(selected.contains(env.id) ? QLTheme.primary : QLTheme.desc)
                        .frame(width: 25, height: 40)
                }
                .buttonStyle(.plain)
                .padding(.leading, 15)
                .frame(width: 40, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 15) {
                HStack(spacing: 0) {
                    Text("\(index + 1)")
                        .font(.system(size: QLTheme.fs(12)))
                        .foregroundColor(QLTheme.desc)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .overlay(RoundedRectangle(cornerRadius: 3).stroke(QLTheme.desc, lineWidth: 1))
                    Spacer().frame(width: 5)
                    HStack(spacing: 0) {
                        Text(env.name)
                            .font(.system(size: QLTheme.fs(16)))
                            .foregroundColor(QLTheme.title)
                            .lineLimit(1)
                        if !env.remarks.isEmpty {
                            Text("(\(env.remarks))")
                                .font(.system(size: QLTheme.fs(14)))
                                .foregroundColor(QLTheme.desc)
                                .lineLimit(1)
                        }
                    }
                    .frame(maxWidth: UIScreen.main.bounds.width * 0.46, alignment: .leading)
                    Spacer().frame(width: 7)
                    if env.enabled {
                        QLTag(text: "已启用", color: QLTheme.primary)
                    } else {
                        QLTag(text: "已禁用", color: QLTheme.badgeRed)
                    }
                    Spacer(minLength: 15)
                    Text(formatMessageTimeText(env.updatedAt.isEmpty ? env.createdAt : env.updatedAt))
                        .font(.system(size: QLTheme.fs(12)))
                        .foregroundColor(QLTheme.desc)
                        .lineLimit(1)
                }
                Text(env.value.replacingOccurrences(of: "\n", with: " "))
                    .font(.system(size: QLTheme.fs(12)))
                    .foregroundColor(QLTheme.desc)
                    .lineLimit(1)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(QLTheme.listBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(QLTheme.rowDivider)
                .frame(height: 0.5)
                .padding(.leading, editMode ? 55 : 15)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if editMode {
                toggleSelect(env)
            } else {
                editorRoute = EnvRoute(env: env)
            }
        }
    }

    private var editActions: [(title: String, icon: String, tint: Color, run: () -> Void)] {
        [
            ("启用", "checkmark.circle", QLTheme.desc, { askBatch("启用") }),
            ("禁用", "slash.circle", QLTheme.desc, { askBatch("禁用") }),
            ("删除", "trash.fill", QLTheme.danger, { askBatch("删除") })
        ]
    }

    private func toggleSelect(_ env: EnvVar) {
        if selected.contains(env.id) {
            selected.remove(env.id)
        } else {
            selected.insert(env.id)
        }
    }

    private func askBatch(_ action: String) {
        if selected.isEmpty {
            hintMessage = "至少选择1个变量"
            return
        }
        pendingAction = action
    }

    @MainActor
    private func executeBatch(_ action: String) async {
        let ids = Array(selected)
        guard !ids.isEmpty else { return }
        do {
            switch action {
            case "启用": try await app.api.envAction("enable", ids: ids)
            case "禁用": try await app.api.envAction("disable", ids: ids)
            case "删除": try await app.api.deleteEnvs(ids: ids)
            default: break
            }
            editMode = false
            selected.removeAll()
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            hintMessage = error.localizedDescription
        }
    }

    @MainActor
    private func load() async {
        guard app.isLoggedIn else { return }
        if all.isEmpty { loading = true }
        errorText = nil
        do {
            all = try await app.api.fetchEnvs()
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
                                .font(.system(size: QLTheme.fs(15)))
                                .autocapitalization(.allCharacters)
                                .disableAutocorrection(true)
                        }
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            Text("变量值").font(.caption).foregroundColor(QLTheme.desc)
                            TextEditor(text: $value)
                                .font(.system(size: QLTheme.fs(13), design: .monospaced))
                                .frame(minHeight: 140)
                        }
                        Divider()
                        VStack(alignment: .leading, spacing: 4) {
                            Text("备注（可留空）").font(.caption).foregroundColor(QLTheme.desc)
                            TextField("", text: $remarks)
                                .font(.system(size: QLTheme.fs(15)))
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
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle(env == nil ? "新增变量" : "编辑变量")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }.foregroundColor(.white)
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
