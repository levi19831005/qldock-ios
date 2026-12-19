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
    return s.replacingOccurrences(of: "T", with: " ").replacingOccurrences(of: ".000Z", with: "")
}

func formatDuration(_ seconds: Double) -> String {
    let s = Int(seconds)
    if s < 60 { return "\(s) 秒" }
    if s < 3600 { return "\(s / 60) 分 \(s % 60) 秒" }
    return "\(s / 3600) 时 \((s % 3600) / 60) 分"
}

func formatBytes(_ value: Double) -> String {
    if value >= 1_073_741_824 { return String(format: "%.1f GB", value / 1_073_741_824) }
    if value >= 1_048_576 { return String(format: "%.1f MB", value / 1_048_576) }
    if value >= 1024 { return String(format: "%.1f KB", value / 1024) }
    return "\(Int(value)) B"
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

    var enabled: Bool {
        if let d = isDisabledFlag { return !d }
        return status == 0
    }
    var statusText: String { enabled ? "已启用" : "已禁用" }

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

// MARK: - 脚本

struct ScriptFile: Identifiable {
    let id = UUID()
    var name: String
    var path: String
    var isDir: Bool
    var size: Int
    var mtime: String

    init(json: [String: Any], parentPath: String) {
        let rawName = J.str(J.first(json, ["name", "filename", "fileName"]))
        let rawPath = J.str(J.first(json, ["path", "fullPath", "full_path"]))
        let resolvedName = rawName.isEmpty ? (rawPath as NSString).lastPathComponent : rawName
        name = resolvedName

        let dirFlag = J.first(json, ["isDir", "is_dir", "directory"])
        let type = J.str(json["type"]).lowercased()
        if let b = dirFlag as? Bool {
            isDir = b
        } else if let s = dirFlag as? String {
            isDir = (s == "true" || s == "1" || s == "directory" || s == "dir")
        } else if let n = dirFlag as? NSNumber {
            isDir = n.boolValue
        } else {
            isDir = (type == "directory" || type == "dir" || type == "folder" || type == "1") || rawName.hasSuffix("/")
        }
        if json["children"] != nil { isDir = true }

        size = J.int(json["size"])
        mtime = J.str(J.first(json, ["mtime", "updatedAt", "createdAt"]))

        if rawPath.isEmpty {
            path = parentPath.isEmpty ? resolvedName : parentPath + "/" + resolvedName
        } else {
            path = rawPath
        }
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
        let table: [(keys: [String], title: String, icon: String, kind: String)] = [
            (["totalTasks", "totalTask", "totalCount", "taskCount", "total"], "任务总数", "clock.fill", "int"),
            (["runningTasks", "runningCount", "running"], "运行中", "bolt.fill", "int"),
            (["successCount", "successTasks", "success"], "成功", "checkmark.circle.fill", "int"),
            (["failCount", "failedTasks", "failed", "fail"], "失败", "xmark.octagon.fill", "int"),
            (["successRate"], "成功率", "percent", "percent"),
            (["avgTime"], "平均耗时", "timer", "duration"),
            (["maxTime"], "最长耗时", "timer.square", "duration"),
            (["idleTasks", "idle"], "空闲任务", "moon.zzz.fill", "int")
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
            case "duration":
                text = formatDuration(num)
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
        let memTotal = J.double(J.first(d, ["memTotal", "mem_total", "memoryTotal"]))
        let memUsed = J.double(J.first(d, ["memUsed", "mem_used", "memoryUsed", "mem"]))
        if memTotal > 0 {
            out.append(Metric(title: "内存", value: "\(formatBytes(memUsed))/\(formatBytes(memTotal))", icon: "memorychip"))
        } else if memUsed > 0 {
            out.append(Metric(title: "内存", value: formatBytes(memUsed), icon: "memorychip"))
        }
        if let disk = J.first(d, ["disk", "diskUsage", "disk_usage"]) {
            let num = J.double(disk)
            out.append(Metric(title: "磁盘", value: num > 100 ? formatBytes(num) : String(format: "%.1f%%", num <= 1.0 ? num * 100 : num), icon: "internaldrive"))
        }
        if let uptime = J.first(d, ["uptime", "upTime"]) {
            out.append(Metric(title: "运行时长", value: formatDuration(J.double(uptime)), icon: "clock.arrow.circlepath"))
        }
        if let load = J.first(d, ["load1", "load", "loadAvg", "load_avg"]) {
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

    static func rank(from value: Any, valueKeys: [String]) -> [RankItem] {
        var list: [Any] = []
        if let arr = value as? [Any] {
            list = arr
        } else {
            let d = J.dict(value)
            list = J.arr(J.first(d, ["list", "data", "items", "ranks", "labels"]))
            if list.isEmpty && !d.isEmpty { list = [d] }
        }
        var out: [RankItem] = []
        for item in list {
            let d = J.dict(item)
            if d.isEmpty { continue }
            let name = J.str(J.first(d, ["name", "label", "taskName", "title", "command"]))
            if name.isEmpty { continue }
            let v = J.first(d, valueKeys) ?? J.first(d, ["count", "total", "value"])
            var text = J.str(v)
            if text.isEmpty, let n = v as? NSNumber { text = n.stringValue }
            out.append(RankItem(name: name, value: text.isEmpty ? "—" : text))
        }
        return out
    }
}
