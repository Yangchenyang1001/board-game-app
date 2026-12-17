# 数据对象文档 · 局域网桌游 App（第一期）

| 项 | 值 |
|---|---|
| 版本 | v0.3.1 |
| 日期 | 2026-12-13 |
| 状态 | **已冻结**（v0.3.1，用户 2026-12-13 确认） |
| 上游 | docs/01-requirements/requirements-spec.md v0.3、docs/02-design/architecture.md v0.2（均已冻结） |
| 判档 | **档 A（有持久化层）**：房主每操作写 JSON 快照（落盘），且多客户端经 WS 协议向房主写入行动意图——存在第二人写入产生脏数据的可能，故写字段级约束与状态机；但**无数据库**，约束落在协议校验与快照 schema 校验，不写 SQL/建表语句 |
| 数据事实源 | 静态规则数据：docs/03-model/research/magical-athlete-data.md（36 名录/筹码/流程已证实；Wild 格位与官方中文【待填】）、docs/03-model/research/splendor-duel-data.md（胜利阈值/配件/回合已证实；单卡数值社区数据待官方逐卡校验）——均**待用户校验**（需求 TBD-2/3）；运行时数据：房主内存+快照 |
| 模式 | 人工审查 |

## 1. 实体清单

| 实体 | 职责 | 所属模块 | 落盘位置 | 本期 |
|---|---|---|---|---|
| Room | 房间元信息与生命周期 | session | 快照 room 段 | 是 |
| Player | 玩家身份/连接/座位 | session | 快照 players 段 | 是 |
| MaSession | 胡闹运动会整局状态（变体/轮抽/场次/回合指针） | rules_core | 快照 session 段 | 是 |
| DraftState | 轮抽池与选取顺序 | rules_core | MaSession 内嵌 | 是 |
| RaceState | 单场竞速：赛道面/位置/特殊格/淘汰/出手序 | rules_core | MaSession 内嵌 | 是 |
| RaceEntry | 某玩家某场派出的运动员（two_player 每场 2 条） | rules_core | MaSession 内嵌 | 是 |
| ScoreBoard | 金/银/铜计分 | rules_core | MaSession 内嵌 | 是 |
| SdSession | 璀璨宝石对决整局状态（回合步/胜利） | rules_core | 快照 session 段 | 是 |
| SdBoard | 单方玩家面板（筹码/卡/预留/特权/皇室/joker） | rules_core | SdSession 内嵌 | 是 |
| SdMarket | 金字塔牌列+5×5 螺旋筹码盘+布袋+特权池 | rules_core | SdSession 内嵌 | 是 |
| AthleteDef | 运动员静态定义（36 名，能力参数） | 规则数据 | assets/rules/magical_athlete/athletes.json | 是 |
| TrackDef | 赛道静态定义（格数/特殊格位/弯道） | 规则数据 | assets/rules/magical_athlete/tracks.json | 是 |
| ChipDef | 筹码堆静态定义（金/银面值序列+铜供给） | 规则数据 | assets/rules/magical_athlete/chips.json | 是 |
| SdCardDef | 发展卡/皇室卡静态定义（67+4） | 规则数据 | assets/rules/splendor_duel/cards.json | 是 |
| SdConfig | 对决常量（胜利阈值/筹码构成/牌列数/上限） | 规则数据 | assets/rules/splendor_duel/config.json | 是 |
| Snapshot | 落盘容器（schema 版本+全量状态） | session | 应用文档目录 snapshot.json（保留最近 2 份） | 是 |
| Message | WS 协议消息 | net | 不落盘 | 是 |

## 2. 字段定义

约束列均为**协议/schema 校验规则**（违反→服务器回 error 或启动校验失败），非数据库约束。

### 2.1 Room
| 字段 | 类型 | 必填 | 约束 | 默认 | 说明 |
|---|---|---|---|---|---|
| room_id | string(uuid) | 是 | 创建时生成，不变 | — | 房间标识 |
| room_name | string | 是 | 1–24 字符 | 「{房主昵称}的房间」 | 信标/大厅展示（J1/L1）；可改 |
| game_id | enum | 是 | magical_athlete / splendor_duel | — | 建房时绑定；换游戏需人数校验（architecture §4.4） |
| host_player_id | string | 是 | 必须存在于 players | — | 房主兼玩家 |
| state | enum | 是 | 见 §5.1 状态机 | lobby | 房间状态 |
| ws_port | int | 是 | 1024–65535 | 47800 起占用+1 | 实际监听端口 |
| protocol_v | int | 是 | 与客户端 join 携带值相等否则拒绝 | 1 | 协议版本 |
| max_players | int | 是 | 由 game_id 派生：MA=6、SD=2 | 派生 | 人数上限 |
| min_players | int | 是 | MA=2、SD=2 | 派生 | 人数下限 |
| created_at | int(ms) | 是 | 单调 | now | 排序/调试 |

