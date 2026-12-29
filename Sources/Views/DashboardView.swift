import SwiftUI

/// 仪表盘（新增栏目）：概览 / 趋势 / 排行 / 运行中 / 系统资源
struct DashboardView: View {
    @EnvironmentObject var app: AppState
    var showsBack: Bool = false
    @State private var data = DashboardData()
    @State private var loading = false
    @State private var errorText: String?
    /// 面板不支持 /api/dashboard（青龙 < 2.21 或精简版）时置真，后续不再请求
    @State private var dashboardUnsupported = false
    /// 回退到任务统计时的说明
    @State private var legacyNote: String?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if let errorText = errorText {
                    ErrorBanner(text: errorText)
                        .padding(12)
                        .background(QLTheme.cardBackground)
                        .cornerRadius(10)
                }

                if loading && data.isEmpty {
                    LoadingRow()
                }

                if !data.metrics.isEmpty {
                    overviewCard
                }
                if let legacyNote = legacyNote {
                    Text(legacyNote)
                        .font(.caption)
                        .foregroundColor(QLTheme.desc)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 4)
                }
                if !data.trend.isEmpty {
                    trendCard
                }
                if !data.running.isEmpty {
                    runningCard
                }
                if !data.topTime.isEmpty {
                    rankCard(title: "耗时排行", items: data.topTime)
                }
                if !data.topCount.isEmpty {
                    rankCard(title: "次数排行", items: data.topCount)
                }
                if !data.labels.isEmpty {
                    rankCard(title: "标签统计", items: data.labels)
                }
                if !data.system.isEmpty {
                    systemCard
                }

                if data.isEmpty && !loading && errorText == nil {
                    EmptyHint(icon: "chart.bar", text: "暂无仪表盘数据\n下拉刷新，或确认面板版本支持 /api/dashboard")
                }
            }
            .padding(15)
        }
        .background(QLTheme.pageBackground)
        .navigationTitle("仪表盘")
        .navigationBarTitleDisplayMode(.inline)
        .qlBackButton(showsBack)
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { Task { await load() } } label: { Image(systemName: "arrow.clockwise") }.foregroundColor(.white)
            }
        }
        .refreshable { await load() }
        .task { await load() }
    }

    private var overviewCard: some View {
        QLCard {
            VStack(alignment: .leading, spacing: 12) {
                QLCardTitle(text: "今日概况")
                let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(data.metrics) { metric in
                        QLStatCell(title: metric.title, value: metric.value, color: QLTheme.primary)
                    }
                }
            }
            .padding(15)
        }
    }

    private var trendCard: some View {
        QLCard {
            VStack(alignment: .leading, spacing: 12) {
                QLCardTitle(text: "近 7 日趋势")
                TrendBars(points: data.trend)
            }
            .padding(15)
        }
    }

    private var runningCard: some View {
        QLCard {
            VStack(alignment: .leading, spacing: 0) {
                QLCardTitle(text: "运行中任务（\(data.running.count)）")
                    .padding(.bottom, 10)
                ForEach(data.running) { task in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.name)
                            .font(.system(size: QLTheme.fs(15)))
                            .foregroundColor(QLTheme.title)
                            .lineLimit(1)
                        if !task.detail.isEmpty {
                            Text(task.detail)
                                .font(.caption)
                                .foregroundColor(QLTheme.desc)
                                .lineLimit(1)
                        }
                    }
                    .padding(.vertical, 8)
                    if task.id != data.running.last?.id {
                        QLDivider(inset: 0)
                    }
                }
            }
            .padding(15)
        }
    }

    private func rankCard(title: String, items: [RankItem]) -> some View {
        QLCard {
            VStack(alignment: .leading, spacing: 0) {
                QLCardTitle(text: title)
                    .padding(.bottom, 10)
                ForEach(items) { item in
                    RankRow(item: item)
                        .padding(.vertical, 7)
                    if item.id != items.last?.id {
                        QLDivider(inset: 0)
                    }
                }
            }
            .padding(15)
        }
    }

    private var systemCard: some View {
        QLCard {
            VStack(alignment: .leading, spacing: 12) {
                QLCardTitle(text: "系统资源")
                let columns = [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)]
                LazyVGrid(columns: columns, spacing: 14) {
                    ForEach(data.system) { metric in
                        QLStatCell(title: metric.title, value: metric.value, color: QLTheme.primary)
                    }
                }
            }
            .padding(15)
        }
    }

    private func isNotFound(_ error: Error) -> Bool {
        if case APIError.http(let status, _) = error { return status == 404 }
        if case APIError.server(let code, _) = error { return code == 404 }
        return false
    }

    @MainActor
    private func load() async {
        guard app.isLoggedIn else { return }
        loading = true
        errorText = nil
        let api = app.api
        var d = DashboardData()

        // 1) 新版面板（青龙 2.21+）的仪表盘接口
        if !dashboardUnsupported {
            do {
                let overview = try await api.dashboard("overview")
                d.metrics = DashboardParser.metrics(from: overview)
            } catch {
                if case APIError.unauthorized = error { app.sessionExpired() }
                if isNotFound(error) {
                    // 面板没有该接口：静默回退，不再报 404
                    dashboardUnsupported = true
                } else if errorText == nil {
                    errorText = error.localizedDescription
                }
            }
        }

        if !dashboardUnsupported {
            if let sys = try? await api.dashboard("system") {
                d.system = DashboardParser.system(from: sys)
            }
            if let trend = try? await api.dashboard("trend") {
                d.trend = DashboardParser.trend(from: trend)
            }
            if let runtime = try? await api.dashboard("runtime") {
                d.running = DashboardParser.running(from: runtime)
            }
            if let topTime = try? await api.dashboard("top-time") {
                d.topTime = DashboardParser.topTime(from: topTime)
            }
            if let topCount = try? await api.dashboard("top-count") {
                d.topCount = DashboardParser.topCount(from: topCount)
            }
            if let labels = try? await api.dashboard("labels") {
                d.labels = DashboardParser.labels(from: labels)
            }
        }

        // 系统资源：旧面板走 /api/system
        if d.system.isEmpty, let sys = try? await api.system() {
            d.system = DashboardParser.system(from: sys)
        }

        // 2) 回退：用任务列表生成概览 / 运行中 / 标签统计
        if d.metrics.isEmpty {
            do {
                let crons = try await api.fetchCrons()
                let list = crons.items
                let enabled = list.filter { $0.enabled }.count
                d.metrics = [
                    Metric(title: "任务总数", value: "\(crons.total)", icon: "clock.fill"),
                    Metric(title: "已启用", value: "\(enabled)", icon: "play.circle.fill"),
                    Metric(title: "已禁用", value: "\(list.count - enabled)", icon: "pause.circle.fill"),
                    Metric(title: "置顶", value: "\(list.filter { $0.isPinned }.count)", icon: "pin.fill")
                ]
                if d.running.isEmpty {
                    d.running = list.filter { $0.isRunning }.map {
                        RunningTask(name: $0.name.isEmpty ? "未命名任务" : $0.name, detail: $0.command)
                    }
                }
                if d.labels.isEmpty {
                    var counts: [String: Int] = [:]
                    for c in list {
                        for l in c.labels { counts[l, default: 0] += 1 }
                    }
                    d.labels = counts.sorted { $0.value > $1.value }.map {
                        RankItem(name: $0.key, value: "\($0.value)")
                    }
                }
                if dashboardUnsupported {
                    legacyNote = "当前面板未提供 /api/dashboard 接口（青龙 2.21 起支持），已改用任务数据生成概览。"
                }
            } catch {
                if case APIError.unauthorized = error { app.sessionExpired() }
                if errorText == nil { errorText = error.localizedDescription }
            }
        } else {
            legacyNote = nil
        }

        data = d
        loading = false
    }
}

