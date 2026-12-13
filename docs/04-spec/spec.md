# Spec · 局域网桌游 App（第一期）

| 项 | 内容 |
|---|---|
| 版本 | v1.0 |
| 日期 | 2026-12-13 |
| 状态 | 已冻结（用户批准开始实现） |
| 上游 | docs/01-requirements/requirements-spec.md v0.3、docs/02-design/architecture.md v0.2.1、docs/03-model/data-model.md v0.3.1、docs/03-model/prototype.md v0.3.1（均已冻结） |
| 冻结条件 | 待定项清零或标注不阻塞 + DoD 可勾选 + 用户明确同意 |
| 模式 | 人工审查 |

规则事实源：docs/03-model/research/magical-athlete-data.md、docs/03-model/research/splendor-duel-data.md（含来源与待校验标记）。本文只写实现规格，不复述需求论证（引用 A 的 ADR D1–D10）。

---

## 1. 目标与成功标准

| # | 标准（可度量） | 验证方式 | 对应 |
|---|---|---|---|
| G1 | 同一 WiFi 下 2–6 台安卓+iPhone 混合设备 30 秒内全部进房；任一合法操作后 ≤1 秒所有端局面逐项一致 | 真机计时 + 各端状态 JSON 导出比对脚本 | FR-1/FR-3（docs/01-requirements/requirements-spec.md §4） |
| G2 | 两款游戏各完整跑通一局至终局，全部规则判定与官方一致；每名运动员 ≥1 条自动化用例通过 | 脚本局（预设 seed）+ rules_core 单测 + 真机全流程 | FR-5..11/FR-13 |
| G3 | 杀 App/锁屏 5 分钟后重进，局面与掉线前完全一致；房主重启后房间可恢复 | FR-4 验收场景真机执行 | FR-4 |

## 2. 非目标

引用 docs/01-requirements/requirements-spec.md §3.2（不重复）。补充本期明确不做：**3 人 Double Racer 变体**（C 裁决 R-05，docs/03-model/review-c.md §5；重提条件：二期且用户要求）。2 人局出手顺序采用**旧版每回合自选**（R-06），2026-08 新版「整场固定」本期不做，留配置位不实现。

## 3. 使用者与场景（实现相关约束）

引用 docs/01-requirements/requirements-spec.md §2。实现约束：
- 房主对局中必须保持 App 前台+亮屏（wakelock_plus，architecture.md §3）；UI 在大厅与对局页常驻提示「房主请保持亮屏」。
- 玩家锁屏/切后台允许，触发掉线暂停而非判负（D6）。
- 简体中文唯一；无账号，昵称本地保存。

## 4. 模块划分

| 模块 | 路径（architecture.md §7） | 职责 | 依赖 |
|---|---|---|---|
| M1 发现 | app/lib/net/discovery.dart | UDP 信标广播/监听、房间列表 | config |
| M2 协议与传输 | app/lib/net/（protocol/ws_client/ws_server） | 消息编解码、WS 服务端/客户端、心跳、seq 幂等 | config |
| M3 会话 | app/lib/session/ | 房间状态机、快照持久化、重连、暂停/恢复 | M2、rules_core |
| M4 运动会引擎 | packages/rules_core/lib/ma/ | 轮抽/派员/竞速/计分结算 | M6 |
| M5 对决引擎 | packages/rules_core/lib/sd/ | 回合/行动/能力/胜利结算 | M6 |
| M6 引擎公共 | packages/rules_core/lib/common/ | 术语谓词、效果原语、seeded RNG、数据 schema 校验 | 无（纯 Dart） |
| M7 UI | app/lib/ui/ | 12 页面渲染与交互（prototype.md §1）、事件动画队列 | M3（只读状态+发意图） |
| M8 音效 | app/lib/audio/ | 事件→SFX 映射、静音 | M7 事件 |
| M9 数据 lint | tools/ | assets/rules/ 提交前校验 | M6 schema |

