# C 阶段审查记录 · 数据对象 + 低保真原型

| 项 | 值 |
|---|---|
| 版本 | v0.1（审查第 1 轮） |
| 日期 | 2026-12-13 |
| 审查对象 | docs/03-model/data-model.md v0.2、docs/03-model/prototype.md v0.2、docs/03-model/prototype.frames.json、docs/03-model/proto/（24 画板 html+md+index） |
| 模式 | 人工审查（用户裁决上升项；其余 AI 自决并留痕） |
| 依据 | references/review-protocol.md 六类（歧义/缺验收/越界/冗余/错误/缺失）；R12 分级 |

## 1. 一致性校验（脚本核对，已通过）

- DSL block id 集合（48，含新增 S5）= prototype.md §4 区块表行集合；无缺无余。
- 24 frame 文件名词干与 width 后缀一致（pc=1440 / mobile=375）；同页两断点区块数相同。
- proto/ 50 文件全部为 proto-gen.mjs 产物（html+md 各 24 + index×2）；index 与 prototype.md §1 页面清单逐行对应（12 页）。
- 校验命令：`node "$env:USERPROFILE\.dsh\skills\spec-driven-dev\scripts\proto-gen.mjs" --dry-run` → 通过。

## 2. 上升项（需用户裁决；R12 ①业务事实 / ②高成本方案 / ③口径冲突）

| 编号 | 类别 | 出处 | 问题 | 候选与建议 | 影响 |
|---|---|---|---|---|---|
| R-01 | ②方案 | data-model.md §3 末条、§8 第 1 条 | MA 36 名能力含持续复制(Copycat)、按次计数(Scoocher)、插队(Skipper)、预测终局(Mastermind)、赛前换能力(Egg/Twin)等交互，通用 trigger/effect DSL 表达不全且验证成本高 | A 通用 DSL（灵活、加角色免代码，但工作量大、交互验证难）；**B 逐运动员专用逻辑+数值参数数据驱动（推荐：36 名固定、官方文本可逐条单测、数值仍零硬编码）** | rules_core 结构、D 阶段用例写法、后续加角色成本 |
| R-02 | ①事实 | data-model.md §2.8 TrackDef、§8；research/magical-athlete-data.md 缺口 1/5 | Wild Wilds 精确格位图、精确总格数、第 2 弯道格号（Blimp 依赖）无官方来源，不编造 | 用户提供官方赛道图/规则书插图照片；或接受【待填】冻结、实现前补齐 | TrackDef 数据、R1 特殊格渲染 |
| R-03 | ①事实 | data-model.md §2.8、§8；两份 research 缺口 | 官方简体中文名录/能力译文与 SD 官方中文文本未取得 | 用户提供官方中文规则书文本；或接受社区译名+AI 自译（显式标注「非官方/待校验」） | K2/K3 规则文案、卡面中文名 |
| R-04 | ①事实 | data-model.md §2.8 SdCardDef/ChipDef、§8；research/splendor-duel-data.md 缺口 | SD 规则文本已经 Dized（发行商认证）+RuleRunner 交叉证实并补正 6 处（data-model v0.2.1）；**仅剩单卡数值**：67+4 为社区 cards.json（张数与官方一致）；金/银面值 3/4/4/5、1/2/2/3 多源证实但缺一手凭证 | 用户按官方卡面/筹码照片逐卡校验（官方视觉包 zip 见研究文档来源）；或接受「待校验」标记冻结、实现数值前校验 | SdCardDef/ChipDef 实现值 |
| R-05 | ②范围 | data-model.md §8 自决条；research/magical-athlete-data.md §2人变体附 | 官方另有 3 人 Double Racer 变体（每场各派 2）；本期是否纳入 | **建议本期不做**（需求 MA 2–6 人标准局+2 人官方变体已覆盖；3 人变体留后续） | 范围与工期 |
| R-06 | ①口径 | data-model.md §2.5 racer_order、§8；research 缺口 6 | 2 人变体出手顺序两版官方口径：2026-08 起整场固定 vs 旧印版每回合自选 | **建议采 2026-08 新口径**（整场固定），旧版不实现 | two_player 回合引擎 |

## 3. 自决项（问题 → 决定 → 落点；均已落入 v0.2）