struct TrendBars: View {
    let points: [TrendPoint]

    private var maxValue: Int {
        max(1, points.map { $0.total }.max() ?? 1)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(points) { p in
                HStack(spacing: 8) {
                    Text(p.label)
                        .font(.caption)
                        .foregroundColor(QLTheme.desc)
                        .frame(width: 44, alignment: .leading)
                    GeometryReader { geo in
                        HStack(spacing: 1) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(QLTheme.primary)
                                .frame(width: max(0, geo.size.width * CGFloat(p.success) / CGFloat(maxValue)))
                            RoundedRectangle(cornerRadius: 2)
                                .fill(QLTheme.danger)
                                .frame(width: max(0, geo.size.width * CGFloat(p.fail) / CGFloat(maxValue)))
                        }
                    }
                    .frame(height: 10)
                    Text("\(p.success)/\(p.fail)")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(QLTheme.desc)
                        .frame(width: 52, alignment: .trailing)
                }
            }
            HStack(spacing: 14) {
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(QLTheme.primary).frame(width: 10, height: 10)
                    Text("成功")
                }
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(QLTheme.danger).frame(width: 10, height: 10)
                    Text("失败")
                }
            }
            .font(.caption2)
            .foregroundColor(QLTheme.desc)
        }
    }
}

struct RankRow: View {
    let item: RankItem

    var body: some View {
        HStack {
            Text(item.name)
                .font(.system(size: QLTheme.fs(15)))
                .foregroundColor(QLTheme.title)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(item.value)
                .font(.caption.monospacedDigit())
                .foregroundColor(QLTheme.desc)
        }
    }
}
