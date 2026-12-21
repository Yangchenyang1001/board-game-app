# 摆局 TableUp · v0.2.0 版本现状与问题总览

> 记录日期：2026-12-21  
> 适用：下一阶段开发启动前的全貌对齐  
> 基线：本地分支 `release/v0.2.0`，HEAD `0299e10`（发布提交 `8663873`，其后只有文档提交 `8b724b7`、`0299e10`）  
> 说明：本文只盘点现状，不实施待办；T-01~T-04 的实施仍等待明确指令。

## 0. 结论速览

- **当前可玩版本是 v0.2.0**：两款桌游「胡闹运动会」（MA）与「璀璨宝石对决」（SD），支持局域网房主/客机联机、断线重连、历史战绩、中断续局、固定玩家资料、对局事件日志、Android 合成短音效与静音。
- **首页与发布物已落地**：新名称「摆局 TableUp」、公告牌双面首页、首页固定一页不滚动、首页背景随机轮换、Android 图标与 v0.2.0 release APK 均已出包。
- **自动化基线健康**（2026-12-21 复跑）：MA 56 项、SD 43 项、session 20 项、Flutter 83 项，合计 **202 项全部通过**；`flutter analyze` 无 error/warning，有 54 条 info。
- **没有记录在案的阻断级功能 bug**，但仍有四类缺口：① 用户已登记的 T-01~T-04 体验待办全部未开工；② 一批路径只过自动化/双模拟器，未上真机或未在 release 包复验；③ iOS、正式签名、规则数据校验尚未关闭；④ README/早期审查文档的测试数、风格与版本信息已经落后。
- **下一阶段最优先**：先做 T-01、T-02、T-04（小而直接的用户体感问题），再做 T-03 BGM 与 release 真机回归；发布前再处理数据签字、iOS 与正式签名。

## 1. 版本、分支与安装包

| 项目 | 现状 |
|---|---|
| App 名 | 摆局 TableUp（代码、Manifest、首页均已改名） |
| 产品版本 | `project/app/pubspec.yaml: version: 0.2.0` |
| 版本显示 bug | `project/app/lib/config.dart:50` 的 `AppConfig.appVersion = '0.1.0'`，设置页显示「App 版本：0.1.0」，与 0.2.0 不一致（未修复） |
| 当前分支 | `release/v0.2.0` @ `0299e10`，本地分支，尚未 push 到远端 |
| 发布提交 | `8663873 release: v0.2.0 摆局 TableUp 首页公告牌与对局体验修复` |
| 其他分支 | `dev/v0.2.0` @ `1b8d9f2`；`main` @ `bcb36ba`（v0.1.0 基线） |
| 安装包 | `dist/摆局TableUp-v0.2.0.apk`，99,488,639 bytes（约 94.9 MiB），SHA-256 `2946FB3011A5801724CE07374B0A84B922D4922ACD0C6D28792D871D5397F702` |
| 包体构成 | 单 APK 含 arm64-v8a / armeabi-v7a / x86_64 三 ABI，并内置多套字体与美术资源，体积偏大 |
| 签名 | `project/app/android/app/build.gradle.kts:36` 的 release 仍使用 `signingConfigs.getByName("debug")`，只适合内测/侧载，不适合正式分发 |
| 平台状态 | Android 已出包；iOS 从未构建（需 macOS/Xcode，TBD-1） |

## 2. 产品全貌

### 2.1 玩法

| 模式 | 人数 | 当前状态 |
|---|---|---|
| 胡闹运动会（Magical Athlete） | 2–6 | 轮抽组队 → 4 场竞速；36 名运动员、能力链、筹码计分、温和/狂野双面赛道；已实现并有成组测试 |
| 璀璨宝石对决（Splendor Duel） | 2 | 拿筹码、买卡、预留、特权、黄金、王室卡与三种胜利条件；已实现，67 张卡 + 4 张王室卡的数据仍是 `verified:false` |
| 联机房间 | — | 房主内嵌权威 WebSocket 服务（默认 47651）；UDP 信标发现（47650）+ 手动 `IP:port` 兜底；快照/重连/座位凭证 |
| 断线/续局 | — | 断线重连、房主重启恢复、主客机历史战绩、大厅原班续局与中断续局已接入；部分分支只有单测/自动化覆盖 |
| 单机 | — | 不联网也能进规则/卡表/运动员查询；没有独立 AI 对手 |

### 2.2 已有界面与系统能力

