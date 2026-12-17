# 美术重设计需求清单（占位资产盘点）v0.1

> 本文只做**盘点 + 提需求**，不改美术代码（按用户「不用你处理」）。
> 当前 App 里所有角色头像、按钮、卡牌、图标均为**程序生成的临时占位**，不是正式美术。
> 下表逐项列出「当前占位状态 → 问题 → 需要美术产出什么 → 规格/风格 → 优先级」，供美术对位重做。
> 风格基准：**茶杯头 / 1930s rubber-hose 卡通**（粗墨线、饼切眼、橡胶管四肢、半调网点阴影、做旧纸张底、复古限色、弹跳动效）。仅参考风格，**不可复制官方资产**（版权）。
> **更新（2026-12）：界面视觉基准改为 [ui-style-spec.md](ui-style-spec.md)（编辑海报风，v5 首页）；动效与贴图仍沿用本文的茶杯头口径。**

---

## 0. 先回答两个结构问题

### 0.1 「为什么不共用一个棋盘？桌游不就是一张棋盘吗？」
对。当前实现**不是一张共用棋盘**：
- 胡闹运动会（MA）：把每个运动员画成**各自独立的一条横向轨道**（`_BoardLane` 一行一条），各跑各的，本质是「多条进度条」拼起来，不是大家围着一张板。
- 璀璨宝石对决（SD）：市场金字塔、筹码盘、我/对手面板是**上下堆叠的独立区块**，也不是一张桌面。

桌游应是**单一棋盘画布**：所有棋子/卡牌/筹码摆在同一张板上，玩家共用。这是结构级重设计（R-01/R-02），不是换皮。

### 0.2 「字能看清楚吗？字体丑、是微软雅黑」
- 当前**没有 bundle 任何字体**（`pubspec.yaml` 无 `fonts:` 段，`cuphead_theme.dart:91` 写 `fontFamily:'Roboto'` 但未打包）→ 中文回退到系统**微软雅黑/Noto**，Latin 回退 Roboto，毫无设计感。
- 多处**深底深字**（计分板深棕、我/对手面板深绿/深navy + 淡字）→ 看不清（R-50）。

---

## 1. 主需求表

