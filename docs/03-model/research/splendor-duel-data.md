# Splendor Duel（璀璨宝石：对决）官方规则数据研究

> 用途：桌游 App 规则引擎数据。出版：Space Cowboys。严格 2 人对战。设计：Marc André & Bruno Cathala。BGG ID：364073（已核实）。
> 方法：官方配件清单 + 发行商认证交互规则(Dized) + 对照官方规则书的第三方摘要(RuleRunner) 交叉验证；全卡表取自社区结构化数据(cards.json)，张数与官方一致，单卡数值标注待官方逐卡校验。
> 标注约定：中文规则表述为「AI 自译，待校验」；【待填】= 缺可靠来源，未编造。

## 胜利条件

三条胜利条件，回合末满足任一即立即获胜（官方规则书 p.9；Dized 发行商认证与 RuleRunner 一致）：
1. **声望胜利**：你的声望点数（Prestige points）≥ **20**。
2. **王冠胜利**：你的王冠（Crowns）总数 ≥ **10**。
3. **单色声望胜利**：你**同一颜色**卡牌上的声望点数合计 ≥ **10**。

原文（英文，Dized 发行商认证）：
> "1. If you have 20 or more Prestige points, you win. 2. If you have 10 or more Crowns, you win. 3. If you have 10 or more Prestige points on cards of the same color, you win!"
> 来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/jDfcPfeeQJm94NVijGRTYA/victory-conditions

判定细节：
- 检查时点：你的回合末（强制行动 + 回合末步骤之后）。满足任一条件游戏立即结束，你获胜。（AI 自译，待校验）
- **无平局裁决**：回合制即时胜利，只检查当前回合玩家状态，不存在双方同时达标，故无需平局规则。与原版「15 分触发后完成当前轮再比总分」根本不同。（来源同上 + RuleRunner "When the Game Ends"）
- 单色胜利的颜色归属：
  - 万能(joker/wild bonus)卡：视为与其所叠放卡牌相同的颜色，计入该色。（Dized 原文："A [joker] card is considered to be of the same color as the cards it is grouped with."）
  - 无 bonus 的纯声望卡：没有颜色，不计入任何单色合计。（由"cards of the same color"规则文本推断，AI 自译，待校验）
- **「6 王冠」不是胜利条件**：王冠作用 = (1) 累计到 10 获胜；(2) 吸引皇室卡——获得第 3 枚、第 6 枚王冠时各选取 1 张皇室卡。胜利阈值是 10 王冠，勿与 6 混淆。（来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/7Yq4Jd06QLmOpzW_Q9j6lw/royal-cards-and-crowns）

## 回合与行动规则

（来源：Dized 发行商认证 Gameplay 各页 + RuleRunner 对照官方规则书 p.4–10；中文为 AI 自译，待校验）

### 回合结构
双方轮流。每回合 = **至多 2 个可选行动**（按固定顺序：先「使用特权」，再「补充牌盘」）+ **恰好 1 个强制行动**（三选一）。可选行动可做 0/1/2 个，不结束回合；之后必须做强制行动。
- 若三个强制行动都无法执行，必须先执行可选行动「补充牌盘」，再选强制行动。
- 你的筹码须始终对对手可见。
来源: https://rulerunner.app/games/splendor-duel/ (How a Turn Works / Optional Actions / Mandatory Action)

### 可选行动 1：使用特权（Use a Privilege）
归还任意数量你的特权卷轴到牌盘上方，每归还 1 个就从牌盘拿 1 枚你选择的宝石或珍珠（**不能拿黄金**）。用掉的特权回到牌盘上方。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/9oLU-E8pSO2C52JwFuLJ_w/use-a-privilege

### 可选行动 2：补充牌盘（Replenish）
布袋非空时才可执行。混洗布袋中筹码，从中心格开始沿版图印刷螺旋依次放到空位，直到布袋空。**执行后对手获得 1 个特权**。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/B7fUdtRPS7el7oFNrJFvyA/replenish-the-game-board