依赖方向硬约束：ui → session → net；session → rules_core；**rules_core 禁止 import Flutter/网络/IO**；ui 禁止规则计算（architecture.md §6）。M4/M5 互不依赖。

## 5. 逐模块规格

### M1 发现

- 输入：房主房间摘要；客户端监听。输出：房间列表（供 P2 J1）。
- 信标：UDP 广播，端口 **47650**（config.beaconPort），每 **2s** 一次；载荷 `{v, room_name, host_nick, game_id, player_count, max_players, ws_port, room_state}`，JSON ≤512B。
- 客户端：监听 47650，按 `ws_port+host_ip` 去重，3 个周期（6s）未收到即移出列表；列表空显示空态引导手动加入（prototype.md P2）。
- 手动兜底：输入 `IP:port`（port 缺省 47651）直连，不依赖广播。
- 边界：iOS 首次触发「本地网络」权限弹窗→拒绝时列表恒空，J3 提示「请允许本地网络权限或手动输入 IP」；路由器 AP 隔离→同上兜底。
- 错误：信标发送失败不阻塞建房（降级为仅手动加入），J3/大厅提示。

### M2 协议与传输

- 信封：`{v:1, type, seq, payload}`，JSON over WebSocket。v 不匹配→拒绝加入（E_VERSION）。
- WS 端口：基准 **47651**，占用则 +1 重试至 5 次；全占用→E_PORT_BUSY 提示重启。
- 消息类型（客户端→服务器）：`join{nick, app_ver}`、`rejoin{join_token}`、`action{kind, ...}`、`leave`、`heartbeat`。
- 消息类型（服务器→客户端）：`join_ok{join_token, player_id, lobby}`、`lobby{...}`、`game_start{snapshot}`、`event{server_seq, kind, delta|snapshot}`、`error{code, msg}`、`pause{reason, offline_players}`、`resume{snapshot}`、`game_over{result}`、`dissolve`、`heartbeat_ack`。
- **seq 幂等**：客户端 action seq 从 1 单调递增；服务器按 player 记录 last_seq，重复 seq 静默丢弃（不回 error）；乱序（seq≤last_seq 且非重复）同样丢弃。
- **重连语义**（B 遗留关闭）：rejoin 成功后服务器发全量快照（event kind=`full`，带当前 server_seq）并递增连接 epoch；客户端重置本地 action seq=0、丢弃所有 server_seq ≤ 快照 seq 的缓冲事件。服务器事件 server_seq 全局单调，不因重连重置。
- 心跳：客户端每 5s 发 heartbeat（config.heartbeatInterval）；服务器 5s 无心跳判 offline→触发 M3 暂停。
- 错误码表（msg 为中文文案，≤20 字，含原因+下一步）：

| code | 触发 | 文案 |
|---|---|---|
| E_VERSION | 协议/App 版本不一致 | 版本不一致，请更新App |
| E_ROOM_FULL | 人数达上限 | 房间已满，无法加入 |
| E_GAME_STARTED | 开局后加入 | 已开局，无法加入 |
| E_GAME_COUNT | 开局人数不在该游戏区间 | 人数不符合该游戏要求 |
| E_NOT_HOST | 非房主执行房主操作 | 只有房主可以这样做 |
| E_NOT_YOUR_TURN | 非回合玩家行动 | 还没轮到你 |
| E_ILLEGAL | 规则校验失败 | 操作不合法：{具体原因} |
| E_BAD_TOKEN | rejoin token 无效/房间已解散 | 凭证失效，请重新加入 |
| E_PORT_BUSY | 端口 5 次占用 | 端口被占用，请重启App |
| E_DATA_INVALID | 规则数据校验失败 | 规则数据错误：{文件名} |

- 边界：昵称重复→服务器自动加数字后缀（不报错）；昵称长度 1–12 字符，超限截断；join 时房间处于 paused→允许加入为 offline 占位？——**不允许**：paused 仅接受 rejoin，新 join 回 E_GAME_STARTED。

