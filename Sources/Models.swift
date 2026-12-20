import Foundation

/// JSON 取值助手：青龙面板不同版本字段略有差异，统一做容错。
enum J {
    static func dict(_ v: Any?) -> [String: Any] { v as? [String: Any] ?? [:] }
    static func arr(_ v: Any?) -> [Any] { v as? [Any] ?? [] }

    static func str(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let n = v as? NSNumber { return n.stringValue }
        return ""
    }

    static func int(_ v: Any?) -> Int {
        if let n = v as? NSNumber { return n.intValue }
        if let s = v as? String { return Int(s) ?? Int(Double(s) ?? 0) }
        return 0
    }

    static func double(_ v: Any?) -> Double {
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String { return Double(s) ?? 0 }
        return 0
    }

    static func bool(_ v: Any?) -> Bool {
        if let b = v as? Bool { return b }
        if let n = v as? NSNumber { return n.boolValue }
        if let s = v as? String { return s == "true" || s == "1" }
        return false
    }

    static func first(_ d: [String: Any], _ keys: [String]) -> Any? {
        for k in keys {
            if let v = d[k], !(v is NSNull) { return v }
        }
        return nil
    }
}

func formatTime(_ s: String) -> String {
    if s.isEmpty { return "—" }
    return s.replacingOccurrences(of: "T", with: " ")
        .replacingOccurrences(of: ".000Z", with: "")
        .replacingOccurrences(of: "Z", with: "")
}

func formatDuration(_ seconds: Double) -> String {
    let s = Int(seconds)
    if s < 60 { return "\(s) 秒" }
    if s < 3600 { return "\(s / 60) 分 \(s % 60) 秒" }
    if s < 86400 { return "\(s / 3600) 小时 \((s % 3600) / 60) 分" }
    return "\(s / 86400) 天 \((s % 86400) / 3600) 小时"
}

func formatBytes(_ value: Double) -> String {
    if value >= 1_073_741_824 { return String(format: "%.1f GB", value / 1_073_741_824) }
    if value >= 1_048_576 { return String(format: "%.1f MB", value / 1_048_576) }
    if value >= 1024 { return String(format: "%.1f KB", value / 1024) }
    return "\(Int(value)) B"
}

func formatEpochMs(_ ms: Double) -> String {
    let date = Date(timeIntervalSince1970: ms / 1000)
    let f = DateFormatter()
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.string(from: date)
}

/// 旧客户端 Utils.formatMessageTime：今天 → 上午/下午 H:mm，昨天 → 昨天 H:mm，其余 → M/d H:mm / yyyy/M/d HH:mm
func formatMessageTime(_ time: Double) -> String {
    if time <= 0 { return "-" }
    let ms = time < 10_000_000_000 ? time * 1000 : time
    let d = Date(timeIntervalSince1970: ms / 1000)
    let cal = Calendar.current
    let now = Date()
    let f = DateFormatter()
    f.locale = Locale(identifier: "zh_CN")
    let cy = cal.component(.year, from: now)
    let dy = cal.component(.year, from: d)
    if cy == dy {
        let cm = cal.component(.month, from: now)
        let dm = cal.component(.month, from: d)
        if cm != dm {
            f.dateFormat = "M/d H:mm"
            return f.string(from: d)
        }
        let cd = cal.component(.day, from: now)
        let dd = cal.component(.day, from: d)
        if cd == dd {
            let h = cal.component(.hour, from: d)
            f.dateFormat = h <= 12 ? "上午 H:mm" : "下午 H:mm"
            return f.string(from: d)
        } else if dd == cd - 1 {
            f.dateFormat = "昨天 H:mm"
            return f.string(from: d)
        }
        f.dateFormat = "M/d H:mm"
        return f.string(from: d)
    }
    f.dateFormat = "yyyy/M/d HH:mm"
    return f.string(from: d)
}

