import SwiftUI
import UIKit

// MARK: - 列表（复刻旧客户端白色主题「定时任务」页）

struct CronListView: View {
    @EnvironmentObject var app: AppState
    @State private var all: [Cron] = []
    @State private var total = 0
    @State private var search = ""
    @State private var tab = 0
    @State private var loading = false
    @State private var errorText: String?

    // 编辑模式
    @State private var editMode = false
    @State private var selected = Set<Int>()

    // 弹窗 / 跳转
    @State private var showNew = false
    @State private var editCron: Cron?
    @State private var detailCron: Cron?
    @State private var logCron: Cron?
    @State private var pendingAction: String?
    @State private var hintMessage: String?

    private let tabs = ["全部", "运行中", "未使用", "已禁用"]

    private var filtered: [Cron] {
        let q = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return all.filter { c in
            if !q.isEmpty {
                let hit = c.name.lowercased().contains(q)
                    || c.command.lowercased().contains(q)
                    || c.schedule.lowercased().contains(q)
                if !hit { return false }
            }
            switch tab {
            case 1: return c.isRunning
            case 2: return !c.hasRun
            case 3: return c.isDisabled
            default: return true
            }
        }
    }

    private var headerTitle: String {
        if editMode && !selected.isEmpty { return "当前选中 \(selected.count) 个任务" }
        return "定时任务"
    }

    private var allSelected: Bool {
        let list = filtered
        return !list.isEmpty && list.allSatisfy { selected.contains($0.id) }
    }

