# 实现审查记录（review-impl）

| 项 | 值 |
|---|---|
| 上游 | docs/04-spec/spec.md v1.0（冻结，用户批准 m00523「按照spec开始开发吧」） |
| 实现目录 | project/（与 docs 同级，用户指定） |
| 阶段 | 实现完成（逻辑+UI+测试+release APK 出包）；iOS/真机验收待办 |
| 日期 | 2026-12-13 |
| 状态 | 待用户验收；安卓 APK 已可安装，剩余阻塞见 §4 |

## 1. 交付结构

```
project/
  packages/
    rules_core/        纯 Dart 规则引擎（无 Flutter 依赖，可单测）
      lib/common/      schema.dart rng.dart errors.dart events.dart colors.dart
      lib/ma/          ma_state.dart ma_engine.dart   胡闹运动会
      lib/sd/          sd_state.dart sd_engine.dart   璀璨宝石对决
      tool/            ma_tests.dart(46) sd_tests.dart(32) smoke.dart
    session_core/      纯 Dart 局域网会话层（主机权威+客户端）
      lib/             host_session.dart client_session.dart protocol.dart
                       transport.dart ws_host.dart ws_client.dart discovery.dart
      tool/            session_tests.dart(11)
  app/                 Flutter UI（安卓/iOS 共用同一 Dart 代码）
    lib/
      main.dart        入口 BoardGameApp + RootRouter
      config.dart      AppConfig（端口/超时/版本）
      state/app_store.dart  ChangeNotifier 全局状态（房间/视图/动作）
      net/assets_loader.dart  rootBundle 读 JSON + 数据门禁
      sfx/sfx.dart     音效占位 + 静音开关
      theme/cuphead_theme.dart  茶杯头配色/字体/描边
      ui/              widgets.dart game_shell.dart home/join/lobby/settings/
                       rules/ma_pages/sd_pages（P1–P12 全页面）
    assets/rules/      magical_athlete/ + splendor_duel/（JSON 数据）
    android/ ios/      flutter create 生成的平台脚手架
    test/widget_test.dart  首页渲染冒烟测试
```

## 2. 实现决策（I-xx）

| 编号 | 决策 | 理由 |
|---|---|---|
| I-01 | 三包分层：rules_core / session_core 纯 Dart，app 仅 Flutter | 引擎与会话可脱离 Flutter 单测（dart run 进程内跑，沙箱可用）；UI 薄壳 |
| I-02 | 每局种子化确定性 RNG（common/rng.dart） | 同种子同序列→可复现测试与回放；DoD G2 脚本局手算比对 |
| I-03 | 主机权威：客户端只发 action，主机结算后广播带 server_seq 的 event+视图 | 防篡改（G1-3）；客户端本地改分被主机覆盖 |
| I-04 | 传输用 dart:io 原生 WebSocket + UDP 信标，零外部网络依赖 | 局域网直连，无外网请求（DoD 抓包项）；信标失败降级手动加入 |
| I-05 | 数据随包 JSON（assets/rules/），加载即校验数量+verified 门禁 | E_DATA_INVALID 带病开局被拒；占位格位可跑引擎用例 |
| I-06 | 音效暂用 SystemSound/HapticFeedback 占位，静音开关与调用点就绪 | 真实音频资产为发布前 TBD；不引入 audioplayers 依赖（本期砍序 D10） |
| I-07 | 保留 package:flutter/material.dart，analysis_options 忽略 deprecated_member_use | 本 SDK 将 material.dart 标 deprecated 建议 material_ui，但 material_ui 不导出框架部件（切换致 1251 编译错误）；material.dart 仍受支持 |
| I-08 | Flutter SDK 迁至纯英文路径（现 G:\flutter_sdk，原 桌游\.sdk\flutter） | 工作区含中文「桌游」，原生 impellerc 着色器编译器按 ANSI 解码路径乱码→#include flutter/runtime_effect.glsl 找不到→widget test/build 崩溃；迁英文路径后着色器编译通过 |
| I-09 | 编译工具链全部置 G 盘英文路径：G:\flutter_sdk + G:\android-build（jdk21/gradle-dist/android-sdk） | 用户指令 m01642「不要在 C 盘，编译相关、与项目无关的全部迁 G 盘」；C 盘对应目录已清空。env.ps1/local.properties/gradle.properties/gradle-wrapper 同步指 G |
| I-10 | 网络可达性探测须强制 TLS1.2；复用本机 Minecraft OpenJDK 21 | PS5.1 Invoke-WebRequest 默认 TLS1.0/1.1 致握手失败误判「不可达」；TLS1.2 后 github/dl.google/maven.aliyun/tencent 镜像可达。JDK 取自 .minecraft\runtime\java-runtime-delta（Microsoft 21.0.3 完整 JDK）。.ps1 脚本用 $PSScriptRoot 取路径，避免源码内中文 literals 被 GBK 解码乱码 |
| I-11 | APK 从 G 盘英文镜像副本构建（G:\boardgame_build\project），源码仍在workspace | AGP 拒绝非 ASCII 项目路径（android.overridePathCheck 仅绕过检查，aapt2/impellerc 仍会乱码）。.sdk\build-apk-ascii.ps1 用 robocopy /E /XD build .dart_tool .gradle 镜像源码到 G:\boardgame_build\project 再构建，产物回拷 workspace。源码唯一真值仍在 桌游\project |
| I-12 | Gradle 仓库全量改阿里云/腾讯/华为镜像 + kotlin.incremental=false | mavenCentral()/gradlePluginPortal() 解析到 Cloudflare(104.18.x) 在此网络卡死；改镜像后快速。flutter_tools/gradle/settings.gradle.kts 的 dependencyResolutionManagement 同步打补丁。Kotlin 增量缓存关闭失败（Could not close incremental caches，AV 文件锁/陈旧缓存）→ kotlin.incremental=false + 清 build 目录后构建成功。HTTP 超时 60s 防卡死 |