| 编号 | 类别 | 对象 | 当前占位状态 | 问题 | 需要的设计产出 | 规格/风格建议 | 优先级 | 涉及代码 |
|---|---|---|---|---|---|---|---|---|
| R-01 | 棋盘结构 | MA 共用赛道板 | 每运动员一条独立横轨（`_BoardLane`） | 非共用棋盘，像进度条 | **一张共用赛道板**：蜿蜒/环形路径，所有棋子同板移动；箭头/绊倒/星/弯道/终点格印在板上 | 需官方赛道图定路径形状（TBD-3）；板做旧纸底+墨线路径+格仔编号 | P0 | ma_pages.dart `_TrackView/_BoardLane` |
| R-02 | 棋盘结构 | SD 共用桌面 | 市场/筹码/面板上下堆叠区块 | 非一张桌面 | **一张桌面布局**：金字塔牌阵+筹码盘+双方玩家垫整合（参考官方 Splendor Duel 板图） | 单画布桌面，牌阵金字塔居中，筹码袋/盘侧置 | P0 | sd_pages.dart |
| R-03 | 棋盘结构 | 玩家垫/计分板 | 深色 InkPanel+淡字 | 不可读 | 浅色可读玩家垫，奖牌/筹码/王冠图标化 | 浅底深字，图标替代纯文字 | P0 | ma_pages/sd_pages 计分板、`_PlayerPanel` |
| R-10 | 字体 | 标题/数字 display | 系统 Roboto 回退 | 无复古感 | **1930s 复古卡通显示体**（Latin/数字），可商用授权 | bundle `assets/fonts/`+pubspec；用于标题/骰点/分数 | P0 | cuphead_theme.dart `CupText.display/title` |
| R-11 | 字体 | 中文正文/标题 | 系统微软雅黑回退 | 丑、无设计 | **圆润卡通黑体/手写体**（如站酷快乐体/庞门正道标题体/思源黑体 Heavy），可商用授权 | bundle 中文字体；标题用卡通体、正文用清晰黑体 | P0 | cuphead_theme.dart `fontFamily` |
| R-12 | 字体 | 字号/对比规范 | tiny=11、部分 9px | 太小、深底深字 | 字号/对比规范：body≥14、tiny≥12；浅底深字或深底浅字 | 建立 type scale + 对比检查 | P0 | cuphead_theme.dart `CupText.*` |
| R-20 | 角色 | 36 运动员插画 | 程序矢量小怪物（`CharLook`+`_CharPainter`） | 占位、区分度靠颜色 | **36 张茶杯头风角色插画**（见 §2 清单），表情/姿态体现能力 | 透明 PNG 512×512，粗墨线+半调；另出 64×64 棋子小图 | P1 | character_avatar.dart |
| R-21 | 角色 | 棋子/token | 头像圆标 | 占位 | 棋盘棋子立体小图（与插画同角色） | 64×64，带底座阴影 | P1 | character_avatar/ma_pages |
| R-30 | 卡牌 | SD 卡框+宝石插画 | 程序化占位贴图（`SdCardArt` 占位卡面 + `GemSprite` 费用/折扣宝石，E-07）+数字 chips | 占位、无正式卡面 | **3 级卡框**（L1/L2/L3 装饰递增）+5 色宝石+珍珠+万能+纯声望插画 | 卡面 300×420；费用/折扣/声望/王冠/能力区排版；真图放 `assets/art/sd/cards/<id>.png` 自动覆盖 | P1 | sd_pages.dart `_CardTile`、gem_sprite.dart |
| R-31 | 卡牌 | SD 能力图标 | Material Icons | 风格不统一 | 5 个手绘能力图标：再动/百搭/拿筹码/拿特权/偷筹码 | 单色墨线小图标 48×48 | P1 | sd_pages.dart `_abilityIcon` |
| R-32 | 卡牌 | 4 皇室卡插画 | 文字按钮 | 占位 | 4 张皇室卡面插画 | 同卡框规格 | P2 | sd_pages `_PendingPanel royal_pick` |
| R-33 | 图标 | 筹码/特权卷/王冠/声望/奖牌 | 筹码已改 `GemSprite` 程序化占位贴图（E-07）；特权卷/王冠/声望/奖牌仍 emoji ♛/圆点/Material | 风格杂 | 手绘筹码(6 色+黄金)、特权卷、王冠、声望星、金银铜奖牌 | 统一墨线+半调；筹码真图放 `assets/art/sd/gems/<color>.png` 自动覆盖 | P1 | widgets.dart `TokenChip`、gem_sprite.dart、计分板 |
| R-40 | 按钮 | CartoonButton | 扁圆角+硬阴影 | 占位 | **橡胶管风按钮**：墨线+半调+按压形变+复古字 | 主/次/小 三态；按下 squash&stretch | P1 | widgets.dart `CartoonButton` |
| R-41 | 组件 | StatusPill/SectionTitle/InkPanel | 扁色块 | 占位 | 统一手绘风组件（墨线牌匾/缎带标题/做旧面板） | 与按钮同语言 | P2 | widgets.dart |
| R-42 | 图标 | 功能图标 | Material Icons+emoji 🏁⭐🪨➜🎲 | 风格杂 | 手绘功能图标集（规则/设置/退出/掷骰/终点/特殊格…） | 统一 48×48 墨线 | P2 | 各页 AppBar/图例 |
| R-43 | 背景 | 各屏背景 | 纯色+半调网点 | 单调 | 每屏插画背景：首页世界地图风、大厅、对局桌面 | 做旧纸+场景插画，低对比不抢内容 | P2 | theme/home/lobby |
| R-50 | 可读性 | 计分板/我/对手面板 | 深棕/深绿底+淡字 | **看不清** | 改浅底深字（或深底浅字），保证 WCAG AA 对比 | 面板底色提亮、文字用 ink | P0 | ma_pages 计分板、sd_pages `_PlayerPanel` |
| R-51 | 可读性 | 赛道刻度/名字 | 浅底淡字 | 偏淡 | 刻度/名字加深、加粗 | tiny≥12 + inkSoft→ink | P1 | ma_pages `_BoardLane` |
| R-60 | 动效 | 移动/掷骰/翻牌/胜利 | 无/简 | 无茶杯头弹跳感 | 棋子跳格、掷骰旋转、翻牌、胜利 fanfare 动效 | squash&stretch、橡皮管弹性 | P2 | 各对局页 |
| R-61 | 音效 | 全局音效 | SystemSound/Haptic 占位 | 无真实音效 | 复古卡通音效包（掷骰/拿筹码/购卡/胜利/按钮） | 可商用授权；保留静音开关 | P2 | sfx.dart |