### 2.2 Player
| 字段 | 类型 | 必填 | 约束 | 默认 | 说明 |
|---|---|---|---|---|---|
| player_id | string(uuid) | 是 | 房内唯一 | — | 身份 |
| nickname | string | 是 | 1–12 字符；重名自动加后缀 | 用户输入 | 无账号本地昵称 |
| join_token | string(uuid) | 是 | 重连凭证，掉线不失效 | — | 重连验 token |
| conn | enum | 是 | online / offline | online | 心跳判定（5s 初始值，config 可调） |
| seat | int | 是 | 0..max-1 唯一 | 加入顺序 | 顺时针顺序=座位序 |
| is_host | bool | 是 | 全房恰一个 true | false | 房主标记 |
| ready | bool | 是 | 仅 lobby 有意义 | false | 准备 |

### 2.3 MaSession
| 字段 | 类型 | 必填 | 约束 | 默认 | 说明 |
|---|---|---|---|---|---|
| variant | enum | 是 | standard(3–6 人每场各派 1) / two_player(2 人每场各派 2，官方变体) | 人数=2→two_player | 研究文档 §2人变体已证实 |
| phase | enum | 是 | 见 §5.2 | draft | 整局阶段 |
| race_index | int | 是 | 0–3 | 0 | 第几场（共 4 场） |
| turn_seat | int | 是 | 有效座位 | 首场掷骰定 | 当前回合玩家 |
| rng_seed | int | 是 | 房主生成，客户端不可见 | 随机 | 骰点/洗牌权威随机 |
| draft | DraftState | 是 | phase=draft 时非空 | — | 轮抽 |
| races | RaceState[4] | 是 | 长度 4 | 按场创建空状态 | 各场状态 |
| entries | RaceEntry[] | 是 | 每运动员整局恰 1 条 | [] | 派员记录 |
| scores | ScoreBoard | 是 | — | 零分 | 计分 |
| used_athlete_ids | string[] | 是 | 与 entries 一致 | [] | 已用运动员（禁再选） |

### 2.4 DraftState
| 字段 | 类型 | 必填 | 约束 | 默认 | 说明 |
|---|---|---|---|---|---|
| round | int | 是 | 1–2 | 1 | 轮次 |
| pool | string[] | 是 | standard=玩家数×2；two_player=8 | 洗牌抽取 | 明牌池 athlete_id |
| pick_order | int[] | 是 | **本轮**蛇形序列（长度=pool 长度）；standard 第 2 轮起点=首轮起手左手边；two_player 第 2 轮=反序（ABBAABBA→BAABBAAB） | 派生 | 每轮重置 |
| pick_cursor | int | 是 | 0..len(pick_order)-1 | 0 | 当前该谁选 |
| teams | map<player_id, string[]> | 是 | 每人最终 standard 4 / two_player 8 | {} | 我的队伍 |
| first_pick_seat | int | 是 | 全体掷骰最高者；平局=次高者先选、全体平局重掷（英版口径，法版差异见研究文档） | 掷骰 | 首轮起手 |