### M3 会话

- 房间状态机：`lobby → playing ⇄ paused → finished → (lobby|新对局)`；状态字段见 data-model.md §2.1。
- 建房：选游戏→起昵称→起 WS（M2）→开信标（M1）→大厅显示房间名+IP:port。房间名默认「{房主昵称}的房间」，可改（≤20 字符）。
- 开局校验：全员 ready 且人数∈游戏区间（MA 2–6；SD 恰好 2）；不满足→开局按钮禁用+原因文案（prototype.md L4）。开局后广播 game_start 并开始逐操作落盘。
- **快照**：每次合法 action 结算后写 JSON 快照（含 schema_ver、room_state、全部游戏状态、rng 状态、join_token 表）；保留最近 2 份（当前+上一份）；写失败→日志 error+继续运行（内存态仍权威），连续 3 次失败提示房主。
- 恢复：房主启动时读最近快照→schema 校验→成功则恢复房间并开信标等待 rejoin；损坏→回退上一份并提示；两份均坏→提示房间作废重开（TBD-7）。
- 掉线：任一玩家 offline→playing→paused，广播 pause；全员 online 后**房主点继续**→resume（发全量快照）。主动 leave 视同掉线（D6/A S3）。房主可解散（dissolve，全员回首页）。
- 房主掉线：客户端心跳失败→显示「房主失联，等待重连」；房主重启恢复后客户端自动 rejoin。
- 再来一局：finished 后房主选 rematch（同游戏同人员，重置游戏状态、保留昵称/token）或 back_to_lobby（换游戏需人数校验 E_GAME_COUNT）。
- 边界：结算时有人掉线→照常结算，掉线者 rejoin 后补看结算页（architecture.md §4.4）；paused 期间一切 action 拒绝（E_ILLEGAL「房间暂停中」）。

### M4 运动会引擎（ma）

状态字段见 data-model.md §2.2–2.6；状态机见 §5.2。本节补判定规则与边界。

**轮抽（draft）**
- 定先选：全员掷 d6，最高先选；**平局重掷**（仅平局者重掷，直至唯一；全体平局也重掷）——采用法版口径（research S1/S4 两说，自决取重掷，理由：实现唯一且与 FR-5 验收「平局重掷」一致）。
- 翻牌数=玩家数×2（standard）；two_player 固定 8 张/轮、顺序 ABBAABBA，第二轮反序 BAABBAAB，每人最终 8 名（research §2人变体）。
- standard 蛇形：顺时针各 1→末位再选第 2→逆时针回首位；第二轮从首轮起手玩家左手边开始。未选中的牌弃掉。
- 行动 `draft_pick{card_id}`：仅当前选取者可选、卡在明牌池、未选过；违反→E_ILLEGAL。选满即进下一选取者；两轮结束→select 阶段。

**赛前派员（select）**
- standard 每人暗选 1；two_player 每人暗选 2（不同运动员）。行动 `select_racer{athlete_ids}`：必须∈自己剩余队伍、数量正确；已用运动员整局禁选。
- 全员确认后同时揭示（广播 reveal 事件）；揭示前他人选择对客户端不可见（快照中掩码，data-model §4 可见性）。
- 首场先手：掷骰定（同轮抽平局重掷）；第 2–4 场先手=上一场**最落后**玩家（two_player=上场得分较低者，平局掷骰）。

