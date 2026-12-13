# 假设登记（跨阶段唯一）

规则：编号全局稳定；状态四值（待裁决/已接受/已改写/已删除）；类别两值（可假设/禁止编造）。
「禁止编造」项必须同时有正文【待填】与 docs/02-design/inputs.env 的 key。末尾批量回收裁决，未提及保持待裁决。

| 编号 | 所在文档 § | 假设值 | 依据 | 推翻代价 | 类别 | 状态 | 裁决 |
|---|---|---|---|---|---|---|---|
| A-1 | docs/02-design/architecture.md §2 最低系统行 | Android 8.0+ / iOS 13+ | Flutter stable 支持范围与主流在用机型，用户未指定 | 改构建配置与插件下限，不影响架构 | 可假设 | 待裁决 | |
| A-2 | docs/02-design/inputs.env IOS_SIGN_METHOD（对应需求 TBD-1） | iOS 签名途径由用户定：免费自签（7 天）/ 付费 $99 账号 / TestFlight | 涉及账号与付费，只能用户给 | 阻塞 iOS 真机验收；不阻塞设计与安卓开发 | 禁止编造 | 待裁决 | |
| A-3 | docs/02-design/inputs.env IOS_BUILD_RESOURCE（对应需求 TBD-1） | iOS 构建资源由用户定：自有 Mac / 云 CI（Codemagic 或 GitHub Actions macOS） | 开发机为 Windows，构建资源涉及外部账号，只能用户给 | 阻塞 iOS 出包；云 CI 需提前空壳构建验证（风险 R4） | 禁止编造 | 待裁决 | |