### 强制行动 A：拿取至多 3 枚筹码（Take up to 3 tokens）
- 从牌盘拿至多 3 枚**相邻**的宝石和/或珍珠，必须构成**不间断直线**（横向、纵向或**斜向**均可）。
- 可以只拿 2 枚相邻，甚至只拿 1 枚。
- **可以混色**（规则只要求直线相邻，不要求同色）。
- **不能拿黄金**；直线中的黄金或空格会打断直线。
- 若拿 **3 枚同色** 或 **2 枚珍珠** → **对手获得 1 个特权**（若牌盘上方无特权，则从你这里拿 1 个）。
- 注意：不存在原版"拿 2 同色需该色拿前≥4"的限制；Duel 拿同色的代价是给对手特权。
原文（Dized）："Take up to 3 adjacent Gem and/or Pearl tokens... uninterrupted horizontal, vertical, or diagonal line... This action cannot be used to take a Gold token. If you... take 3 tokens of the same color or 2 Pearls, your opponent takes 1 Privilege."
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/3qORvnOeQ1Gaiaj4GSsXSA/take-up-to-3-tokens

### 强制行动 B：保留 1 张卡 + 拿 1 黄金（Reserve）
- 从牌盘拿 1 枚黄金，然后保留 1 张珠宝卡：可从金字塔选，或从任一牌堆顶抽 1 张。
- **保留是唯一获得黄金的方式**。
- 保留上限 **3 张**，对对手**保密**（可随时查看自己的）；保留卡在买前无效果。
- 若牌盘上**没有黄金**，或你已有 3 张保留卡，则不能保留。
- 从金字塔保留的卡，用对应牌堆补 1 张（牌堆空则不补）。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/BuFP8RwtQVGfmwSGBEK-jw/take-1-gold-and-reserve-1-jewel-card

### 强制行动 C：购买 1 张珠宝卡（Purchase）
- 从金字塔或你的保留区选 1 张，支付成本（卡左下角），正面放到你面前。
- **折扣**：你每个 bonus 使未来购买减 1 枚对应颜色；带 2 bonus 的卡减 2。可减到 0，**不可为负**（不能靠买卡赚筹码）。
- **珍珠无 bonus**，珍珠成本不可折扣；**黄金可代付任意 1 枚宝石或珍珠**。
- 花费的筹码放入**布袋**。
- 从金字塔购买的卡，用对应牌堆补 1 张正面卡。
- 已购卡按 bonus 颜色分列摆放，可叠放但卡顶（点数/王冠/bonus）须可见。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/G7hr0LU8QO2kZQBsNmDbiA/purchase-1-jewel-card ; https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/7RWC4mQCSdG7FOXIQxuo_Q/jewel-cards-and-bonuses

### 购买后：卡牌能力（5 种，立即结算）
1. **再动（replay）**：本回合结束后立即再进行一个回合。
2. **万能 bonus（wild/joker）**：将此卡叠放在你一张**有 bonus** 的珠宝卡上，其 bonus 视为与所叠卡同色。若你没有带 bonus 的卡，则不能购买万能 bonus 卡。
3. **拿同色筹码（matching token）**：从牌盘拿 1 枚与此卡 bonus 同色的筹码；若无则忽略。
4. **拿特权（privilege）**：拿 1 个特权；若无可用则从对手拿 1 个（若你已持有全部 3 个则无事发生）。
5. **偷筹码（steal）**：从对手拿 1 枚宝石或珍珠；对手没有则忽略；**不能偷黄金**。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/08JPI1S0TdGej5OmdNXQMQ/card-abilities

### 王冠与皇室卡
- 部分珠宝卡顶部有 1+ 王冠。获得**第 3 枚**王冠时，选取 1 张可用皇室卡并结算其能力；获得**第 6 枚**时再选 1 张。每人最多 2 张皇室卡。
- 拿皇室卡**不是行动**，放在你的珠宝卡旁。皇室卡给声望点数 + 能力（见卡牌数据章节皇室卡表）。
- 王冠两大作用：累计到 10 获胜；吸引皇室卡（3/6 王冠）。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/7Yq4Jd06QLmOpzW_Q9j6lw/royal-cards-and-crowns