/// 把接口返回的时间（毫秒/秒时间戳字符串、ISO 字符串、GMT 字符串）格式化成旧客户端样式
func formatMessageTimeText(_ raw: String) -> String {
    let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    if s.isEmpty || s == "0" || s.lowercased() == "null" { return "-" }
    if let num = Double(s) { return formatMessageTime(num) }
    let iso = ISO8601DateFormatter()
    if let d = iso.date(from: s) { return formatMessageTime(d.timeIntervalSince1970 * 1000) }
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    for fmt in ["yyyy-MM-dd HH:mm:ss", "yyyy-MM-dd HH:mm", "yyyy/MM/dd HH:mm:ss", "yyyy/MM/dd HH:mm"] {
        f.dateFormat = fmt
        if let d = f.date(from: s) { return formatMessageTime(d.timeIntervalSince1970 * 1000) }
    }
    return s
}

// MARK: - 服务器

struct ServerConfig: Codable, Identifiable, Equatable {
    var id: UUID = UUID()
    var name: String
    var address: String
    var username: String
}

// MARK: - 定时任务

struct Cron: Identifiable {
    var id: Int
    var name: String
    var command: String
    var schedule: String
    var status: Int
    var isDisabledFlag: Bool?
    var isPinned: Bool
    var labels: [String]
    var lastRunningTime: String
    var lastExecutionTime: String
    var logPath: String
    var createdAt: String
    var updatedAt: String
    var raw: [String: Any]

    /// 是否已禁用（面板 isDisabled = 1，或 status = 2）
    var isDisabled: Bool {
        if let d = isDisabledFlag { return d }
        return status == 2
    }
    var enabled: Bool { !isDisabled }
    /// 青龙 CrontabStatus：running = 0, idle = 1, disabled = 2, queued = 3
    var isRunning: Bool { status == 0 && !isDisabled }
    /// 是否运行过（last_running_time 为空或 0 视为「未使用」）
    var hasRun: Bool {
        let s = lastRunningTime.trimmingCharacters(in: .whitespacesAndNewlines)
        return !(s.isEmpty || s == "0" || s.lowercased() == "null")
    }
    var statusText: String {
        if isRunning { return "运行中" }
        return isDisabled ? "已禁用" : "已启用"
    }

    init(json: [String: Any]) {
        raw = json
        id = J.int(J.first(json, ["id", "cronId"]))
        name = J.str(J.first(json, ["name", "taskName"]))
        command = J.str(J.first(json, ["command", "cmd"]))
        schedule = J.str(json["schedule"])
        status = J.int(json["status"])
        if let d = J.first(json, ["isDisabled", "is_disabled"]) {
            isDisabledFlag = J.bool(d)
        } else {
            isDisabledFlag = nil
        }
        isPinned = J.bool(J.first(json, ["isPinned", "is_pinned", "pinned"]))
        labels = J.arr(json["labels"]).map { J.str($0) }.filter { !$0.isEmpty }
        lastRunningTime = J.str(J.first(json, ["last_running_time", "lastRunningTime"]))
        lastExecutionTime = J.str(J.first(json, ["last_execution_time", "lastExecutionTime"]))
        logPath = J.str(J.first(json, ["log_path", "logPath"]))
        createdAt = J.str(J.first(json, ["createdAt", "created_at", "createdTime"]))
        updatedAt = J.str(J.first(json, ["updatedAt", "updated_at", "updatedTime"]))
    }
}

// MARK: - 环境变量

struct EnvVar: Identifiable {
    var id: Int
    var name: String
    var value: String
    var remarks: String
    var status: Int
    var isDisabledFlag: Bool?
    var position: Int
    var labels: [String]
    var createdAt: String
    var updatedAt: String

    var enabled: Bool {
        if let d = isDisabledFlag { return !d }
        return status == 0
    }

    init(id: Int, name: String, value: String, remarks: String) {
        self.id = id
        self.name = name
        self.value = value
        self.remarks = remarks
        self.status = 0
        self.isDisabledFlag = nil
        self.position = 0
        self.labels = []
        self.createdAt = ""
        self.updatedAt = ""
    }

