# 青龙 · iOS 原生复刻（SwiftUI，TrollStore IPA）

参照旧版 **青龙客户端 3.0.0**（`work.newtab.ql`，上游 `ayoulx/qinglong-app`）的界面重做，并新增 **仪表盘** 标签页。
通过 GitHub Actions 的 macOS runner 编译成未签名 arm64 IPA，TrollStore 安装。**不需要 Mac。**

> 旧客户端因面板接口迭代已不可用；本工程直接对接青龙面板当前版本的 `api/*`。

## 版本 1.0 更新

- 应用图标：`青龙淡绿玻璃.png`；版本号 1.0
- 定时任务 / 环境变量 / 配置文件：按旧客户端白色主题截图 1:1 复刻（#F1F1F1 顶栏、居中搜索、分段筛选、编辑模式批量操作、状态标签）
- 修复运行中状态：`status == 0` 判定运行中，运行期间 3 秒轮询刷新
- 我的：新增 字体大小 / 系统设置 / 关于软件
- 系统设置：白色主题、黑色主题、跟随系统、自定义颜色主题、退出登录、退出登录并清空本地数据
- 字体大小：0.6 ~ 1.4 全局缩放
- 关于软件：版本 1.0 与原应用信息

## 底部标签（与旧版一致 + 新增仪表盘）

| 标签 | 说明 | 图标 |
|---|---|---|
| 仪表盘 | **新增**：今日概况、近 7 日趋势、耗时/次数排行、标签统计、运行中任务、系统资源 | 新绘制 `icon_dashboard(_checked).png` |
| 定时任务 | 列表、搜索、新建/编辑、启停、运行/停止、置顶、删除、任务日志 | 取自旧客户端 `icon_cron*.png` |
| 环境变量 | 列表、搜索、新增/编辑、启停、删除 | 取自旧客户端 `icon_env*.png` |
| 配置文件 | 面板 `/ql/config` 目录文件查看与编辑保存 | 取自旧客户端 `icon_file*.png` |
| 我的 | 账号信息、仪表盘入口、功能宫格（脚本/依赖/订阅/日志/登录日志）、多账号、关于 | 取自旧客户端 `icon_other*.png` |

## 视觉对齐旧客户端

- 主题色 `#20B54F`，AppBar 渐变 `#5DD16F → #099657`（含返回按钮与标题栏）
- 底栏未选中图标灰 `#BABABA`、选中绿 `#33B363`，文字 11pt
- 页面底色 `#F5F5F5`、卡片白底圆角 10、分割线 `#E0E0E0`、正文 `#1A1A1A`、次要文字 `#B3B3B3`
- 状态色沿用旧客户端：危险 `#EA4D3E`、警告 `#F19A39`、次要 `#5D5E70`、紫 `#A356D6`

## 应用图标与名称

- 图标：`D:/workbuddy数据存放/2026-12-19-20-32-49/青龙图标B_透明.png`（2048×2048 透明底）→ iOS 不允许 alpha，按图内深蓝底 `#1E227D` 合成，输出 120/180/76/167/1024 各尺寸
- 应用名：**青龙**（`CFBundleDisplayName` / `CFBundleName`）
- 版本：1.0（`CFBundleShortVersionString`）

## 接口对照（取自面板 master 分支源码）

| 模块 | 接口 |
|---|---|
| 登录 / 2FA | `POST api/user/login`（2FA 账号返回 `code 420`）、`PUT api/user/two-factor/login`、`GET api/user`、`POST api/user/logout` |
| 定时任务 | `api/crons`（GET/POST/PUT/DELETE）、`api/crons/{id}`、`api/crons/{id}/log`、`api/crons/{run,stop,enable,disable,pin,unpin}`（body 为纯数字数组） |
| 环境变量 | `api/envs`（POST body 为数组）、`api/envs/{enable,disable}`、`DELETE api/envs` |
| 配置文件 | `GET api/configs/files`、`GET api/configs/detail?path=`、`POST api/configs/save` |
| 脚本 | `GET api/scripts`、`GET api/scripts/detail?path=&file=`、`POST api/scripts` |
| 依赖 | `api/dependencies`、`api/dependencies/reinstall` |
| 订阅 | `api/subscriptions`、`api/subscriptions/{run,stop,enable,disable}` |
| 日志 | `GET api/logs`、`GET api/logs/detail?path=&file=`、`GET api/user/login-log` |
| 仪表盘 | `api/dashboard/{overview,trend,top-time,top-count,runtime,labels,system}`（旧面板自动回退到任务统计） |

## 构建：GitHub Actions（无需 Mac）

1. 仓库 → **Actions** → **build-native-ipa** → **Run workflow**
2. 运行结束 → 页面底部 **Artifacts** 下载 `QLDock-native-ipa` → 解压得 `build/QLDock.ipa`

命令行等价：

```bash
gh workflow run build-native-ipa -R <USER>/<REPO> --ref main
gh run download -R <USER>/<REPO> -n QLDock-native-ipa -D out
```

## 安装（TrollStore）

1. `QLDock.ipa` 传到 iPhone（AirDrop / iCloud / Filza / 局域网 HTTP）
2. TrollStore → `+` → 选择 IPA；或「文件」里长按 IPA → 共享 → TrollStore
3. 打开「青龙」→ 允许本地网络 → 填面板地址（如 `http://192.168.1.10:5700`）+ 账号密码

bundle id `com.qinglongwu.dock.ios.native`，arm64，最低 iOS 15.0。

## 目录结构

```
Sources/
├─ main.swift / AppDelegate.swift      UIKit 入口 + 绿色渐变导航栏外观
├─ Theme.swift                         配色、图标加载、QLCard 组件
├─ Models.swift                        Cron / EnvVar / ScriptFile / 仪表盘模型与容错解析
├─ APIClient.swift                     青龙 API 客户端（async/await，自签证书放行）
├─ AppState.swift                      登录态、多服务器、Keychain 凭据
├─ KeychainStore.swift                 钥匙串封装
└─ Views/
   ├─ RootView.swift                   底部标签 + 五个页面
   ├─ Components.swift                 搜索框、标签栏、卡片、状态标签
   ├─ DashboardView.swift              仪表盘
   ├─ CronViews.swift / EnvViews.swift / ConfigViews.swift
   ├─ ExtraViews.swift                 依赖 / 订阅 / 日志 / 登录日志
   ├─ ScriptViews.swift / OtherView.swift / LoginView.swift
Resources/Info.plist、AppIcon*.png、icons/*.png
build_unsigned_ipa.sh                  swiftc 直接编译 arm64 + 打包 IPA
.github/workflows/build-ipa.yml        macos-latest runner 自动构建
```

## 已知边界

- 未实现：通知渠道配置、OpenAPI 应用管理、面板系统日志中心、订阅新建/编辑表单（可查看与运行）
- 仪表盘依赖 `api/dashboard/*`（面板 2.22+）；旧面板自动回退为任务统计视图
- 令牌与密码存于系统钥匙串（`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`）
- 未在真机验证：构建与产物结构已校验（Mach-O arm64、Info.plist、图标资源齐全），实机交互需安装后确认