### 2.5 RaceState
| 字段 | 类型 | 必填 | 约束 | 默认 | 说明 |
|---|---|---|---|---|---|
| face | enum | 是 | mild / wild；顺序 mild,wild,mild,wild | 派生 | 赛道面 |
| positions | map<athlete_id, int> | 是 | 0..track.length；越线钳制=length（超长越线算完成，Stickler 在场除外：须恰好格数否则不移动） | 0 | 位置（格索引） |
| tripped | string[] | 是 | 摔倒=跳过整个下次回合（不掷骰、不触发能力、不产生 pre-move pending）；先走完当前移动再标记 | [] | TRIP 标记 |
| eliminated | string[] | 是 | M.O.U.T.H. 吞吃淘汰；淘汰者能力失效 | [] | 淘汰名单 |
| finished_order | string[] | 是 | 越线顺序；第 2 名入列即本场结束；Mastermind 猜中可强制结束（预测者第 2，若本人第 1 则兼第 1）；无人第 2（被吞）→该场银花作废 | [] | 名次 |
| stars_taken | map<athlete_id, int> | 是 | 星格停上+1 铜（1 分片） | {} | 星格计数 |
| first_seat | int | 是 | 首场掷骰；后续 standard=上场最落后（或最先被淘汰）者；two_player=上场得分较低者、平局掷骰 | 派生 | 本场先手 |
| racer_order | map<player_id, int[]>? | two_player 必填 | **每回合开始时由当前 turn_seat 玩家自选其 2 名运动员的出手顺序**（旧版规则，用户裁决 R-06）；仅本回合有效，只取 turn_seat 的值；选择公开广播（规则未要求保密，自决） | 回合开始时选定 | 回合内完整动完一名再动另一名；「other racers」含自己第二名 |
| turn_step | enum | two_player 必填 | order_select → racer_1 → racer_2；standard 无此字段（单运动员） | order_select | 回合内子步骤（R-06） |

### 2.6 RaceEntry / ScoreBoard
| 字段 | 类型 | 必填 | 约束 | 说明 |
|---|---|---|---|---|
| RaceEntry.player_id / athlete_id / race_index / slot | string/string/int/int | 是 | athlete_id 全局唯一；(player_id,race_index,slot) 唯一；slot∈{0} standard / {0,1} two_player | 暗选揭示后写入 |
| ScoreBoard.gold / silver / bronze | map<player_id, int> | 是 | 非负；bronze=积分点数（3 分片找零为物理抽象，引擎按点数计，不模拟换零） | 金/银筹码值+铜分累加 |

### 2.7 SdSession / SdBoard / SdMarket
| 字段 | 类型 | 必填 | 约束 | 说明 |
|---|---|---|---|---|
| SdSession.turn_seat | int | 是 | 0/1 | 回合方 |
| SdSession.first_seat | int | 是 | 0/1，开局随机；**后手开局先拿 1 特权** | 先手（研究文档 §补充牌列与筹码盘） |
| SdSession.turn_step | enum | 是 | optional_privilege → optional_refill → mandatory → end_check（可选步可跳过；顺序依 Dized/RuleRunner，官方 PDF 措辞级待校验） | 回合内步骤 |
| SdSession.phase | enum | 是 | action / over | 对局/终局 |
| SdSession.rng_seed | int | 是 | 房主生成，客户端不可见（同 MaSession.rng_seed） | 洗牌/补盘/先手权威随机 |
| SdSession.win | enum? | 否 | prestige_total(≥20) / crowns(≥10) / mono_color_prestige(≥10)；**回合末即时获胜、无平局**；joker 按所叠卡颜色计单色；无 bonus 卡无色不计单色 | 胜利条件（已证实，研究文档 §胜利条件） |
| SdSession.royal_available | string[] | 是 | 4 张皇室卡池；王冠达 3/6 时当前玩家选 1（每人最多 2） | 皇室卡选取 |
| SdBoard.tokens | map<color, int> | 是 | 键=蓝白绿黑红+pearl+gold；回合末总数>10 弃到 10 | 持有筹码 |
| SdBoard.bonuses | map<color, int> | 是 | 由已购卡派生；joker 叠卡后视为所叠卡色 | 折扣 |
| SdBoard.cards | string[] | 是 | card_id 引用闭合；**仅珠宝卡，不含皇室**（皇室在 royals，防声望重复计） | 已购珠宝卡 |
| SdBoard.joker_on | map<joker_card_id, host_card_id> | 是 | host 必须有 bonus；joker 不独立产 bonus | 万能卡叠放 |
| SdBoard.reserved | string[] | 是 | 上限 3；内容仅持有者可见（§5.4）；仅保留行动能拿黄金且盘上有黄金 | 预留卡 |
| SdBoard.privileges | int | 是 | 0..3 | 特权卷轴数 |
| SdBoard.royals | string[] | 是 | ≤2 | 已选皇室卡 |
| SdBoard.prestige / crowns | int | 是 | 由卡派生：prestige=cards+royals 之和；crowns=cards 之和（皇室无王冠） | 声望/王冠 |
| SdMarket.rows | string[][3] | 是 | 每行 L1=5 / L2=4 / L3=3；买/预留后从**对应等级牌堆**补 1 张正面卡（牌堆空则不补；自动补牌不给特权） | 金字塔牌列 |
| SdMarket.board | (color\|null)[25] | 是 | 5×5 螺旋盘；空位=null | 筹码盘位置（拿取=相邻直线至多 3） |
| SdMarket.bag | map<color, int> | 是 | 初始 5 色各 4+pearl 2+gold 3；花费入袋；补盘从袋随机放回空位（中心起沿螺旋） | 布袋 |
| SdMarket.privilege_pool | int | 是 | 初始 3 | 特权池 |
| SdMarket.deck_remaining | int[3] | 是 | 牌堆总量 30/24/13；**开局翻牌 5/4/3 后余 25/20/10**；非负 | 各级牌库余量 |