## 3. 验证结果（本机已执行）

| 验证 | 命令 | 结果 |
|---|---|---|
| MA 引擎 | dart run tool/ma_tests.dart | pass=46 fail=0 |
| SD 引擎 | dart run tool/sd_tests.dart | pass=32 fail=0 |
| 会话层 | dart run tool/session_tests.dart | pass=12 fail=0 |
| 静态分析 | flutter analyze（app） | No issues found |
| Widget 冒烟 | flutter test（app） | All tests passed（首页渲染创建/加入入口） |
| Android APK | .sdk\build-apk-ascii.ps1（flutter build apk --release，G 盘英文镜像） | **成功**：app-release.apk 49.7MB，package com.cuphead.boardgame.boardgame_app，versionName 0.1.0，minSdk 24 / targetSdk 36，native-code arm64-v8a/armeabi-v7a/x86_64，label 局域网桌游派对 |

合计 90 条自动化用例通过（MA 46 + SD 32 + 会话 12）+ release APK 出包。引擎/会话用 `dart run`（进程内）；analyze/test/APK 需英文路径工具链（I-08/I-09/I-11）。APK 产物：project/app/build/app/outputs/flutter-apk/app-release.apk（G 盘镜像构建后回拷）。

## 4. 安卓构建工具链（已搭建）与剩余阻塞

> 更正：初版曾判「下载主机全不可达」为**误判**——Windows PowerShell 5.1 的 Invoke-WebRequest 默认 TLS1.0/1.1，握手失败被当成不可达。强制 TLS1.2 后 github.com / dl.google.com / maven.aliyun.com / mirrors.cloud.tencent.com / *.flutter-io.cn 均可达（见 I-10）。安卓工具链已据此搭好。

| 项 | 状态 | 说明 |
|---|---|---|
| JDK | 就绪 | 复用本机 Minecraft 自带 Microsoft OpenJDK **21.0.3 LTS**（完整 JDK，含 javac），复制到 G:\android-build\jdk21 |
| Gradle | 就绪 | 9.5.0-all（240MB）自 mirrors.cloud.tencent.com 下载，wrapper distributionUrl 指向本地 file:///G:/android-build/gradle-9.5.0-all.zip |
| Android SDK | 就绪 | cmdline-tools 自 dl.google.com；platform-tools 37.0.3 + platforms;android-36 + build-tools;36.0.0；构建期 AGP 自动补装 NDK r28c(28.2.13676358) + CMake 3.22.1 + platforms;android-35 |
| Maven 依赖 | 就绪 | 全量阿里云/腾讯/华为镜像（I-12），google() 直连 dl.google.com；kotlin.incremental=false |
| **release APK** | **已出包** | app-release.apk 49.7MB（universal，三架构），见 §3 |
| 工具链位置 | G 盘 | 用户指令 m01642「编译相关、与项目无关的全部迁 G 盘」：G:\flutter_sdk + G:\android-build（C 盘已清空） |
| iOS 真机构建 | 阻塞 | Windows 无 Xcode/macOS（TBD-1），需用户定安装途径 |
| 真机 DoD | 阻塞 | G1-1/G1-2/G3-1/G3-2 真机部分、冷启动≤5s、≥30fps 需安卓/iPhone 真机（APK 已可装安卓真机） |

