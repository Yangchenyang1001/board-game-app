# 摆局 TableUp · 局域网桌游派对

**Android 试玩版 v0.2.2** · [下载 ARM64 安装包（16.2 MB）](https://github.com/Yangchenyang1001/board-game-app/releases/download/v0.2.2/TableUp-0.2.2-arm64-v8a.apk) · [其他机型、校验值和更新说明](https://github.com/Yangchenyang1001/board-game-app/releases/tag/v0.2.2)

**升级时请直接覆盖安装，保留本机战绩。** 0.2.1 用户先下载一次相同架构的 APK。之后离开房间，点「设置 → 关于 → 检查更新」即可联网检查并下载新版。首次使用按安卓提示允许摆局安装应用，返回后确认更新。下载包含本仓库的试玩预发布版。

局域网对局无需联网检查版本。0.2.1 与 0.2.2 可以一起玩胡闹运动会和璀璨宝石对决的基础玩法。新游戏或新模式需要所有玩家都支持。

多数安卓手机选 ARM64。此版使用调试签名，供体验与测试。下载 APK 即可安装，源码压缩包不含安装程序。iOS 版本尚未验证。

![首页、胡闹运动会与宝石对决的界面预览](docs/screenshots/v0.2.1/preview.png)

一个**局域网联机**的桌游派对 App：一台设备当房主（内嵌权威服务器），其余设备在同一 Wi-Fi 下加入即可同玩，无需互联网、无需账号。第一期收录两款桌游：

| 游戏 | 人数 | 玩法概要 |
|---|---|---|
| **胡闹运动会**（Magical Athlete） | 2–6 | 轮抽组建 4 人运动员队伍 → 4 场竞速；掷骰移动 + 角色能力连锁结算，按金/银/铜筹码计总分 |
| **璀璨宝石对决**（Splendor Duel） | 2 | 双人引擎构筑对决：拿筹码 / 购卡 / 预留，攒折扣与特权，先达声望 / 王冠 / 单色胜利条件者胜 |

进入首页后，一名玩家创建房间，其他玩家在同一 Wi-Fi 下点「加入房间」。点按或上滑便签可翻看游戏提示，点右下角的骰子可以单独掷骰。

---

## 特性

- **局域网联机**：UDP 信标自动发现房间 + 手动 `IP:port` 加入兜底；房主设备内嵌 WebSocket 权威服务器。
- **断线重连**：seq/epoch 快照协议，重连恢复座位与凭证；房主失联/玩家离线自动暂停与恢复。
- **信息隐藏**：对决预留卡对对手掩码（只露张数），主机按座位做可见性裁剪。
- **规则内置**：App 内规则查阅 + 卡表/运动员查询，离线可玩。
- **跨平台**：Flutter 单代码库，本次提供 Android 安装包。
- **确定性规则引擎**：纯 Dart、种子驱动随机，便于回放与测试。

## 技术栈与架构

```
project/
├─ app/                  # Flutter 客户端（UI / 状态 / 网络宿主）
│  └─ lib/
│     ├─ state/          # AppStore：房间/对局状态、重连看门狗、错误吐司
│     ├─ net/            # ws_host / ws_client / discovery(UDP) / assets_loader / snapshot_store
│     ├─ ui/             # 大厅/轮抽/竞速/对决/结算/规则/设置 + 茶杯头组件与角色头像
│     ├─ theme/          # cuphead_theme：配色/墨线面板/可读性
│     └─ sfx/            # 音效占位 + 静音开关
├─ packages/
│  ├─ rules_core/        # 纯 Dart 规则引擎：ma/（运动会）sd/（对决）+ 公共 rng/schema/errors
│  └─ session_core/      # 主机/客机会话、协议、WS 传输、可见性掩码、重连
└─ tools/
```

- **权威主机**：房主设备跑 `session_core` 主机端，所有行动经主机校验后广播快照；客户端只渲染视图 + 发送意图。
- **规则与美术分离**：规则数据在 `project/app/assets/rules/`，原图与压缩资源分别位于 `project/app/assets/art/` 和 `project/app/assets/compact/`。

## 快速开始

前置：Flutter SDK（Dart ≥ 3.5）、Android SDK（构建 APK 时）。

```bash
cd project/app
flutter pub get          # 依赖 rules_core / session_core（path 引用）
flutter run              # 真机或模拟器
flutter build apk --release --split-per-abi  # 产物在 build/app/outputs/flutter-apk/
```

iOS：需 macOS + Xcode，`flutter build ios`（本仓库未在 Mac 上验证）。

### 一键启动（本机模拟器）

项目根目录下有两个 **`.bat`**，**双击即可运行**，每次都会自动同步最新代码 → 构建 → 安装 → 打开 App（改完代码再双击一次即可更新）：

- `启动单机调试.bat`：确保 `bg_test` (5554) 已启动并部署最新代码
- `启动双机联调.bat`：启动 `bg_test` + `bg_test2`（5556），两台都部署最新代码

> 首次启动模拟器 + 首次构建较慢（约 1–3 分钟），之后只做增量构建。需要停止模拟器时运行 `.\.sdk\emu-stop.ps1`。

### 局域网联机

1. 所有设备连**同一 Wi-Fi**。
2. 房主：首页「创建房间」→ 大厅等待；客机：「加入房间」自动发现或手动输入房主 `IP:47651`。
3. 全员准备后房主「开始游戏」。

> 端口：WebSocket `47651`，UDP 信标 `47650`（见 `app/lib/config.dart`）。
> Android 需 `CHANGE_WIFI_MULTICAST_STATE` 权限并持 MulticastLock（已内置）才能收广播。
> **模拟器为 NAT 网络，UDP 广播无法跨模拟器**；模拟器联调请用手动加入 + `adb forward tcp:47651 tcp:47651`（客机连 `10.0.2.2:47651`）。真机同 Wi-Fi 才能验证自动发现。

## 测试

规则/会话为纯 Dart 自检脚本（进程内运行，无需 flutter test 子进程）：

```bash
cd project/packages/rules_core
dart run tool/ma_tests.dart        # 运动会 46 项
dart run tool/sd_tests.dart        # 对决 32 项
cd ../session_core
dart run tool/session_tests.dart   # 会话/重连/掩码 12 项
cd ../../app
flutter test                       # widget 测试
flutter analyze                    # 静态检查（应无问题）
```

## 开发脚本（`.sdk/`，本地工具·不入库）

> `.sdk/` 为**本机开发/工具链脚本，不随仓库分发**（已 gitignore）。仓库只含项目源码与设计文档。下表仅供本机参考；新机器需自行安装 Flutter/Android SDK 并调整 `env.ps1` 路径。

| 脚本 | 作用 |
|---|---|
| `../启动单机调试.bat` | 根目录脚本：同步最新代码 → 构建 → 装到单台模拟器并启动（含起模拟器） |
| `../启动双机联调.bat` | 根目录脚本：同步最新代码 → 构建 → 装到双模拟器、端口转发并启动（含起两台模拟器） |
| `run-one.ps1` / `run-two.ps1` | 上面两个 `.bat` 实际执行的 PowerShell 脚本（由 `.bat` 自动调用） |
| `env.ps1` | 注入 Flutter/Android SDK 环境变量（路径按本机调整） |
| `update-app.ps1` | 镜像到 ASCII 路径 → build apk → 双模拟器 install -r |
| `emu-two.ps1` / `emu-stop.ps1` | 起/停双模拟器（房主+客机） |
| `run-app.ps1` / `hot_reload.dart` | 运行 / 热重载 |
| `build-apk.ps1` / `sdk-install.ps1` | APK 构建 / Android SDK 安装 |

> 中文工作区路径会触发 Flutter shader 编译问题，构建脚本会镜像到 ASCII 路径（如 `G:\boardgame_build`）再 build。

## 文档（spec-driven 四阶段）

| 阶段 | 文档 |
|---|---|
| 需求规格 | [requirements-spec](docs/01-requirements/requirements-spec.md) |
| 概要设计 | [architecture](docs/02-design/architecture.md) |
| 数据对象/原型 | [data-model](docs/03-model/data-model.md)、[prototype](docs/03-model/prototype.md) |
| spec | [spec](docs/04-spec/spec.md) |
| 实现审查/缺陷记录 | [review-impl](docs/04-spec/review-impl.md) |
| 美术重设计清单 | [redesign-brief](docs/05-design/redesign-brief.md) |
| 下一版本待办 | [next-version-todo](docs/06-testing/next-version-todo-2026-12-18.md) |
| 版本现状总览 | [version-status-2026-12-21](docs/06-testing/version-status-2026-12-21.md) |
| 实测截图 | [docs/screenshots](docs/screenshots/) |

## 版本与分支

- [v0.2.2 源码](https://github.com/Yangchenyang1001/board-game-app/tree/v0.2.2) · [升级、联机兼容与发布记录](docs/06-testing/tableup-0.2.2-android.md)
- 本次发布分支为 `release/v0.2.2`。上一版见 [v0.2.1 验证记录](docs/06-testing/tableup-0.2.1-android.md)。
- 提交约定：`fix:` 缺陷修复、`feat:` 新功能、`chore:` 版本/工具/文档；body 列缺陷编号（B-xx/E-xx，见 review-impl）。

## 已知限制 / 占位

- **美术为占位**：角色/卡牌/按钮/图标均程序矢量临时件，待按 redesign-brief 重做；部分面板竖向空撑为占位结构缺陷（redesign-brief §6）。
- **赛道特殊格占位**：箭头/绊倒/星格渲染管线已就绪，但当前数据为 normal，待官方赛道图（TBD-3）。
- **规则数据待官方校验**：`assets/rules/*.json` 标 `verified:false`，张数与官方一致但单卡/单角色数值需对照官方卡面核对。
- **iOS 未构建**：需 Mac/Xcode 验证。
- **自动发现需真机**：模拟器 NAT 不支持跨机 UDP 广播。

## 版权说明

角色头像、卡面、按钮等为**原创占位美术**，不使用任何官方受版权保护资产。「胡闹运动会」「璀璨宝石对决」指代对应实体桌游的玩法实现；规则数据来源于社区整理，待官方校验。正式发行前需替换为授权美术与官方校验数据。
