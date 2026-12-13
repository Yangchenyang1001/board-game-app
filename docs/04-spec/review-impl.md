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
| 会话层 | dart run tool/session_tests.dart | pass=11 fail=0 |
| 静态分析 | flutter analyze（app） | No issues found |
| Widget 冒烟 | flutter test（app） | All tests passed（首页渲染创建/加入入口） |
| Android APK | .sdk\build-apk-ascii.ps1（flutter build apk --release，G 盘英文镜像） | **成功**：app-release.apk 49.7MB，package com.cuphead.boardgame.boardgame_app，versionName 0.1.0，minSdk 24 / targetSdk 36，native-code arm64-v8a/armeabi-v7a/x86_64，label 局域网桌游派对 |

合计 89 条自动化用例通过 + release APK 出包。引擎/会话用 `dart run`（进程内）；analyze/test/APK 需英文路径工具链（I-08/I-09/I-11）。APK 产物：project/app/build/app/outputs/flutter-apk/app-release.apk（G 盘镜像构建后回拷）。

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