### 4.1 出安卓包步骤（已验证成功）

```powershell
Set-ExecutionPolicy -Scope Process Bypass -Force
& .\.sdk\build-apk-ascii.ps1   # 镜像源码到 G:\boardgame_build\project（英文路径）→ pub get → build apk --release → 回拷 workspace
# 产物：project\app\build\app\outputs\flutter-apk\app-release.apk
```

要点：源码含中文路径，AGP/aapt2/impellerc 需英文路径，故从 G 盘英文镜像副本构建（I-11）；仓库走国内镜像 + kotlin.incremental=false（I-12）；工具链均 G 盘（I-09）。NDK/CMake 由 AGP 构建期自动安装。

## 5. DoD 状态映射（spec §10）

| DoD | 状态 | 依据 |
|---|---|---|
| G2-1 轮抽蛇形/人数 | 自动化覆盖 | ma_tests 轮抽用例 |
| G2-2 two_player ABBAABBA | 自动化覆盖 | ma_tests two_player |
| G2-3 派员暗选/已用禁选 | 自动化覆盖 | ma_tests 暗选+视图掩码 |
| G2-4 格效箭头/石头/星 | 自动化覆盖 | ma_tests 格效用例 |
| G2-5 能力链/循环保护 | 自动化覆盖 | ma_tests Romantic/Banana/Scoocher×Huge Baby/Suckerfish |
| G2-6 36 运动员各≥1 用例 | 用例已覆盖；**能力表用户校验签字待办（TBD-2）** | ma_tests 36 名 |
| G2-7 单场名次/筹码面值/先手补偿 | 自动化覆盖 | ma_tests 结算 |
| G2-8 终局分数/平局并列 | 自动化覆盖 | ma_tests 终局 |
| G2-9 SD 三胜利条件 | 自动化覆盖；**正式开局需 verified 签字（TBD-3）** | sd_tests 20/10/10 |
| G2-10 SD 非法操作拒绝 | 自动化覆盖 | sd_tests 非法操作 |
| G2-11 SD 特权流转 | 自动化覆盖 | sd_tests 特权 |
| G2-12 SD 回合末弃牌/皇室/replay | 自动化覆盖 | sd_tests 回合末 |
| G3-3 快照损坏回退 | 自动化覆盖 | session_tests |
| G3-4 seq 重复/乱序/重连不重放 | 自动化覆盖 | session_tests |
| 数据 lint/verified 门禁 | 加载校验已实现 | assets_loader 数量+门禁 |
| G1-1/G1-2 真机进房/≤1s 一致 | APK 已出包；**真机执行待办** | §3/§4，装 app-release.apk 后两台安卓真机验证 |
| G1-3 防篡改 | 设计保证+会话用例；真机抽查待办 | I-03 |
| G3-1/G3-2 真机重进/房主重启 | 逻辑用例覆盖；真机待办 | session_tests + §4 |
| 抓包无外网/静音/冷启动/fps | 静音已实现；抓包/fps 真机待办 | I-04/I-06 + §4 |

## 6. TBD 状态（spec §11）

| 编号 | 状态 |
|---|---|
| TBD-1 iOS 安装途径 | 仍待用户决定；阻塞 iOS 真机验收（§4） |
| TBD-2 MA 数据校验签字 | 引擎用占位格位跑通；正式开局前需用户校验签字 |
| TBD-3 SD 单卡 verified | 引擎跑通；正式开局前需逐卡 verified:true |
| TBD-6 App 正式名 | 工作名「局域网桌游派对」先行 |

## 7. 遗留 / 二期

- 真实音频资产替换占位音效（I-06，发布前）。
- 每能力断言级用例清单细化（spec §12，G2-6 执行时产出）。
- 二期：2026-08 新版出手顺序配置位、Double Racer、房主迁移（TBD-7）。
- App 图标/启动图当前为 flutter 默认，发布前替换茶杯头风格美术。

## 8. 模拟器联调 bug 修复（B-xx，用户截图驱动）

> 双安卓模拟器（emulator-5554 房主 / emulator-5556 客机，adb forward tcp:47651 互通）实机点测，按用户截图逐个修复。每修一轮用 `.sdk\update-app.ps1`（robocopy 镜像→`build apk --debug`→adb install -r 两台）推送，约 2 分钟。**必须 --debug**：已装 debug 包，release 签名不同 install -r 会失败。