    init(json: [String: Any]) {
        id = J.int(J.first(json, ["id", "envId"]))
        name = J.str(J.first(json, ["name", "varName"]))
        value = J.str(J.first(json, ["value", "varValue"]))
        remarks = J.str(J.first(json, ["remarks", "remark"]))
        status = J.int(json["status"])
        if let d = J.first(json, ["isDisabled", "is_disabled"]) {
            isDisabledFlag = J.bool(d)
        } else {
            isDisabledFlag = nil
        }
        position = J.int(json["position"])
        labels = J.arr(json["labels"]).map { J.str($0) }.filter { !$0.isEmpty }
        createdAt = J.str(J.first(json, ["createdAt", "created_at"]))
        updatedAt = J.str(J.first(json, ["updatedAt", "updated_at"]))
    }
}

// MARK: - 脚本 / 配置文件

struct ScriptFile: Identifiable {
    let id = UUID()
    var name: String
    var path: String
    var isDir: Bool
    var size: Int
    var mtime: String

    init(json: [String: Any], parentPath: String) {
        // 青龙面板 /api/scripts 返回 IFile：{ title, key, type: "directory"|"file", parent, createTime, size?, children? }
        let rawTitle = J.str(J.first(json, ["title", "name", "filename", "fileName", "file", "label"]))
        let rawKey = J.str(J.first(json, ["key", "path", "fullPath", "full_path", "file"]))
        let resolvedName = rawTitle.isEmpty ? (rawKey as NSString).lastPathComponent : rawTitle
        name = resolvedName

        let type = J.str(json["type"]).lowercased()
        if let b = J.first(json, ["isDir", "is_dir"]) as? Bool {
            isDir = b
        } else if let b = J.first(json, ["isDir", "is_dir"]) as? NSNumber {
            isDir = b.boolValue
        } else {
            isDir = (type == "directory" || type == "dir" || type == "folder" || type == "1")
                || rawKey.hasSuffix("/") || json["children"] != nil
        }

        size = J.int(json["size"])
        if let ct = J.first(json, ["createTime", "createdAt", "mtime", "updatedAt"]) {
            if let n = ct as? NSNumber, n.doubleValue > 1_000_000_000_000 {
                mtime = formatEpochMs(n.doubleValue)
            } else {
                mtime = J.str(ct)
            }
        } else {
            mtime = ""
        }

        if rawKey.isEmpty {
            path = parentPath.isEmpty ? resolvedName : parentPath + "/" + resolvedName
        } else {
            path = rawKey
        }
    }
}

// MARK: - 依赖

struct Dependency: Identifiable {
    var id: Int
    var name: String
    var type: Int
    var remark: String
    var status: Int
    var created: String

    var typeText: String {
        switch type {
        case 0: return "nodejs"
        case 1: return "python3"
        case 2: return "linux"
        default: return "未知"
        }
    }

    var statusText: String {
        switch status {
        case 0: return "安装中"
        case 1: return "已安装"
        case 2: return "安装失败"
        case 3: return "卸载中"
        case 4: return "已卸载"
        case 5: return "卸载失败"
        case 6: return "排队中"
        case 7: return "已取消"
        default: return "未知"
        }
    }

    init(json: [String: Any]) {
        id = J.int(json["id"])
        name = J.str(json["name"])
        type = J.int(json["type"])
        remark = J.str(json["remark"])
        status = J.int(json["status"])
        created = J.str(J.first(json, ["created", "createdAt", "timestamp"]))
    }
}

// MARK: - 日志目录

struct LogFileItem: Identifiable {
    let id = UUID()
    let name: String
    /// 日志所属目录（相对 /ql/log，顶层文件为空串）
    let dir: String
}

struct LogDir: Identifiable {
    let id = UUID()
    let name: String
    var files: [LogFileItem]