| 编号 | 类别 | 问题 | 决定 | 落点 |
|---|---|---|---|---|
| S-01 | 缺失 | J1/L1 展示房间名但 Room 无该字段 | 增 room_name（1–24 字符，默认「{房主昵称}的房间」） | data-model §2.1、§7 |
| S-02 | 缺失 | 心跳无协议消息类型 | msg.type 增 ping/pong | data-model §3 |
| S-03 | 歧义 | pick_order 整局还是本轮不明 | 明确本轮蛇形、每轮重置；two_player 第 2 轮反序 | data-model §2.4 |
| S-04 | 错误 | first_seat 后续场次口径 standard 与 two_player 不同 | 分变体：standard=上场最落后/最先淘汰；two_player=上场得分较低、平局掷骰 | data-model §2.5 |
| S-05 | 缺失 | Egg/Twin/Sisyphus 赛前能力无阶段与 UI 落点 | ma.phase 增 pre_race；原型增 S5 区块（无则隐藏） | data-model §5.2、§7；prototype §3.5/§4；frames.json |
| S-06 | 缺失 | 2 人官方变体（各派 2/各抽 8）未建模 | variant 字段+entries.slot+racer_order+轮抽 8 张×2 轮 | data-model §2.3–2.6；prototype D2/D3/S2/S4 note |
| S-07 | 冗余 | 铜 3 分片找零是否模拟 | 引擎按点数抽象，不模拟物理找零 | data-model §2.6、§8 |
| S-08 | 歧义 | 越线超长位置值 | 钳制=length 算完成；Stickler 在场须恰好否则不移动 | data-model §2.5 |
| S-09 | 缺失 | M.O.U.T.H. 淘汰与无人第 2 | eliminated 字段；无人第 2→该场银花作废 | data-model §2.5 |
| S-10 | 缺失 | Mastermind 猜中强制终局 | finished_order 支持强制结束（预测者第 2，可兼第 1）；状态机补边 | data-model §2.5、§5.2 |
| S-11 | 缺失 | 结算优先级/循环/移动语义无落点 | 新增 §5.5，术语以 research §术语 为准 | data-model §5.5 |
| S-12 | 缺失 | SD 回合结构（2 可选+1 强制）未建模 | turn_step 枚举+可选可跳过；措辞级待校验归 R-04 | data-model §2.7、§3 |
| S-13 | 错误 | SD 筹码盘误作纯计数 | 实为 5×5 螺旋位置盘：board[25]+bag；拿取=相邻直线至多 3 | data-model §2.7、§3 |
| S-14 | 缺失 | joker 叠卡/皇室卡选取未建模 | joker_on 映射+royals≤2+royal_available（3/6 王冠触发） | data-model §2.7 |
| S-15 | 歧义 | 轮抽定先选平局英/法版差异 | 采英版 CMYK 口径（次高先选、全平重掷）；差异留痕 | data-model §2.4、§8 |
| S-16 | 页面细节 | 小屏 6 泳道展示 | 纵排+当前泳道置顶，不做双指缩放（D 可重提） | prototype §3.6 |
| S-17 | 歧义 | 买/预留后自动补牌 vs 可选补盘特权 | 自动补牌不给特权；可选 refill 给对手 1 特权；措辞级待校验归 R-04 | data-model §2.7、§3 |

## 4. 收敛判定

- 第 1 轮：上升 6 项（待用户裁决）+ 自决 17 项（已落盘）。歧义/缺验收类自决项已全部闭合；剩余歧义均绑定上升项（R-01 DSL 形状、R-02 格位）。
- 冻结条件：用户对 R-01…R-06 给出结论 → 回写正文+变更记录 → 第 2 轮复审无新增歧义/缺验收 → 提请冻结。
- 【待填】/【待校验】项（R-02/03/04）不阻塞文档冻结，但阻塞对应实现数值写入（R8）。

## 5. 用户裁决记录

| 编号 | 用户结论 | 日期 | 回写落点 |
|---|---|---|---|
| R-01 | B：逐运动员专用逻辑+参数数据驱动 | 2026-12-13 | data-model.md §2.8 AthleteDef.params、§3 能力实现方案、§8 |
| R-02 | 按官方桌游赛道样式，UI 适配自决（S/U 形均可）；精确格位不行用户后面再提供 | 2026-12-13 | data-model.md §2.8 TrackDef（视觉自适应自决；格位仍【待填】，用户后续提供） |
| R-03 | 接受 AI 自译+标注「非官方译文」 | 2026-12-13 | data-model.md §2.8 ability_text_zh 口径不变；App 规则页注明非官方（D 阶段落文案） |
| R-04 | 接受「待校验」标记冻结，实现数值前再校验 | 2026-12-13 | data-model.md SdCardDef/ChipDef 保留待校验标记；D 阶段列「逐卡校验」为实现前置任务 |
| R-05 | 本期不做，留后续 | 2026-12-13 | data-model.md §8 非目标 |
| R-06 | **旧版：每回合自选顺序**（推翻推荐的 2026-08 新口径） | 2026-12-13 | data-model.md §2.5 racer_order 重写+补 turn_step、§3 ma.race 子步骤、§8；prototype.md P6 R3 补顺序选择；frames.json 同步 |