### 回合末步骤（按序）
1. 结算所购卡能力（上）。
2. 检查王冠（第 3/6 枚 → 选皇室卡）。
3. **筹码上限**：若筹码（宝石+珍珠+黄金）>10，自选弃到 10，弃牌入布袋。回合中可暂时超过 10，仅回合末弃。
4. 检查胜利条件（见「胜利条件」）。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/lRg7nZjAT92CoGyPz3P_Yw/end-of-player-turn-details ; https://rulerunner.app/games/splendor-duel/ (The 10-Token Limit)

### 特权获取途径汇总
开局后手得 1；对手补充牌盘；对手拿 3 同色或 2 珍珠；你买带「拿特权」能力的卡；皇室卡能力给予。若牌盘上方无特权则从对手拿；若你已持有全部 3 个则无事发生。特权共 3 个。
来源: https://rulerunner.app/games/splendor-duel/ (Getting a Privilege)

### 补充牌列（金字塔）与筹码盘
- 金字塔：L1 翻 5 张、L2 翻 4 张、L3 翻 3 张（5/4/3）。卡离开金字塔（买/保留）即用对应牌堆补 1 张正面卡；牌堆空则不补。
- 筹码盘：5×5 格，25 枚筹码开局随机放置（中心格起沿印刷螺旋）。花费/弃掉的筹码入布袋；补充牌盘时从布袋随机放回空位。
- 开局：随机选先手，其对手先拿 1 个特权。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/HQXxjnt5RxmFbQ1pM3ED0A/2-reveal-cards ; https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/vRfQM6oLS2ux6e72C5Ph4A/3-setup-the-board ; https://rulerunner.app/games/splendor-duel/ (Setup)

## 卡牌数据（统计+样例+全表来源）

### 张数统计（官方配件清单 + cards.json 逐张清点一致）
| 等级 | 张数 | 构成 |
|---|---|---|
| 等级 1 | 30 | 5 色各 5 + 万能 4 + 无bonus 1 |
| 等级 2 | 24 | 5 色各 4 + 万能 3 + 无bonus 1 |
| 等级 3 | 13 | 5 色各 2 + 万能 2 + 无bonus 1 |
| 合计 | 67 | 另含 4 张皇室卡 |

来源（官方"67 Jewel cards divided into 3 levels"）: https://www.spacecowboys-games.com/game/splendor-duel/

### 全表来源与可靠性声明
- 结构化全卡表来源（社区/学生项目 leopoldch/splendor-duel-digital，UTC LO21 课程项目）：
  https://cdn.jsdelivr.net/gh/leopoldch/splendor-duel-digital@main/src/cards.json
  （GitHub: https://github.com/leopoldch/splendor-duel-digital/blob/main/src/cards.json）
- **张数已与官方配件清单核对一致（67=30+24+13）**；但**单卡成本/bonus/声望/王冠/能力为社区数据，待官方逐卡校验**。官方卡面图见视觉包：https://cdn.svc.asmodee.net/production-spacecowboys/uploads/2025/11/SPLENDOR-DUEL.zip
- 字段说明：成本顺序 = 白/蓝/绿/红/黑/珍珠；bonus色"万能"=joker（叠卡复制颜色）；"无"=无bonus纯声望卡。能力：再动=replay / 同色=拿1枚同色筹码 / 特权=拿1特权 / 偷=偷对手1宝石或珍珠 / —=无。
- 成本中**不含黄金**：黄金是万能支付筹码，不是卡成本；卡成本只含五色宝石+珍珠。（AI 自译，待校验）

### 代表性样例行
- 等级1 Carte_8：成本 0/0/0/0/3/0，红bonus×1，声望0，王冠1，无能力。（纯王冠卡）
- 等级1 Carte_34：成本 0/0/0/4/0/1，无bonus，声望3，王冠0。（无bonus纯声望卡）
- 等级2 Carte_55：成本 0/0/6/0/0/1，万能bonus×1，声望0，王冠2。（双王冠万能卡）
- 等级3 Carte_59：成本 8/0/0/0/0/0，无bonus，声望6，王冠0。（最高纯声望卡）
- 等级3 Carte_70：成本 0/0/0/0/8/0，万能bonus×1，声望0，王冠3。（三王冠万能卡）