---

## 2. 角色插画清单（36，R-20）

> 当前均为 `character_avatar.dart` 程序矢量占位。需 36 张正式插画 + 36 张棋子小图。
> 建议姿态/道具呼应能力（仅提示，美术可自由发挥）。

| # | id | 中文 | 英文 | 能力特征（供造型参考） |
|---|---|---|---|---|
| 1 | alchemist | 炼金术师 | Alchemist | 掷1/2改移4；烧瓶/炼金 |
| 2 | baba_yaga | 芭芭雅嘎 | Baba Yaga | 绊倒同格者；巫婆/研钵 |
| 3 | banana | 香蕉 | Banana | 绊倒超越者；香蕉皮 |
| 4 | blimp | 飞艇 | Blimp | 弯道前+3后-1；飞艇 |
| 5 | centaur | 半人马 | Centaur | 超越者-2；半人马 |
| 6 | cheerleader | 啦啦队长 | Cheerleader | 末位+2自己+1；啦啦球 |
| 7 | coach | 教练 | Coach | 同格+1；哨子/战术板 |
| 8 | copycat | 复制猫 | Copycat | 复制领跑者；猫/镜子 |
| 9 | dicemonger | 骰子贩子 | Dicemonger | 他人可重掷自己+1；骰子摊 |
| 10 | duelist | 决斗者 | Duelist | 同格决斗高者+2；击剑/手套 |
| 11 | egg | 蛋 | Egg | 赛前抽3选1能力；蛋 |
| 12 | flip_flop | 翻转蛙 | Flip Flop | 互换位置；蛙/拖鞋 |
| 13 | genius | 天才 | Genius | 预测骰点猜中再动；大脑/灯泡 |
| 14 | gunk | 粘液怪 | Gunk | 他人-1；粘液 |
| 15 | hare | 野兔 | Hare | +2但独自领跑跳过；兔 |
| 16 | heckler | 起哄者 | Heckler | 他人原地我+2；起哄/喇叭 |
| 17 | huge_baby | 巨大婴儿 | Huge Baby | 他人不得同格；巨型婴儿 |
| 18 | hypnotist | 催眠师 | Hypnotist | 拉人到己格；怀表/螺旋眼 |
| 19 | inchworm | 蠕虫 | Inchworm | 他人掷1跳过我+1；蠕虫 |
| 20 | lackey | 跟班 | Lackey | 他人掷6我先+2；跟班 |
| 21 | leaptoad | 跳蛙 | Leaptoad | 跳过有人格；跳蛙 |
| 22 | legs | 长腿 | Legs | 可移5；长腿 |
| 23 | lovable_loser | 可爱输家 | Lovable Loser | 独自末位+1铜片；可怜可爱 |
| 24 | magician | 魔术师 | Magician | 重掷≤2取最后；魔术帽 |
| 25 | mastermind | 策士 | Mastermind | 预测冠军猜中得第2；军师/棋盘 |
| 26 | mouth | 大嘴 | M.O.U.T.H. | 吞同格单人；大嘴 |
| 27 | party_animal | 派对动物 | Party Animal | 拉人向己+同格加成；派对 |
| 28 | rocket_scientist | 火箭科学家 | Rocket Scientist | 双倍移动后绊倒；火箭 |
| 29 | romantic | 浪漫者 | Romantic | 单人同格我+2；爱心 |
| 30 | scoocher | 挤挤怪 | Scoocher | 他人能力每次我+1；挤 |
| 31 | sisyphus | 西西弗斯 | Sisyphus | 赛前4片掷6回起点-1；推石 |
| 32 | skipper | 船长 | Skipper | 他人掷1我插队；船长帽 |
| 33 | stickler | 拘泥者 | Stickler | 他人须恰好越线；尺子/教条 |
| 34 | suckerfish | 吸盘鱼 | Suckerfish | 跟随同格者移动；吸盘鱼 |
| 35 | third_wheel | 电灯泡 | Third Wheel | 瞬移到恰2人格；灯泡 |
| 36 | twin | 双子 | Twin | 选曾获胜者能力；双子 |

