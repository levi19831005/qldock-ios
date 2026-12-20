import SwiftUI

// MARK: - 依赖管理

struct DependencyListView: View {
    @EnvironmentObject var app: AppState
    @State private var items: [Dependency] = []
    @State private var loading = false
    @State private var errorText: String?
    @State private var search = ""

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                QLSearchBar(text: $search, placeholder: "搜索依赖")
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
                    EmptyHint(icon: "shippingbox", text: "还没有依赖")
                } else {
                    List {
                        ForEach(items) { dep in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(dep.name)
                                        .font(.system(size: QLTheme.fs(15), weight: .medium))
                                        .foregroundColor(QLTheme.title)
                                        .lineLimit(1)
                                    Spacer(minLength: 4)
                                    StatusBadge(text: dep.typeText, color: QLTheme.primary)
                                    StatusBadge(text: dep.statusText,
                                               color: dep.status == 1 ? QLTheme.primary : QLTheme.tabInactive)
                                }
                                if !dep.remark.isEmpty {
                                    Text(dep.remark)
                                        .font(.caption)
                                        .foregroundColor(QLTheme.desc)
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
                                    Task { await remove(dep) }
                                } label: {
                                    Label("卸载", systemImage: "trash")
                                }
                                Button {
                                    Task { await reinstall(dep) }
                                } label: {
                                    Label("重装", systemImage: "arrow.clockwise")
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
        .navigationTitle("依赖管理")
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
            items = try await app.api.fetchDependencies(search: search)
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
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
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

// MARK: - 任务日志（面板日志目录）

struct LogListView: View {
    @EnvironmentObject var app: AppState
    @State private var items: [ScriptFile] = []
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        Group {
            if loading && items.isEmpty {
                LoadingRow()
            } else if items.isEmpty {
                EmptyHint(icon: "list.clipboard", text: "没有日志文件")
            } else {
                List {
                    ForEach(items) { item in
                        NavigationLink(destination: LogDetailView(path: item.path, file: item.name)) {
                            HStack(spacing: 10) {
                                Image(systemName: "doc.plaintext")
                                    .foregroundColor(QLTheme.primary)
                                Text(item.name)
                                    .font(.system(size: QLTheme.fs(15)))
                                    .foregroundColor(QLTheme.title)
                                    .lineLimit(1)
                                Spacer()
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
        .navigationTitle("任务日志")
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
            items = try await app.api.fetchLogs()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }
}

struct LogDetailView: View {
    @EnvironmentObject var app: AppState
    let path: String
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
        .background(QLTheme.pageBackground)
        .navigationTitle(file)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    @MainActor
    private func load() async {
        loading = true
        errorText = nil
        do {
            let dir = (path as NSString).deletingLastPathComponent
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
