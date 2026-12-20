import Foundation
import Combine
import UIKit

final class AppState: ObservableObject {
    @Published var servers: [ServerConfig] = []
    @Published var currentServerID: UUID?
    @Published var isLoggedIn = false
    @Published var isBootstrapping = true
    @Published var username = ""
    @Published var twoFactorRequired = false
    @Published var busy = false
    @Published var loginError: String?
    /// 个人资料（可在「我的」页修改）
    @Published var nickname: String = ""
    @Published var avatarImage: UIImage? = nil

    private var client: APIClient?
    private let defaults = UserDefaults.standard
    private let serversKey = "qldock.servers"
    private let currentKey = "qldock.currentServer"
    private var didBootstrap = false
    private let nicknameKey = "ql.profile.nickname"

    private var avatarPath: String {
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        return dir.appendingPathComponent("avatar.jpg").path
    }

    /// 读取本地保存的头像与昵称
    func loadProfile() {
        nickname = defaults.string(forKey: nicknameKey) ?? ""
        if let img = UIImage(contentsOfFile: avatarPath) {
            avatarImage = img
        } else {
            avatarImage = nil
        }
    }

    func saveNickname(_ n: String) {
        let v = n.trimmingCharacters(in: .whitespacesAndNewlines)
        nickname = v
        defaults.set(v, forKey: nicknameKey)
    }