---

## 3. SD 卡牌美术数量（R-30/31/32）

- 珠宝卡 **67**：L1=30、L2=24、L3=13。
- 按 bonus 色：red / green / white / black / blue 五色 + 万能(joker) + 纯声望(无 bonus)。
- 皇室卡 **4**。
- 能力图标 **5**：extra_turn / joker / gain_token / gain_privilege / steal_token。
- 筹码 **6** 色（5 宝石+珍珠）+ 黄金；特权卷、王冠、声望星、金银铜奖牌。
- 卡面需排版区：费用 chips、折扣 bonus、声望、王冠、能力图标（当前 `_CardTile` 仅色块+数字）。

---

## 4. 占位符替换约定（给美术）

- 所有占位资产在重做前统一加 **「占位 PLACEHOLDER」角标 + 资产编号**（R-xx / 角色 id / 卡 id），便于对位替换。
- **统一目录（v1.3）**：美术贴图唯一根目录为 `project/app/assets/art/`，按类别分目录存储（`athletes/`、`sd/cards/`、`sd/gems/`、`icons/`、`backgrounds/`、`ui/`），每目录含 README 清单、根目录 `assets/art/README.md` 为总表，目录均在 `pubspec.yaml` 登记。**禁止**把美术贴图散落在 `docs/`、`mockups/` 或代码目录。界面贴图位一律用 `ArtSlot(assetId)`（`lib/ui/poster_ui.dart`）留占位，详见 `ui-style-spec.md` §6.1/§6.2。
- 路径：`project/app/assets/art/athletes/<id>.png`、`project/app/assets/art/athletes/token_<id>.png`、`project/app/assets/art/sd/gems/<color>.png`、`project/app/assets/art/sd/cards/<cardId>.png`、`project/app/assets/art/backgrounds/<name>.png`、`project/app/assets/art/icons/<name>.png`、`project/app/assets/art/ui/<name>.png`、字体 `project/app/assets/fonts/`。
  - `gems/<color>.png` 的 color 键 = `white/blue/green/red/black/gold/pearl`（对应 `Cup.gemColor`）。
  - `cards/<cardId>.png` 的 cardId = `assets/rules/sd/cards.json` 的卡 id（67 张珠宝卡 + 4 张皇室卡 `Carte_1..Carte_4`，共用目录，不再使用 `royal_<id>.png`）。
- 完整数量与分类口径见 [ui-redesign-inventory.md](ui-redesign-inventory.md)：贴图合计 **203 张**（另有字体 3 族、可选 9-slice 组件底图 9 张）。
- 替换时按编号一一对应，不改逻辑代码（逻辑与美术分离：数据在 `assets/rules/`，美术在 `assets/art/`）。
- **E-07 已落地占位贴图层**：`gem_sprite.dart` 的 `GemSprite`/`SdCardArt` 先尝试读上述 PNG（`Image.asset` + `errorBuilder`），读不到则回退**程序化矢量占位贴图**（切面宝石/占位卡面，带「占位」角标）。美术只需把真 PNG 丢进对应目录即自动覆盖，无需改代码。

## 5. 优先级汇总