    var body: some View {
        GeometryReader { geo in
            VStack(spacing: 0) {
                QLFlatHeader(
                    title: headerTitle,
                    leftText: editMode ? "完成" : "编辑",
                    onLeft: { toggleEditMode() },
                    buttons: [
                        QLHeaderButton(text: editMode ? (allSelected ? "全不选" : "全选") : nil,
                                       symbol: editMode ? nil : "plus",
                                       action: {
                                           if editMode { toggleSelectAll() } else { showNew = true }
                                       })
                    ]
                )
                QLSearchCell(text: $search)
                QLSegmentedControl(items: tabs, selection: $tab)
                content(width: geo.size.width)
            }
            .background(QLTheme.listBackground.ignoresSafeArea())
            .overlay(alignment: .bottom) {
                if editMode {
                    QLEditActionBar(actions: editActions)
                }
            }
        }
        .navigationBarHidden(true)
        .background(hiddenLinks)
        .sheet(isPresented: $showNew) {
            NavigationView {
                CronEditorView(cron: nil, onDone: { Task { await load() } })
            }
            .environmentObject(app)
        }
        .sheet(item: $editCron) { cron in
            NavigationView {
                CronEditorView(cron: cron, onDone: { Task { await load() } })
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
        .task {
            await load()
            // 有任务在运行时每 3 秒轮询一次，保证「运行中」状态及时出现/消失
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                if Task.isCancelled { break }
                if all.contains(where: { $0.isRunning }) {
                    await load(silent: true)
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            Task { await load(silent: true) }
        }
    }

    // MARK: 隐藏跳转

    private var hiddenLinks: some View {
        Group {
            NavigationLink(isActive: Binding(get: { detailCron != nil },
                                             set: { if !$0 { detailCron = nil } })) {
                if let c = detailCron {
                    CronDetailView(cron: c, onChanged: { Task { await load() } })
                } else {
                    EmptyView()
                }
            } label: { EmptyView() }
                .hidden()

            NavigationLink(isActive: Binding(get: { logCron != nil },
                                             set: { if !$0 { logCron = nil } })) {
                if let c = logCron {
                    CronLogView(cronID: c.id, name: c.name)
                } else {
                    EmptyView()
                }
            } label: { EmptyView() }
                .hidden()
        }
    }

    // MARK: 列表

    @ViewBuilder
    private func content(width: CGFloat) -> some View {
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
            EmptyHint(icon: "clock", text: emptyHint)
            Spacer()
        } else {
            List {
                ForEach(filtered) { cron in
                    row(cron, width: width)
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                        .listRowSeparator(.hidden)
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            if !editMode {
                                Button(role: .destructive) {
                                    Task { await delete(cron) }
                                } label: { Label("删除", systemImage: "trash") }
                                Button {
                                    Task { await toggle(cron) }
                                } label: {
                                    Label(cron.isDisabled ? "启用" : "禁用",
                                          systemImage: cron.isDisabled ? "checkmark.circle" : "slash.circle")
                                }
                                .tint(QLTheme.purple)
                                Button {
                                    Task { await pin(cron) }
                                } label: {
                                    Label(cron.isPinned ? "取消置顶" : "置顶",
                                          systemImage: cron.isPinned ? "pin.slash" : "pin")
                                }
                                .tint(QLTheme.warning)
                                Button {
                                    editCron = cron
                                } label: { Label("编辑", systemImage: "pencil") }
                                    .tint(QLTheme.success)
                            }
                        }
                        .swipeActions(edge: .leading, allowsFullSwipe: false) {
                            if !editMode {
                                Button {
                                    Task { await runOrStop(cron) }
                                } label: {
                                    Label(cron.isRunning ? "停止" : "运行",
                                          systemImage: cron.isRunning ? "stop.fill" : "play.fill")
                                }
                                .tint(Color(hex: 0xD25535))
                                Button {
                                    logCron = cron
                                } label: { Label("日志", systemImage: "doc.plaintext") }
                                    .tint(Color(hex: 0x606467))
                            }
                        }
                }
            }
            .listStyle(.plain)
            .background(QLTheme.listBackground)
        }
    }

    private var emptyHint: String {
        if !search.isEmpty { return "没有匹配的任务" }
        switch tab {
        case 1: return "没有运行中的任务"
        case 2: return "没有未使用的任务"
        case 3: return "没有已禁用的任务"
        default: return "还没有任务，点右上角 + 新建"
        }
    }

    private func row(_ cron: Cron, width: CGFloat) -> some View {
        HStack(spacing: 0) {
            if editMode {
                Button {
                    toggleSelect(cron)
                } label: {
                    Image(systemName: selected.contains(cron.id) ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: QLTheme.fs(23)))
                        .foregroundColor(selected.contains(cron.id) ? QLTheme.primary : QLTheme.desc)
                        .frame(width: 25, height: 40)
                }
                .buttonStyle(.plain)
                .padding(.leading, 15)
                .frame(width: 40, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 0) {
                    Text(cron.name.isEmpty ? "未命名任务" : cron.name)
                        .font(.system(size: QLTheme.fs(17)))
                        .foregroundColor(QLTheme.title)
                        .lineLimit(1)
                        .frame(maxWidth: width * (cron.isDisabled ? 0.45 : 0.55), alignment: .leading)
                    if cron.isRunning {
                        Spacer().frame(width: 7)
                        QLRunningBadge()
                    }
                    if cron.isDisabled {
                        Spacer().frame(width: 7)
                        QLDisabledBadge()
                    }
                    Spacer(minLength: 4)
                    Text(formatMessageTimeText(cron.lastExecutionTime))
                        .font(.system(size: QLTheme.fs(12)))
                        .foregroundColor(QLTheme.desc)
                        .lineLimit(1)
                }
                Text(cron.schedule)
                    .font(.system(size: QLTheme.fs(14)))
                    .foregroundColor(QLTheme.desc)
                    .lineLimit(1)
                Text(cron.command)
                    .font(.system(size: QLTheme.fs(14)))
                    .foregroundColor(QLTheme.desc)
                    .lineLimit(1)
            }
            .padding(.horizontal, 15)
            .padding(.vertical, 8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cron.isPinned ? QLTheme.pinnedRow : QLTheme.listBackground)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(QLTheme.rowDivider)
                .frame(height: 0.5)
                .padding(.leading, editMode ? 55 : 15)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if editMode {
                toggleSelect(cron)
            } else {
                detailCron = cron
            }
        }
    }

    // MARK: 编辑模式

    private var editActions: [(title: String, icon: String, tint: Color, run: () -> Void)] {
        [
            ("运行", "play.circle.fill", QLTheme.desc, { askBatch("运行") }),
            ("停止", "stop.circle.fill", QLTheme.desc, { askBatch("停止") }),
            ("启用", "checkmark.circle", QLTheme.desc, { askBatch("启用") }),
            ("禁用", "slash.circle", QLTheme.desc, { askBatch("禁用") }),
            ("置顶", "pin.fill", QLTheme.desc, { askBatch("置顶") }),
            ("取消置顶", "pin.slash.fill", QLTheme.desc, { askBatch("取消置顶") }),
            ("删除", "trash.fill", QLTheme.danger, { askBatch("删除") })
        ]
    }

