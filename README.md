# 青龙助手 iOS 原生复刻（SwiftUI，TrollStore IPA）

按 Android 版 **青龙助手 1.0.51（com.qinglongwu.dock）** 的界面与功能，用 SwiftUI 原生复刻的 iOS 客户端。
通过 GitHub Actions 的 macOS runner 编译成未签名 arm64 IPA，TrollStore 安装。**不需要 Mac。**

> 和 `trollstore-qlwrapper/` 的区别：那个是 WKWebView 套壳；这个是原生 SwiftUI 界面，直接调青龙面板 `api/*` 接口。

## 功能对照（Android 版 → iOS 原生版）

| 模块 | 接口（取自 APK dex） | 已实现 |
|---|---|---|
| 登录 / 2FA | `POST api/user/login`、`POST api/user/two-factor/login`、`GET api/user`、`POST api/user/logout` | ✅ 账号密码登录、6 位动态码、记住密码（钥匙串） |
| 多服务器 | 本地保存 + 自动切换 | ✅ 服务器列表、切换、删除、添加（登录并保存） |
| 仪表盘 | `api/dashboard/overview`、`system`、`trend`、`runtime`、`top-time`、`top-count`、`labels`（旧版回退 `api/system` + `api/crons`） | ✅ 概况卡片、系统资源、7 日趋势柱状图、运行中任务、排行、标签统计 |
| 定时任务 | `api/crons`（GET/POST/PUT/DELETE）、`api/crons/{id}`、`api/crons/{id}/log`、`run`/`stop`/`enable`/`disable`/`pin`/`unpin` | ✅ 列表、搜索、新建、编辑、删除、启停、运行/停止、置顶、日志、常用 Cron 预设 |
| 环境变量 | `api/envs`、`api/envs/enable`、`disable`、`DELETE api/envs` | ✅ 列表、搜索、新增、编辑（名称/值/备注）、启停、删除 |
| 脚本 | `api/scripts`、`api/scripts/detail` | ✅ 目录浏览、源码查看/编辑、保存、新建文件 |
| 我的 | — | ✅ 当前连接、服务器管理、退出登录、关于 |
| 安全 | — | ✅ Token/密码存系统钥匙串（Keychain）、ATS 放行局域网 http、自签 https 证书放行（仅当前面板主机） |

## 构建：方式一（GitHub Actions，无需 Mac）

1. 新建一个 GitHub 仓库（私有也行），把 **`trollstore-qldock-native/` 整个目录** 推到仓库根目录（保持目录名不变；工作流路径是 `trollstore-qldock-native/**`）。
2. 打开仓库 → **Actions** → 左侧选 **build-native-ipa** → **Run workflow** → Run。
3. 等 2~4 分钟，点进这次运行 → 页面底部 **Artifacts** → 下载 **QLDock-native-ipa**（zip，解压得 `QLDock.ipa`）。

命令行等价操作：

```bash
cd trollstore-qldock-native
git init && git add . && git commit -m "native qldock"
git branch -M main
git remote add origin https://github.com/<USER>/<REPO>.git
git push -u origin main
gh workflow run build-native-ipa -R <USER>/<REPO> --ref main
gh run download -R <USER>/<REPO> -n QLDock-native-ipa -D out
```

## 安装（TrollStore）

1. 把 `QLDock.ipa` 传到手机（AirDrop / iCloud / Filza / 局域网 HTTP）。
2. TrollStore → `+` → 选 `QLDock.ipa`；或在「文件」里长按 IPA → 共享 → TrollStore。
3. 打开「青龙助手」→ 填面板地址（如 `http://192.168.1.10:5700`）+ 账号密码 → 登录。
4. 首次访问局域网会弹「本地网络」权限，允许即可。

TrollStore 支持范围以你设备系统为准（TrollStore 2 主要覆盖 iOS 14.0–16.6.1 / 17.0，视设备而定）；本工程最低 iOS 15.0。

## 目录结构

```
trollstore-qldock-native/
├─ Sources/
│  ├─ main.swift / AppDelegate.swift      # UIKit 入口 + UIHostingController
│  ├─ Models.swift                        # Cron / EnvVar / ScriptFile / 仪表盘模型 + JSON 容错解析
│  ├─ APIClient.swift                     # 青龙 API 客户端（async/await，自签证书放行）
│  ├─ AppState.swift                      # 登录态、多服务器、Keychain 凭据
│  ├─ KeychainStore.swift                 # 钥匙串封装
│  └─ Views/
│     ├─ RootView.swift / LoginView.swift
│     ├─ DashboardView.swift
│     ├─ CronViews.swift                  # 列表 / 详情 / 编辑 / 日志
│     ├─ EnvViews.swift
│     ├─ ScriptViews.swift
│     ├─ SettingsView.swift
│     └─ Components.swift
├─ Resources/Info.plist、AppIcon*.png
├─ build_unsigned_ipa.sh                  # swiftc 直接编译 arm64 + 打包 IPA
└─ .github/workflows/build-ipa.yml        # macos-14 runner 自动构建
```

## 说明与已知边界

- 接口路径与字段名来自对 Android 版 APK dex 的静态提取（`api/*`、`isDisabled`、`isPinned`、`labels`、`twoFactorActivated`、`successRate`、`lanUrl` 等）以及青龙面板 2.x 的公开 API 约定；解析层对字段做了多别名容错，缺字段不会崩。
- 仪表盘 `api/dashboard/*` 与 `api/scripts/detail` 属于较新面板版本接口：旧面板会自动回退（仪表盘用任务列表统计；脚本详情按 `path` / `path+file` / `path+filename` 三种参数依次尝试）。
- 登录两步验证按 `twoFactorActivated` 判断并调用 `api/user/two-factor/login`（body: `username`/`password`/`code`）；若你的面板版本字段不同，改 `AppState.login` 里的判断即可。
- 未实现：推送渠道配置、OpenAPI 应用管理、系统设置/日志中心、订阅管理、依赖管理、IP 黑名单等（Android 版有，但属于二级功能；需要的话按同样方式加页面即可）。
- **构建状态**：本机为 Windows，无 `swiftc`，Swift 代码未在本地编译；已做括号配平与 iOS 15 API 检查。真正的编译在 GitHub Actions 的 macOS runner 上完成，若 CI 报错把日志贴回来即可修。