### 2.8 静态规则数据（AthleteDef / TrackDef / ChipDef / SdCardDef / SdConfig）
| 实体.字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| AthleteDef.id / name_en / name_zh | string | id 唯一；双语必填；zh 社区译名标「非官方」 | 36 名已证实（研究文档名录）；官方简中【待填】 |
| AthleteDef.ability_text_en / ability_text_zh | string | 必填；zh 标「AI 自译，待校验」 | 能力原文逐字来自官方规则书转录 |
| AthleteDef.optional | enum | can(12) / mandatory(23) / mixed(1, Dicemonger) | CAN=可选；混合=重掷可选+自身移 1 强制 |
| AthleteDef.params | object | 每运动员数值参数（+n/-n/格数/次数等） | 数值零硬编码（architecture 规范）；**能力逻辑=逐运动员专用结算函数+参数数据驱动**（用户裁决 R-01=B） |
| TrackDef.face / length / squares / corner_2_index | enum/int/Square[]/int? | Mild=纯空白；length≈30【待官方赛道图校验】；Wild squares 与 corner_2_index【待填：官方赛道图，用户后续提供（R-02）】 | 逻辑赛道=线性格序列；**视觉渲染 S/U 形自适应自决**（R-02）；不编造格位 |
| Square.type / param | enum / int? | normal/arrow/trip/star/mud/finish；arrow=位移格数（可负，独立移动不算主移动）；mud=后退格数（默认 -1，设计稿占位扩展，非官方已证实数据） | 停上即触发，与到达方式无关 |
| ChipDef.gold_stack / silver_stack | int[] | [3,4,4,5] / [1,2,2,3]（堆顶→底=第 1→4 场；多源证实，一手凭证缺） | 每场取堆顶 |
| ChipDef.bronze_supply | object | 3 分×9 + 1 分×16；3 分片仅找零用，非独立奖励 | 引擎按点数抽象 |
| SdCardDef.id / level / cost / bonus / bonus_count / prestige / crowns / ability | string/int/map<color,int>/color?/int/int/int/enum | level∈1..3；cost 键∈六色（含 pearl）；ability∈extra_turn/joker/gain_token/gain_privilege/steal_token/none；**joker 判定=ability==joker（不另设 is_joker 字段）**；全 67+4 表见研究文档（**社区数据，待官方逐卡校验**） | joker：L1=4/L2=3/L3=2；无 bonus 纯声望卡 L1/2/3 各 1（3/5/6 分） |
| SdConfig | object | win 阈值 20/10/10；tokens 5 色各 4+pearl 2+gold 3；privileges 3；royals 4（3/6 王冠触发，每人≤2）；rows 5/4/3；reserve_limit 3；hand_limit 10；decks 30/24/13 | 已证实（Dized+RuleRunner 交叉）；官方 PDF 措辞级待校验 |

### 2.9 Snapshot / Message
| 字段 | 类型 | 约束 | 说明 |
|---|---|---|---|
| Snapshot.schema_v | int | 与 App 版本兼容表匹配；不兼容→拒绝恢复并提示 | 快照版本 |
| Snapshot.seq | int | 单调递增=最后已应用行动 seq | 恢复/重放边界 |
| Snapshot.room / players / session | object | 全量；校验失败回退上一份 | 全量状态 |
| Message.v / type / seq / payload | int/enum/int/object | v 匹配；seq 客户端单调；type 见 §3 | 协议消息 |

## 3. 枚举与常量（取值+业务含义）

