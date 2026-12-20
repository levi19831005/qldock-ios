import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case unauthorized
    case twoFactorRequired
    case server(code: Int, message: String)
    case http(Int, String)
    case network(String)
    case decoding(String)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "面板地址无效"
        case .unauthorized:
            return "登录已过期，请重新登录"
        case .twoFactorRequired:
            return "该账号已开启两步验证，请输入 6 位动态码"
        case .server(let code, let message):
            return message.isEmpty ? "请求失败 (code \(code))" : message
        case .http(let status, let text):
            return "HTTP \(status) \(text)"
        case .network(let message):
            return "网络错误：\(message)"
        case .decoding(let message):
            return "数据解析失败：\(message)"
        }
    }
}

/// 自签证书放行：仅对当前面板主机生效。
final class TrustDelegate: NSObject, URLSessionDelegate {
    let host: String
    init(host: String) { self.host = host }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        let space = challenge.protectionSpace
        if space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = space.serverTrust,
           host.isEmpty || space.host == host {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}

/// 青龙面板 API 客户端（接口路径取自 Android 版 青龙助手 1.0.51 的 dex）。
final class APIClient {
    let baseURL: URL
    var token: String?
    private let session: URLSession
    private let trustDelegate: TrustDelegate

    init(baseURL: URL, token: String? = nil) {
        self.baseURL = baseURL
        self.token = token
        let d = TrustDelegate(host: baseURL.host ?? "")
        self.trustDelegate = d
        let cfg = URLSessionConfiguration.default
        cfg.timeoutIntervalForRequest = 20
        cfg.timeoutIntervalForResource = 45
        cfg.requestCachePolicy = .reloadIgnoringLocalCacheData
        self.session = URLSession(configuration: cfg, delegate: d, delegateQueue: nil)
    }

    private func makeURL(_ path: String, query: [String: String]) throws -> URL {
        var comps = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        var basePath = comps?.path ?? ""
        if basePath.hasSuffix("/") { basePath.removeLast() }
        let p = path.hasPrefix("/") ? path : "/" + path
        comps?.path = basePath + p
        if !query.isEmpty {
            comps?.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps?.url else { throw APIError.invalidURL }
        return url
    }

    func request(_ method: String, _ path: String,
                 query: [String: String] = [:],
                 body: Any? = nil) async throws -> Any {
        let url = try makeURL(path, query: query)
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        if let token = token, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        if let body = body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])
        }

