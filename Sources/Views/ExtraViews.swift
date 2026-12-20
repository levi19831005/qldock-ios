import SwiftUI

// MARK: - 依赖管理（复刻旧客户端白色主题「依赖管理」页）

struct DependencyListView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.presentationMode) private var presentationMode
    @State private var all: [Dependency] = []
    @State private var search = ""
    @State private var tab = 0
    @State private var loading = false
    @State private var errorText: String?
    @State private var editMode = false
    @State private var selected = Set<Int>()
    @State private var showAdd = false
    @State private var pendingAction: String?
    @State private var hintMessage: String?

    private let tabs = ["NodeJS", "Python3", "Linux"]

    private var filtered: [Dependency] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all.filter { d in
            guard d.type == tab else { return false }
            if q.isEmpty { return true }
            return d.name.lowercased().contains(q) || d.remark.lowercased().contains(q)
        }
    }

    private var headerTitle: String {
        if editMode && !selected.isEmpty { return "当前选中 \(selected.count) 个依赖" }
        return "依赖管理"
    }

    private var allSelected: Bool {
        let list = filtered
        return !list.isEmpty && list.allSatisfy { selected.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            QLFlatHeader(
                title: headerTitle,
                leftSymbol: "chevron.left",
                onLeft: { presentationMode.wrappedValue.dismiss() },
                buttons: [
                    QLHeaderButton(text: editMode ? "完成" : "编辑", action: {
                        editMode.toggle()
                        selected.removeAll()
                        search = ""
                    }),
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
                                           showAdd = true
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
        .sheet(isPresented: $showAdd) {
            NavigationView {
                AddDependencyView(onDone: { Task { await load() } })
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
            EmptyHint(icon: "shippingbox", text: search.isEmpty ? "还没有依赖，点右上角 + 新增" : "没有匹配的依赖")
            Spacer()
        } else {
            List {
                ForEach(filtered) { dep in
                    row(dep)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if !editMode {
                                Button(role: .destructive) {
                                    Task { await remove(dep) }
                                } label: { Label("删除", systemImage: "trash") }
                                Button {
                                    Task { await reinstall(dep) }
                                } label: { Label("重新安装", systemImage: "arrow.clockwise") }
                                    .tint(QLTheme.success)
                            }
                        }
                }
            }
            .listStyle(.plain)
            .background(QLTheme.listBackground)
        }
    }

    private func row(_ dep: Dependency) -> some View {
        HStack(spacing: 0) {
            if editMode {
                Button {
                    toggleSelect(dep)
                } label: {
                    Image(systemName: selected.contains(dep.id) ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: QLTheme.fs(23)))
                        .foregroundColor(selected.contains(dep.id) ? QLTheme.primary : QLTheme.desc)
                        .frame(width: 25, height: 40)
                }
                .buttonStyle(.plain)
                .padding(.leading, 15)
                .frame(width: 40, alignment: .leading)
            }
            HStack(spacing: 0) {
                Text(dep.name)
                    .font(.system(size: QLTheme.fs(17)))
                    .foregroundColor(QLTheme.title)
                    .lineLimit(1)
                    .padding(.vertical, 10)
                Spacer().frame(width: 5)
                if dep.status == 1 {
                    QLTag(text: "已安装", color: QLTheme.primary)
                } else if dep.status == 2 {
                    QLTag(text: "安装失败", color: QLTheme.badgeRed)
                } else {
                    HStack(spacing: 3) {
                        ProgressView()
                            .progressViewStyle(CircularProgressViewStyle(tint: QLTheme.primary))
                            .scaleEffect(0.55)
                            .frame(width: 11, height: 11)
                        Text(dep.statusText)
                            .font(.system(size: 9))
                            .foregroundColor(QLTheme.primary)
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 3)
                    .frame(height: 16)
                    .background(QLTheme.primary.opacity(0.1))
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(QLTheme.primary, lineWidth: 1))
                    .cornerRadius(2)
                }
                Spacer(minLength: 8)
                Text(formatMessageTimeText(dep.created))
                    .font(.system(size: QLTheme.fs(12)))
                    .foregroundColor(QLTheme.desc)
                    .lineLimit(1)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 10)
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
            if editMode { toggleSelect(dep) }
        }
    }

    private var editActions: [(title: String, icon: String, tint: Color, run: () -> Void)] {
        [
            ("重新安装", "arrow.clockwise", QLTheme.desc, { askBatch("重新安装") }),
            ("删除", "trash.fill", QLTheme.danger, { askBatch("删除") })
        ]
    }

    private func toggleSelect(_ dep: Dependency) {
        if selected.contains(dep.id) {
            selected.remove(dep.id)
        } else {
            selected.insert(dep.id)
        }
    }

    private func askBatch(_ action: String) {
        if selected.isEmpty {
            hintMessage = "至少选择1个依赖"
            return
        }
        pendingAction = action
    }

    @MainActor
    private func executeBatch(_ action: String) async {
        let ids = Array(selected)
        guard !ids.isEmpty else { return }
        do {
            if action == "重新安装" {
                try await app.api.reinstallDependencies(ids: ids)
            } else {
                try await app.api.deleteDependencies(ids: ids)
            }
            editMode = false
            selected.removeAll()
            await load()
            if action == "重新安装" {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                await load()
            }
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
            all = try await app.api.fetchDependencies()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }

    @MainActor
    private func remove(_ dep: Dependency) async {
        do {
            try await app.api.deleteDependencies(ids: [dep.id])
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func reinstall(_ dep: Dependency) async {
        do {
            try await app.api.reinstallDependencies(ids: [dep.id])
            await load()
            try? await Task.sleep(nanoseconds: 1_200_000_000)
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }
}

/// 新增依赖（类型 + 名称，多个换行）
struct AddDependencyView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let onDone: () -> Void

    @State private var type = 0
    @State private var nameText = ""
    @State private var saving = false
    @State private var errorText: String?

    private let types = ["NodeJS", "Python3", "Linux"]

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                QLCard {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("依赖类型")
                            .font(.system(size: QLTheme.fs(15), weight: .semibold))
                            .foregroundColor(QLTheme.title)
                        HStack(spacing: 8) {
                            ForEach(types.indices, id: \.self) { i in
                                Button {
                                    type = i
                                } label: {
                                    Text(types[i])
                                        .font(.system(size: QLTheme.fs(14)))
                                        .foregroundColor(type == i ? .white : QLTheme.title)
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 9)
                                        .background(type == i ? QLTheme.primary : QLTheme.pageBackground)
                                        .cornerRadius(8)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(15)
                }

                QLCard {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("名称")
                            .font(.system(size: QLTheme.fs(15), weight: .semibold))
                            .foregroundColor(QLTheme.title)
                        TextEditor(text: $nameText)
                            .font(.system(size: QLTheme.fs(14), design: .monospaced))
                            .frame(minHeight: 130)
                            .autocapitalization(.none)
                            .disableAutocorrection(true)
                        Text("多个依赖请换行，每行一个")
                            .font(.caption)
                            .foregroundColor(QLTheme.desc)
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
                .disabled(saving || nameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("新增依赖")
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
        let names = nameText.split(whereSeparator: { $0 == "\n" || $0 == "\r" })
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        do {
            try await app.api.createDependencies(names: names, type: type)
            onDone()
            dismiss()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        saving = false
    }
}

// MARK: - 订阅管理

struct SubscriptionListView: View {
    @EnvironmentObject var app: AppState
    @State private var items: [Subscription] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var search = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                QLSearchBar(text: $search, placeholder: "搜索订阅")
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .background(QLTheme.pageBackground)

            if let errorText = errorText {
                ErrorBanner(text: errorText)
                    .padding(.horizontal, 15)
                    .padding(.top, 8)
            }

            Group {
                if loading && items.isEmpty {
                    LoadingRow()
                } else if items.isEmpty {
                    EmptyHint(icon: "arrow.down.circle", text: "还没有订阅")
                } else {
                    List {
                        ForEach(items) { sub in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(sub.name.isEmpty ? "未命名订阅" : sub.name)
                                        .font(.system(size: QLTheme.fs(15), weight: .medium))
                                        .foregroundColor(QLTheme.title)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    StatusBadge(text: sub.enabled ? "已启用" : "已禁用",
                                               color: sub.enabled ? QLTheme.primary : QLTheme.tabInactive)
                                }
                                if !sub.schedule.isEmpty {
                                    HStack(spacing: 4) {
                                        Image(systemName: "clock").font(.caption2)
                                        Text(sub.schedule).font(.caption)
                                    }
                                    .foregroundColor(QLTheme.desc)
                                }
                                if !sub.url.isEmpty {
                                    Text(sub.url)
                                        .font(.caption2)
                                        .foregroundColor(QLTheme.hint)
                                        .lineLimit(1)
                                }
                            }
                            .padding(.vertical, 10)
                            .padding(.horizontal, 12)
                            .background(QLTheme.cardBackground)
                            .cornerRadius(10)
                            .listRowInsets(EdgeInsets(top: 6, leading: 15, bottom: 6, trailing: 15))
                            .listRowBackground(Color.white)
                            .listRowSeparatorTint(QLTheme.separator)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                Button(role: .destructive) {
                                    Task { await remove(sub) }
                                } label: {
                                    Label("删除", systemImage: "trash")
                                }
                                Button {
                                    Task { await action(sub, "enable/disable") }
                                } label: {
                                    Label(sub.enabled ? "禁用" : "启用",
                                          systemImage: sub.enabled ? "pause.circle" : "play.circle")
                                }
                                .tint(QLTheme.purple)
                                Button {
                                    Task { await action(sub, "run") }
                                } label: {
                                    Label("运行", systemImage: "bolt.fill")
                                }
                                .tint(QLTheme.warning)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .background(QLTheme.pageBackground)
                }
            }
        }
        .background(QLTheme.pageBackground)
        .navigationTitle("订阅管理")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .refreshable { await load() }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard app.isLoggedIn else { return }
        loading = true
        errorText = nil
        do {
            items = try await app.api.fetchSubscriptions(search: search)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }

    @MainActor
    private func action(_ sub: Subscription, _ name: String) async {
        do {
            try await app.api.subscriptionAction(name == "enable/disable" ? (sub.enabled ? "disable" : "enable") : name,
                                                ids: [sub.id])
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func remove(_ sub: Subscription) async {
        do {
            try await app.api.deleteSubscriptions(ids: [sub.id])
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }
}

// MARK: - 任务日志（面板日志目录树）

struct LogListView: View {
    @EnvironmentObject var app: AppState
    @State private var dirs: [LogDir] = []
    @State private var expanded = Set<String>()
    @State private var search = ""
    @State private var loading = false
    @State private var errorText: String?

    private var filteredDirs: [LogDir] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return dirs }
        return dirs.compactMap { d in
            let files = d.files.filter { $0.name.lowercased().contains(q) }
            if d.name.lowercased().contains(q) || !files.isEmpty {
                return LogDir(name: d.name, files: files.isEmpty ? d.files : files)
            }
            return nil
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                QLSearchBar(text: $search, placeholder: "搜索日志")
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
            .background(QLTheme.pageBackground)

            if let errorText = errorText, dirs.isEmpty {
                ErrorBanner(text: errorText)
                    .padding(.horizontal, 15)
                    .padding(.top, 8)
                Spacer()
            } else if loading && dirs.isEmpty {
                Spacer()
                ProgressView()
                Spacer()
            } else if filteredDirs.isEmpty {
                Spacer()
                EmptyHint(icon: "list.clipboard", text: "没有日志文件")
                Spacer()
            } else {
                List {
                    ForEach(filteredDirs) { dir in
                        DisclosureGroup(isExpanded: Binding(
                            get: { expanded.contains(dir.name) || !search.isEmpty },
                            set: { open in
                                if open { expanded.insert(dir.name) } else { expanded.remove(dir.name) }
                            })) {
                            if dir.files.isEmpty {
                                Text("这个目录里没有日志文件")
                                    .font(.system(size: QLTheme.fs(13)))
                                    .foregroundColor(QLTheme.desc)
                            } else {
                                ForEach(dir.files) { f in
                                    NavigationLink(destination: LogDetailView(dir: f.dir, file: f.name)) {
                                        Text(f.name)
                                            .font(.system(size: QLTheme.fs(14)))
                                            .foregroundColor(QLTheme.title)
                                            .lineLimit(1)
                                    }
                                }
                            }
                        } label: {
                            HStack(spacing: 8) {
                                Image(systemName: "folder.fill")
                                    .foregroundColor(QLTheme.primary)
                                Text(dir.name)
                                    .font(.system(size: QLTheme.fs(16)))
                                    .foregroundColor(QLTheme.title)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                Text("\(dir.files.count)")
                                    .font(.system(size: QLTheme.fs(12)))
                                    .foregroundColor(QLTheme.desc)
                            }
                        }
                        .listRowBackground(QLTheme.cardBackground)
                    }
                }
                .listStyle(.plain)
                .background(QLTheme.pageBackground)
            }
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle("任务日志")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .task { await load() }
    }

    @MainActor
    private func load() async {
        guard app.isLoggedIn else { return }
        loading = true
        errorText = nil
        do {
            dirs = try await app.api.fetchLogDirs()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }
}

struct LogDetailView: View {
    @EnvironmentObject var app: AppState
    let dir: String
    let file: String
    @State private var content = ""
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let errorText = errorText {
                    ErrorBanner(text: errorText).padding(.bottom, 8)
                }
                Text(content.isEmpty ? (loading ? "" : "暂无日志内容") : content)
                    .font(.system(size: QLTheme.fs(12), design: .monospaced))
                    .foregroundColor(QLTheme.title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle(file)
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { Task { await load() } } label: { Image(systemName: "arrow.clockwise") }.foregroundColor(.white)
            }
        }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        loading = true
        errorText = nil
        do {
            content = try await app.api.fetchLogContent(path: dir, file: file)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }
}

// MARK: - 登录日志

struct LoginLogView: View {
    @EnvironmentObject var app: AppState
    @State private var rows: [[String: Any]] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        Group {
            if loading && rows.isEmpty {
                LoadingRow()
            } else if rows.isEmpty {
                EmptyHint(icon: "person.badge.clock", text: "没有登录记录")
            } else {
                List {
                    ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 6) {
                                Text(J.str(J.first(row, ["address", "ip"])).isEmpty
                                     ? "未知地址" : J.str(J.first(row, ["address", "ip"])))
                                    .font(.system(size: QLTheme.fs(15), weight: .medium))
                                    .foregroundColor(QLTheme.title)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                let status = J.int(J.first(row, ["status"]))
                                // 面板 LoginStatus 枚举：0 = success，1 = fail
                                StatusBadge(text: status == 1 ? "失败" : "成功",
                                           color: status == 1 ? QLTheme.danger : QLTheme.primary)
                            }
                            Text(timeText(row))
                                .font(.caption)
                                .foregroundColor(QLTheme.desc)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 12)
                        .background(QLTheme.cardBackground)
                        .cornerRadius(10)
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
        .navigationTitle("登录日志")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .refreshable { await load() }
        .task { await load() }
    }

    private func timeText(_ row: [String: Any]) -> String {
        let ts = J.first(row, ["timestamp", "time", "createdAt"])
        if let n = ts as? NSNumber, n.doubleValue > 1_000_000_000_000 {
            return formatEpochMs(n.doubleValue)
        }
        let text = J.str(ts)
        return text.isEmpty ? "—" : text.replacingOccurrences(of: "T", with: " ")
    }

    @MainActor
    private func load() async {
        guard app.isLoggedIn else { return }
        loading = true
        errorText = nil
        do {
            rows = try await app.api.fetchLoginLog()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }
}