- room.state：lobby(等人/可加入) / playing(对局中) / paused(有人掉线全员等待) / over(结算) / dissolved(解散，终态)
- player.conn：online(心跳正常) / offline(心跳超时，触发暂停)
- ma.variant：standard(3–6 人各派 1) / two_player(2 人各派 2，官方变体)
- ma.phase：draft(轮抽) / select(暗选派员) / pre_race(赛前能力：Egg 抽3选1、Twin 选既往胜者、Sisyphus 取4铜) / race(竞速回合) / race_result(单场结算) / final(终局结算)
- ma.race 回合子步骤（two_player，R-06 旧版口径）：order_select(当前玩家自选 2 名出手顺序) → racer_1 → racer_2；standard 单运动员无 order_select
- track.face：mild(温和面，纯空白) / wild(狂野面，箭头/石头/星)
- square.type：normal(普通) / arrow(额外独立位移、不算主移动) / trip(摔倒、跳过下次回合) / star(+1 铜 1 分片) / mud(泥沼后退，设计稿占位扩展，默认 -1 格，非官方数据) / finish(终点线)
- chip.kind：gold(第 1 名取堆顶) / silver(第 2 名取堆顶) / bronze(星格/能力铜分)
- sd.turn_step：optional_privilege(归还**任意数量**特权，每换 1 宝石/珍珠，不能换黄金，可跳过) / optional_refill(布袋随机补空位，对手+1 特权，袋空不可做，可跳过) / mandatory(拿筹码/保留/购买 三选一；**三者皆不可执行时必须先做 optional_refill**) / end_check(四步序：①结算所购卡能力→②王冠达 3/6 选皇室→③筹码>10 弃到 10→④胜利判定)
- sd.action：use_privilege / refill / take_tokens(相邻横竖斜直线至多 3 枚宝石/珍珠，可混色可 1–2 枚，不能拿黄金；拿 3 同色或 2 珍珠→对手+1 特权) / reserve(拿 1 黄金+预留 1 卡：金字塔选或**任一牌堆顶抽**；上限 3 保密；盘上无黄金或已满 3 不可) / buy(bonus 折扣每点减 1 同色至 0 不负；pearl 无折扣；gold 代付任意 1 宝石/珍珠；花费入袋；金字塔购买同级补 1；**joker 卡须已有带 bonus 的卡才可买**)。强制行动完成后系统自动进 end_check，**无 end_turn 玩家行动**
- sd.ability：extra_turn(再动) / joker(万能 bonus 叠卡) / gain_token(拿 1 枚同色筹码) / gain_privilege(拿 1 特权，池空则从对手拿) / steal_token(偷对手 1 宝石/珍珠，不能偷黄金) / none
- sd.win_condition：prestige_total(≥20) / crowns(≥10) / mono_color_prestige(同色≥10)——即时获胜无平局（已证实）
- msg.type：join / join_ack / lobby / start / action / event / error / pause / resume / reconnect / snapshot / game_over / dissolve / ping / pong
- error.code：version_mismatch / room_full / game_started / not_your_turn / illegal_action / dup_seq / bad_token / snapshot_corrupt（中文文案 D 阶段定）
- **能力实现方案（已裁决 R-01=B）**：逐运动员专用结算函数 + 参数数据驱动（AthleteDef.params）。通用 trigger/effect DSL 不采用——Copycat 持续复制、Scoocher 按次计数、Skipper 插队、Mastermind 预测终局、Egg/Twin 赛前换能力等交互无法用统一原语完整表达。每函数配独立用例（D 阶段列出）。

## 4. 关系（基数+承载）

- Room 1—N Player（快照内嵌 players 数组）
- Room 1—1 MaSession 或 SdSession（按 game_id 二选一，内嵌）
- MaSession 1—4 RaceState；1—N RaceEntry；RaceEntry N—1 AthleteDef（id 引用，跨文件：运行时→assets）
- RaceState.positions 键 ⊆ 本场 entries.athlete_id；used_athlete_ids = entries.athlete_id 全集（一致性校验）
- SdSession 1—2 SdBoard；1—1 SdMarket；SdBoard.cards/reserved/joker_on N—1 SdCardDef（id 引用）
- Snapshot 1—1 Room+players+session（全量内嵌，无外键库）
- 级联：dissolve→删快照；rematch→session 重置、players 保留；athlete 被选→从 draft.pool 移除并入 teams；买/预留→rows 空位从 deck 补、deck_remaining-1

## 5. 状态机与可见性