    func saveAvatar(_ image: UIImage) {
        let side: CGFloat = 360
        let size = image.size
        let scale = min(1, side / max(size.width, size.height, 1))
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: target)
        let resized = renderer.image { _ in image.draw(in: CGRect(origin: .zero, size: target)) }
        if let data = resized.jpegData(compressionQuality: 0.85) {
            try? data.write(to: URL(fileURLWithPath: avatarPath), options: .atomic)
            avatarImage = UIImage(contentsOfFile: avatarPath) ?? resized
        }
    }

    func clearProfile() {
        defaults.removeObject(forKey: nicknameKey)
        try? FileManager.default.removeItem(atPath: avatarPath)
        nickname = ""
        avatarImage = nil
    }

    var api: APIClient { client! }

    var currentServer: ServerConfig? {
        servers.first { $0.id == currentServerID }
    }

    // MARK: - 凭据存取

    private func tokenAccount(_ id: UUID) -> String { "token.\(id.uuidString)" }
    private func passAccount(_ id: UUID) -> String { "pass.\(id.uuidString)" }

    func savedPassword(for id: UUID) -> String? {
        KeychainStore.read(account: passAccount(id))
    }

    // MARK: - 持久化

    private func loadServers() {
        if let data = defaults.data(forKey: serversKey),
           let list = try? JSONDecoder().decode([ServerConfig].self, from: data) {
            servers = list
        }
        if let s = defaults.string(forKey: currentKey), let id = UUID(uuidString: s) {
            currentServerID = id
        }
        if currentServerID == nil { currentServerID = servers.first?.id }
    }

    private func saveServers() {
        if let data = try? JSONEncoder().encode(servers) {
            defaults.set(data, forKey: serversKey)
        }
        if let id = currentServerID {
            defaults.set(id.uuidString, forKey: currentKey)
        } else {
            defaults.removeObject(forKey: currentKey)
        }
    }

    // MARK: - 启动

    @MainActor
    func bootstrap() async {
        if didBootstrap { return }
        didBootstrap = true
        loadServers()
        loadProfile()

        guard let srv = currentServer,
              let token = KeychainStore.read(account: tokenAccount(srv.id)), !token.isEmpty,
              let url = URL(string: srv.address) else {
            isBootstrapping = false
            return
        }

        let c = APIClient(baseURL: url, token: token)
        do {
            let user = try await c.fetchUser()
            client = c
            username = J.str(J.first(user, ["username", "name"]))
            if username.isEmpty { username = srv.username }
            isLoggedIn = true
        } catch APIError.unauthorized {
            KeychainStore.delete(account: tokenAccount(srv.id))
        } catch {
            // 网络暂时不可用时停在登录页，保留地址供重试
            loginError = error.localizedDescription
        }
        isBootstrapping = false
    }

    // MARK: - 登录

    func normalizeAddress(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.isEmpty { return s }
        if !s.lowercased().hasPrefix("http://") && !s.lowercased().hasPrefix("https://") {
            s = "http://" + s
        }
        while s.hasSuffix("/") { s.removeLast() }
        return s
    }

    private func hostName(_ address: String) -> String {
        if let host = URL(string: address)?.host, !host.isEmpty {
            if let port = URL(string: address)?.port { return "\(host):\(port)" }
            return host
        }
        return address
    }

    @MainActor
    @discardableResult
    func login(address: String, username: String, password: String, code: String?,
               remember: Bool, serverName: String? = nil) async -> Bool {
        loginError = nil
        let normalized = normalizeAddress(address)
        guard let url = URL(string: normalized), url.host != nil else {
            loginError = "面板地址无效，例如 http://192.168.1.10:5700"
            return false
        }

        busy = true
        defer { busy = false }

        do {
            let c = APIClient(baseURL: url)
            if let code = code, !code.isEmpty {
                let res = try await c.twoFactorLogin(username: username, password: password, code: code)
                try await finishLogin(client: c, res: res, address: normalized, username: username,
                                      password: password, remember: remember, serverName: serverName)
                return true
            }

            let res = try await c.login(username: username, password: password)
            let token = J.str(res["token"])
            if token.isEmpty {
                if J.bool(J.first(res, ["twoFactorActivated", "twoFactor", "needTwoFactor"])) {
                    twoFactorRequired = true
                    return false
                }
                throw APIError.server(code: 400, message: "登录响应中没有 token")
            }
            try await finishLogin(client: c, res: res, address: normalized, username: username,
                                  password: password, remember: remember, serverName: serverName)
            return true
        } catch APIError.twoFactorRequired {
            // 青龙登录接口对开启 2FA 的账号返回 code=420，此时需要再提交 6 位动态码
            twoFactorRequired = true
            loginError = nil
            return false
        } catch {
            if case APIError.unauthorized = error {
                loginError = "账号或密码错误，或需要动态码"
            } else {
                loginError = error.localizedDescription
            }
            return false
        }
    }

    @MainActor
    private func finishLogin(client c: APIClient, res: [String: Any], address: String, username: String,
                             password: String, remember: Bool, serverName: String?) async throws {
        let token = J.str(res["token"])
        guard !token.isEmpty else {
            throw APIError.server(code: 400, message: "登录响应中没有 token")
        }
        c.token = token

        var srv: ServerConfig
        if let idx = servers.firstIndex(where: { $0.address == address && $0.username == username }) {
            srv = servers[idx]
            if let n = serverName, !n.isEmpty { srv.name = n }
        } else {
            srv = ServerConfig(name: (serverName?.isEmpty == false ? serverName! : hostName(address)),
                               address: address, username: username)
            servers.append(srv)
        }

        currentServerID = srv.id
        KeychainStore.write(token, account: tokenAccount(srv.id))
        if remember {
            KeychainStore.write(password, account: passAccount(srv.id))
        } else {
            KeychainStore.delete(account: passAccount(srv.id))
        }
        saveServers()

        client = c
        self.username = username
        isLoggedIn = true
        twoFactorRequired = false
        loginError = nil
    }

    @MainActor
    func cancelTwoFactor() {
        twoFactorRequired = false
        loginError = nil
    }

    // MARK: - 会话

    @MainActor
    func sessionExpired() {
        if let id = currentServerID {
            KeychainStore.delete(account: tokenAccount(id))
        }
        client = nil
        isLoggedIn = false
        twoFactorRequired = false
        loginError = "登录已过期，请重新登录"
    }

    @MainActor
    func logout() {
        if let c = client {
            Task { await c.logout() }
        }
        if let id = currentServerID {
            KeychainStore.delete(account: tokenAccount(id))
        }
        client = nil
        isLoggedIn = false
        twoFactorRequired = false
        username = ""
        loginError = nil
    }

    /// 退出登录并清空本地数据：删除所有服务器配置、凭据与本地设置
    @MainActor
    func logoutAndClearAll() {
        if let c = client {
            Task { await c.logout() }
        }
        for s in servers {
            KeychainStore.delete(account: tokenAccount(s.id))
            KeychainStore.delete(account: passAccount(s.id))
        }
        if let id = currentServerID {
            KeychainStore.delete(account: tokenAccount(id))
            KeychainStore.delete(account: passAccount(id))
        }
        let d = UserDefaults.standard
        d.removeObject(forKey: serversKey)
        d.removeObject(forKey: currentKey)
        clearProfile()
        ThemeStore.shared.resetToDefaults()
        d.synchronize()

        servers = []
        currentServerID = nil
        client = nil
        isLoggedIn = false
        twoFactorRequired = false
        username = ""
        loginError = nil
    }

    @MainActor
    func switchServer(_ srv: ServerConfig) async {
        currentServerID = srv.id
        saveServers()
        loginError = nil

        if let token = KeychainStore.read(account: tokenAccount(srv.id)), !token.isEmpty,
           let url = URL(string: srv.address) {
            let c = APIClient(baseURL: url, token: token)
            do {
                let user = try await c.fetchUser()
                client = c
                let name = J.str(J.first(user, ["username", "name"]))
                username = name.isEmpty ? srv.username : name
                isLoggedIn = true
                twoFactorRequired = false
                return
            } catch {
                // 令牌失效或网络不可用，回到登录页
            }
        }
        client = nil
        isLoggedIn = false
        twoFactorRequired = false
    }

    @MainActor
    func deleteServer(_ srv: ServerConfig) {
        KeychainStore.delete(account: tokenAccount(srv.id))
        KeychainStore.delete(account: passAccount(srv.id))
        servers.removeAll { $0.id == srv.id }
        if currentServerID == srv.id {
            currentServerID = servers.first?.id
            client = nil
            isLoggedIn = false
            username = ""
        }
        saveServers()
    }
}