### 完整 67 张珠宝卡表（社区数据，待官方逐卡校验）

#### 等级 1（30 张）
| id | 成本(白/蓝/绿/红/黑/珍) | bonus色 | bonus数 | 声望 | 王冠 | 能力 |
|---|---|---|---|---|---|---|
| Carte_5 | 2/0/0/0/2/1 | 红 | 1 | 0 | 0 | 再动 |
| Carte_6 | 1/1/1/0/1/0 | 红 | 1 | 0 | 0 | — |
| Carte_7 | 2/3/0/0/0/0 | 红 | 1 | 1 | 0 | — |
| Carte_8 | 0/0/0/0/3/0 | 红 | 1 | 0 | 1 | — |
| Carte_9 | 0/2/2/0/0/0 | 红 | 1 | 0 | 0 | 同色 |
| Carte_10 | 1/1/0/1/1/0 | 绿 | 1 | 0 | 0 | — |
| Carte_11 | 0/0/0/2/2/1 | 绿 | 1 | 0 | 0 | 再动 |
| Carte_12 | 3/0/0/0/2/0 | 绿 | 1 | 1 | 0 | — |
| Carte_13 | 2/2/0/0/0/0 | 绿 | 1 | 0 | 0 | 同色 |
| Carte_14 | 0/0/0/3/0/0 | 绿 | 1 | 0 | 1 | — |
| Carte_15 | 0/1/1/1/1/0 | 白 | 1 | 0 | 0 | — |
| Carte_16 | 0/3/0/0/0/0 | 白 | 1 | 0 | 1 | — |
| Carte_17 | 0/0/2/3/0/0 | 白 | 1 | 1 | 0 | — |
| Carte_18 | 0/0/0/2/2/0 | 白 | 1 | 0 | 0 | 同色 |
| Carte_19 | 0/2/2/0/0/1 | 白 | 1 | 0 | 0 | 再动 |
| Carte_20 | 1/1/1/1/0/0 | 黑 | 1 | 0 | 0 | — |
| Carte_21 | 0/0/2/2/0/0 | 黑 | 1 | 0 | 0 | 同色 |
| Carte_22 | 0/2/3/0/0/0 | 黑 | 1 | 1 | 0 | — |
| Carte_23 | 3/0/0/0/0/0 | 黑 | 1 | 0 | 1 | — |
| Carte_24 | 2/2/0/0/0/1 | 黑 | 1 | 0 | 0 | 再动 |
| Carte_25 | 0/0/3/0/0/0 | 蓝 | 1 | 0 | 1 | — |
| Carte_26 | 1/0/1/1/1/0 | 蓝 | 1 | 0 | 0 | — |
| Carte_27 | 0/0/2/2/0/1 | 蓝 | 1 | 0 | 0 | 再动 |
| Carte_28 | 0/0/0/2/3/0 | 蓝 | 1 | 1 | 0 | — |
| Carte_29 | 2/0/0/0/2/0 | 蓝 | 1 | 0 | 0 | 同色 |
| Carte_30 | 0/2/0/2/1/1 | 万能 | 1 | 1 | 0 | — |
| Carte_31 | 2/0/2/0/1/1 | 万能 | 1 | 1 | 0 | — |
| Carte_32 | 4/0/0/0/0/1 | 万能 | 1 | 0 | 1 | — |
| Carte_33 | 0/0/0/0/4/1 | 万能 | 1 | 1 | 0 | — |
| Carte_34 | 0/0/0/4/0/1 | 无 | 0 | 3 | 0 | — |