**竞速（race）**
- 回合结构（standard）：当前玩家掷 1d6→主移动→格效/能力链→回合顺时针传递。
- **two_player 回合结构（R-06 旧版口径）**：每回合开始 `order_select`——当前玩家从自己 2 名在场运动员中选 1 名先动（行动 `order_select{athlete_id}`，选择公开广播）；完整动完一名（掷骰+移动+能力链）再动另一名；每名各掷各的骰。「other racers」类能力**包含自己的第二名**。
- 主移动=掷骰格数前进；越线只需≥终点（移动超长也算），**Stickler 在场时其他选手须恰好格数越线**。
- 能力结算优先级：① 赛道格效 → ② 当前回合玩家能力 → ③ 其他玩家顺时针。CAN=可选（弹询问，行动 `ability_choice{athlete_id, use, targets}`）；无 CAN=强制自动。
- 格效（Wild 面）：箭头=独立位移（不算主移动，可前可后）；石头=绊倒（跳过下次主移动，不掷骰，能力仍可触发）；星=+1 铜。触发判定只看「停在」，与到达方式无关。Mild 面无特殊格。
- 术语谓词（M6 提供，逐条按 research §术语实现）：主移动≠移动≠Warp；移动 0 格不算移动；同格=都停下；超越=移动开始在后、结束在前（同格起步不算）；末位/领跑可并列；领跑不含已越线者；起点格算一格。
- **循环保护**：同一触发链按发生顺序执行一轮即停（Scoocher×Huge Baby 型）；多次互动不算循环（Scoocher×Suckerfish 可持续）。循环致无人能完赛→该场立即结束、无人得剩余分。实现：结算链深度计数器+触发指纹去重，阈值 config.abilityChainLimit（默认 64）。
- 绊倒实现：先完整走完当前移动→置 tripped→下次主移动跳过并清除；重掷（Reroll）使前一次掷骰视为未发生。
- 单场结束：**第 2 名越线瞬间**立即结束；第 1 取金堆顶、第 2 取银堆顶（面值序列金 3/4/4/5、银 1/2/2/3，data-model §2.6）；用过运动员移出。
- 终局：4 场后金+银+铜总分最高胜，平局并列无加赛。铜 3 分片仅作找零（3×1 分兑换），不作独立奖励。
- 能力实现方案（**C 裁决 R-01=B**，architecture.md §2 已同步回写 v0.2.1）：每名运动员 1 个专用结算函数 `resolve_<athlete_id>(ctx, params)`，参数（数值/方向/目标规则）来自 assets/rules/magical_athlete/athletes.json；公共原语（move/warp/trip/give_chip/…）与术语谓词在 M6。36 名逐条映射表见 data-model.md §2.8；新增运动员=加数据+加函数+加用例。
- 边界：赛道精确格位【待填：官方赛道图】→数据表格位字段留空时**禁止开局**（E_DATA_INVALID）；开发期用 research 已证实的格效规则+占位格位跑引擎用例，占位格位标 `placeholder:true`，lint 拦截其进入正式开局。

### M5 对决引擎（sd）

状态字段见 data-model.md §2.7；状态机见 §5.3。规则事实源 research/splendor-duel-data.md §胜利条件/回合与行动规则。

**开局**：67 张珠宝卡按级洗入 3 牌堆（seed=rng_seed）；金字塔翻 L1×5/L2×4/L3×3；5×5 筹码盘 25 枚随机放置（中心起螺旋）；随机先手，**后手得 1 特权**；特权共 3。