    /// 解析 /api/logs 返回的目录树：目录节点带 children（文件），兼容 files 字符串数组
    static func parse(_ list: [Any]) -> [LogDir] {
        var out: [LogDir] = []
        var loose: [LogFileItem] = []
        for raw in list {
            let d = J.dict(raw)
            let title = J.str(J.first(d, ["title", "name", "label"]))
            let type = J.str(d["type"]).lowercased()
            let isDir = type == "directory" || type == "dir" || d["children"] != nil || d["files"] != nil
            if isDir {
                var files: [LogFileItem] = []
                for ch in J.arr(d["children"]) {
                    let cd = J.dict(ch)
                    let ct = J.str(cd["type"]).lowercased()
                    let cname = J.str(J.first(cd, ["title", "name"]))
                    if ct == "directory" || cd["children"] != nil {
                        for sub in J.arr(cd["children"]) {
                            let sd = J.dict(sub)
                            let sname = J.str(J.first(sd, ["title", "name"]))
                            if !sname.isEmpty {
                                files.append(LogFileItem(name: sname, dir: title + "/" + cname))
                            }
                        }
                    } else if !cname.isEmpty {
                        files.append(LogFileItem(name: cname, dir: title))
                    }
                }
                for f in J.arr(d["files"]) {
                    if let s = f as? String, !s.isEmpty {
                        files.append(LogFileItem(name: s, dir: title))
                    }
                }
                out.append(LogDir(name: title, files: files))
            } else if !title.isEmpty {
                loose.append(LogFileItem(name: title, dir: ""))
            }
        }
        if !loose.isEmpty {
            out.insert(LogDir(name: "日志文件", files: loose), at: 0)
        }
        return out
    }
}

// MARK: - 订阅

struct Subscription: Identifiable {
    var id: Int
    var name: String
    var url: String
    var schedule: String
    var status: Int
    var isDisabledFlag: Bool?
    var remark: String

    var enabled: Bool {
        if let d = isDisabledFlag { return !d }
        return status == 0
    }

    init(json: [String: Any]) {
        id = J.int(json["id"])
        name = J.str(json["name"])
        url = J.str(json["url"])
        schedule = J.str(json["schedule"])
        status = J.int(json["status"])
        if let d = J.first(json, ["isDisabled", "is_disabled"]) {
            isDisabledFlag = J.bool(d)
        } else {
            isDisabledFlag = nil
        }
        remark = J.str(json["remark"])
    }
}

// MARK: - 仪表盘

struct Metric: Identifiable {
    let id = UUID()
    let title: String
    let value: String
    let icon: String
}

struct TrendPoint: Identifiable {
    let id = UUID()
    let label: String
    let success: Int
    let fail: Int
    var total: Int { success + fail }
}

struct RankItem: Identifiable {
    let id = UUID()
    let name: String
    let value: String
}

struct RunningTask: Identifiable {
    let id = UUID()
    let name: String
    let detail: String
}

struct DashboardData {
    var metrics: [Metric] = []
    var system: [Metric] = []
    var trend: [TrendPoint] = []
    var topTime: [RankItem] = []
    var topCount: [RankItem] = []
    var labels: [RankItem] = []
    var running: [RunningTask] = []

    var isEmpty: Bool {
        metrics.isEmpty && system.isEmpty && trend.isEmpty && running.isEmpty
            && topTime.isEmpty && topCount.isEmpty && labels.isEmpty
    }
}

enum DashboardParser {

    static func metrics(from value: Any) -> [Metric] {
        let dict = J.dict(value)
        guard !dict.isEmpty else { return [] }
        // 青龙 /api/dashboard/overview：{ total, enabled, disabled, todayRuns, todaySuccess, todayFail, successRate, avgTime(ms) }
        let table: [(keys: [String], title: String, icon: String, kind: String)] = [
            (["total", "totalTasks", "totalTask", "totalCount", "taskCount"], "任务总数", "clock.fill", "int"),
            (["enabled", "enabledCount"], "已启用", "play.circle.fill", "int"),
            (["disabled", "disabledCount"], "已禁用", "pause.circle.fill", "int"),
            (["todayRuns", "runningTasks", "runningCount"], "今日运行", "bolt.fill", "int"),
            (["todaySuccess", "successCount", "successTasks", "success"], "今日成功", "checkmark.circle.fill", "int"),
            (["todayFail", "failCount", "failedTasks", "failed", "fail"], "今日失败", "xmark.octagon.fill", "int"),
            (["successRate"], "成功率", "percent", "percent"),
            (["avgTime"], "平均耗时", "timer", "msduration")
        ]
        var out: [Metric] = []
        for row in table {
            guard let v = J.first(dict, row.keys) else { continue }
            if v is [Any] || v is [String: Any] { continue }
            let num = J.double(v)
            var text: String
            switch row.kind {
            case "percent":
                text = String(format: "%.1f%%", num <= 1.0 ? num * 100 : num)
            case "msduration":
                text = formatDuration(num / 1000)
            default:
                text = "\(J.int(v))"
            }
            out.append(Metric(title: row.title, value: text, icon: row.icon))
        }
        return out
    }