- **P0（可玩/可读底线）**：R-10/R-11/R-12 字体、R-50 对比、R-01/R-02/R-03 共用棋盘与玩家垫。
- **P1（核心美术）**：R-20/R-21 角色、R-30/R-31/R-33 卡牌与图标、R-40 按钮、R-51。
- **P2（润色）**：R-32/R-41/R-42/R-43/R-60/R-61。
- 计数与动效面清单见 [ui-redesign-inventory.md](ui-redesign-inventory.md)：**203 张贴图、18 个动效处理面（12 主界面 + 6 浮层/反馈，其中 7 个核心对局/结算页）**。

> 注：本清单未改动任何美术代码。若需要把现有占位换成带「占位」角标的灰模以便美术对位，另行确认后再做。

## 6. 已知占位布局缺陷（重设计时一并消除，暂不做美术微 polish）

> 用户反馈（m05183）：「留个占位符，后面重新 UI 设计吧，现在改了也丑的很。而且一直往下翻会拉长样式傻逼的很。」
> 决定：**保留现有占位、停止增量美术微调**，整体重设计时统一解决；下列缺陷登记在案，不在占位阶段反复修补。

- **D-01 竖向空撑**：SD/MA 信息面板（`_PlayerPanel`、日志 `InkPanel`）为上下堆叠的自适应区块，内容稀疏时留下大片空白、越往下翻越显得被「拉长」。根因是「堆叠自适应面板」这一占位结构本身，而非单点样式。**消除方式 = R-01/R-02 单一固定棋盘画布**：固定版面、信息收进玩家垫/侧栏，不再用一堆自动高度面板纵向堆叠。
- **D-02 空日志占位盒**：日志为空时仍渲染一个空圆角盒，观感像坏掉的空白块。重设计时日志改为固定高度的侧栏/抽屉，空态给一句占位文案。
- **D-03 占位标记缺失**：当前占位资产未加「占位 PLACEHOLDER」角标（§4 约定），美术对位替换时不易识别。待用户确认后统一加角标+编号。**E-07 部分解决**：`GemSprite`/`SdCardArt` 程序化占位已带「占位」角标；角色头像/按钮/功能图标仍无角标。

## 7. E-07 占位贴图层（SD 宝石/卡牌，已落地代码）

> 用户反馈（m05356）：「宝石对决棋盘里的宝石都是字，换成占位符贴图，后面需要换成各色宝石；卡牌也只有字，后面各个卡片换成占位符贴图。」
> 决定：引入**占位贴图层**——现在用程序化矢量贴图（非文字），将来直接放真 PNG 覆盖；代码工作委派子代理，lead 只规划+文案。

- 新增 `project/app/lib/ui/gem_sprite.dart`：
  - `GemSprite{color,size,badge}`：先 `Image.asset('assets/art/sd/gems/<color>.png')`，失败回退程序化切面宝石矢量（粗墨线+高光/暗切面；white 钻石切工、pearl 圆珠、gold 币/锭）；`badge` 加「占位」角标；`Semantics` 带中文宝石名。
  - `SdCardArt{cardId,level,bonusColor,width,height}`：先 `Image.asset('assets/art/sd/cards/<cardId>.png')`，失败回退占位卡面（奶油底+居中大 GemSprite+level 标记+「占位」角标+墨边框）。
- 替换点：`_TokenBoard` 宝石格文字→`GemSprite`；`TokenChip` 纯色圆→`GemSprite`+count 徽章；`_CardTile` 中部空白→`SdCardArt`、费用/折扣色块→`GemSprite`+数字；`_showCard` 加卡面预览。
- 资产覆盖：pubspec 声明 `assets/art/sd/gems/`、`assets/art/sd/cards/`（各含 README 占位清单）；美术丢真 PNG 即覆盖，**不改代码**。
- 边界：仅 UI 渲染；规则/网络/协议/payload/MA 不动；功能性数字（count/声望/王冠/费用值）保留为文字徽章。
- 状态：代码委派子代理编写，**未跑测试/模拟器**；待验证项见 review-impl.md「待验证项（E-07）」。

