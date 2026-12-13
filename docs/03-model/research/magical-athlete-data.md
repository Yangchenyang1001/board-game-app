# Magical Athlete（胡闹运动会）官方规则数据研究

> 适用版本：**CMYK 2025 重出版**（BGG ID 454103；设计 Richard Garfield / Takashi Ishida；插画 Angela Kirkwood）。
> 本文档只做规则数据搜集，不含任何代码。每条事实附来源（见下方「来源清单」键位，键位对应完整 URL）。
> 翻译政策：无官方中文处，能力译文标注「AI 自译，待校验」；中文译名采用社区译名并标明非官方。
> 缺失数据一律写【待填：需要什么来源】，不编造数值/能力/格位。
>
> **版本排除**：2002 旧版《Magical Athlete》（25 角色、0–4 价位筹码推挤选秀、5 轮赛制，角色如 Assassin/Spy/Witch/Ninja 等）与扩展《Magical Athlete: Second Wind》（赛道 Twisty Twirl / Whirly World，角色 Bite Mark/Cheatah/Kraken 等）**均不适用本文档**，禁止混入。来源：cunlema FAQ 版本警示 [S1]、playplus Second Wind 专文（独立扩展）。

## 来源清单（键位 → URL）

| 键 | 来源 | URL |
|---|---|---|
| S1 | cunlema 规则原文（英文规则书全文转录 + 25 条 CMYK 2026‑08 官方勘误 + 2人/3人变体原文） | https://cunlema.cn/rules/007_454103_magical-athlete.html |
| S2 | cunlema 游戏页（中文社区译名、速览、中文 FAQ） | https://cunlema.cn/game/magical-athlete |
| S3 | zhuoyouku 中文新手交互指南 | https://www.zhuoyouku.com/rulebook/rule_magical_athlete |
| S4 | Ludingo 英文规则页（声明逐条对照出版社规则书核实；引用 iello PDF + BGG 筹码专帖） | https://ludingo.app/en/games/magical-athlete |
| S5 | BGG 筹码面值专帖 "what are the values on the trophy tokens"（一手，主站 403 未直抓，经 S4 转证） | https://boardgamegeek.com/thread/3629047/what-are-the-values-on-the-trophy-tokens |
| S6 | iello 法文官方规则书 PDF | https://iello.fr/wp-content/uploads/2026/02/Magical-Athlete_Rulebook_FR_Light.pdf |
| S7 | iello 官方 FAQ v2.0 PDF（整合 CMYK 2026‑08 澄清） | https://iello.fr/wp-content/uploads/2026/07/Point-regle-Athletes-de-compete-2.0_V2.pdf |
| S8 | playplus 越文全规则（36 角色全文 + 变体，译自官方规则书） | https://playplus.vn/blogs/news/huong-dan-cach-choi-board-game-magical-athlete |
| S9 | nkboardgame 泰文全规则（36 角色全文 + 变体） | https://www.nkboardgame.com/games/magical-athlete |
| S10 | cwowd 法文评测（每面 30 格、Mild 面空白） | https://cwowd.fr/articles/mathem-w-joue-a-ses-jeux-72-magical-athlete |
| S11 | dados‑em‑jogo 数字辅助棋盘（明确声明为简化线性表示、非官方布局） | https://dados-em-jogo.github.io/magical-athlete/tabuleiro.html |
| S12 | Asmodee 西语商品页（组件计数） | https://www.asmodee.es/product/magical-athlete/ |
| S13 | 集石游戏页（出版语言含简体中文，2025） | https://www.gstonegames.com/game/info-47066.html |
| S14 | 集石「魔力总动员汉化」术语帖 | https://www.gstonegames.com/bbs/floor-4-570756-1.html |
| S15 | frogames 商品页（指出金/银面值只印在筹码上、规则书正文不列） | https://frogames.it/en/products/scheda-magico-atleta-magical-athlete |
| S16 | gamemarket 日版（Arclight，组件计数） | https://gamemarket.jp/game/189353 |
| S17 | Geeky Hobbies 英文规则（含 Two/Three Player Game 章节） | https://www.geekyhobbies.com/magical-athlete-rules/ |
| S18 | BoardGameVideo「All 36 Characters' Powers」视频（备查） | https://www.boardgamevideo.com/videos/magical-athlete-all-36-characters-powers-L43SMsERRAQ |
| S19 | JB Hi‑Fi 商品页（组件计数） | https://www.jbhifi.com.au/products/magical-athlete-board-game |
| S20 | iello FAQ 网页版 | https://iello.fr/athletes-de-compete-tatillon-repond-a-vos-questions/ |