    static func system(from value: Any) -> [Metric] {
        var out: [Metric] = []
        if let list = value as? [Any] {
            for item in list {
                let d = J.dict(item)
                let title = J.str(J.first(d, ["title", "name", "label"]))
                let v = J.str(J.first(d, ["value", "val", "text"]))
                if !title.isEmpty && !v.isEmpty {
                    out.append(Metric(title: title, value: v, icon: "cpu"))
                }
            }
            return out
        }
        let d = J.dict(value)
        guard !d.isEmpty else { return [] }
        if let cpu = J.first(d, ["cpu", "cpuUsage", "cpu_usage"]) {
            let num = J.double(cpu)
            out.append(Metric(title: "CPU", value: String(format: "%.1f%%", num <= 1.0 ? num * 100 : num), icon: "cpu"))
        }
        if let cpus = J.first(d, ["cpus", "cores"]) {
            out.append(Metric(title: "CPU 核心", value: "\(J.int(cpus)) 核", icon: "cpu"))
        }
        // 青龙 /api/dashboard/system：{ platform, uptime, memTotal, memFree, memUsagePercent, heapUsed, heapTotal, loadAvg, cpus }
        let memTotal = J.double(J.first(d, ["memTotal", "mem_total", "memoryTotal"]))
        let memFree = J.double(J.first(d, ["memFree", "mem_free", "memoryFree"]))
        let memUsedRaw = J.double(J.first(d, ["memUsed", "mem_used", "memoryUsed", "mem"]))
        let memUsed = memUsedRaw > 0 ? memUsedRaw : (memTotal > 0 && memFree > 0 ? memTotal - memFree : 0)
        if memTotal > 0 {
            let pct = J.str(J.first(d, ["memUsagePercent", "memUsage"]))
            let value = pct.isEmpty
                ? "\(formatBytes(memUsed))/\(formatBytes(memTotal))"
                : "\(formatBytes(memUsed))/\(formatBytes(memTotal)) (\(pct)%)"
            out.append(Metric(title: "内存", value: value, icon: "memorychip"))
        } else if memUsed > 0 {
            out.append(Metric(title: "内存", value: formatBytes(memUsed), icon: "memorychip"))
        }
        let heapUsed = J.double(J.first(d, ["heapUsed", "heap_used"]))
        let heapTotal = J.double(J.first(d, ["heapTotal", "heap_total"]))
        if heapTotal > 0 {
            out.append(Metric(title: "面板堆内存", value: "\(Int(heapUsed))/\(Int(heapTotal)) MB", icon: "memorychip"))
        }
        if let disk = J.first(d, ["disk", "diskUsage", "disk_usage"]) {
            let num = J.double(disk)
            out.append(Metric(title: "磁盘", value: num > 100 ? formatBytes(num) : String(format: "%.1f%%", num <= 1.0 ? num * 100 : num), icon: "internaldrive"))
        }
        if let uptime = J.first(d, ["uptime", "upTime"]) {
            out.append(Metric(title: "面板运行时长", value: formatDuration(J.double(uptime)), icon: "clock.arrow.circlepath"))
        }
        if let load = J.first(d, ["loadAvg", "load1", "load", "load_avg"]) {
            let text: String
            if let arr = load as? [Any] {
                text = arr.map { String(format: "%.2f", J.double($0)) }.joined(separator: " / ")
            } else {
                text = String(format: "%.2f", J.double(load))
            }
            out.append(Metric(title: "负载", value: text, icon: "waveform.path.ecg"))
        }
        return out
    }