### 5.1 Room.state
lobby →(房主 start，人数∈[min,max]) playing；playing →(任一 conn=offline) paused；paused →(掉线者重连+房主继续) playing；playing →(终局判定) over；over →(再来一局) playing / (回大厅) lobby；任意 →(房主解散) dissolved（终态）；paused 且房主永久失联→客户端侧房间作废（TBD-7，无迁移边，重开新房）

### 5.2 ma.phase
draft →(teams 各 standard 4 / two_player 8) select；select →(全员暗选确认+揭示) pre_race；pre_race →(Egg/Twin 选取完成或无赛前能力) race；race →(finished_order 长度 2，或 Mastermind 强制结束，或循环致无人能完赛) race_result；race_result →(race_index<3) select / (=3) final；final →(rematch) draft

### 5.3 sd.phase / turn_step
action：turn_step 按 optional_privilege→optional_refill→mandatory→end_check 推进（可选步可跳过；三强制皆不可→必须先 optional_refill）；end_check →(任一 win_condition 达成) over；否则**若本回合触发 extra_turn（再动卡/皇室 Carte_1）→同 turn_seat 回 optional_privilege**；否则换 turn_seat 回 optional_privilege；over →(rematch) action

### 5.4 可见性规则（隐藏信息）
- select 阶段：他人暗选在 reveal 前对所有其他玩家不可见（服务器只广播「已确认」布尔）
- SdBoard.reserved 内容：仅持有者可见；对手只见张数
- SdMarket.bag / deck 顺序：仅房主内存，不下发（补盘随机结果广播）
- rng_seed / 牌库顺序：仅房主内存，不下发
- 其余局面全量广播（FR-3 一致性）

### 5.5 MA 结算规则（研究文档已证实口径）
- 同时触发优先级：① 赛道格效果 → ② 当前回合玩家 → ③ 其他玩家（顺时针）
- 无限循环：按发生顺序执行一轮即停；若循环致无人能完赛，该场结束、无人得剩余分
- 移动语义：移动 0 格不算移动；Warp 不算移动但到达即算「停在」（格效触发）；超越=移动开始在后、结束在前（同格起步不算）；同格=双方都停下
- 绊倒：先完整走完当前移动再标记；跳过下次主移动（不掷骰），能力仍触发
- 重掷：前一次掷骰视为从未发生、不触发能力；只指最近一次
- 能力失效：选手获胜或离开比赛后失效（另有说明除外）
- 术语全表以 research/magical-athlete-data.md §术语 为准（D 阶段规则文本引用）

## 6. 生命周期

- Snapshot：每应用一个 action 写一次；保留最近 2 份（snapshot.json / snapshot.prev.json）；房主启动校验 schema_v+引用闭合→恢复或回退；dissolve 删除
- Player：join 创建；offline 不删除（保留席位与 token）；dissolve 全删
- RaceEntry：reveal 时创建；整局不删（used 校验依赖）
- 静态数据：App 启动加载+校验；失败→错误页阻断开局（architecture §4.5）

## 7. 与界面映射（要素→区块；区块定义见 docs/03-model/prototype.md §4）

| 要素 | 区块 |
|---|---|
| Room.room_name/ws_port/game_id | L1、J1 |
| Player.nickname/conn/ready/is_host | L2、L3 |
| Room.state+min/max | L4（禁用原因） |
| 发现广播摘要（room 名/host/人数/game） | J1 |
| DraftState.round/pick_order/pick_cursor/first_pick_seat | D1 |
| DraftState.pool + AthleteDef.name/ability 摘要 | D2 |
| DraftState.teams[me] | D3、D4 |
| MaSession.race_index + RaceState.face | S1、R1 |
| RaceEntry 暗选/揭示 | S2、S3、S4 |
| Egg/Twin 赛前选取 + Sisyphus 自动取铜 | S5 |
| RaceState.positions/tripped/eliminated/squares(TrackDef) | R1 |
| turn_seat+骰点(event)+racer_order(two_player) | R2、R3 |
| 能力结算链(event log)+可选能力询问 | R3、R4 |
| ScoreBoard | R5、E1、F1 |
| ChipDef.gold_stack / silver_stack 剩余 | E2 |
| RaceState.first_seat+下一场 face | E3 |
| finished_order+筹码 gained | E1、F1、F2 |
| SdMarket.rows/board/bag/privilege_pool | G1 |
| SdBoard(me).tokens/bonuses/cards/joker_on/reserved/privileges/royals | G2 |
| SdBoard(opp) 同要素（reserved 掩码） | G3 |
| sd.action/turn_step 可选性+选中态 | G4 |
| SdBoard.prestige/crowns/单色声望 | G5 |
| SdSession.win | T1、T2 |
| AthleteDef 全文/TrackDef 说明/术语表 | K2、K3、R6 入口 |
| Player.nickname 编辑/静音开关/版本 | C1、C2、C3 |
| pause 原因+offline 名单 | 暂停覆盖层（P6/P9 状态，见 prototype §5） |
| error.code 中文文案 | J3、R6、G6 提示位 |

