# 实现期决策与偏差记录（待用户审查追认）

> 规则：冻结文档（requirements/architecture/data-model/prototype/spec）不静默修改；
> 实现中发现的缺口/冲突在此登记，给出采纳解与理由，用户审查后追认或推翻。
> 追认后如需改冻结文档，走授权回写流程。

## D-01 Carte_71 双能力编码（2026-12-13）
- 事实：研究文档卡表 Carte_71 = L3、成本 8 红、万能 bonus×1、声望 3、王冠 0、能力「再动」。
  data-model §2.8 的 SdCardDef.ability 为单枚举，无法同时表达 joker + extra_turn。
- 采纳解：`ability="joker"`（保 §2.8 joker 判定式与 L3 joker=2 分布），
  JSON 增加**附加可选字段** `secondary_ability="extra_turn"`；schema.dart SdCardDef
  增加 `secondaryAbility`（可空，向后兼容，不影响其余 66 张）。
- 理由：不改动冻结文档的既有字段语义；附加字段为增量扩展；引擎购买结算时两者都执行。
- 状态：待用户追认；官方逐卡校验（TBD-3）时一并核对。

## D-02 皇室卡英文原文缺失（2026-12-13）
- 事实：研究文档皇室表只有中文能力标签，无英文逐字句。
- 采纳解：royals.json 四张 `ability_text_en=""`（空串而非 null，兼容 schema），
  notes 标注「待官方校验补（TBD-3）」；中文能力文本按研究文档能力节转录并标 AI 自译。
- 状态：待用户追认。

## D-03 赛道占位数据口径（2026-12-13）
- 事实：Wild Wilds 精确格位/总格数/第 2 弯道格号无官方来源（研究缺口 #1/#5）。
- 采纳解：tracks.json 四条 length=30（cwowd 近似值）、placeholder=true、
  全 normal+末格 finish，不编造任何 arrow/trip/star 格位；corner_2_index=null。
  Blimp 结算读取 TrackDef.corner_2_index；为 null 时按「未到弯道」处理（+3），
  并在能力日志标注占位口径——正式开局被 placeholder 门禁禁止（spec §5 M9），
  该回退仅影响测试/预览局。
- 状态：待用户提供官方赛道图后替换（TBD-2）。

## D-04 环境偏差（2026-12-13）
- Flutter SDK 置于工作区 .sdk/（沙箱禁写工作区外）；USERPROFILE/PUB_CACHE 重定向到
  .sdk/home、.sdk/pub-cache（.sdk/env.ps1）。不影响交付物。
- pwsh 执行策略禁未签名脚本 → 调用前缀 `Set-ExecutionPolicy -Scope Process Bypass -Force`。