- **首页**：公告牌双面 Hero（「摆局 / TableUp」↔「桌游派对 / PARTY」）、翻转动画、装饰木牌/便签/骰子；背景从 `home.png / lobby.png / result.png` 三张中随机，重进首页或 App 回前台会换一张；375×812 固定设计高度用 `FittedBox` 整页等比缩放，不再滚动。发布后到现在的代码见 `project/app/lib/ui/home_page.dart`、`notice_board_hero.dart`。
- **玩家资料**：昵称、12 个头像、6 种配色，本地持久化；房间内保存会同步资料；大厅/对局/历史按既有位置展示，首页顶栏与对局计分面板按用户决定不新增资料条。
- **历史与恢复**：`MatchHistoryStore` 维护完成/中断记录；主机保留快照供续局，完成对局清理完整快照；历史页/续局入口已接入。
- **对局信息**：事件日志（event feed）覆盖拿筹码、购买、特权、能力、王室卡等；SD 信息展示优化（分色宝石、折后实付）属于待办 T-04，尚未做。
- **声音**：Android `AudioTrack` 运行时合成 6 类短音（join/card/error/win/dice/tap），有静音开关；大厅首页/设置页有反馈 toast 与试听入口；**没有 BGM**；iOS/Web/桌面静默降级；静音图标状态待办 T-01 未做。
- **视觉**：当前主界面为「编辑海报风」（Poster 组件、橙/奶油/墨色），并保留 1930s 卡通影响；大量美术为已入库的 PNG（卡图、背景、运动员头像、图标、Logo）。README 仍写「程序矢量占位、茶杯头风格」，已经落后。
- **其他**：规则/卡表查询、设置页、底部导航（首页/战绩/规则/设置）、返回确认、错误 toast、调试 API（debug-only）等。

### 2.3 数据与美术资源

- 规则数据：`project/app/assets/rules/{athletes,tracks,chips,cards,royals,config}.json`。
- 美术资源：`project/app/assets/art/`（背景、卡图、图标、头像等）。
- 状态：规则数值与官方文本尚未签收（TBD-2/TBD-3）；MA 特殊格数据仍为 `normal` 占位（渲染管线支持箭头/绊倒/星格，等官方赛道图）；SD 王室卡官方文案 `verified:false`（TBD-3）。

## 3. 技术架构与代码地图

- **Flutter 客户端** `project/app/`：UI / AppStore / WS 主机与客机 / UDP 发现 / 快照存储 / 音频通道 / 历史记录。
- **规则层** `project/packages/rules_core/`：纯 Dart、种子驱动 RNG、确定性规则引擎；`ma/` 与 `sd/` 分开，SD 已抽出 `sd_action_rules.dart` 供 UI 与引擎共用校验。
- **会话层** `project/packages/session_core/`：主机/客机会话、协议、可见性掩码、快照、重连凭证、座位。
- **测试**：规则与 session 是纯 Dart 自检脚本（`tool/ma_tests.dart`、`tool/sd_tests.dart`、`tool/session_tests.dart`）；App 侧是 `project/app/test/*_test.dart` 共 16 个测试文件。
- **规模**：`app/lib` + `rules_core/lib` + `session_core/lib` 共 55 个 Dart 文件、约 21,545 行；测试为 202 项（见 §4）。
- **构建环境**：Flutter SDK 位于 `G:\flutter_sdk`；Android SDK/JDK 在 `G:\android-build`。本机网络访问 Gradle/Maven 不稳定，出包时需要离线 Gradle + 临时本地 Maven 仓库；中文工程路径会触发 Flutter shader 问题，过往构建会先镜像到 ASCII 路径。仓库没有 CI 配置。
- **运行边界**：房主设备必须保持 App 前台/亮屏；房主永久失联的房间按本期设计作废重开（TBD-7，房主迁移留二期）；模拟器 NAT 下 UDP 自动发现不可用，联调必须手动 `IP:port` + `adb forward`。

## 4. 当前基线验证结果（2026-12-21 复跑）

| 套件 | 命令/入口 | 结果 |
|---|---|---|
| MA 规则 | `dart run tool/ma_tests.dart` | 56 / 56 通过 |
| SD 规则 | `dart run tool/sd_tests.dart` | 43 / 43 通过 |
| 会话/重连/掩码 | `dart run tool/session_tests.dart` | 20 / 20 通过 |
| Flutter App | `flutter test --no-pub` | 83 / 83 通过（16 个测试文件） |
| 静态分析 | `flutter analyze --no-pub` | 0 error / 0 warning；54 条 info（主要是 `prefer_const_*`） |

**说明**：

- 本次复跑全部通过；Dart 测试没有失败项。`flutter test` 结束时有一条访问 GitHub 取 tags 的网络 stderr，但退出码为 0，不影响测试结果。
- README 里仍写 MA 46 / SD 32 / session 12，`manual-playtest-2026-12-17.md` 里写 SD 43 / MA 56 / session 20 / Flutter 82；实际 Flutter 已是 83（新增首页测试）。这些文档数字需要统一到本表。
- 仓库无 CI，没有自动在干净环境跑上述命令的门禁。

## 5. 目前存在的问题