**回合**：至多 2 可选（固定顺序：先特权后补充）+恰好 1 强制（三选一）。三个强制都无法执行→必须先补充再选强制。
- `privilege_use{count, colors[]}`：归还 n 个特权→拿 n 枚宝石/珍珠（不能黄金）；特权回牌盘上方。
- `replenish{}`：布袋非空才可；混洗后从中心沿螺旋填空位；**执行后对手得 1 特权**。
- `take_tokens{positions[]}`：1–3 枚、不间断直线（横/竖/斜）、可混色、不能黄金（黄金/空格打断直线）；拿 3 同色或 2 珍珠→对手得 1 特权（牌盘无特权则从你拿）。
- `reserve{card_id | deck_level}`：拿 1 黄金+保留 1 卡（金字塔或牌堆顶）；无黄金或已 3 张→E_ILLEGAL；保留卡对对手保密（掩码）；金字塔保留即补牌。
- `purchase{card_id, payment}`：成本折扣=已有 bonus（双 bonus 卡减 2），可减到 0 不可为负；珍珠不可折扣；黄金代付任意宝石/珍珠；花费入布袋；金字塔购买即补牌（牌堆空不补）。
- 购买后能力（立即结算，5 种）：replay=本回合后再一回合；joker=叠放在自己一张有 bonus 的卡上（无 bonus 卡则**禁止购买**该万能卡）；matching=拿 1 枚同色筹码（无则忽略）；privilege=拿 1 特权（无则从对手拿，已持全 3 则无事）；steal=偷对手 1 宝石/珍珠（不能黄金，无则忽略）。
- 王冠：第 3/6 枚时选 1 张皇室卡（`royal_pick{royal_id}`，每人最多 2 张），结算其能力；拿皇室卡不是行动。
- 回合末按序：能力→王冠/皇室→**筹码>10 自选弃到 10**（`discard_tokens{...}`，弃入布袋；回合中可暂超）→胜利检查。
- **胜利**（回合末只查当前玩家）：声望≥20 / 王冠≥10 / 单色声望≥10，任一立即获胜，无平局。joker 卡计入所叠卡颜色；无 bonus 纯声望卡不计任何单色。声望=珠宝卡+皇室卡（data-model §2.7 派生口径）。
- 边界：牌堆空→金字塔对应列不补；布袋空→replenish 禁用；双方都无合法强制且布袋空→不可能态（take_tokens 至少可拿 1 枚，盘空时由 replenish 前置保证；若盘与布袋同时空=数据错误，lint 拦截）。
- 单卡数值【待校验：TBD-3】：cards.json 逐卡标 `verified:false`，lint 警告不拦截引擎用例；**正式开局前必须全部 verified:true**（用户校验签字），否则 E_DATA_INVALID。

### M6 引擎公共

- seeded RNG：xorshift128+（自决，理由：确定性可复现、无依赖），seed 存快照；客户端不可预知。
- 术语谓词库（MA 用）：is_main_move/is_move/is_warp/shares_space/passes/is_alone/is_last/is_lead/ahead/behind/stopped_on，签名与语义逐条按 research §术语；每谓词 ≥1 条单测。
- 效果原语：move/warp/trip/reroll/give_chip/take_chip/swap_position/force_move 等，MA 专用函数组合调用。
- schema 校验：assets/rules/ 全部 JSON 启动时校验（字段齐全/引用闭合/数值合法/placeholder 与 verified 标记）；失败→E_DATA_INVALID 错误页指出文件与字段，禁止带病开局（architecture.md §4.5）。

### M7 UI

- 12 页面与区块严格按 docs/03-model/prototype.md §1–§4 与 proto/ 画板；页面跳转按 §5 交互约定。
- 状态来源唯一：session store（provider）；UI 只读快照+发 action 意图，禁止本地结算。
- 事件动画队列：收到 event 按 server_seq 入队顺序播放；动画未播完不阻塞下一事件入队；「跳过动画」点击直接收敛到最新快照。
- 赛道渲染：CustomPainter；逻辑线性格序列→视觉 S/U 自适应（C 裁决 R-02）；6 泳道纵排、当前泳道置顶（prototype.md P6）；小屏横向滚动+缩略全局条。
- 错误展示：error 消息→SnackBar/对话框，文案用 M2 错误码表原文；非法操作不改变本地状态。
- 占位美术：全部素材占位图形先行（FR-16），风格指南经用户确认后替换，不改布局结构。

### M8 音效

- 事件映射：掷骰/冲线/能力触发/胜利/购买/拿筹码 ≥6 类 SFX；audioplayers 播放，不阻塞操作。
- 静音：设置页开关（P12 C2），本地持久化；静音后全部无声。iOS 音频会话打断（来电）后恢复。
- P1：资源不足按 D10 砍序推迟，不阻塞 P0。