#### 等级 2（24 张）
| id | 成本(白/蓝/绿/红/黑/珍) | bonus色 | bonus数 | 声望 | 王冠 | 能力 |
|---|---|---|---|---|---|---|
| Carte_35 | 0/0/5/2/0/0 | 蓝 | 2 | 1 | 0 | — |
| Carte_36 | 2/4/0/0/0/1 | 蓝 | 1 | 2 | 0 | 特权 |
| Carte_37 | 0/0/4/0/3/0 | 蓝 | 1 | 1 | 0 | 偷 |
| Carte_38 | 2/0/0/2/2/1 | 蓝 | 1 | 2 | 1 | — |
| Carte_39 | 0/2/2/2/0/1 | 黑 | 1 | 2 | 1 | — |
| Carte_40 | 0/0/0/2/4/1 | 黑 | 1 | 2 | 0 | 特权 |
| Carte_41 | 5/2/0/0/0/0 | 黑 | 2 | 1 | 0 | — |
| Carte_42 | 4/0/3/0/0/0 | 黑 | 1 | 1 | 0 | 偷 |
| Carte_43 | 3/0/0/4/0/0 | 绿 | 1 | 1 | 0 | 偷 |
| Carte_44 | 0/2/4/0/0/1 | 绿 | 1 | 2 | 0 | 特权 |
| Carte_45 | 2/2/0/0/2/1 | 绿 | 1 | 2 | 1 | — |
| Carte_46 | 0/0/0/5/2/0 | 绿 | 2 | 1 | 0 | — |
| Carte_47 | 2/0/0/0/5/0 | 红 | 2 | 1 | 0 | — |
| Carte_48 | 2/2/2/0/0/1 | 红 | 1 | 2 | 1 | — |
| Carte_49 | 0/3/0/0/4/0 | 红 | 1 | 1 | 0 | 偷 |
| Carte_50 | 0/0/2/4/0/1 | 红 | 1 | 2 | 0 | 特权 |
| Carte_51 | 0/4/0/3/0/0 | 白 | 1 | 1 | 0 | 偷 |
| Carte_52 | 4/0/0/0/2/1 | 白 | 1 | 2 | 0 | 特权 |
| Carte_53 | 0/0/2/2/2/1 | 白 | 1 | 2 | 1 | — |
| Carte_54 | 0/5/2/0/0/0 | 白 | 2 | 1 | 0 | — |
| Carte_55 | 0/0/6/0/0/1 | 万能 | 1 | 0 | 2 | — |
| Carte_56 | 0/0/6/0/0/1 | 万能 | 1 | 2 | 0 | — |
| Carte_57 | 0/6/0/0/0/1 | 万能 | 1 | 0 | 2 | — |
| Carte_58 | 0/6/0/0/0/1 | 无 | 0 | 5 | 0 | — |

#### 等级 3（13 张）
| id | 成本(白/蓝/绿/红/黑/珍) | bonus色 | bonus数 | 声望 | 王冠 | 能力 |
|---|---|---|---|---|---|---|
| Carte_59 | 8/0/0/0/0/0 | 无 | 0 | 6 | 0 | — |
| Carte_60 | 3/0/3/0/5/1 | 蓝 | 1 | 3 | 2 | — |
| Carte_61 | 2/6/2/0/0/0 | 蓝 | 1 | 4 | 0 | — |
| Carte_62 | 0/0/2/6/2/0 | 红 | 1 | 4 | 0 | — |
| Carte_63 | 0/5/3/0/3/1 | 红 | 1 | 3 | 2 | — |
| Carte_64 | 6/2/0/0/2/0 | 白 | 1 | 4 | 0 | — |
| Carte_65 | 0/3/0/5/3/1 | 白 | 1 | 3 | 2 | — |
| Carte_66 | 5/3/0/3/0/1 | 绿 | 1 | 3 | 2 | — |
| Carte_67 | 0/2/6/2/0/0 | 绿 | 1 | 4 | 0 | — |
| Carte_68 | 3/0/5/3/0/1 | 黑 | 1 | 3 | 2 | — |
| Carte_69 | 2/0/0/2/6/0 | 黑 | 1 | 4 | 0 | — |
| Carte_70 | 0/0/0/0/8/0 | 万能 | 1 | 0 | 3 | — |
| Carte_71 | 0/0/0/8/0/0 | 万能 | 1 | 3 | 0 | 再动 |

### 皇室卡（4 张，非珠宝卡；第 3/6 王冠时选取）
| id | 声望 | 能力 |
|---|---|---|
| Carte_1 | 2 | 再动 |
| Carte_2 | 3 | — |
| Carte_3 | 2 | 特权 |
| Carte_4 | 2 | 偷 |
来源（皇室卡数据同 cards.json；机制见 royal-cards-and-crowns）: https://cdn.jsdelivr.net/gh/leopoldch/splendor-duel-digital@main/src/cards.json
注：cards.json 未给皇室卡标注王冠需求字段；官方机制为"第3/6王冠时各选1张可用皇室卡"，皇室卡本身无单独王冠门槛。（AI 自译，待校验）