| 编号 | 现象（用户截图） | 根因 | 修复 |
|---|---|---|---|
| B-01 | 点「加入」后页面无反馈，不知成功与否（m04213） | join_page 加入按钮无 loading/禁用态，成功无吐司、不自动进大厅 | 重写 join_page.dart：connecting→按钮「正在加入…」+禁用+进度行；监听 store，inRoom false→true 绿吐司「已加入房间」+自动 pop 露出大厅；connectError 红吐司+红字贴按钮 |
| B-02 | 派员页能选到「不在本队」的运动员，确认报「flip_flop 不在本队」（m04269） | **重连/rejoin 全量快照不恢复 playerId**：进程重启后 ClientSession.playerId=null，走 prefs 旧 token rejoin→full 快照不含 player_id→mySeat 回退 0→UI 显示房主(seat0)队伍，但主机按客机真实 seat1 校验→拒绝 | host_session._rejoin full payload 增 `player_id`+`seat`；client_session full 分支恢复 playerId；app_store.onError 对 badToken（房主重建房间致旧 token 失效）清 token 自动重新 join；新增回归测试「rejoin restores playerId」 |
| B-03 | 轮抽页房主永远显示「你的回合」可点，但点了报「非当前选取者」；客机永远「等待」无法选（模拟器联调实测） | **视图键名不一致**：MaDraft.toJson 只发 `pick_order`/`pick_cursor`，UI 却读 `d['currentPicker']`（camelCase）→恒 null→回退 0→picker 恒为 0：房主(seat0)恒判 myTurn、客机(seat1)恒判非 myTurn | MaDraft.toJson 增 `current_picker`；UI 改读 `d['current_picker']`；currentPicker getter 加越界保护（pickCursor==length 时返 -1，避免轮抽结束后 toJson 触发 RangeError）。全 UI 仅此一处 camelCase 键名错配（已 grep 确认） |

注：MA two_player 变体每队 8 名（4 场×每场 2 名），派员页列 8 名本身正确；B-02 是座位错位而非数量错。会话测试 11→**12**（新增 rejoin 身份恢复回归用例）。

## 9. 体验优化（E-xx，用户反馈驱动）

