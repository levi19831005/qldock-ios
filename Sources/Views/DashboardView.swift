import SwiftUI

struct DashboardView: View {
    @EnvironmentObject var app: AppState
    @State private var data = DashboardData()
    @State private var loading = false
    @State private var errorText: String?

    private var columns: [GridItem] {
        [
            GridItem(.flexible(), spacing: 12),
            GridItem(.flexible(), spacing: 12)
        ]
    }

    var body: some View {
        List {
            if let errorText = errorText {
                Section { ErrorBanner(text: errorText) }
            }

            if loading && data.isEmpty {
                LoadingRow()
            }

            if !data.metrics.isEmpty {
                Section(header: Text("今日概况")) {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(data.metrics) { m in MetricCard(metric: m) }
                    }
                    .padding(.vertical, 4)
                }
            }

            if !data.system.isEmpty {
                Section(header: Text("系统资源")) {
                    LazyVGrid(columns: columns, spacing: 12) {
                        ForEach(data.system) { m in MetricCard(metric: m) }
                    }
                    .padding(.vertical, 4)
                }
            }

            if !data.trend.isEmpty {
                Section(header: Text("近 7 日趋势")) {
                    TrendBars(points: data.trend)
                }
            }

            if !data.running.isEmpty {
                Section(header: Text("运行中任务（\(data.running.count)）")) {
                    ForEach(data.running) { task in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(task.name)
                                .font(.subheadline.weight(.medium))
                                .lineLimit(1)
                            if !task.detail.isEmpty {
                                Text(task.detail)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                            }
                        }
                    }
                }
            }

            if !data.topTime.isEmpty {
                Section(header: Text("耗时排行")) {
                    ForEach(data.topTime) { item in RankRow(item: item) }
                }
            }

            if !data.topCount.isEmpty {
                Section(header: Text("次数排行")) {
                    ForEach(data.topCount) { item in RankRow(item: item) }
                }
            }

            if !data.labels.isEmpty {
                Section(header: Text("标签统计")) {
                    ForEach(data.labels) { item in RankRow(item: item) }
                }
            }

            if data.isEmpty && !loading && errorText == nil {
                Section {
                    EmptyHint(icon: "chart.bar", text: "暂无仪表盘数据，下拉刷新或点右上角重试")
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("仪表盘")
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { Task { await load() } } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .refreshable { await load() }
        .task { await load() }
    }

    @MainActor
    private func handle(_ error: Error) {
        if case APIError.unauthorized = error {
            app.sessionExpired()
        }
    }

    @MainActor
    private func load() async {
        guard app.isLoggedIn else { return }
        loading = true
        errorText = nil
        let api = app.api
        var d = DashboardData()

        do {
            let overview = try await api.dashboard("overview")
            d.metrics = DashboardParser.metrics(from: overview)
        } catch {
            handle(error)
            if case APIError.unauthorized = error { loading = false; return }
        }

        if let sys = try? await api.dashboard("system") {
            d.system = DashboardParser.system(from: sys)
        }
        if d.system.isEmpty, let sys = try? await api.system() {
            d.system = DashboardParser.system(from: sys)
        }
        if let trend = try? await api.dashboard("trend") {
            d.trend = DashboardParser.trend(from: trend)
        }
        if let runtime = try? await api.dashboard("runtime") {
            d.running = DashboardParser.running(from: runtime)
        }
        if let topTime = try? await api.dashboard("top-time") {
            d.topTime = DashboardParser.rank(from: topTime, valueKeys: ["avgTime", "maxTime", "time", "value", "total", "count"])
        }
        if let topCount = try? await api.dashboard("top-count") {
            d.topCount = DashboardParser.rank(from: topCount, valueKeys: ["count", "total", "value", "successCount", "failCount"])
        }
        if let labels = try? await api.dashboard("labels") {
            d.labels = DashboardParser.rank(from: labels, valueKeys: ["count", "total", "value"])
        }

        if d.metrics.isEmpty {
            do {
                let crons = try await api.fetchCrons()
                let list = crons.items
                let enabled = list.filter { $0.enabled }.count
                let pinned = list.filter { $0.isPinned }.count
                d.metrics = [
                    Metric(title: "任务总数", value: "\(crons.total)", icon: "clock.fill"),
                    Metric(title: "已启用", value: "\(enabled)", icon: "play.circle.fill"),
                    Metric(title: "已禁用", value: "\(list.count - enabled)", icon: "pause.circle.fill"),
                    Metric(title: "置顶", value: "\(pinned)", icon: "pin.fill")
                ]
            } catch {
                handle(error)
                if errorText == nil { errorText = error.localizedDescription }
            }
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
                        .foregroundColor(.secondary)
                        .frame(width: 46, alignment: .leading)
                    GeometryReader { geo in
                        HStack(spacing: 1) {
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.green)
                                .frame(width: max(0, geo.size.width * CGFloat(p.success) / CGFloat(maxValue)))
                            RoundedRectangle(cornerRadius: 2)
                                .fill(Color.red.opacity(0.8))
                                .frame(width: max(0, geo.size.width * CGFloat(p.fail) / CGFloat(maxValue)))
                        }
                    }
                    .frame(height: 10)
                    Text("\(p.success)/\(p.fail)")
                        .font(.caption2.monospacedDigit())
                        .foregroundColor(.secondary)
                        .frame(width: 54, alignment: .trailing)
                }
            }
            HStack(spacing: 14) {
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.green).frame(width: 10, height: 10)
                    Text("成功")
                }
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2).fill(Color.red.opacity(0.8)).frame(width: 10, height: 10)
                    Text("失败")
                }
            }
            .font(.caption2)
            .foregroundColor(.secondary)
        }
        .padding(.vertical, 4)
    }
}