> 可信度说明：S1 为社区对 RulesPal 2025 官方规则书的逐字转录并内联 CMYK 2026‑08 勘误，与 S8（越）/S9（泰）/S10（法）多源交叉一致；金/银面值以 S4（对照规则书核实）+ S5（BGG 专帖）为准。BGG 主站与 xmlapi 直接抓取返回 403/401，故一手筹码照片/专帖原帖未直抓，列为缺口。

## 运动员名录

- 共 **36 名**，与组件「36 Racer Cards / 36 Racers」一致 [S12][S19][S16]。
- 「能力原文」逐字取自 S1 英文规则书 Racer Info（括号内为官方能力名）。
- 「中文译名」采用 cunlema 社区译名 [S2]，**非官方中文**；官方简体中文版已出版 [S13] 但官方名录文本未取得（见缺口）。
- 「译文」均为 **AI 自译，待校验**（部分口径参照 S2 中文 FAQ）。
- 「CAN/强制」按原文有无 "I can / can" 判定：含 CAN＝可选；无 CAN＝强制。Dicemonger 为混合。
- 来源：主源 S1；越/泰全文交叉 S8/S9。

| 编号 | 英文名 | 中文译名(社区,非官方) | 能力原文(英文) | 译文(AI自译,待校验) | CAN/强制 | 来源 |
|---|---|---|---|---|---|---|
| 1 | Alchemist | 炼金术师 | When I roll a 1 or 2 for my main move, I can move 4 instead. (Transmute 'N' Scoot) | 主移动掷出 1 或 2 时，可改为移动 4 格。 | CAN | S1;S8/S9 |
| 2 | Baba Yaga | 芭芭雅嘎 | Trip any racer that stops on my space, or when I stop on theirs. (Leg It) | 任何停在我格上的选手、或我停到其格上的选手，被绊倒。 | 强制 | S1;S8/S9 |
| 3 | Banana | 香蕉 | I trip any racer that passes me. (The Slip) | 任何超越我的选手被绊倒。 | 强制 | S1;S8/S9 |
| 4 | Blimp | 飞艇 | When I start my turn before the second corner of the track, I get +3 to my main move. On or after that corner, I get -1. (Blow It) | 回合开始时若在赛道第 2 弯道之前，主移动 +3；在第 2 弯道处或之后，-1。 | 强制 | S1;S8/S9 |
| 5 | Centaur | 半人马 | When I pass a racer, they move -2. (Hoofwhack) | 我超越某选手时，该选手后退 2 格（不能退过起点格）。 | 强制 | S1;S8/S9 |
| 6 | Cheerleader | 啦啦队长 | Before my main move, I can make the racer(s) in last place move 2. If I do, I move 1. (Rah Rah) | 主移动前，可令末位选手移动 2 格；若如此做，我移动 1 格。 | CAN | S1;S8/S9 |
| 7 | Coach | 教练 | Everyone on my space gets +1 to their main move, including me. (Good Hustle) | 与我同格的所有选手（含我）主移动 +1。 | 强制 | S1;S8/S9 |
| 8 | Copycat | 复制猫 | I have the power of the racer currently in the lead. If there's a tie, I pick. (Copy That) | 持续拥有当前领跑选手的能力；领跑并列时由我选。 | 强制(持续) | S1;S8/S9 |
| 9 | Dicemonger | 骰子贩子 | Anyone can reroll their main move once per turn. When another racer does it, I move 1. (Dicey Deals) | 任何人每回合可重掷主移动 1 次；其他选手重掷时，我移动 1 格。 | 混合(重掷CAN/自身移1强制) | S1;S8/S9 |
| 10 | Duelist | 决斗者 | Whenever a racer shares my space, I can shout DUEL! We roll our dice and whoever rolls highest moves 2. I win ties. (Duel!) | 只要有选手与我同格，我可喊「决斗！」：双方掷骰，高者移动 2 格，平局我胜。 | CAN | S1;S8/S9 |
| 11 | Egg | 蛋 | Before my race, draw 3 new racers from the deck and pick one. I have its powers. (Scramble) | 赛前从牌堆抽 3 张新选手选 1，获得其能力（仍用蛋棋子，保留自身赛前能力）。 | 强制 | S1;S8/S9 |
| 12 | Flip Flop | 翻转蛙 | I can skip rolling for my main move and swap spaces with another racer instead. We flop flip simultaneously. (Flop Flip) | 可跳过主移动掷骰，改为与另一选手互换位置（同时发生，属 Warp 不算移动）。 | CAN | S1;S8/S9 |
| 13 | Genius | 天才 | I can predict what number I'll roll for my main move. If I'm right, I take another turn after this one. (Think Good) | 可预测主移动掷骰点数；猜准则本回合后再获得一个回合。 | CAN | S1;S8/S9 |
| 14 | Gunk | 粘液怪 | Other racers get -1 to their main move. (Goop 'Em) | 其他选手主移动 -1（减移动格数，不改骰面点数）。 | 强制 | S1;S8/S9 |
| 15 | Hare | 野兔 | I get +2 to my main move. When I start my turn alone in the lead, I skip my main move. (Hubris) | 主移动 +2；但若回合开始时独自领跑，则跳过该次主移动。 | 强制 | S1;S8/S9 |
| 16 | Heckler | 起哄者 | When a racer ends their turn within 1 space of where they started, I move 2. (Schadenfreude) | 某选手结束回合时距其回合开始位置不超过 1 格（含原地），我移动 2 格（含刚从绊倒恢复者）。 | 强制 | S1;S8/S9 |
| 17 | Huge Baby | 巨大婴儿 | No one can ever be on my space, besides the Start. Whenever that would happen, put the racer on the space behind me instead. (Really Huge) | 除起点格外，任何人不得停在我格上；即将发生时把该选手放到我后方一格（不算移动）。 | 强制 | S1;S8/S9 |
| 18 | Hypnotist | 催眠师 | Before my main move, I can warp a racer to my space. (Hssssst) | 主移动前，可将一名选手 Warp（瞬移）到我所在格。 | CAN | S1;S8/S9 |
| 19 | Inchworm | 蠕虫 | When another racer rolls a 1 for their main move, they skip that move and I move 1. (Wriggle) | 其他选手主移动掷出 1 时，其跳过该移动，我移动 1 格（若 Skipper 在场，我先移 1 再由 Skipper 行动）。 | 强制 | S1;S8/S9 |
| 20 | Lackey | 跟班 | When another racer rolls a 6 for their main move, I move 2 before they move. (Very Good Sire) | 其他选手主移动掷出 6 时，我在其移动前先移动 2 格。 | 强制 | S1;S8/S9 |
| 21 | Leaptoad | 跳蛙 | While moving, I skip spaces with other racers on them. (Jumpfrog) | 移动时跳过有其他选手停留的格子。 | 强制 | S1;S8/S9 |
| 22 | Legs | 长腿 | I can skip rolling for my main move and move 5 instead. (Jog) | 可跳过主移动掷骰，改为移动 5 格（仍算主移动，可被 Gunk -1 / Coach +1）。 | CAN | S1;S8/S9 |
| 23 | Lovable Loser | 可爱输家 | Before my main move, I get 1 point chip if I'm alone in last place. (D'Aww) | 主移动前，若我独自处于末位，获得 1 片积分片（铜 1 分）。 | 强制 | S1;S8/S9 |
| 24 | Magician | 魔术师 | I must use whatever my last roll is. I can reroll my main move up to two times. (Poof) | 主移动最多可重掷 2 次，但必须采用最后一次结果。 | CAN | S1;S8/S9 |
| 25 | Mastermind | 策士 | At the start of my first turn, I predict which racer will win the race. If I'm right, the race ends immediately and I finish 2nd. (Know-It-All) | 我首回合开始时预测谁将赢得本场；猜中则比赛立即结束、我得第 2 名（可预测自己，同时拿第 1 与第 2）。 | 强制 | S1;S8/S9 |
| 26 | M.O.U.T.H. | 大嘴 | When I stop on a space with exactly one other racer, they're eliminated from the race. (Chomp) | 我停到恰好只有 1 名其他选手的格上时，该选手被淘汰（若吞到无人第二冲线，该场无人得银花，可弃该片）。 | 强制 | S1;S8/S9 |
| 27 | Party Animal | 派对动物 | Before my main move, all racers move 1 space towards me. Each other racer on my space gives me +1 to my main move. (Animal Magnetism) | 主移动前，所有选手向我方向移动 1 格；我格上每有 1 名其他选手，我主移动 +1。 | 强制 | S1;S8/S9 |
| 28 | Rocket Scientist | 火箭科学家 | When I roll for my main move, I can move double that number. If I do, I trip after moving. (Kablooey) | 主移动掷骰后，可改为移动双倍点数；若如此做，移动后我被绊倒。 | CAN | S1;S8/S9 |
| 29 | Romantic | 浪漫者(浪漫游猎者) | When anyone stops on a space with exactly one other racer, I move 2. (Ah, Love!) | 任何选手停到恰好只有 1 名其他选手的格上时，我移动 2 格（两人同时移到同格则触发两次）。 | 强制 | S1;S8/S9 |
| 30 | Scoocher | 挤挤怪 | When another racer's power happens, I move 1. (Scooch Scooch) | 其他选手能力每发生一次，我移动 1 格（Gunk 每个 -1、Dicemonger 每次重掷、Leaptoad 每跳过 1 格、Magician 每次重掷各计 1 次）。 | 强制 | S1;S8/S9 |
| 31 | Sisyphus | 西西弗斯 | Before my race, I take 4 point chips. When I roll a 6 for my main move, instead of moving, I warp to the Start and lose 1 point chip. (Keep Rollin') | 赛前取 4 片积分片；主移动掷出 6 时不移动，改为 Warp 回起点并失去 1 片（传送后仍保留该次主移动）。 | 强制 | S1;S8/S9 |
| 32 | Skipper | 船长 | When anyone rolls a 1 for their main move, I go next in turn order. After I go, turn order continues to my left. (Salty Dog) | 任何人主移动掷出 1 时，我立即成为下一个行动者；我行动后顺位回到我左边（除非我又掷 1 再行动）。 | 强制 | S1;S8/S9 |
| 33 | Stickler | 拘泥者 | Other racers can only cross the finish line by moving the exact amount they need. If they overshoot, they don't move. (Actually...) | 其他选手必须恰好移动所需格数才能越线；若超过则不移动（含主移动与能力等一切移动）。 | 强制 | S1;S8/S9 |
| 34 | Suckerfish | 吸盘鱼 | When a racer on my space moves, I can also move to their new space. (Sucker!) | 与我同格的选手移动时，我可随之移到其新格（一旦开始跟随须跟完该移动；可用此能力越线）。 | CAN | S1;S8/S9 |
| 35 | Third Wheel | 电灯泡 | Before my main move, I can warp to any space with exactly 2 racers on it. (Roll Through) | 主移动前，可 Warp 到恰好有 2 名选手的格上（之后仍进行主移动）。 | CAN | S1;S8/S9 |
| 36 | Twin | 双子 | Before my race, I can pick a racer who won a previous race and race with their powers. (Double Dip) | 赛前可选一名此前赢过比赛的选手，以其能力参赛（仍用双子棋子，保留自身赛前能力）。 | CAN | S1;S8/S9 |

**CAN/强制统计**：CAN 可选 12 名（Alchemist, Cheerleader, Duelist, Flip Flop, Genius, Hypnotist, Legs, Magician, Rocket Scientist, Suckerfish, Third Wheel, Twin）；混合 1 名（Dicemonger）；强制 23 名。合计 36。

### 官方备注 / 勘误要点（逐字口径来自 S1，交叉 S8/S9）
- **Copycat**：持续拥有领跑者能力（不限自己回合）；与被复制者矛盾时（如 Huge Baby）以被复制者为准；不复制「赛前(before my race)」类能力。〔勘误 Q18〕
- **Huge Baby**：只禁止他人「停在」其格（起点除外），不限制他人超越到其前面；把人放到后方一格**不算移动**，视为「只是停在那格」。〔勘误 Q16〕
- **Romantic**：被 Huge Baby 推后一格也算「停在」，该格恰好 1 名其他选手即触发移 2；0 人或 ≥2 人不触发。〔勘误 Q17〕
- **M.O.U.T.H.**：吞到无人第二冲线 → 该场无人得第 2 名分，可弃该场银花片。〔勘误 Q4〕
- **Mastermind**：可预测自己；猜中后比赛立即结束、策士得第 2，若本人即第 1 则同时拿第 1 与第 2（官方明写最强 combo）。〔勘误 Q19〕
- **Sisyphus**：掷 6 不移动、Warp 回起点并失 1 片；角色说明另写「传送后仍获得主移动」。掷超过 4 个 6 仍继续扣分（假设有分可扣）。〔勘误 Q20〕
- **Egg vs Twin**：都用自己棋子、都保留自身赛前能力；Egg 从牌堆抽 3 选 1（不限是否赢过），Twin 只能选此前获胜过的选手。〔勘误 Q25〕
- **Duelist**：同格即可喊决斗，一回合（含他人回合）可多次；不能打断进行中动作（如掷骰与移动之间）；平局决斗者胜。〔勘误 Q15〕
- **Gunk × Legs**：Legs 移 5 算主移动，被 Gunk -1 后变 4；Gunk 减移动格数而非骰面（故 6 仍是 6，Lackey 照常触发）。〔勘误 Q14〕
- **Scoocher**：按实际效果次数计数（Gunk 每个 -1、Dicemonger 每次重掷、Leaptoad 每跳过 1 个有人格、Magician 每次重掷即使未采用）。〔勘误 Q21〕
- **Baba Yaga**：与 Duelist 同格可决斗但 Duelist 仍被绊倒；Hypnotist 可对其施法但仍被绊倒。（S1 角色备注）
- **Flip Flop**：互换是 Warp，不算移动、不掷骰；互换后不与对方同格。（S1 角色备注）
- **Cheerleader**：末位多人须全部 cheer；无论几人末位我只 +1；cheer 自己＝两次独立移动（先 2 后 1）。（S1 角色备注）
- **无「蜗牛 Snail」**：36 名中无此角色，相近为 Inchworm/Suckerfish/Leaptoad/Flip Flop。〔勘误 Q24〕

## 赛道

- 双面赛道板：**Mild Mile（温和）** 与 **Wild Wilds（狂野）**，整局各用两次，默认顺序 Mild → Wild → Mild → Wild（可赛前约定改赛程或只用一面）。[S1][S4][S8][S9]
- **Mild Mile = 纯空白赛道，无特殊格**。来源：cwowd「au recto les cases sont vides」[S10]；Ludingo「Mild Mile is a plain track」[S4]；dados 数字棋盘「Mild Mile, sem casas especiais」[S11]。
- **格数**：cwowd 称每面 **30 格**（«une piste de 30 cases»）[S10]；dados 数字工具用「Casa 0＝起点 · Casa 30＝终点」但**明确声明为简化线性表示、非官方布局**（"a pista real … é maior e serpenteia … não como layout oficial"）[S11]。故记「约 30 格/面」，精确格数与布局以官方赛道图为准。
- **Wild Wilds 特殊格三类**（效果逐字引官方 S1，交叉 S4/S8/S9/S11）：
  - **箭头 Arrows**：「When you stop on a space with an arrow, move the number of spaces shown in the arrow's direction. This counts as a separate move than how you got there, and never part of your main move, if it matters.」停上后按箭头方向再移指定格数；是一次**独立移动**，**永不算主移动**。方向可前可后（dados 分 Avance N / Recue N [S11]；cunlema FAQ 举例「前进 4」「后退 3」箭头 [S2]）。
  - **石头 Trip**：「When you stop on a space with a rock, you trip!」停上即绊倒。
  - **星 Star**：「When you stop on a space with a star, take a bronze 1 point chip.」停上取 1 片铜 1 分。
- **触发判定**：只看是否「停在」该格，与到达方式无关（主移动、箭头、被推后都一样触发格效）。〔S1 勘误 Q13〕
- **第 2 弯道**：Blimp 能力参照「赛道第 2 弯道」；dados 数字工具把第 12、15 格标为第 2 弯道参照，但属简化非官方 [S11]。官方确切格号【待填】。
- **精确格位（第几格是何种箭头/石头/星、各箭头数值与方向、第 2 弯道确切格号）= 【待填：需官方赛道图 / 规则书赛道插图】**。现有来源均未给出官方逐格布局，不编造。

## 筹码

- **金杯 Gold Trophy（第 1 名）共 4 片**；堆叠最大在底、最小在顶，每场取堆顶。堆顶→底（即第 1→4 场）面值：**3, 4, 4, 5**。[S4][S5]
- **银花 Silver Rosette（第 2 名）共 4 片**；同堆叠规则。堆顶→底（第 1→4 场）面值：**1, 2, 2, 3**。[S4][S5]
- **铜 Bronze**：**3 分片 9 张 + 1 分片 16 张**。[S12][S19][S16][S8]。3 分片用于兑换 3 个 1 分片找零（"A bronze 3-point chip replaces three 1-point chips, to make change"）[S4]。
- **面值来源说明**：规则书正文**不印**金/银具体面值，只印在筹码上（frogames 明确指出 [S15]；dados 同口径 [S11]）。数值经 Ludingo 逐条对照出版社规则书核实 [S4]，其引用 BGG 筹码面值专帖 [S5] 与 iello 法文规则书 PDF [S6]。**一手凭证（筹码照片 / BGG 专帖原帖）未直抓（BGG 403），列为缺口**；当前数值可信度高（多源一致）。
- **铜分发放口径**（官方正文明写）：① 星格停上 → 铜 1 分片 [S1]；② Lovable Loser 主移动前独自末位 → 1 片 [S1]；③ Sisyphus 赛前取 4 片、每掷 6 失 1 片 [S1]。**3 分铜片的发放方式正文未述**（cunlema 勘误 Q5 [S1]），按找零理解 [S4]，勿当独立奖励规则引用。
- 计分：每场仅前两名得分（第 1 金堆顶、第 2 银堆顶）；4 场后金+银+铜总分最高胜，平局并列共同庆祝、无加赛。[S1][S4]
- 越线规则：只需越线即可（即使移动超长）；但 Stickler 在场时其他选手须恰好格数越线。[S4][S1]

## 2人变体

**结论：「两人局每局派两个人」属官方规则，已证实。** 来源：S1 英文规则书「2 Player Variant」原文 + S8（越）/S9（泰）一致。

- **轮抽 Recruiting**：从牌堆翻 8 张明牌蛇形轮抽，顺序 **ABBAABBA**；再翻 8 张以**反序**（BAABBAAB）轮抽，直到双方各 8 名（双方共 16 名）。[S1][S4][S8][S9]
- **准备 Preparing**：每场双方**同时暗选 2 名不同选手**同时揭示，场上共 4 名；每人取 **2 颗骰子**（每名运动员 1 颗，便于记忆哪名已动）。[S1][S4][S9]
- **比赛 Racing**：每回合须**完整动完一名再动另一名**；「other racers」类能力**包含自己的第二名**。[S1][S8][S9]
  - **出手顺序的版本差异（重要）**：
    - S1 转录规则书原文：首回合选 1 名先动，其后每回合「按自定顺序」完整动完一名再动另一名（即每回合可自选顺序）。
    - **S4 指出 2026‑08 官方更新**：两名运动员的出手顺序**赛前固定、整场不变**（"set your two racers … in the order they'll take their turns: that order stays the same for the whole race. Official rule since August 2026. Rulebooks printed before that still let you choose the order every turn."）。
    - 引擎实现建议：采用 2026‑08 官方口径（顺序整场固定），并保留旧版「每回合自选」作为可配置项。两说并列注明。
- **先手**：第 1 场后，**上场得分较低者**先手；平局掷骰决定。[S1][S4][S8][S9]
- **3 人 Double Racer 变体**（附带）：翻 6 张明牌蛇形轮抽，重复 4 次（轮换先手），每人 8 名；每场各派 2 名（场上 6 名），每人 2 骰；回合内按自定顺序完整动完一名再动另一名；「other racers」含自己第二名。[S1][S4][S8][S9]

## 轮抽与流程细节

- **人数**：2–6 人（推荐 3–5）；约 30 分钟；6+ 岁。[S3][S4][S9]
- **轮抽翻牌数（玩家数×2）**：3 人 6 张 / 4 人 8 张 / 5 人 10 张 / 6 人 12 张。[S1][S3][S8][S9]
- **定先选**：全体掷骰，最高者先选。**平局裁决版本差异**：英版规则书「平局由次高者先选；全体平局则重掷」；法版规则书「平局者重掷」。[S1][S4]
- **蛇形**：顺时针各选 1 张；末位选完后**反序**（末位再选第 2 张，逆时针回到首位），每人 2 张。4 人例：A1 B2 C3 D4 → D5 C6 B7 A8。[S1][S8][S9]
- **第二轮**：重新翻牌，从**首轮起手玩家的左边**开始，再蛇形一次；结束每人共 4 名。未被选中的牌不用。[S1][S4][S8]
- **快速开局（法版建议）**：首局可每人随机发 4 名直接开赛，熟悉能力后再用轮抽。[S4]
- **每场流程**：首场前掷骰定先手（同轮抽）；每人从手中暗选 1 名同时揭示，棋子放起点格；每名运动员整局只上 1 场；轮流掷骰主移动，顺时针传回合。[S1][S8][S9]
- **结束**：第 1 名越线比赛继续；**第 2 名越线瞬间立即结束**，其余不再行动。第 1 取金堆顶、第 2 取银堆顶。[S1 勘误 Q3][S4]
- **赛后**：该场用过的牌与棋子移出游戏；翻面赛道；全体同时揭示新选手放起点；**上场最落后（或最先被淘汰）者**下场先手。[S1][S4][S8]
- **终局**：第 4 场结束游戏结束；金+银+铜总分最高胜；平局并列共同庆祝、无 tiebreaker。[S1][S4]
- **能力结算优先级**（同时触发）：① 赛道格效果 → ② 当前回合玩家 → ③ 其他玩家（顺时针）。[S1][S8][S9]
- **CAN/强制**：原文含 CAN＝可选；其余全部强制（即使对自己不利）。[S1][S4][S8]
- **无限循环**：按发生顺序执行一轮即停（例 Scoocher 撞 Huge Baby）；但 Scoocher×Suckerfish 这类多次互动**不算循环**，可持续触发。若循环导致无人能完赛，该场就此结束、无人得剩余分。[S1 勘误 Q23][S11]
- **争议裁决**：完全卡住时掷骰决定谁对（roll off）。[S1][S4][S7]

## 术语

逐条官方定义（英文口径 S1，中文口径 S2/S3/S14，交叉 S8/S9）：

- **主移动 Main move**：每回合必做的动作——掷骰并移动对应格数。许多能力专门绑定「主移动」。[S1]
- **移动 Move**：因主移动、能力或任何明确使用「move」一词的情况改变格子。**「移动 0 格」不算移动**，不触发以移动为条件的能力。[S1 勘误 Q11]
- **Warp 瞬移/传送**：把棋子直接放到新格，**不算「移动」**，不触发超越/同格等能力；但**到达后即算「停在」该格**，格效照常触发。[S1 勘误 Q10]
- **同格 Sharing a space**：两名选手**都停下**在同一格才算；移动/瞬移过程中暂时途经同格**不算**。[S1]
- **超过/超越 Passing**：一次移动**开始时**在某选手后方、**结束时**在其前方才算。**同格起步走到前面不算超越**（同格不分前后），香蕉不触发。[S1 勘误 Q6]
- **独自 Alone**：没有与其他选手共享格子。[S1]
- **末位 Last place**：当前离起点最近的选手（**可多人并列**）。[S1][S2]
- **领跑 Lead**：当前离终点最近的选手（**不含已越线者**；可并列）。[S1][S2]
- **前方/后方 Ahead/Behind**：停在更接近终点格＝前方，更接近起点格＝后方；**同格不分前后**。[S1]
- **格子 Space**：从起点格到终点线之间的所有位置；**起点格算一格**；终点线之后不算。[S1]
- **停在格上 Stopping on a space**：完成移动进入该格、或以其他方式（如 Flip Flop 的 Warp）到达并停留，即算「停在」。[S1]
- **绊倒 Trip**：跳过**下一次主移动**（连骰子都不掷），但能力仍可触发、其他方式移动仍可用。触发时**先完整走完当前移动**，再把棋子面朝下放倒；下个回合翻回正面表示恢复。**绊倒不会提前结束当前移动**。[S1 勘误 Q7/Q8]
- **重掷 Reroll**：重掷后前一次掷骰视为从未发生、不触发任何能力；重掷只指**最近一次**掷骰。[S1 勘误 Q22]
- **定时能力**：如「主移动前」类，每回合只触发一次。[S1]
- **能力失效**：选手获胜或离开比赛后能力失效（另有说明除外）。[S1]
- **同时到达**：「停在同一格」类能力即使选手同时到达也触发。[S1]
- **绊倒来源**：① 停在 Wild 石头格；② 超越香蕉(The Slip)；③ Rocket Scientist 选择翻倍移动后；④ Baba Yaga 的 Leg It。[S1 勘误 Q9]

## 缺口清单

| # | 缺口 | 需要什么来源 | 现状 |
|---|---|---|---|
| 1 | **Wild Wilds 精确格位图**（第几格是箭头/石头/星、各箭头数值与方向、第 2 弯道确切格号、精确总格数） | 官方赛道图 / 规则书赛道插图（CMYK 或 iello 法文规则书 PDF 内页 [S6]，或 BGG 文件区赛道照片） | cwowd 称约 30 格/面 [S10]；dados 为简化非官方 [S11]；**不编造格位** |
| 2 | **官方简体中文名录译名与能力译文** | 官方简体中文版规则书（已出版 [S13]，文本未取得） | 现用 cunlema 社区译名 [S2] + AI 自译，待官方校验 |
| 3 | **金/银面值一手凭证** | 筹码实物照片 / BGG 专帖原帖 [S5]（主站 403 未直抓） | 数值 3/4/4/5 与 1/2/2/3 经 Ludingo 对照规则书证实 [S4]，可信度高但缺一手 |
| 4 | **3 分铜片官方发放口径** | 官方规则书明文（正文未述，cunlema Q5 [S1]） | 按找零理解 [S4]，勿当独立奖励 |
| 5 | **Blimp「第 2 弯道」官方确切格号** | 同缺口 1（官方赛道图） | dados 标 12/15 格为简化参照 [S11]，非官方 |
| 6 | **2 人变体出手顺序最终口径** | CMYK 2026‑08 官方更新原文 [S7] | S4 称 2026‑08 起顺序整场固定；S1 转录为每回合自选；建议采新口径并保留旧版可配置 |

---
*搜集完成。名录 36 条齐全；赛道格位与官方中文两处明确待填；其余各项已证实并附来源。本文档为研究资料，数值/能力以官方规则书与勘误为最终依据。*
