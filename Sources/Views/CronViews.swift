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
        List {
            if let errorText = errorText {
                Section { ErrorBanner(text: errorText) }
            }

            Section(footer: Text(crons.isEmpty ? "" : "共 \(total > 0 ? total : crons.count) 个任务")) {
                if loading && crons.isEmpty {
                    LoadingRow()
                } else if crons.isEmpty {
                    EmptyHint(icon: "clock", text: search.isEmpty ? "还没有任务，点右上角 + 新建" : "没有匹配的任务")
                } else {
                    ForEach(crons) { cron in
                        NavigationLink(destination: CronDetailView(cron: cron, onChanged: { Task { await load() } })) {
                            CronRow(cron: cron)
                        }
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
                            .tint(cron.enabled ? .orange : .green)
                            Button {
                                Task { await run(cron) }
                            } label: {
                                Label("运行", systemImage: "bolt.fill")
                            }
                            .tint(.blue)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $search, prompt: "搜索任务名称或命令")
        .onChange(of: search) { newValue in
            Task {
                try? await Task.sleep(nanoseconds: 350_000_000)
                if newValue == search { await load(search: newValue) }
            }
        }
        .navigationTitle("定时任务")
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
                        .foregroundColor(.blue)
                }
                Text(cron.name.isEmpty ? "未命名任务" : cron.name)
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(1)
                Spacer(minLength: 4)
                StatusBadge(text: cron.statusText, color: cron.enabled ? .green : .gray)
            }
            if !cron.schedule.isEmpty {
                HStack(spacing: 4) {
                    Image(systemName: "clock").font(.caption2)
                    Text(cron.schedule).font(.caption)
                }
                .foregroundColor(.secondary)
            }
            Text(cron.command)
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(1)
            if !cron.labels.isEmpty {
                HStack(spacing: 4) {
                    ForEach(cron.labels.prefix(3), id: \.self) { label in
                        StatusBadge(text: label, color: .blue)
                    }
                }
            }
        }
        .padding(.vertical, 2)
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
        List {
            Section(header: Text("基本信息")) {
                InfoRow(title: "名称", value: cron.name)
                HStack {
                    Text("状态")
                        .foregroundColor(.secondary)
                        .frame(width: 84, alignment: .leading)
                    StatusBadge(text: cron.statusText, color: cron.enabled ? .green : .gray)
                    if cron.isPinned { StatusBadge(text: "置顶", color: .blue) }
                    Spacer()
                }
                .font(.subheadline)
                InfoRow(title: "定时规则", value: cron.schedule.isEmpty ? "未设置（仅手动）" : cron.schedule)
                InfoRow(title: "命令", value: cron.command)
                if !cron.labels.isEmpty {
                    InfoRow(title: "标签", value: cron.labels.joined(separator: "、"))
                }
                InfoRow(title: "上次运行", value: formatTime(cron.lastExecutionTime))
                InfoRow(title: "创建时间", value: formatTime(cron.createdAt))
                InfoRow(title: "日志路径", value: cron.logPath)
            }

            if let message = message {
                Section { Text(message).font(.footnote).foregroundColor(.secondary) }
            }

            Section(header: Text("操作")) {
                Button { Task { await action("run") } } label: {
                    Label("立即运行", systemImage: "bolt.fill")
                }
                Button { Task { await action("stop") } } label: {
                    Label("停止任务", systemImage: "stop.fill")
                }
                Button { Task { await action(cron.enabled ? "disable" : "enable") } } label: {
                    Label(cron.enabled ? "禁用任务" : "启用任务",
                          systemImage: cron.enabled ? "pause.circle" : "play.circle")
                }
                Button { Task { await action(cron.isPinned ? "unpin" : "pin") } } label: {
                    Label(cron.isPinned ? "取消置顶" : "置顶", systemImage: "pin")
                }
                NavigationLink(destination: CronLogView(cronID: cron.id, name: cron.name)) {
                    Label("查看日志", systemImage: "doc.plaintext")
                }
                Button(role: .destructive) { Task { await deleteCron() } } label: {
                    Label("删除任务", systemImage: "trash")
                }
            }
        }
        .listStyle(.insetGrouped)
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

    @State private var name = ""
    @State private var command = ""
    @State private var schedule = ""
    @State private var labels = ""
    @State private var saving = false
    @State private var errorText: String?
    @State private var loaded = false

    var body: some View {
        Form {
            Section(header: Text("任务")) {
                TextField("任务名称", text: $name)
                VStack(alignment: .leading, spacing: 6) {
                    Text("执行命令").font(.caption).foregroundColor(.secondary)
                    TextEditor(text: $command)
                        .font(.system(.footnote, design: .monospaced))
                        .frame(minHeight: 96)
                }
                TextField("定时规则（必填，如 0 8 * * *）", text: $schedule)
                    .autocapitalization(.none)
                    .disableAutocorrection(true)
                Menu("常用定时规则") {
                    Button("每分钟") { schedule = "* * * * *" }
                    Button("每 5 分钟") { schedule = "*/5 * * * *" }
                    Button("每 30 分钟") { schedule = "*/30 * * * *" }
                    Button("每小时") { schedule = "0 * * * *" }
                    Button("每天 8 点") { schedule = "0 8 * * *" }
                    Button("每周一 0 点") { schedule = "0 0 * * 1" }
                    Button("每月 1 号 0 点") { schedule = "0 0 1 * *" }
                }
                TextField("标签（逗号分隔，可留空）", text: $labels)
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
                .disabled(saving || name.isEmpty || command.isEmpty || schedule.isEmpty)
            }

            Section(footer: Text("定时规则必填：标准 Cron 表达式（如 0 8 * * *），或 @once / @boot。")) { EmptyView() }
        }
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
            if loading && log.isEmpty {
                LoadingRow()
            }
            if let errorText = errorText {
                ErrorBanner(text: errorText).padding()
            }
            Text(log.isEmpty ? (loading ? "" : "暂无日志内容") : log)
                .font(.system(size: 12, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding()
                .textSelection(.enabled)
        }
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