| 编号 | 反馈 | 实现 |
|---|---|---|
| E-01 | 「官方桌游有角色图标，你这都是字没有念的欲望。改成只展示角色图标，点击图标后展示具体技能描述」（m04537） | 新增 `project/app/lib/ui/character_avatar.dart`：36 名运动员各一个**原创**茶杯头风格矢量小怪物（`CharLook` 数据表驱动 `_CharPainter`，6 体型×4 眼型×15 头饰×4 嘴型组合，饼切眼+粗墨线+硬投影+半调网点；无官方美术资产，规避版权）。新增 `athlete_icons.dart`：`AthleteIconGrid`（头像+名字+可选/强制小标+选中/可操作角标）+ `openAthleteSheet`（底部弹层：大头像+完整技能中文描述+英文原文+操作按钮）。`ma_pages.dart` 轮抽明牌池/派员剩余队伍/能力发动选人（egg/twin/copycat/hypnotist/duel/mastermind）全部改为图标网格→点击弹技能详情→详情内按钮确认选取/派出；我的队伍、竞速泳道、单场结算名次亦加头像。删除旧 `_AthleteTile` 文字瓦片。实测：图标网格区分度高、点击弹层正确显示技能与「选取这名运动员」按钮、确认后入队且回合正确交替。analyze 无问题 |
| E-02 | 「一直在闪凭证失效，也搜不到，也加入不了主机」（m04674） | **根因 1（凭证失效循环）**：① `host_session._join` 在 `room==null` 时误返 `badToken`（语义应为「房间已关闭」），使客户端 B-02 自动重加入逻辑误触发；② 客户端看门狗在**未加入房间**时仍周期性触发重连→重 join→`badToken`→`toast`，每 ~11s 刷一次「凭证失效」。修复：`protocol.dart` 新增 `E_ROOM_CLOSED`「房间已关闭，请重新加入」，`_join` 无房间/已解散改返该码；`app_store.dart` 看门狗与心跳加 `inRoom` 守卫（未加入不自动重连），`onError` 对终止性错误（roomClosed/roomFull/gameStarted/version）调 `_abortClient` 停重连+清凭证+清晰提示一次，badToken 自动重加入加 `_badTokenRecovering` 再入保护，`toast` 加 2.5s 同文案去抖，重连定时器加「已健康连接即停」守卫并优先用内存 token，`leaveRoom`/终止时清 prefs 旧 token。**根因 2（搜不到）**：Android WiFi 驱动默认过滤广播包，`MainActivity` 原是裸 `FlutterActivity` 未持 MulticastLock。修复：`MainActivity.kt` 增 `boardgame/multicast` MethodChannel（acquire/release 引用计数 MulticastLock），`discovery.dart` 扫描/信标 start 前 acquire、stop 时 release，信标改发受限广播+各网卡子网定向广播（/24 估算），扫描 bind 去掉 Android 不支持的 `reusePort`。Manifest 已有 `CHANGE_WIFI_MULTICAST_STATE` 权限。analyze 无问题、会话测试 12 过。注：模拟器为 NAT 网络，UDP 广播本就无法跨模拟器，发现需真机同 Wi-Fi 验证；模拟器手动加入走 adb forward（10.0.2.2:47651）。**实机验证（双模拟器）**：清数据全新启动→房主建房→客机手动加入干净进大厅(2/6)无吐司→房主解散→客机干净回首页→房主重建→客机重加入干净，+4s/+16s 截图字节一致（画面稳定无闪烁），凭证失效循环已消除 |
| E-03 | 「没有棋盘吗只有数据，官方不是有棋盘吗？谁会玩这个纯看数字的游戏？」（m04877/m04973） | 竞速页 `_TrackView` 原为 `LinearProgressIndicator` 进度条+数字（纯数据），重写为**真正的棋盘**：每条泳道一行离散格仔轨道（`len+1` 格，`Expanded` 等宽自适应），格类型按 `SquareDef.type` 渲染——起点(芥末黄「起」)/普通(奶油/做旧纸棋盘格)/箭头(青绿➜)/绊倒(樱桃红🪨)/星(金黄⭐)/终点(黑白格🏁)；角色棋子=原创头像圆标落在当前格（`pos*cellW` 定位，越线钳制），完赛金环/当前樱桃环+▶高亮整条泳道；下方 0/5/…/30 里程刻度；顶部赛道名(温和英里/狂野荒野)+格数徽标+图例。`_BoardLane`/`_BoardCell`/`_Legend` 三个新组件。特殊格当前为占位 normal（TBD-3 待官方赛道图），渲染管线已支持 arrow/trip/star。实测双模拟器：4 泳道棋子分别停在 5/9/7/1 格，当前玩家高亮，棋盘格/起点/终点/刻度清晰，非进度条。analyze 无问题。最终实机截图见 docs/screenshots/final-ma.png（MA 竞速）与 final-sd.png（SD） |
| E-04 | 「璀璨宝石对决一打开就报错：type 'bool' is not a subtype of type 'num?' in type cast」（m05014） | 根因：SD 视图 `extra_turn` 是 **bool**（sd_state.dart:254），而 sd_pages.dart `_TurnBanner` 用 `_i(v['extra_turn'])==1` 读取，`_i` 内 `as num?` 对 bool 抛 cast 异常→整页红屏。修复：该处改 `v['extra_turn']==true`；并把 UI 数值助手 `_i` 加 bool 容错（`v is bool ? (v?1:0) : (v as num?)?.toInt() ?? 0`）防同类潜伏崩溃。analyze 无问题，重建装机实测 SD 开局正常渲染市场金字塔+筹码盘 |
| E-05 | 「你这个丑的 UI 配色？茶杯头也是这样看不清字？」（m05134，SD 我/对手面板深绿/深navy、回合横幅深红、胜利/特权面板深底淡字） | 根因：`inkPanel()` 直接把传入的低透明度点缀色当 `BoxDecoration.color`，合成后偏深，而文字用墨黑→深底深字不可读。修复：① `inkPanel()` 统一保证浅底——先把传入色 `Color.alphaBlend` 到奶油纸，若亮度<0.62 再提亮，确保墨黑文字可读（一处修复覆盖 SD/MA 所有面板与横幅）；② 新增 `readableOn(bg)` 按亮度选前景（浅底墨黑/深底奶油），`CartoonButton` 与 `StatusPill` 前景改用它（深红/葡萄紫按钮改白字、浅金徽章改黑字）。属可读性修复（对应 redesign-brief R-50/R-12），非整体美术重做。analyze 无问题，重建装机实测面板浅底深字清晰 |
| E-06 | 「选角色点击后弹窗说明并确认，改成点击后下方展示内容，可选则展示确认按钮」（m05314） | 交互改造：移除 `openAthleteSheet` 底部弹层，新增 `AthleteDetailPanel` 内联面板置于图标网格**下方**；仅当上下文可操作时面板内渲染确认按钮，否则只读。覆盖轮抽明牌池/我的队伍/派员/能力选人四处。代码委派子代理编写（用户指定 deepseek v4.1 flash 1017，但本环境唯一授权子代理路由为 bailian-tpp/qwen4-max，经「你来决策」授权改用之）。**按要求未跑测试/模拟器**，待验证项见下 |
| E-07 | 「宝石对决棋盘宝石都是字、卡牌也只有字，换占位符贴图，后面换真宝石/真卡面」（m05356） | 引入占位贴图层：新增 `gem_sprite.dart`（`GemSprite`/`SdCardArt`，先读 `assets/art/sd/gems|cards/*.png`、失败回退程序化矢量占位+「占位」角标）；`_TokenBoard` 宝石格文字→GemSprite、`TokenChip` 纯色圆→GemSprite+count 徽章、`_CardTile` 中部空白→SdCardArt+费用/折扣 GemSprite、`_showCard` 加卡面预览；pubspec 声明两资产目录(各含 README 清单)，美术丢真 PNG 即覆盖不改代码。仅 UI 渲染，规则/网络/MA 不动。代码委派子代理（qwen4-max），lead 只规划+文案；交接见 redesign-brief.md §7/§4/R-30/R-33。**未跑测试/模拟器**，待验证项见下 |

