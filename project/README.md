# 局域网桌游 App（第一期）

依据 `../docs/04-spec/spec.md` v1.0 实现。目录结构见 `../docs/02-design/architecture.md` §7（根目录改为 project/，用户指定）。

## 结构

- `app/` — Flutter 应用（UI + 客户端 + 房主服务器）
- `packages/rules_core/` — 纯 Dart 规则引擎（MA / SD），禁止 Flutter/网络/IO 依赖
- `tools/` — 规则数据 lint
- `app/assets/rules/` — 静态规则数据 JSON（禁止放代码）

## 开发环境

Flutter SDK 位于仓库根 `../.sdk/flutter`（3.50.3 / Dart 3.14.3，国内镜像）。
环境变量：`PUB_HOSTED_URL=https://pub.flutter-io.cn`、`FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn`。

```pwsh
$env:PATH = "$PWD\..\.sdk\flutter\bin;$env:PATH"
cd packages/rules_core; dart pub get; dart test     # 引擎单测
cd ../../tools; dart pub get; dart run bin/lint.dart ../app/assets/rules   # 数据 lint
cd ../app; flutter pub get; flutter analyze; flutter test
flutter build apk --debug                            # 安卓包
```

## 口径说明（spec 覆盖上游默认值）

- WS 基准端口 47651、信标 UDP 47650（spec §5 M1/M2）
- 房间名 ≤20 字符、昵称 1–12 字符（spec §5 M2/M3）
- 错误码与消息类型以 spec §5 M2 表为准
- 轮抽平局=重掷（法版口径，spec §5 M4）
- 2 人变体出手顺序=旧版每回合自选（C 裁决 R-06）

## 数据门禁

- `tracks.json` 格位 `placeholder:true` → 禁止正式开局（可跑引擎用例）
- `cards.json` 单卡 `verified:false` → 正式开局前须全部校验（TBD-3）