### 5.1 用户已登记的下一版本待办（全部未开工）

详见 `docs/06-testing/next-version-todo-2026-12-18.md`。

| 编号 | 问题 | 根因/现状 | 优先级 |
|---|---|---|---|
| T-01 | 首页声音按钮看不出当前是否静音 | `home_page.dart:265-271` 虽在 `volume_up / volume_off` 间切换，但 `poster_icons.dart:58-59` 把两者都映射到 `'volume'` 且只有 `volume.png`，界面永远是无斜线喇叭；点击/toast 反馈已有 | 高（用户明确） |
| T-02 | 设置页「保存」点击没反应 | `settings_page.dart:243-253` 只发起异步 `store.setProfile(...)`，没有 await、收键盘或成功提示；保存逻辑本身会落盘 | 高（用户明确） |
| T-03 | 缺少大厅与各游戏的 8-bit BGM | 只有短音效 `SfxKind`，无 Bgm 轨道；MainActivity 只有单次 `playTone`；RootRouter 未接生命周期；需新增循环 AudioTrack、场景切换、静音/前后台联动 | 中（新版本明确要求） |
| T-04 | SD 看不到自己各色宝石、看不到折后实付、不知道怎么操作 | 汇总条只显示总筹码数和奖励；卡牌详情只显示原价与卡自身折扣；买卡的实付/缺口计算在 `_doBuy` 内部未展示；无流程引导；「兑换」具体含义待实施前和用户确认 | 高（用户明确） |

**注意**：上述四项在 `release/v0.2.0` 中均不包含；实施时建议每项独立 commit，沿用「先确认文案/范围 → 代码 + 测试 → 实机截图」节奏。

### 5.2 验证与验收缺口（不是已确认 bug，但上线前必须补）

- **真机覆盖**：现有实机记录以双 Android 模拟器为主；没有物理真机双机、不同路由器/NAT 环境下的完整联机验收。
- **自动发现**：UDP 信标与 MulticastLock 已实现，但真实同 Wi-Fi 下自动发现尚未验证；模拟器必须手动加入 `10.0.2.2:47651`。
- **release 包复验**：v0.2.0 release APK 已出包但缺少独立的「安装到真机 → 双机联机 → 完整一局」验收记录；已有实机记录主要来自 debug 构建。
- **SD 整局**：旧回归里没有在设备上从开局完整打到 20 声望/王冠/单色胜利和终局页；SD-06、SD-11 等高影响修复未在该整局路径中重跑；SD-07 常驻额外回合徽章、SD-10 棋盘同步、同色拿筹码选位、特权同色多选、卡图白带、黑宝石命名等只有自动化回归。
- **MA 整局**：3–6 人实机、第 3/4 场狂野赛道、整局回到结算页没有逐项复验；第 2 场派员页赛道面的修复在旧构建上观察到问题，新构建尚未回到该页面复看。
- **历史/续局边界**：删除中断记录的确认、房主删房后客机「对局已失效」、客机「主机尚未载入本局」、多记录时「还有 N 条可继续」、已完成详情页等主要由单测/自动化覆盖。
- **音效**：只验证了 Android 短音能触发，无硬件听感/音量逐音校验；iOS 无音频实现。
- **数据验收**：MA 能力/赛道格位/筹码与 SD 67 张卡的 `verified:false` 仍待官方校验签字；这个状态按 spec 会阻断「正式开局」，不是代码 bug，但会影响后续发布。
- **跨平台**：Android↔iOS 互通是目标，但 iOS 从未构建，没有任何 iOS 设备上的验证记录。

### 5.3 发布工程与文档债

- **正式签名未配置**：release 构建仍用 debug key（见 `build.gradle.kts:36`）；上商店或正式分发前需要签名策略与密钥管理。
- **包体**：单 APK 约 94.9 MiB，包含三 ABI 与较大字体/美术资源；可考虑 ABI split / App Bundle、字体子集化、资源压缩后再决定发布格式。
- **App 内版本号错误**：`AppConfig.appVersion` 仍为 `0.1.0`，设置页显示错误；建议改为从构建注入或与 `pubspec.yaml` 单一来源同步。
- **文档漂移**：README 仍称当前风格为茶杯头占位矢量、测试数仍是 46/32/12、分支仍写 dev、应用名仍是旧工作名；`review-impl.md` 还保留早期「音效占位、图标未做、名称未定」等结论；两处都与 v0.2.0 不符，下一阶段容易误判。
- **构建自动化不足**：依赖本机 Flutter/Android SDK 路径和离线 Gradle/Maven 仓库；没有 CI，跨机器复现成本高。
- **房主生命周期约束**：房主切后台/锁屏可能中断服务，房主永久失联只能重开新房（TBD-7 为已知设计边界，不是 bug）。