## 待验证项（E-06，未测试，后续联调逐项勾销）

- [ ] 轮抽：点图标→网格下方内联面板显示技能中文/英文；仅 `myTurn` 显示「选取这名运动员」确认按钮；非 myTurn 只读无按钮。
- [ ] 轮抽确认：`store.act('draft_pick',{'athlete_id':id})` payload 不变；确认后入队、回合正确交替、明牌池减少。
- [ ] 派员：内联面板「加入派出/取消派出」按钮随 `_picked` 切换；`need` 上限（two_player=2）与替换逻辑不变；暗选确认/揭示流程不变。
- [ ] 能力选人（egg/twin/copycat/hypnotist/duel/mastermind）：内联面板「选择这名」→`onPick(id)` 正确触发对应能力结算。
- [ ] 我的队伍/只读上下文：面板无确认按钮。
- [ ] 重复点同一图标折叠面板；点不同图标切换面板内容；选中环/可操作手型标保留。
- [ ] `openAthleteSheet` 已删除且全仓库无残留调用（grep 确认）。
- [ ] 面板在 ListView 内随滚动、位于网格下方不遮挡网格；375 小屏不溢出/不超宽。
- [ ] `flutter analyze` 无 error；SD/网络/规则代码未被误改。
- [ ] 双模拟器实机回放上述流程（本轮按要求跳过）。

## 待验证项（E-07，未测试，后续联调逐项勾销）

- [ ] 筹码盘 5×5：有宝石格渲染切面宝石贴图（非单字），7 色（white/blue/green/red/black/gold/pearl）形状/颜色可区分；空格仍纸色；选中樱桃红描边保留。
- [ ] 玩家面板/折扣行 `TokenChip` 显示宝石贴图+count 徽章（count 数字仍可读）。
- [ ] 市场金字塔 `_CardTile`：中部为占位卡面（SdCardArt），费用/折扣为 GemSprite+数字；prestige/crowns/ability 保留；enabled 樱桃红描边保留。
- [ ] `_showCard` 弹层含卡面预览与宝石费用行。
- [ ] 资产覆盖：往 `assets/art/sd/gems/red.png` 放任意 PNG 后筹码盘红宝石格显示该 PNG（errorBuilder 回退失效即覆盖成功）；cards 同理抽一张验证。
- [ ] 占位角标「占位」在 GemSprite(badge)/SdCardArt 上可见；Semantics 中文宝石名存在。
- [ ] 375 小屏筹码盘/卡面不溢出、不超宽；贴图尺寸随格宽缩放。
- [ ] `flutter analyze` 无 error；pubspec 资产目录声明正确（含 README 占位清单）、`flutter build` 不因缺资产报错。
- [ ] 规则/网络/协议/payload/MA 代码零改动（git diff 仅 ui/gem_sprite/widgets/sd_pages/pubspec/assets）。
- [ ] 双模拟器实机回放 SD 全流程（本轮按要求跳过）。