## 筹码与配件

官方配件清单（Space Cowboys 官方游戏页，英文原文逐项）：
- 1 Victory tile（胜利板块）
- 67 Jewel cards divided into 3 levels（67 张珠宝卡，分 3 级）
- 1 Bag（布袋）
- 3 Privilege scrolls（3 个特权卷轴）
- 25 Tokens: 4 in each of the 5 gem colors (blue, white, green, black, red), 2 Pearls, and 3 Gold（25 枚筹码：5 色宝石各 4 + 2 珍珠 + 3 黄金）
- 1 Board（版图，5×5 格螺旋）
- 4 Royal cards（4 张皇室卡）
来源: https://www.spacecowboys-games.com/game/splendor-duel/

筹码构成汇总（规则引擎用）：
| 类型 | 数量 |
|---|---|
| 蓝宝石 | 4 |
| 白宝石 | 4 |
| 绿宝石 | 4 |
| 黑宝石 | 4 |
| 红宝石 | 4 |
| 珍珠 | 2 |
| 黄金 | 3 |
| 合计筹码 | 25 |
| 特权卷轴 | 3 |
| 皇室卡 | 4 |
| 珠宝卡 | 67 |

- 珍珠：独立筹码（非万能），可像宝石一样被拿取，部分卡成本需珍珠；**无珍珠 bonus**，珍珠成本不可折扣，但黄金可代付珍珠。
- 黄金：万能支付筹码，仅通过保留获得；不能通过拿筹码行动或特权从牌盘拿取。
来源: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/PJJxuiWPSUOJPB3vMsMzsA/gems-and-pearls ; https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/P7IDb7gJRjqsVoigcrVxMw/gold

## 与原版差异（防止混用原版 Splendor 规则）

| 维度 | 原版 Splendor | Splendor Duel |
|---|---|---|
| 人数 | 2–4 人 | 严格 2 人 |
| 胜利 | 15 声望触发，完成当前轮后比总分；平局比买卡少者 | 三条件即时胜利（20声望/10王冠/单色10声望），无平局 |
| 贵族/皇室 | 贵族：回合末仅凭 bonus 自动来访，每张3分，数量=玩家数+1 | 皇室卡：第3/6王冠时主动选取，4张，各带声望+能力，每人最多2张 |
| 筹码 | 每色7枚（2人局每色4枚）+5黄金，无珍珠 | 5色各4 + 2珍珠 + 3黄金 = 25 |
| 拿筹码 | 拿3不同色，或拿2同色（需该色拿前≥4） | 拿至多3枚相邻直线（横/竖/斜）宝石/珍珠，可混色；拿3同色或2珍珠给对手1特权；不能拿黄金 |
| 保留 | 保留+1黄金，上限3 | 保留+1黄金（仅保留能拿黄金），上限3，保密 |
| bonus | 每卡1个bonus | 有卡带2个bonus；另有万能(joker)bonus卡（复制所叠卡颜色） |
| 珍珠 | 无 | 新增珍珠筹码（2枚），部分卡成本需珍珠 |
| 特权 | 无 | 新增3个特权卷轴，用特权换筹码 |
| 牌列 | 每级翻4张 | 金字塔 L1=5/L2=4/L3=3 |
| 筹码回收 | 花费筹码放桌面中央 | 花费/弃筹码入布袋；补盘从布袋随机放回，对手得1特权 |
| 卡牌能力 | 无 | 5种能力（再动/万能bonus/拿同色/拿特权/偷） |
| 王冠 | 无 | 新增王冠（部分卡带），用于胜利+触发皇室卡 |
| 筹码上限 | 回合末≤10 | 回合末≤10（相同） |
| 珠宝卡总数 | 90（40/30/20）+贵族 | 67（30/24/13）+4皇室卡 |