### 5.4 已记录但本轮不处理的体验/设计项

来自 `manual-playtest-2026-12-17.md` 的「保留未改」与设计侧记录：

- SD 市场卡片的橙色粗边框、筹码页规则条与拖盘之间留白（用户此前决定保留）。
- SD 预留卡缩略图仅约 18×25 px，可读性偏弱。
- SD 王室卡官方文本仍待校验（TBD-3）；当前选择按钮文案是基于能力枚举生成的短文案。
- MA「复制猫」类能力需要先点目标再点右下角「选择」，新玩家不容易发现。
- MA 竞速页当前仍是每条运动员一条独立横轨的设计；`redesign-brief.md` 的 R-01 希望改为一张共用赛道板，需要官方赛道图与美术方案。
- 首页/对局/战绩资料条保持一致现状（用户此前明确决定不补齐）。
- 技能释放的发光/音效不统一：MA 已有部分能力发光实现，SD 没有通用发光；事件音效多映射到普通 tap（`event_feed`/对局页现有逻辑）。属于增强项，尚未排期。

## 6. 下一阶段建议路线

### 阶段 A（v0.2.x 体验修补，建议先做）

1. **T-01** 静音图标：新增 `volume_off.png` 或更换图标源，修正 `poster_icons.dart` 映射，补首页 widget 断言。
2. **T-02** 设置保存反馈：async + unfocus + toast，补测试验证「有反馈且仍持久化」。
3. **T-04** SD 信息展示：先确认用户说的「兑换」指哪一步，再实现分色筹码、折后实付/缺口/黄金补足展示，并复用引擎校验。
4. **版本显示修复**：同步 `AppConfig.appVersion` 与 0.2.0，顺手统一 README / manual 的测试数字。

### 阶段 B（v0.3.0 音频与验证，建议并行准备）

1. **T-03** 8-bit BGM：大厅/首页、SD、MA 三套循环曲目，静音、生命周期、切歌/释放在 `RootRouter` 与 `MainActivity` 打通，补测试与实机听感确认。
2. **release APK 真机回归**：两台 Android 真机完整走「创建/加入 → 各自一局 → 中断恢复 → 历史 → 删除/退出」；补此前只自动化覆盖的 SD/MA 路径。
3. **自动发现真机验证**：同 Wi-Fi、不同路由/AP 隔离、MulticastLock 权限、失败回退手动 IP。
4. **文档同步**：README 风格/版本/分支/测试数、review-impl 的历史状态标注、版本显示统一。

### 阶段 C（正式发布门槛）

- 规则数据与官方文本校验签字（TBD-2/TBD-3）、MA 特殊格官方赛道图。
- iOS 构建与安装途径（TBD-1）、Android↔iOS 联调。
- 正式签名、包体优化/发布格式、CI 与干净环境可复现构建。
- 将 MA 共用赛道/技能发光/音效等增强项与二期功能（房主迁移等）按产品优先级排期。

## 7. 需要你决定的事项

1. T-04 的「兑换」具体指拿筹码、买卡、用黄金补差，还是希望统一改叫「兑换」？决定 T-04 的文案与交互。
2. 下一版本号用 v0.2.1 还是 v0.3.0？T-01/T-02/T-04 单独发一版，还是与 T-03 BGM 一起发？
3. iOS 构建途径（自签/付费账号/TestFlight/云构建）与 Android 正式签名策略。
4. 是否接受把当前 release APK 先作为内测侧载包，正式签名与商店发布另行安排。
5. MA/SD 官方规则数据的校验来源与时间点（TBD-2/TBD-3）。

## 8. 关键入口

- 当前待办：[next-version-todo-2026-12-18.md](next-version-todo-2026-12-18.md)
- 最新实机记录：[manual-playtest-2026-12-17.md](manual-playtest-2026-12-17.md)
- MA 狂野赛道集成记录：[ma-wild-integration-2026-12-17.md](ma-wild-integration-2026-12-17.md)
- 架构与历史审查：[architecture.md](../02-design/architecture.md)、[review-impl.md](../04-spec/review-impl.md)
- 视觉规范：[ui-style-spec.md](../05-design/ui-style-spec.md)、[redesign-brief.md](../05-design/redesign-brief.md)
- 首页实现：[home_page.dart](../../project/app/lib/ui/home_page.dart)、[notice_board_hero.dart](../../project/app/lib/ui/notice_board_hero.dart)
- 规则引擎：[rules_core](../../project/packages/rules_core)、[session_core](../../project/packages/session_core)
- v0.2.0 安装包：[摆局TableUp-v0.2.0.apk](../../dist/摆局TableUp-v0.2.0.apk)

---

*本文档基于 2026-12-21 的 `release/v0.2.0` 工作区实际运行测试与文档/代码核对；未修改应用代码，也未实施 T-01~T-04。*