        let result: (Data, URLResponse)
        do {
            result = try await session.data(for: req)
        } catch {
            throw APIError.network(error.localizedDescription)
        }
        let data = result.0
        let response = result.1

        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw APIError.unauthorized }

        var json: Any?
        if !data.isEmpty {
            json = try? JSONSerialization.jsonObject(with: data, options: [.fragmentsAllowed])
        }

        if let dict = json as? [String: Any] {
            let code = J.int(dict["code"])
            if code == 401 { throw APIError.unauthorized }
            if code == 420 { throw APIError.twoFactorRequired }
            if code == 0 || (code >= 200 && code < 300) {
                return dict["data"] ?? [:]
            }
            let msg = J.str(dict["message"])
            if status >= 400 { throw APIError.http(status, msg) }
            throw APIError.server(code: code, message: msg)
        }

        if status >= 400 {
            let text = String(data: data, encoding: .utf8) ?? ""
            throw APIError.http(status, text.isEmpty ? "" : String(text.prefix(200)))
        }
        if let text = String(data: data, encoding: .utf8) { return text }
        throw APIError.decoding("空响应")
    }

    // MARK: - 用户

    func login(username: String, password: String) async throws -> [String: Any] {
        let data = try await request("POST", "api/user/login", body: ["username": username, "password": password])
        return J.dict(data)
    }

    func twoFactorLogin(username: String, password: String, code: String) async throws -> [String: Any] {
        let data = try await request("PUT", "api/user/two-factor/login",
                                     body: ["username": username, "password": password, "code": code])
        return J.dict(data)
    }

    func fetchUser() async throws -> [String: Any] {
        J.dict(try await request("GET", "api/user"))
    }

    func logout() async {
        _ = try? await request("POST", "api/user/logout")
    }

    // MARK: - 定时任务

    func fetchCrons(page: Int = 1, size: Int = 200, search: String = "") async throws -> (items: [Cron], total: Int) {
        let data = try await request("GET", "api/crons", query: [
            "page": "\(page)", "size": "\(size)", "searchValue": search, "filters": "", "sorter": ""
        ])
        if let dict = data as? [String: Any] {
            let list = J.arr(J.first(dict, ["data", "list", "items", "crons"]))
            let total = J.int(J.first(dict, ["total", "count"]))
            return (list.map { Cron(json: J.dict($0)) }, total > 0 ? total : list.count)
        }
        let list = J.arr(data)
        return (list.map { Cron(json: J.dict($0)) }, list.count)
    }

    func fetchCron(id: Int) async throws -> [String: Any]? {
        let data = try await request("GET", "api/crons/\(id)")
        if let dict = data as? [String: Any] { return dict }
        if let arr = data as? [Any], let first = arr.first as? [String: Any] { return first }
        return nil
    }

    func cronAction(_ action: String, ids: [Int]) async throws {
        // 青龙 /api/crons/{run,stop,enable,disable,pin,unpin} 的 body 是纯数字数组
        _ = try await request("PUT", "api/crons/\(action)", body: ids)
    }

    func createCron(name: String, command: String, schedule: String, labels: [String]) async throws {
        let body: [String: Any] = ["name": name, "command": command, "schedule": schedule, "labels": labels]
        _ = try await request("POST", "api/crons", body: body)
    }

    func updateCron(id: Int, name: String, command: String, schedule: String, labels: [String]) async throws {
        _ = try await request("PUT", "api/crons", body: [
            "id": id, "name": name, "command": command, "schedule": schedule, "labels": labels
        ])
    }

    func deleteCrons(ids: [Int]) async throws {
        _ = try await request("DELETE", "api/crons", body: ids)
    }

    func fetchCronLog(id: Int) async throws -> String {
        let data = try await request("GET", "api/crons/\(id)/log")
        if let s = data as? String { return s }
        let d = J.dict(data)
        if let s = J.first(d, ["log", "content", "data"]) as? String { return s }
        return ""
    }

    // MARK: - 环境变量

    func fetchEnvs(search: String = "") async throws -> [EnvVar] {
        let data = try await request("GET", "api/envs", query: ["searchValue": search, "page": "1", "size": "500"])
        let list: [Any]
        if let dict = data as? [String: Any] {
            list = J.arr(J.first(dict, ["data", "list", "items"]))
        } else {
            list = J.arr(data)
        }
        return list.map { EnvVar(json: J.dict($0)) }
    }

    func saveEnv(_ env: EnvVar) async throws {
        if env.id > 0 {
            _ = try await request("PUT", "api/envs", body: [
                "id": env.id, "name": env.name, "value": env.value, "remarks": env.remarks, "labels": env.labels
            ])
        } else {
            // 青龙 POST /api/envs 的 body 是数组：[{ name, value, remarks, labels }]
            _ = try await request("POST", "api/envs", body: [[
                "name": env.name, "value": env.value, "remarks": env.remarks, "labels": env.labels
            ]])
        }
    }

    func envAction(_ action: String, ids: [Int]) async throws {
        _ = try await request("PUT", "api/envs/\(action)", body: ids)
    }

    func deleteEnvs(ids: [Int]) async throws {
        _ = try await request("DELETE", "api/envs", body: ids)
    }

    // MARK: - 脚本

    func fetchScripts(path: String) async throws -> [ScriptFile] {
        let data = try await request("GET", "api/scripts", query: ["path": path, "searchValue": ""])
        let list: [Any]
        if let dict = data as? [String: Any] {
            list = J.arr(J.first(dict, ["data", "list", "items", "children"]))
        } else {
            list = J.arr(data)
        }
        return list.map { ScriptFile(json: J.dict($0), parentPath: path) }
    }

    /// 青龙：GET /api/scripts/detail?path=<相对目录>&file=<文件名> → data 为文件内容字符串。
    func fetchScriptContent(directory: String, filename: String, fullPath: String) async throws -> String {
        let attempts: [[String: String]] = [
            ["path": directory, "file": filename],
            ["path": directory, "filename": filename],
            ["path": fullPath]
        ]
        var lastError: Error = APIError.server(code: 400, message: "读取脚本失败")
        for q in attempts {
            do {
                let data = try await request("GET", "api/scripts/detail", query: q)
                if let s = data as? String { return s }
                let d = J.dict(data)
                if let s = J.first(d, ["content", "body", "text", "data"]) as? String { return s }
                if let dict = data as? [String: Any], dict.isEmpty { return "" }
            } catch let e as APIError {
                if case .unauthorized = e { throw e }
                lastError = e
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    func saveScript(directory: String, filename: String, content: String) async throws {
        _ = try await request("POST", "api/scripts", body: [
            "path": directory, "filename": filename, "content": content
        ])
    }

    /// 导入本地文件到脚本目录：
    ///  - 文本文件走 POST api/scripts（filename/path/content），兼容各版本面板
    ///  - 二进制文件走 multipart 上传（字段 file），仅新面板支持
    func importScriptFile(directory: String, filename: String, data: Data) async throws {
        if let text = String(data: data, encoding: .utf8), !text.contains("\0") {
            try await saveScript(directory: directory, filename: filename, content: text)
            return
        }
        try await uploadScriptFile(directory: directory, filename: filename, data: data)
    }

    /// 上传本地文件到脚本目录（multipart/form-data，字段名 file）
    func uploadScriptFile(directory: String, filename: String, data: Data, mimeType: String = "application/octet-stream") async throws {
        let boundary = "----QLDockBoundary\(UUID().uuidString)"
        var body = Data()
        func appendField(_ name: String, _ value: String) {
            body.append("--\(boundary)\r\n".data(using: .utf8)!)
            body.append("Content-Disposition: form-data; name=\"\(name)\"\r\n\r\n".data(using: .utf8)!)
            body.append("\(value)\r\n".data(using: .utf8)!)
        }
        appendField("filename", filename)
        appendField("path", directory)
        body.append("--\(boundary)\r\n".data(using: .utf8)!)
        body.append("Content-Disposition: form-data; name=\"file\"; filename=\"\(filename)\"\r\n".data(using: .utf8)!)
        body.append("Content-Type: \(mimeType)\r\n\r\n".data(using: .utf8)!)
        body.append(data)
        body.append("\r\n--\(boundary)--\r\n".data(using: .utf8)!)

        var req = URLRequest(url: try makeURL("api/scripts", query: [:]))
        req.httpMethod = "POST"
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        if let token = token, !token.isEmpty {
            req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
        req.httpBody = body

        let result: Data
        let response: URLResponse
        do {
            (result, response) = try await session.data(for: req)
        } catch {
            throw APIError.network(error.localizedDescription)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status == 401 { throw APIError.unauthorized }
        if let dict = (try? JSONSerialization.jsonObject(with: result)) as? [String: Any] {
            let code = J.int(dict["code"])
            if code == 401 { throw APIError.unauthorized }
            if code >= 200 && code < 300 { return }
            throw APIError.server(code: code, message: J.str(dict["message"]))
        }
        if status >= 400 {
            throw APIError.http(status, String(data: result, encoding: .utf8) ?? "")
        }
    }

    /// 新建目录（面板 api/scripts 的 directory 字段）
    func createScriptDirectory(directory: String, name: String) async throws {
        _ = try await request("POST", "api/scripts", body: [
            "filename": name, "path": directory, "directory": name
        ])
    }

    // MARK: - 配置文件（面板 /ql/config 目录）

    /// GET /api/configs/files → [{ title, value }]
    func fetchConfigFiles() async throws -> [String] {
        let data = try await request("GET", "api/configs/files")
        let list: [Any]
        if let dict = data as? [String: Any] {
            list = J.arr(J.first(dict, ["data", "list", "items"]))
        } else {
            list = J.arr(data)
        }
        return list.map { J.str(J.first(J.dict($0), ["title", "value", "name", "file"])) }
            .filter { !$0.isEmpty }
    }

    /// GET /api/configs/detail?path=<文件名> → 文件内容（部分版本用 file 参数）
    func fetchConfigContent(path: String) async throws -> String {
        let attempts: [[String: String]] = [
            ["path": path],
            ["file": path],
            ["path": path, "file": path]
        ]
        var lastError: Error = APIError.server(code: 400, message: "读取配置文件失败")
        for q in attempts {
            do {
                let data = try await request("GET", "api/configs/detail", query: q)
                if let s = data as? String { return s }
                let d = J.dict(data)
                if let s = J.first(d, ["content", "data", "text"]) as? String { return s }
                if data is [String: Any] { return "" }
            } catch let e as APIError {
                if case .unauthorized = e { throw e }
                lastError = e
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    /// POST /api/configs/save  body: { name, content }
    func saveConfig(name: String, content: String) async throws {
        _ = try await request("POST", "api/configs/save", body: ["name": name, "content": content])
    }

    // MARK: - 依赖

    func fetchDependencies(search: String = "") async throws -> [Dependency] {
        let data = try await request("GET", "api/dependencies", query: ["searchValue": search])
        let list: [Any]
        if let dict = data as? [String: Any] {
            list = J.arr(J.first(dict, ["data", "list", "items"]))
        } else {
            list = J.arr(data)
        }
        return list.map { Dependency(json: J.dict($0)) }
    }

    /// POST /api/dependencies  body: [{ name, type, remark }]（type: 0=nodejs, 1=python3, 2=linux）
    func createDependencies(names: [String], type: Int, remark: String = "") async throws {
        let body: [[String: Any]] = names.map { ["name": $0, "type": type, "remark": remark] }
        _ = try await request("POST", "api/dependencies", body: body)
    }

    func deleteDependencies(ids: [Int]) async throws {
        _ = try await request("DELETE", "api/dependencies", body: ids)
    }

    func reinstallDependencies(ids: [Int]) async throws {
        _ = try await request("PUT", "api/dependencies/reinstall", body: ids)
    }

    // MARK: - 订阅

    func fetchSubscriptions(search: String = "") async throws -> [Subscription] {
        let data = try await request("GET", "api/subscriptions", query: ["searchValue": search])
        let list: [Any]
        if let dict = data as? [String: Any] {
            list = J.arr(J.first(dict, ["data", "list", "items"]))
        } else {
            list = J.arr(data)
        }
        return list.map { Subscription(json: J.dict($0)) }
    }

    func subscriptionAction(_ action: String, ids: [Int]) async throws {
        _ = try await request("PUT", "api/subscriptions/\(action)", body: ids)
    }

    func deleteSubscriptions(ids: [Int]) async throws {
        _ = try await request("DELETE", "api/subscriptions", body: ids)
    }

    // MARK: - 日志

    /// GET /api/logs → 日志目录树（IFile 结构）
    func fetchLogs(path: String = "") async throws -> [ScriptFile] {
        let attempts: [[String: String]] = path.isEmpty
            ? [["path": ""], [:]]
            : [["path": path]]
        var lastError: Error = APIError.server(code: 400, message: "读取日志失败")
        for q in attempts {
            do {
                let data = try await request("GET", "api/logs", query: q)
                let list: [Any]
                if let dict = data as? [String: Any] {
                    list = J.arr(J.first(dict, ["data", "list", "items", "children"]))
                } else {
                    list = J.arr(data)
                }
                return list.map { ScriptFile(json: J.dict($0), parentPath: path) }
            } catch let e as APIError {
                if case .unauthorized = e { throw e }
                lastError = e
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    /// GET /api/logs → 日志目录树（目录 + 子文件）
    func fetchLogDirs() async throws -> [LogDir] {
        var lastError: Error = APIError.server(code: 400, message: "读取日志失败")
        for q in [[String: String](), ["path": ""]] {
            do {
                let data = try await request("GET", "api/logs", query: q)
                let list: [Any]
                if let dict = data as? [String: Any] {
                    list = J.arr(J.first(dict, ["data", "list", "items", "children", "dirs"]))
                } else {
                    list = J.arr(data)
                }
                return LogDir.parse(list)
            } catch let e as APIError {
                if case .unauthorized = e { throw e }
                lastError = e
            } catch {
                lastError = error
            }
        }
        throw lastError
    }

    /// 日志文本：新版 GET api/logs/detail?path=<目录>&file=<文件名>；旧版 GET api/logs/<目录>/<文件名>
    func fetchLogContent(path: String, file: String) async throws -> String {
        var lastError: Error = APIError.server(code: 400, message: "读取日志失败")
        do {
            let data = try await request("GET", "api/logs/detail", query: ["path": path, "file": file])
            if let s = data as? String { return s }
            let d = J.dict(data)
            if let s = J.first(d, ["content", "data", "text"]) as? String { return s }
            if data is [String: Any] { return "" }
        } catch let e as APIError {
            if case .unauthorized = e { throw e }
            lastError = e
        } catch {
            lastError = error
        }
        let legacyPath = path.isEmpty ? "api/logs/\(file)" : "api/logs/\(path)/\(file)"
        do {
            let data = try await request("GET", legacyPath, query: [:])
            if let s = data as? String { return s }
            let d = J.dict(data)
            if let s = J.first(d, ["content", "data", "text"]) as? String { return s }
            return ""
        } catch let e as APIError {
            if case .unauthorized = e { throw e }
            throw e
        } catch {
            throw lastError
        }
    }

    /// GET /api/user/login-log → 登录记录
    func fetchLoginLog() async throws -> [[String: Any]] {
        let data = try await request("GET", "api/user/login-log")
        let list: [Any]
        if let dict = data as? [String: Any] {
            list = J.arr(J.first(dict, ["data", "list", "items"]))
        } else {
            list = J.arr(data)
        }
        return list.map { J.dict($0) }
    }

    // MARK: - 仪表盘 / 系统

    func dashboard(_ name: String) async throws -> Any {
        try await request("GET", "api/dashboard/\(name)")
    }

    func system() async throws -> Any {
        try await request("GET", "api/system")
    }
}
