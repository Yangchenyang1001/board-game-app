# 美术补全统一风格说明（2026-12）

> 目标：把 `docs/05-design/ui-redesign-inventory.md` 的 203 张贴图一次补齐，并在 Flutter 中全部通过 `ArtSlot` 接入。
> 所有规则数据以 `project/app/assets/rules/` 为准；所有产物落到 `project/app/assets/art/`。
> 生成脚本与对比图存 `docs/05-design/art/`，禁止把脚本产物写到项目外。

## 总体风格

- **传播与构图**：1930s rubber-hose 橡皮管动画 + 新狂野主义（New Wildism）拼贴海报。
  - 橡皮管：粗黑墨线、外扩的圆润肢体、白手套、馅饼眼、夸张的嘴和动作、软弯曲的四肢。
  - 新狂野：高饱和有限色盘、大块不规则剪纸、硬投影、半调网点、纸张颗粒、错位拼贴、粗犷手工感。
  - 不要照抄任何官方角色/卡面/UI；角色以运动员 id 和技能语意为原创原型重新设计。
- **墨线**：主轮廓粗、内部线细，线宽随缩放变化；墨线颜色 `#141414` 而非纯黑。边缘允许轻微抖动/双线/断线，避免机械矢量感。
- **上色**：大色块 + 1-2 层同色系暗部/亮部，避免写实渐变；可叠少量纸张颗粒和半调网点。
- **可读性**：小尺寸（10–20px）下轮廓与主色仍要一眼可辨；正式图不含「占位」字样，也不放不规则细字。
- **透明**：头像/图标/宝石/棋子输出透明 PNG；背景铺满画布。

## 共用色盘

| 名称 | HEX |
|---|---|
| ink 墨 | `#141414` |
| inkSoft 软墨 | `#2B2620` |
| cream 奶油 | `#FBF7EC` |
| paper 纸 | `#F7F2E6` |
| orange 橙 | `#FF5A1A` |
| accent 深橙 | `#CC3E0A` |
| yellow 黄 | `#FFD21E` |
| yellowDeep 深黄 | `#F2BE08` |
| red 红 | `#E6392E` |
| blue 蓝 | `#1F44D9` |
| blueDeep 深蓝 | `#1736B8` |
| green 绿 | `#2F7D5B` |
| teal 青 | `#1D8A8A` |
| skin 暖肤 | `#F2B58B` / `#C97A4A` / `#8C4B2E` |
| brown 木棕 | `#6B4A2F` |
| burgundy 酒红 | `#7A2E2E` |
| grey 灰 | `#9A9A9A` |

## 输出目录与规格

- `project/app/assets/art/athletes/<id>.png`：36 张，512×512 透明 PNG，运动员头像（以 `athletes.json` 的 36 个 id 命名）。
- `project/app/assets/art/athletes/token_<id>.png`：36 张，64×64 透明 PNG，棋子（圆底座/投影 + 小头像，缩小后仍可辨）。
- `project/app/assets/art/sd/gems/<color>.png`：7 张，128×128 透明 PNG，`white/blue/green/red/black/gold/pearl`；参考手绘宝石质感（粗墨线、切面、纸张颗粒、略歪斜）。
- `project/app/assets/art/sd/cards/Carte_1.png` … `Carte_71.png`：71 张，300×420 PNG；`Carte_5..Carte_71` 为 67 张珠宝卡（按 `cards.json`），`Carte_1..Carte_4` 为 4 张皇室卡。
  - 珠宝卡要求：类似官方桌游的珠宝展示感，画面为“穿戴宝石/首饰盒/戒指/项链/胸针”等；同色折扣可用同一套底图，但必须覆盖每个 id 文件；卡面要留出顶栏与底栏的干净区域（程序会叠数字徽章/费用），不得画出重复的费用数字。
  - 皇室卡先做简单可用的原创设计即可（金/酒红/王冠/权杖），不阻塞验收。
- `project/app/assets/art/icons/sd_<ability>.png`：5 张，48×48 透明 PNG，墨线单色；`extra_turn/joker/gain_token/gain_privilege/steal_token`。
- `project/app/assets/art/icons/chip_gold.png`、`chip_silver.png`、`chip_bronze3.png`、`chip_bronze1.png`：48×48，奖牌/筹码贴图（金/银/铜 3 分/铜 1 分；可画数字或点数，但小尺寸要清晰）。
- `project/app/assets/art/icons/status_scroll.png`、`status_crown.png`、`status_prestige.png`：48×48，特权卷/王冠/声望。
- `project/app/assets/art/icons/<name>.png`：30 张，48×48 墨线透明图标。名称固定：
  `back close home rules settings leave create join ready start search network dice confirm cancel wait reconnect volume info legend expand sort copy refresh again lobby help menu done block`。
- `project/app/assets/art/ui/avatar_player.png`：256×256，玩家通用头像位（原创海报吉祥物式玩家，不要画成官方 IP）。
- `project/app/assets/art/ui/role_host.png`、`role_ready.png`、`role_guest.png`、`role_offline.png`：96×96 透明徽章。
- `project/app/assets/art/backgrounds/home.png`、`lobby.png`、`rules.png`、`ma_board.png`、`sd_board.png`、`result.png`：750×1624 PNG。
  - 背景会被叠加在橙底上（默认透明度约 0.45–0.6），必须低对比、主体退到边缘/留白，中间区域给正文面板；避免密集深色导致标题/正文不可读。

## 验收自检

1. 文件数量与命名逐项核对，无占位字样。
2. 透明图留 6–10% 安全边距；小尺寸（32/48px）看轮廓仍清楚。
3. 用 Python Pillow 生成一张 contact sheet（`docs/05-design/art/contact-*.png`）并肉眼检查。
4. 脚本可重跑；随机种子固定。
5. 不修改 `project/app/lib/` 和既有文档（由主代理接入）。