### M9 数据 lint（tools/）

- 提交前跑：schema 校验 + 引用闭合（athlete_id/card_id 存在）+ 数值区间 + placeholder/verified 统计报告。
- 规则数据变更未跑 lint 禁止提交（architecture.md §6）；lint 失败退出码非 0。

## 6. 数据模型引用

字段/类型/可见性/默认值全部见 docs/03-model/data-model.md §2–§4，本文不复制。新增约束：
- 快照文件增加 `schema_ver`（整数，当前 1）与 `epoch`（重连代数）；升级不兼容时拒绝恢复并提示重开。
- athletes.json 每条目必含 `resolver`（函数名键）与 `params`；cards.json 每卡必含 `verified` 布尔。
- 赛道数据 `spaces[]` 必含 `placeholder` 布尔；true 时禁止正式开局。

## 7. 接口与交互契约

- 调用方：M7→M3 发意图；M3→M4/M5 同步调用 `apply_action(state, action) -> {state', events[]}`（纯函数，无副作用）；M3 负责落盘与广播。
- 失败语义：apply_action 抛 `IllegalAction(code, reason)`→M3 回 error，状态不变；引擎内部异常→M3 记 error 日志+回 E_ILLEGAL，状态不变（禁止半更新）。
- 幂等：M2 seq 去重；apply_action 本身无副作用可重放。
- 随机：一切随机经 M6 RNG（引擎内），禁止 DateTime.now/Random() 散落。

## 8. 状态与流程

引用 data-model.md §5（房间/MA/SD 状态机）与 architecture.md §4（5 条业务流）。本文补异常路径：
- 空：房间列表空→手动加入引导；牌堆空→不补牌；布袋空→replenish 禁用。
- 超限：昵称>12 截断；房间名>20 截断；筹码>10 回合末强制弃；保留>3 拒绝。
- 超时：心跳 5s→暂停；无行动超时自动操作（纯真人 D5，永不托管）。
- 部分失败：快照写失败→内存态继续+提示；信标失败→手动兜底；SFX 失败→静默降级。
- 并发重复提交：seq 幂等丢弃；两名玩家同时 action→服务器单线程串行结算（Dart isolate 内事件循环天然串行）。
- 暂停中行动：一律 E_ILLEGAL「房间暂停中」。

## 9. 内容与文案规范

- 全部 UI 文案简体中文；错误文案 ≤20 字、含原因+下一步（M2 表）。
- 昵称 1–12 字符、房间名 ≤20 字符；重复昵称自动数字后缀。
- 运动员/卡牌中文名：AI 自译标「非官方译名」（C 裁决 R-03），规则页脚注声明；禁用茶杯头/Splendor/Magical Athlete 商标与角色名（A §5 合规）。
- 规则查阅页（P11）：正文来自 research 文档整理，术语表逐条对应 M6 谓词；卡表查询支持 id/中文名搜索。
- App 名称：工作名「局域网桌游派对」（TBD-6），正式名发布前定。

## 10. 验收清单（DoD）

每条可由第三方独立判定；G=第 1 节标准。