## 6. 变更记录

| 版本 | 日期 | 摘要 | 依据 |
|---|---|---|---|
| v0.1 | 2026-12-13 | 第 1 轮审查：一致性校验通过；上升 6 项+自决 17 项落盘 | C 阶段人工审查 |
| v0.2 | 2026-12-13 | §5 裁决记录填全 6 项；R-04 范围收窄为仅单卡数值（规则文本已证实）；R-06 用户选旧版口径，触发 data-model v0.3 与原型 R3 修改 | 用户裁决（ask_user_question 2026-12-13） |
| v0.3 | 2026-12-13 | 新增 §7 第 2 轮审查记录（15 项全自决，无上升项）；data-model v0.3.1 / prototype v0.3.1 同步 | C 审查第 2 轮（用户要求再审一轮） |

## 7. 第 2 轮审查记录（2026-12-13，全自决，无上升项）

问题类型六类口径；本轮 15 项均为内部一致性/措辞/缺失字段细节，按 R12 自决直接修，逐条留档：

| 编号 | 原文摘要 | 类型 | 问题 → 我的决定 → 落点 |
|---|---|---|---|
| §头部-1 | data-model 头部「版本 v0.2」 | 错误 | 变更记录已到 v0.3 → 头部补 v0.3.1 → data-model.md 头部 |
| §2.5-1 | racer_order「当前玩家自选」 | 歧义 | 未指明取谁的值/是否保密 → 明确只取 turn_seat 值、公开广播（规则未要求保密）→ data-model.md §2.5 |
| §2.7-1 | SdBoard.cards「已购卡（含皇室）」 | 歧义 | 与 royals 字段重复计声望风险 → cards 仅珠宝卡；prestige=cards+royals、crowns=cards → data-model.md §2.7 |
| §2.7-2 | deck_remaining「初始 30/24/13」 | 歧义 | 总量 vs 开局翻牌后余量混淆 → 总量 30/24/13、开局后余 25/20/10 → data-model.md §2.7 |
| §2.7-3 | SdSession 无 rng_seed | 缺失 | SD 洗牌/补盘/先手需权威随机（MA 已有）→ 补 SdSession.rng_seed，可见性同 MA → data-model.md §2.7、§5.4 |
| §3-1 | sd.action 含 end_turn | 冗余 | 回合由系统自动推进，非玩家行动 → 删 end_turn，注明强制行动后自动 end_check → data-model.md §3 |
| §5.3-1 | 状态机无再动分支 | 缺失 | extra_turn 卡/皇室 Carte_1 触发后同玩家再回合未建模 → end_check 后补 extra_turn 分支（同 turn_seat）→ data-model.md §5.3 |
| §7-1 | 映射「ChipDef.stack_values」 | 错误 | 字段实名 gold_stack/silver_stack → 改名 → data-model.md §7 |
| §2.8-1 | SdCardDef.is_joker | 冗余 | 与 ability==joker 完全重复 → 删字段，注明判定式 → data-model.md §2.8 |
| §2.3-1 | races 默认「空」与长度 4 约束 | 歧义 | → 改「按场创建空状态」→ data-model.md §2.3 |
| proto§1-1 | P4 目的「轮抽 4 名」 | 错误 | two_player 为 8 → 补 standard 4 / two_player 8 → prototype.md §1 |
| proto§3.4-1 | D3「4 槽」 | 错误 | 同上 → prototype.md §3.4 |
| proto§6-1 | 「能力方案待裁决」 | 错误 | R-01 已裁决=B → 改已关闭 → prototype.md §6 |
| proto§5-1 | 无出手顺序选择交互约定 | 缺失 | R-06 新增交互无约定 → 补 order_select 对话框条目（公开、当前玩家专属）→ prototype.md §5 |
| proto§4-1 | G2/G3 无皇室/万能叠卡；S5 无 Sisyphus 口径 | 缺失 | data-model §7 已映射 royals/joker_on 到 G2/G3 → 补要素+frames.json 同步；S5 注 Sisyphus 自动仅日志 → prototype.md §4、frames.json |

收敛判定：本轮 15 项全部为错误/歧义/冗余/缺失类内部问题，已全修；无新增上升项。第 1 轮上升 6 项已全部裁决关闭。剩余【待填】仅外部素材（R-02 格位图、R-04 单卡数值），不阻塞冻结。