    static func trend(from value: Any) -> [TrendPoint] {
        var list: [Any] = []
        if let arr = value as? [Any] {
            list = arr
        } else {
            let d = J.dict(value)
            list = J.arr(J.first(d, ["trend", "list", "data", "days", "items"]))
        }
        var out: [TrendPoint] = []
        for item in list {
            let d = J.dict(item)
            if d.isEmpty { continue }
            let rawLabel = J.str(J.first(d, ["date", "day", "label", "time", "name"]))
            let label: String
            if rawLabel.count > 5 && rawLabel.contains("-") {
                label = String(rawLabel.dropFirst(5).prefix(5))
            } else {
                label = rawLabel.isEmpty ? "—" : rawLabel
            }
            let success = J.int(J.first(d, ["success", "successCount", "successTasks"]))
            let failRaw = J.int(J.first(d, ["fail", "failCount", "failed", "failedTasks"]))
            let total = J.int(J.first(d, ["total", "count", "totalCount"]))
            let fail = failRaw > 0 ? failRaw : max(0, total - success)
            out.append(TrendPoint(label: label, success: success, fail: fail))
        }
        return Array(out.suffix(7))
    }

    static func running(from value: Any) -> [RunningTask] {
        var list: [Any] = []
        if let arr = value as? [Any] {
            list = arr
        } else {
            let d = J.dict(value)
            if let inner = J.first(d, ["running", "list", "data", "items"]) {
                list = J.arr(inner)
            }
        }
        return list.map { item in
            let d = J.dict(item)
            let name = J.str(J.first(d, ["name", "taskName", "command", "cmd"]))
            let detail = J.str(J.first(d, ["command", "cmd", "schedule", "pid", "status"]))
            return RunningTask(name: name.isEmpty ? "任务" : name, detail: detail)
        }
    }

    static func rows(from value: Any, keys: [String] = ["data", "list", "items", "ranks", "labels"]) -> [[String: Any]] {
        var arr: [Any] = []
        if let a = value as? [Any] {
            arr = a
        } else {
            let d = J.dict(value)
            arr = J.arr(J.first(d, keys))
            if arr.isEmpty && !d.isEmpty { arr = [d] }
        }
        return arr.map { J.dict($0) }.filter { !$0.isEmpty }
    }

    /// /api/dashboard/top-time: [{ rank, name, avgTime(ms), maxTime(ms) }]
    static func topTime(from value: Any) -> [RankItem] {
        rows(from: value).compactMap { d in
            let name = J.str(J.first(d, ["name", "taskName", "title", "command"]))
            if name.isEmpty { return nil }
            let avg = J.double(J.first(d, ["avgTime", "avg_time"]))
            let maxT = J.double(J.first(d, ["maxTime", "max_time"]))
            var parts: [String] = []
            if avg > 0 { parts.append("均 " + formatDuration(avg / 1000)) }
            if maxT > 0 { parts.append("最长 " + formatDuration(maxT / 1000)) }
            return RankItem(name: name, value: parts.isEmpty ? "—" : parts.joined(separator: " · "))
        }
    }

    /// /api/dashboard/top-count: [{ rank, name, runCount, avgTime, successRate }]
    static func topCount(from value: Any) -> [RankItem] {
        rows(from: value).compactMap { d in
            let name = J.str(J.first(d, ["name", "taskName", "title", "command"]))
            if name.isEmpty { return nil }
            let runs = J.int(J.first(d, ["runCount", "run_count", "count", "total"]))
            let rate = J.str(J.first(d, ["successRate", "success_rate"]))
            var parts = ["\(runs) 次"]
            if !rate.isEmpty { parts.append("成功率 " + rate + "%") }
            return RankItem(name: name, value: parts.joined(separator: " · "))
        }
    }

    /// /api/dashboard/labels: [{ label, count, todayRuns, successRate, avgTime }]
    static func labels(from value: Any) -> [RankItem] {
        rows(from: value).compactMap { d in
            let name = J.str(J.first(d, ["label", "name", "title"]))
            if name.isEmpty { return nil }
            let count = J.int(J.first(d, ["count", "total"]))
            let runs = J.int(J.first(d, ["todayRuns", "runs"]))
            return RankItem(name: name, value: "\(count) 个任务 · 今日 \(runs) 次")
        }
    }
}