- [ ] G1-1 真机 2/3/4/5/6 人各一次：30s 内全部进房（安卓+iPhone 混合至少各 1 台）
- [ ] G1-2 操作→全端一致 ≤1s（状态导出比对脚本，抽查 ≥10 次操作）
- [ ] G1-3 客户端篡改本地状态不影响判定（改本地分数后行动仍被服务器拒绝/覆盖）
- [ ] G2-1 MA 轮抽：4 人局翻 16 张/每人 4 张/蛇形顺序断言；2/3/5/6 人各跑通
- [ ] G2-2 MA two_player：8 张 ABBAABBA+反序、每场派 2、每回合 order_select、other racers 含己方第二名
- [ ] G2-3 MA 派员暗选：揭示前他端不可见；已用禁选
- [ ] G2-4 MA 格效：箭头/石头/星各 1 条自动化用例；箭头不算主移动
- [ ] G2-5 MA 能力链：Romantic/Banana/Scoocher 教学示例与规则书一致；循环保护用例（Scoocher×Huge Baby 停、×Suckerfish 不停）
- [ ] G2-6 MA 36 名运动员各 ≥1 条用例通过；能力表用户校验签字（TBD-2）
- [ ] G2-7 MA 单场：第 2 名越线即停、金/银堆顶面值 3/4/4/5 与 1/2/2/3、先手补偿
- [ ] G2-8 MA 终局：脚本局分数与手算一致；平局并列
- [ ] G2-9 SD 完整一局至任一胜利条件；20/10/10 三条件各 1 条用例
- [ ] G2-10 SD 非法操作拒绝：拿黄金直线、超 3 保留、无黄金保留、珍珠折扣、负成本、joker 无 bonus 卡禁购
- [ ] G2-11 SD 特权流转：3 同色/2 珍珠/补充/开局后手各给对手特权；牌盘空时从对手拿
- [ ] G2-12 SD 回合末：>10 弃牌、皇室 3/6 王冠、replay 再动
- [ ] G3-1 玩家杀 App/锁屏 5 分钟重进局面一致
- [ ] G3-2 房主杀 App 重启恢复房间，客户端 token 重连
- [ ] G3-3 快照损坏回退上一份用例
- [ ] G3-4 seq 重复/乱序丢弃用例；重连后旧事件不重放
- [ ] 数据 lint 通过且 placeholder/verified 门禁生效（带病开局被拒）
- [ ] 抓包验证无外网请求；静音开关生效；冷启动 ≤5s、占位期赛道页 ≥30fps（真机 profile）

## 11. 待定项（TBD）

| 编号 | 内容 | 处理 | 阻塞 |
|---|---|---|---|
| TBD-1 | iOS 安装途径与构建资源（A §8） | 【待填：用户决定】 | 不阻塞 spec 与安卓实现；阻塞 iOS 真机验收 |
| TBD-2 | MA 数据校验（格位图+能力译文+筹码一手凭证，research 缺口 1/2/3/5） | 用户校验签字；格位图用户后续提供 | 不阻塞引擎开发（占位格位跑用例）；阻塞 G2-6 与正式开局 |
| TBD-3 | SD 单卡数值逐卡校验（67 张社区数据） | verified 门禁 | 不阻塞引擎开发；阻塞 G2-9 正式开局 |
| TBD-6 | App 正式名称 | 工作名先行 | 不阻塞（发布前定） |

## 12. 遗留问题

- [回写→已关闭] architecture.md §2 规则引擎行已按 C 裁决 R-01=B 回写（v0.2.1，用户授权 2026-12-13）。
- [实现期] 每能力用例清单细化到断言级（G2-6 执行时产出，存 packages/rules_core/test/）。
- [二期] 2026-08 新版出手顺序配置位、Double Racer、房主迁移（TBD-7）。

## 13. 变更记录

| 版本 | 日期 | 摘要 | 确认人 |
|---|---|---|---|
| v0.1 | 2026-12-13 | 初稿：依据 A v0.3/B v0.2/C v0.3.1 与两份 research 生成；9 模块规格+错误码表+22 条 DoD | 待用户逐行审查 |
| v0.1 | 2026-12-13 | 回写同步：architecture.md v0.2.1（R-01=B 表述）后更新上游版本号与 §5 M4/§12 措辞 | 用户授权回写（ask_user_question 2026-12-13） |
| v1.0 | 2026-12-13 | 冻结：用户批准按 spec 开始实现；实现目录改为 project/（与 docs 同级，用户指定 m00523）；TBD-1/2/3/6 按 §11 标注不阻塞 | 确认人=用户（m00523「按照spec开始开发吧」） |