原版对照来源: https://en.doc.boardgamearena.com/Gamehelpsplendor ; https://www.zhuoyouku.com/rulebook/rule_splendor
Duel 来源: https://rulerunner.app/games/splendor-duel/ ; https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/splendor-duel
注：zhuoyouku 原版中文指南有"如果还平：共享胜利"一句，为指南自加，官方原版规则无此句；Duel 为即时胜利无平局。（AI 自译，待校验）

## 缺口清单（待填）

1. 【待填：单卡官方逐卡校验】cards.json 为社区/学生项目数据，张数与官方一致（67），但单卡成本/bonus/声望/王冠/能力需对照官方卡面逐张核对。需要来源：官方卡牌清单或卡面扫描（官方视觉包 https://cdn.svc.asmodee.net/production-spacecowboys/uploads/2025/11/SPLENDOR-DUEL.zip 含卡面图）。
2. 【待填：官方中文规则文本】zhuoyouku.com 仅有原版《璀璨宝石》中文交互指南，无 Splendor Duel 中文页。本文档中文规则表述为 AI 自译。需要来源：官方中文版规则（如 GoKids 繁中 PDF 或 Asmodee 中文）。
3. 【待填：官方英文 PDF 原文措辞级核对】本环境 web_fetch 不支持读取 PDF，规则文本经 RuleRunner（自称对照官方规则书）+ Dized（发行商认证）交叉验证。需要来源：人工对照官方英文 PDF https://cdn.svc.asmodee.net/production-spacecowboys/uploads/2025/11/SCSPL2P01EN_Rules_Planche_BD.pdf 确认逐句措辞。

非缺口说明：平局裁决——Duel 为回合制即时胜利，无双方同时达标情形，故无需平局规则（已确认，非待填）。

## 来源清单（汇总）

官方：
- 官方游戏页（配件清单）: https://www.spacecowboys-games.com/game/splendor-duel/
- 官方英文规则 PDF: https://cdn.svc.asmodee.net/production-spacecowboys/uploads/2025/11/SCSPL2P01EN_Rules_Planche_BD.pdf
- 官方法文规则 PDF: https://cdn.svc.asmodee.net/production-spacecowboys/uploads/2025/12/SCSPL2P01FR_Rules_PLANCHE.pdf
- 官方视觉包（卡面图）: https://cdn.svc.asmodee.net/production-spacecowboys/uploads/2025/11/SPLENDOR-DUEL.zip

发行商认证交互规则（Dized）:
- 总入口: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/splendor-duel
- 胜利条件: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/jDfcPfeeQJm94NVijGRTYA/victory-conditions
- 拿筹码: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/3qORvnOeQ1Gaiaj4GSsXSA/take-up-to-3-tokens
- 保留: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/BuFP8RwtQVGfmwSGBEK-jw/take-1-gold-and-reserve-1-jewel-card
- 购买: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/G7hr0LU8QO2kZQBsNmDbiA/purchase-1-jewel-card
- 卡牌能力: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/08JPI1S0TdGej5OmdNXQMQ/card-abilities
- 王冠与皇室卡: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/7Yq4Jd06QLmOpzW_Q9j6lw/royal-cards-and-crowns
- 特权: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/qxDtZdX0RTmW32ukW7JTqQ/privilege-scrolls
- 翻牌(金字塔): https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/HQXxjnt5RxmFbQ1pM3ED0A/2-reveal-cards
- 版图设置: https://rules.dized.com/game/W-CkaRFlR36L6fiDQiWcHQ/vRfQM6oLS2ux6e72C5Ph4A/3-setup-the-board

第三方对照官方:
- RuleRunner（自称对照官方规则书，含页码）: https://rulerunner.app/games/splendor-duel/

全卡表（社区数据，待官方校验）:
- https://cdn.jsdelivr.net/gh/leopoldch/splendor-duel-digital@main/src/cards.json
- https://github.com/leopoldch/splendor-duel-digital/blob/main/src/cards.json

BGG（ID 已核实=364073）:
- https://boardgamegeek.com/boardgame/364073/splendor-duel

原版对照:
- https://en.doc.boardgamearena.com/Gamehelpsplendor
- https://www.zhuoyouku.com/rulebook/rule_splendor
