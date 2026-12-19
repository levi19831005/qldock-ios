import SwiftUI

// MARK: - 列表

struct CronListView: View {
    @EnvironmentObject var app: AppState
    @State private var crons: [Cron] = []
    @State private var total = 0
    @State private var search = ""
    @State private var loading = false
    @State private var errorText: String?
    @State private var showNew = false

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
        .navigationTitle("定时任务")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { showNew = true } label: { Image(systemName: "plus") }
            }
        }
        .sheet(isPresented: $showNew) {
            NavigationView {
                CronEditorView(cron: nil, onDone: { Task { await load() } })
            }
            .environmentObject(app)
        }
        .refreshable { await load() }
        .task { await load() }
    }

    private var searchBar: some View {
        HStack {
            QLSearchBar(text: $search, placeholder: "搜索任务名称或命令")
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
        if loading && crons.isEmpty {
            LoadingRow()
        } else if crons.isEmpty {
            EmptyHint(icon: "clock", text: search.isEmpty ? "还没有任务，点右上角 + 新建" : "没有匹配的任务")
        } else {
            List {
                ForEach(crons) { cron in
                    NavigationLink(destination: CronDetailView(cron: cron, onChanged: { Task { await load() } })) {
                        CronRow(cron: cron)
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 15, bottom: 6, trailing: 15))
                    .listRowBackground(Color.white)
                    .listRowSeparatorTint(QLTheme.separator)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                        Button(role: .destructive) {
                            Task { await delete(cron) }
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        Button {
                            Task { await toggle(cron) }
                        } label: {
                            Label(cron.enabled ? "禁用" : "启用",
                                  systemImage: cron.enabled ? "pause.circle" : "play.circle")
                        }
                        .tint(QLTheme.purple)
                        Button {
                            Task { await run(cron) }
                        } label: {
                            Label("运行", systemImage: "bolt.fill")
                        }
                        .tint(QLTheme.warning)
                    }
                }
                if !crons.isEmpty {
                    Text("共 \(total > 0 ? total : crons.count) 个任务")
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
            let res = try await app.api.fetchCrons(search: search ?? self.search)
            crons = res.items
            total = res.total
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }

    @MainActor
    private func toggle(_ cron: Cron) async {
        do {
            try await app.api.cronAction(cron.enabled ? "disable" : "enable", ids: [cron.id])
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func run(_ cron: Cron) async {
        do {
            try await app.api.cronAction("run", ids: [cron.id])
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func delete(_ cron: Cron) async {
        do {
            try await app.api.deleteCrons(ids: [cron.id])
            await load()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }
}

struct CronRow: View {
    let cron: Cron

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                if cron.isPinned {
                    Image(systemName: "pin.fill")
                        .font(.caption2)
                        .foregroundColor(QLTheme.primary)
                }
                Text(cron.name.isEmpty ? "未命名任务" : cron.name)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundColor(QLTheme.title)
                    .lineLimit(1)
                Spacer(minLength: 4)
                StatusBadge(text: cron.statusText, color: cron.enabled ? QLTheme.primary : QLTheme.tabInactive)
            }
            if !cron.schedule.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "clock").font(.caption2)
                    Text(cron.schedule).font(.caption)
                }
                .foregroundColor(QLTheme.desc)
            }
            Text(cron.command)
                .font(.caption)
                .foregroundColor(QLTheme.desc)
                .lineLimit(1)
            if !cron.labels.isEmpty {
                HStack(spacing: 4) {
                    ForEach(cron.labels.prefix(3), id: \.self) { label in
                        StatusBadge(text: label, color: QLTheme.primary)
                    }
                }
            }
        }
        .padding(.vertical, 10)
        .padding(.horizontal, 12)
        .background(QLTheme.cardBackground)
        .cornerRadius(10)
    }
}

// MARK: - 详情

struct CronDetailView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    @State private var cron: Cron
    @State private var loading = false
    @State private var message: String?
    @State private var showEditor = false
    var onChanged: () -> Void = {}

    init(cron: Cron, onChanged: @escaping () -> Void = {}) {
        _cron = State(initialValue: cron)
        self.onChanged = onChanged
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                infoCard
                if let message = message {
                    ErrorBanner(text: message)
                        .padding(12)
                        .background(QLTheme.cardBackground)
                        .cornerRadius(10)
                }
                actionCard
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .navigationTitle("任务详情")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("编辑") { showEditor = true }
            }
        }
        .sheet(isPresented: $showEditor) {
            NavigationView {
                CronEditorView(cron: cron, onDone: {
                    Task { await reload() }
                    onChanged()
                })
            }
            .environmentObject(app)
        }
        .task { await reload() }
    }

    private var infoCard: some View {
        QLCard {
            VStack(spacing: 10) {
                InfoRow(title: "名称", value: cron.name)
                InfoRow(title: "状态", value: cron.statusText)
                InfoRow(title: "定时规则", value: cron.schedule.isEmpty ? "未设置（仅手动）" : cron.schedule)
                InfoRow(title: "命令", value: cron.command)
                if !cron.labels.isEmpty {
                    InfoRow(title: "标签", value: cron.labels.joined(separator: "、"))
                }
                InfoRow(title: "上次运行", value: formatTime(cron.lastExecutionTime))
                InfoRow(title: "创建时间", value: formatTime(cron.createdAt))
                InfoRow(title: "日志路径", value: cron.logPath)
            }
            .padding(15)
        }
    }

    private var actionCard: some View {
        QLCard {
            VStack(spacing: 0) {
                actionRow("立即运行", "bolt.fill") { Task { await action("run") } }
                QLDivider(inset: 15)
                actionRow("停止任务", "stop.fill") { Task { await action("stop") } }
                QLDivider(inset: 15)
                actionRow(cron.enabled ? "禁用任务" : "启用任务",
                          cron.enabled ? "pause.circle" : "play.circle") {
                    Task { await action(cron.enabled ? "disable" : "enable") }
                }
                QLDivider(inset: 15)
                actionRow(cron.isPinned ? "取消置顶" : "置顶", "pin") {
                    Task { await action(cron.isPinned ? "unpin" : "pin") }
                }
                QLDivider(inset: 15)
                NavigationLink(destination: CronLogView(cronID: cron.id, name: cron.name)) {
                    HStack {
                        Image(systemName: "doc.plaintext")
                            .foregroundColor(QLTheme.primary)
                            .frame(width: 24)
                        Text("查看日志").foregroundColor(QLTheme.title)
                        Spacer()
                        Image(systemName: "chevron.right")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(QLTheme.hint)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
                QLDivider(inset: 15)
                actionRow("删除任务", "trash", tint: QLTheme.danger) { Task { await deleteCron() } }
            }
        }
    }

    private func actionRow(_ title: String, _ icon: String, tint: Color = QLTheme.primary,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: icon).foregroundColor(tint).frame(width: 24)
                Text(title).foregroundColor(tint)
                Spacer()
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @MainActor
    private func reload() async {
        do {
            if let json = try await app.api.fetchCron(id: cron.id) {
                cron = Cron(json: json)
            }
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
        }
    }

    private func actionTitle(_ name: String) -> String {
        switch name {
        case "run": return "立即运行"
        case "stop": return "停止任务"
        case "enable": return "启用任务"
        case "disable": return "禁用任务"
        case "pin": return "置顶"
        case "unpin": return "取消置顶"
        default: return name
        }
    }

    @MainActor
    private func action(_ name: String) async {
        loading = true
        message = nil
        do {
            try await app.api.cronAction(name, ids: [cron.id])
            message = "已发送「\(actionTitle(name))」"
            await reload()
            onChanged()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            message = error.localizedDescription
        }
        loading = false
    }

    @MainActor
    private func deleteCron() async {
        do {
            try await app.api.deleteCrons(ids: [cron.id])
            onChanged()
            dismiss()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            message = error.localizedDescription
        }
    }
}

// MARK: - 编辑 / 新建

struct CronEditorView: View {
    @EnvironmentObject var app: AppState
    @Environment(\.dismiss) private var dismiss
    let cron: Cron?
    let onDone: () -> Void

    private struct CronPreset: Identifiable {
        let id = UUID()
        let title: String
        let value: String
    }

    private let cronPresets: [CronPreset] = [
        CronPreset(title: "每分钟", value: "* * * * *"),
        CronPreset(title: "每 5 分钟", value: "*/5 * * * *"),
        CronPreset(title: "每 30 分钟", value: "*/30 * * * *"),
        CronPreset(title: "每小时", value: "0 * * * *"),
        CronPreset(title: "每天 8 点", value: "0 8 * * *"),
        CronPreset(title: "每周一 0 点", value: "0 0 * * 1"),
        CronPreset(title: "每月 1 号 0 点", value: "0 0 1 * *")
    ]

    @State private var name = ""
    @State private var command = ""
    @State private var schedule = ""
    @State private var labels = ""
    @State private var saving = false
    @State private var errorText: String?
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                QLCard {
                    VStack(alignment: .leading, spacing: 10) {
                        field("任务名称", text: $name)
                        Divider()
                        VStack(alignment: .leading, spacing: 6) {
                            Text("执行命令").font(.caption).foregroundColor(QLTheme.desc)
                            TextEditor(text: $command)
                                .font(.system(size: 13, design: .monospaced))
                                .frame(minHeight: 96)
                        }
                        Divider()
                        field("定时规则（必填，如 0 8 * * *）", text: $schedule)
                        Divider()
                        field("标签（逗号分隔，可留空）", text: $labels)
                    }
                    .padding(15)
                }

                QLCard {
                    VStack(alignment: .leading, spacing: 0) {
                        Text("常用定时规则")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundColor(QLTheme.title)
                            .padding(.bottom, 8)
                        ForEach(cronPresets, id: \.title) { item in
                            Button {
                                schedule = item.value
                            } label: {
                                HStack {
                                    Text(item.title).font(.system(size: 15)).foregroundColor(QLTheme.title)
                                    Spacer()
                                    Text(item.value)
                                        .font(.system(size: 13, design: .monospaced))
                                        .foregroundColor(QLTheme.desc)
                                }
                                .padding(.vertical, 9)
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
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
                .disabled(saving || name.isEmpty || command.isEmpty || schedule.isEmpty)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .navigationTitle(cron == nil ? "新建任务" : "编辑任务")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }
            }
        }
        .onAppear {
            guard !loaded else { return }
            loaded = true
            if let cron = cron {
                name = cron.name
                command = cron.command
                schedule = cron.schedule
                labels = cron.labels.joined(separator: ", ")
            }
        }
    }

    private func field(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundColor(QLTheme.desc)
            TextField("", text: text)
                .font(.system(size: 15))
                .autocapitalization(.none)
                .disableAutocorrection(true)
        }
    }

    @MainActor
    private func save() async {
        saving = true
        errorText = nil
        let labelList = labels.split(separator: ",")
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        do {
            if let cron = cron {
                try await app.api.updateCron(id: cron.id, name: name, command: command, schedule: schedule, labels: labelList)
            } else {
                try await app.api.createCron(name: name, command: command, schedule: schedule, labels: labelList)
            }
            onDone()
            dismiss()
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        saving = false
    }
}

// MARK: - 日志

struct CronLogView: View {
    @EnvironmentObject var app: AppState
    let cronID: Int
    let name: String
    @State private var log = ""
    @State private var loading = false
    @State private var errorText: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if let errorText = errorText {
                    ErrorBanner(text: errorText).padding(.bottom, 8)
                }
                Text(log.isEmpty ? (loading ? "" : "暂无日志内容") : log)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundColor(QLTheme.title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .navigationTitle(name.isEmpty ? "任务日志" : "日志 · \(name)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { Task { await load() } } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .task { await load() }
    }

    @MainActor
    private func load() async {
        loading = true
        errorText = nil
        do {
            log = try await app.api.fetchCronLog(id: cronID)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }
}