## 8. 遗留问题

- [C 审查·已裁决] R-01=B 逐运动员专用结算函数+参数数据驱动（用户 2026-12-13 裁决，见 review-c.md §5）。
- [待填] Wild Wilds 精确格位图、精确总格数、第 2 弯道格号（Blimp 依赖）——需官方赛道图；不编造。
- [待填] 官方简体中文名录/能力译文（现社区译名+AI 自译）；SD 官方中文规则文本。
- [待校验] 金/银面值一手凭证（数值多源证实 3/4/4/5、1/2/2/3）；SD 单卡数值官方逐卡校验（社区 cards.json）；SD 回合步顺序/补牌特权口径官方 PDF 措辞级核对。
- [用户裁决 R-06] 2 人变体出手顺序采**旧版每回合自选**（用户明确选择，推翻研究推荐的 2026-08 新口径）；RaceState 补 turn_step=order_select→racer_1→racer_2。轮抽平局采英版口径（次高先选）。[用户裁决 R-05] 3 人 Double Racer 官方变体**本期不做**（非目标，留后续）；铜 3 分片按点数抽象不模拟找零。[用户裁决 R-02] 赛道视觉 S/U 形自适应自决，精确格位待用户后续提供官方图。
- [D] 协议错误码中文文案、每能力用例清单、快照 schema 兼容表。

## 9. 变更记录

| 版本 | 日期 | 摘要 | 依据 |
|---|---|---|---|
| v0.1 | 2026-12-13 | 初稿：档 A 判定、17 实体、字段/枚举/状态机/可见性/映射 | C 阶段初稿（人工审查模式） |
| v0.2 | 2026-12-13 | 并入两份研究：MA 补 variant/pre_race/eliminated/racer_order/筹码面值/结算优先级/术语口径，2 人变体证实；SD 填胜利阈值 20/10/10、配件构成、turn_step、5×5 盘/布袋/joker/皇室、卡数 30/24/13+4；Room 补 room_name；msg 补 ping/pong；DSL 原语锁定改为待裁决 R-01 | ma-data/sd-data 研究交付（research/ 两文档，带来源）；自决项见 §8 |
| v0.2.1 | 2026-12-13 | SD 规则补正 6 处：特权可归还任意数量；保留可抽任一牌堆顶；joker 须已有 bonus 卡才可买；end_check 细化四步序；开局后手先拿 1 特权（补 first_seat）；三强制皆不可必须先补盘；金字塔补牌来源改为对应牌堆（非布袋） | research/splendor-duel-data.md §回合与行动规则（Dized 发行商认证+RuleRunner 交叉） |
| v0.3 | 2026-12-13 | 按用户裁决落盘：R-01=B 能力专用函数+参数驱动；R-06 改旧版每回合自选顺序（racer_order 语义重写+补 turn_step）；R-02 赛道视觉 S/U 自适应、格位待用户图；R-03 接受 AI 自译标非官方；R-04 待校验标记冻结；R-05 Double Racer 不做 | 用户裁决（review-c.md §5，2026-12-13） |
| v0.3.1 | 2026-12-13 | 第 2 轮自审修正 10 处：头部版本号补齐；racer_order 明确取 turn_seat 值+公开；cards 不含皇室防声望重复计；prestige/crowns 派生口径；deck_remaining 区分局总量与开局后余量；补 SdSession.rng_seed；删 end_turn 玩家行动（系统自动推进）；§5.3 补 extra_turn 再动分支；§7 stack_values→gold_stack/silver_stack；SdCardDef 删冗余 is_joker（=ability==joker）；races 默认值措辞 | C 审查第 2 轮（自决项，review-c.md §7） |
| 冻结 | 2026-12-13 | v0.3.1 冻结；【待填】仅外部素材（R-02 格位图/R-04 单卡数值），不阻塞下游文档、阻塞实现数值写入 | 用户明确确认（ask_user_question「冻结 C，进入 D」） |