    private func toggleEditMode() {
        editMode.toggle()
        selected.removeAll()
    }

    private func toggleSelect(_ cron: Cron) {
        if selected.contains(cron.id) {
            selected.remove(cron.id)
        } else {
            selected.insert(cron.id)
        }
    }

    private func toggleSelectAll() {
        let list = filtered
        if allSelected {
            selected.removeAll()
        } else {
            selected = Set(list.map { $0.id })
        }
    }

    private func askBatch(_ action: String) {
        if selected.isEmpty {
            hintMessage = "至少选择1个任务"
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
            case "运行": try await app.api.cronAction("run", ids: ids)
            case "停止": try await app.api.cronAction("stop", ids: ids)
            case "启用": try await app.api.cronAction("enable", ids: ids)
            case "禁用": try await app.api.cronAction("disable", ids: ids)
            case "置顶": try await app.api.cronAction("pin", ids: ids)
            case "取消置顶": try await app.api.cronAction("unpin", ids: ids)
            case "删除": try await app.api.deleteCrons(ids: ids)
            default: break
            }
            editMode = false
            selected.removeAll()
            await load(silent: true)
            // 运行后稍等面板更新状态再刷新一次
            if action == "运行" {
                try? await Task.sleep(nanoseconds: 1_200_000_000)
                await load(silent: true)
            }
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            hintMessage = error.localizedDescription
        }
    }

    // MARK: 数据

    @MainActor
    private func load(silent: Bool = false) async {
        guard app.isLoggedIn else { return }
        if !silent && all.isEmpty { loading = true }
        do {
            let res = try await app.api.fetchCrons()
            all = res.items
            total = res.total
            errorText = nil
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            if !silent { errorText = error.localizedDescription }
        }
        loading = false
    }

    @MainActor
    private func toggle(_ cron: Cron) async {
        do {
            try await app.api.cronAction(cron.isDisabled ? "enable" : "disable", ids: [cron.id])
            await load(silent: true)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func pin(_ cron: Cron) async {
        do {
            try await app.api.cronAction(cron.isPinned ? "unpin" : "pin", ids: [cron.id])
            await load(silent: true)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func runOrStop(_ cron: Cron) async {
        do {
            try await app.api.cronAction(cron.isRunning ? "stop" : "run", ids: [cron.id])
            await load(silent: true)
            if !cron.isRunning {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                await load(silent: true)
            }
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
    }

    @MainActor
    private func delete(_ cron: Cron) async {
        do {
            try await app.api.deleteCrons(ids: [cron.id])
            await load(silent: true)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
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
    @State private var pendingConfirm: String?
    var onChanged: () -> Void = {}

    init(cron: Cron, onChanged: @escaping () -> Void = {}) {
        _cron = State(initialValue: cron)
        self.onChanged = onChanged
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                infoCard
                if let message = message {
                    ErrorBanner(text: message)
                        .padding(12)
                        .background(QLTheme.cardBackground)
                        .cornerRadius(10)
                }
                actionCard
                deleteCard
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationBarHidden(false)
        .navigationTitle("任务详情")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton()
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("编辑") { showEditor = true }.foregroundColor(.white)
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
        .confirmationDialog(confirmTitle,
                            isPresented: Binding(get: { pendingConfirm != nil },
                                                 set: { if !$0 { pendingConfirm = nil } }),
                            titleVisibility: .visible) {
            Button(confirmButton) {
                let name = pendingConfirm
                pendingConfirm = nil
                guard let name = name else { return }
                if name == "delete" {
                    Task { await deleteCron() }
                } else {
                    Task { await action(name) }
                }
            }
            Button("取消", role: .cancel) { pendingConfirm = nil }
        } message: {
            Text(confirmMessage)
        }
        .task { await reload() }
    }

    private var confirmTitle: String {
        switch pendingConfirm ?? "" {
        case "run": return "确认立即运行？"
        case "stop": return "确认停止任务？"
        case "enable": return "确认启用任务？"
        case "disable": return "确认禁用任务？"
        case "pin": return "确认置顶？"
        case "unpin": return "确认取消置顶？"
        case "delete": return "确认删除任务？"
        default: return "确认操作？"
        }
    }

    private var confirmMessage: String {
        switch pendingConfirm ?? "" {
        case "run": return "将立即运行「\(cron.name)」"
        case "stop": return "将停止正在运行的「\(cron.name)」"
        case "enable": return "启用后按定时规则自动运行"
        case "disable": return "禁用后定时规则不再触发"
        case "pin": return "置顶后显示在列表最前面"
        case "unpin": return "取消后不再置顶显示"
        case "delete": return "删除「\(cron.name)」后无法恢复"
        default: return ""
        }
    }

    private var confirmButton: String {
        pendingConfirm == "delete" ? "删除" : "确定"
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
                InfoRow(title: "上次运行", value: formatMessageTimeText(cron.lastExecutionTime))
                InfoRow(title: "创建时间", value: formatMessageTimeText(cron.createdAt))
                InfoRow(title: "日志路径", value: cron.logPath)
            }
            .padding(15)
        }
    }

    private var actionCard: some View {
        QLCard {
            VStack(spacing: 0) {
                actionRow("立即运行", "bolt.fill") { pendingConfirm = "run" }
                QLDivider(inset: 15)
                actionRow("停止任务", "stop.fill") { pendingConfirm = "stop" }
                QLDivider(inset: 15)
                actionRow(cron.isDisabled ? "启用任务" : "禁用任务",
                          cron.isDisabled ? "play.circle" : "pause.circle") {
                    pendingConfirm = cron.isDisabled ? "enable" : "disable"
                }
                QLDivider(inset: 15)
                actionRow(cron.isPinned ? "取消置顶" : "置顶", "pin") {
                    pendingConfirm = cron.isPinned ? "unpin" : "pin"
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
                            .font(.system(size: QLTheme.fs(12), weight: .semibold))
                            .foregroundColor(QLTheme.hint)
                    }
                    .padding(.horizontal, 15)
                    .padding(.vertical, 16)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    /// 删除按钮单独一张卡片，和「查看日志」拉开距离，避免误触
    private var deleteCard: some View {
        Button {
            pendingConfirm = "delete"
        } label: {
            HStack {
                Spacer()
                Image(systemName: "trash")
                    .font(.system(size: QLTheme.fs(15)))
                    .foregroundColor(QLTheme.danger)
                Text("删除任务")
                    .font(.system(size: QLTheme.fs(16), weight: .medium))
                    .foregroundColor(QLTheme.danger)
                Spacer()
            }
            .padding(.vertical, 15)
            .background(QLTheme.cardBackground)
            .cornerRadius(10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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
            .padding(.vertical, 16)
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
                                .font(.system(size: QLTheme.fs(13), design: .monospaced))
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
                            .font(.system(size: QLTheme.fs(15), weight: .semibold))
                            .foregroundColor(QLTheme.title)
                            .padding(.bottom, 8)
                        ForEach(cronPresets, id: \.title) { item in
                            Button {
                                schedule = item.value
                            } label: {
                                HStack {
                                    Text(item.title).font(.system(size: QLTheme.fs(15))).foregroundColor(QLTheme.title)
                                    Spacer()
                                    Text(item.value)
                                        .font(.system(size: QLTheme.fs(13), design: .monospaced))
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
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationTitle(cron == nil ? "新建任务" : "编辑任务")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button("取消") { dismiss() }.foregroundColor(.white)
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
                .font(.system(size: QLTheme.fs(15)))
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
                    .font(.system(size: QLTheme.fs(12), design: .monospaced))
                    .foregroundColor(QLTheme.title)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .textSelection(.enabled)
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground.ignoresSafeArea())
        .navigationBarHidden(false)
        .navigationTitle(name.isEmpty ? "任务日志" : "日志 · \(name)")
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
            log = try await app.api.fetchCronLog(id: cronID)
        } catch {
            if case APIError.unauthorized = error { app.sessionExpired() }
            errorText = error.localizedDescription
        }
        loading = false
    }
}

