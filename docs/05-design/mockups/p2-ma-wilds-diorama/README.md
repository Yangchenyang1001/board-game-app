# P2-MA 狂野赛道 · 固定视角 2.5D 手绘地景预览（v3）

状态：**设计预览 + 游戏资产已接入**（2026-12-16）。设计稿本身只改本目录文件（`index.html` + 3 张 png + 本 README）；另按资产任务导出了 `project/app/assets/art/backgrounds/ma_board_wild.png` 与 `project/app/assets/art/ma/special_*.png`。Flutter MA 对局页已接入 `ma_board_wild.png`、特殊格贴图（加速垫/香蕉皮/星/泥沼）与真实 token；wild 赛道临时格位写入 `tracks.json`（placeholder=true，待官方图定稿）。

> **31 格口径（2026-12-16）**：已从原 32 站改为与 Flutter `_TrackBoard` 一致的 31 格——0..29 站点 + 30 终点；终点不再占单格（旧 31 号位置），而是 row3 col0-1 的宽终点门，中心 `(49,450)`。导出模式下路面按精确站点坐标生成，不做抖动。

## 文件

| 文件 | 说明 |
|---|---|
| `index.html` | 单文件预览页（HTML + 内联 SVG/JS，字体引用同目录 `fonts/`），375×812 手机框 |
| `preview-main.png` | 纯屏幕主预览，375×812 @2x → 750×1624 |
| `preview-hop-strip.png` | 一次跳格三帧（起跳 / 腾空 / 落地），1240×460 @2x → 2480×920 |
| `preview-dice-roll.png` | 2.5D 骰子 13 帧中的 4 帧（静止 / 翻滚 / 冲击 / 定格），1240×380 @2x → 2480×760 |

## 这版相对上一版改了什么

- **紧密蛇形赛道**：4 行 × 8 列、31 格（0..29 站点 + 30 终点占 row3 col0-1），左右满宽（26 → 348）占据上半屏；不再是一格一格的棋盘块，而是压在草地上的**连续土路**（墨边 + 土色路面 + 车辙亮线 + 站间脚印/尘土），站号用小号 Cooper 数字贴着路缘。
- **特殊站改场景物件**（按上一轮评审意见）：加速垫、香蕉皮（绊倒）、蛋糕美食（★奖励）、泥沼（后退）、木牌起点门、终点旗门；被香蕉皮绊倒的棋子头顶冒金星（甲示例站在 7 号香蕉皮上）。
- **示例棋子改蓝色尖帽角色**（按用户给的参考图里的蓝帽巫师），立牌站在香蕉皮上并冒金星；其余 3 枚棋子仍在场（乙@5 黄帽、丙@12 褐帽、丁@15 兜帽）。
- **底部互动区补齐**：场上动态（事件卡 + 内容）、等待条、轮到谁 + 你的回合 + 记录、两张能力卡（催眠师 / 第三条腿）、右侧 2.5D 骰子与“点我掷骰”、提示条、计分板（金/银/铜芯片）、棋盘图例；面板顶边撕纸，高度 304。
- **2.5D 骰子按已做好的动效落地**：`index.html` 内 `DIE_SHAPE/DIE_FACES/DIE_FRAMES` 与 `project/app/lib/ui/die_button.dart` 一致，13 帧 × 75ms，点击骰子播放；`#dice` 视图展示 4 帧分解。

## 棋盘数据（当前预览）

4 行蛇形，31 格（0 起点 → 29 站点 → 30 终点）：

- 列 x：`COL_X = [26, 72, 118, 164, 210, 256.6, 302.6, 348]`
- 行 y：`ROW_Y = [162, 258, 354, 450]`（行距 96，列距 46）
- 行 0 / 2 从左到右，行 1 / 3 从右到左；站 `i` 的坐标：`row = floor(i/8), k = i%8, col = row%2==0 ? k : 7-k`，`x = COL_X[col]`、`y = ROW_Y[row]`；预览中普通站带 ±1.3 / ±1.8 的小抖动，特殊站抖动缩至 0.35 倍。**导出模式使用无抖动精确坐标**。
- 终点 30：占 row3 col0-1（宽两格），中心 `(49,450)`，用宽终点旗门表示；不再有旧的 31 号单格站。

| 站 | 类型 | 站 | 类型 |
|---|---|---|---|
| 0 | 起点木门 | 16 | 普通 |
| 3 | 加速垫 `→+2` | 18 | 蛋糕美食（★奖励） |
| 7 | 香蕉皮（绊倒 + 冒金星） | 22 | 香蕉皮（绊倒） |
| 11 | 蛋糕美食（★奖励） | 26 | 加速垫 `←+3` |
| 14 | 泥沼 `←-1` | 30 | 终点旗门（宽两格） |

（特殊站数值沿用现有 wild 规则的临时格，规则配置定稿后需同步 `SPECIAL` 表。）

示例棋子：甲@7（蓝帽巫师，绊倒冒金星）、乙@5、丙@12、丁@15；立牌底 = `tile.y - 5*s`；`tokenScale(y) = 0.92 + 0.14*(y-162)/288`，越靠下越大。

## 截图里的页面结构（375×812）

- 顶栏 36（标题「第 2 场 · 狂野荒野」+ 4 个进度点）→ 丝带事件（玩家甲 掷出 3 点 · 前进到 7 格）
- 地景 + 土路棋盘：土路约 y=146..475；两侧与上下留白区填土丘/池塘/枯树/枯草/花/石头/兽骨/乌鸦/蘑菇/路标；棋盘下缘 482..500 为图例条
- 底部 HUD（top 508，高 304，撕纸顶边）：场上动态 + 等待条 / 2.5D 骰子（70px + 提示）/ 回合行 / 能力卡 ×2 / 计分板（玩家甲 7/30 金1银0铜0；玩家乙 5/30 金0银1铜2）；底部预留约 24 安全区

## 与 Flutter 的对应关系（资产已导出，Dart 接入未执行）

- 地景与土路：已导出纯场景底图 `project/app/assets/art/backgrounds/ma_board_wild.png`（750×1624，无站点数字/圆点、无特殊格物件、无棋子/UI，仅保留起终点门与路面脚印）；特殊物件已单独切为透明 PNG，按站表坐标叠加。
- 站表：把 `COL_X / ROW_Y / SPECIAL / tokenScale` 移入 Dart 常量（375×812 逻辑坐标），替换 `ma_pages.dart` 的 `_TrackBoard` 网格与 `_Token` 放置；数字用 Cooper 字体栈。
- 棋子：复用 `CharacterAvatar`/`ArtSlot` 占位贴图 + 现有硬投影；甲乙丙丁角色贴图从 `project/app/assets/art/athletes/token_*.png` 取，甲用蓝帽巫师素材。
- 跳格：按 `hopFx` 三段（压扁 1.06/0.84 → 抛物线 + 旋转 -12° + 阴影落到目标格 → 落地 1.07/0.82 回弹），逐格执行；起跳/落点环与尘土可简化或省略。
- 骰子：直接复用 `die_button.dart` 的 `DieButton`（13 帧 × 75ms），把预览里的 70px 版样式对齐；`_MaDiceRoll` 可在结果帧接 `DiceFace` 定格。
- 互动区：`场上动态` 用现有本地事件流（`_MaRaceState`）文本；等待条/能力卡/计分板/图例分别对应 `_WaitingCard`、`_MaPendingPrompt`/`_RaceActions`、`_Scoreboard`、`_TrackView` 图例；「记录」仅视觉占位，落码时可接日志弹层或删掉。

## 游戏资产导出（2026-12-16）

本稿保留原预览（默认打开），并新增两个导出模式：

| URL | 视口 / 导出 | 内容 |
|---|---|---|
| `index.html` | 375×812 | 原交互预览：顶栏、事件 ribbon、图例、HUD、棋子、骰子、站点数字、特殊物件、跳格动画全部保留 |
| `index.html?export=board` | 440×920 视口，2× → 裁 750×1624 | 纯场景底图：隐藏顶栏/ribbon/图例/HUD/棋子/骰子/站点数字/圆点/特殊格物件；保留地面、土路、池塘/枯树/花/石/兽骨/乌鸦等装饰、起点木门、终点旗门（门牌文字保留）与路面脚印。路面用 `tilesExact` 无抖动坐标，`COL_X/ROW_Y` 与 Flutter `_TrackBoard` 逐格对齐，终点在 `(49,450)` 宽两格。 |
| `index.html?export=special&type=speed\|trip\|star\|mud` | 440×920 视口，2× 透明 → 裁 160×160 | 单个特殊格图标，透明背景：speed=加速垫（双向箭头）、trip=香蕉皮、star=蛋糕/星星、mud=泥沼；无文字标签。由 `renderSpecialExport()` 调原 SVG 函数（`speedPad`/`bananaPeel`/`cakeFood`/`mudPit`），`getBBox` 居中，统一 160×160。 |

### 导出命令（Windows / Edge headless + PIL）

```powershell
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$dir  = 'C:\Users\43779\Desktop\board-game-app\docs\05-design\mockups\p2-ma-wilds-diorama'
$url  = 'file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/mockups/p2-ma-wilds-diorama/index.html'
$tmp  = "$env:TEMP\edge-ma-wilds-export"
New-Item -ItemType Directory -Force -Path $tmp | Out-Null

# 1) 底图（2×，稍后用 PIL 裁掉手机框）
& $edge --headless --disable-gpu --hide-scrollbars --no-first-run `
  --user-data-dir="$tmp\edge-board" --force-device-scale-factor=2 `
  --window-size=440,920 --virtual-time-budget=6000 `
  --screenshot="$tmp\wild-board-raw.png" "$url?export=board"

# 2) 特殊格（2×，透明背景；裁 160×160）
foreach ($t in 'speed','trip','star','mud') {
  & $edge --headless --disable-gpu --hide-scrollbars --no-first-run `
    --user-data-dir="$tmp\edge-$t" --force-device-scale-factor=2 `
    --window-size=440,920 --default-background-color=00000000 `
    --virtual-time-budget=4000 `
    --screenshot="$tmp\special-$t-raw.png" "$url?export=special&type=$t"
}
```

裁剪与校验（DSH 自带 Python + Pillow）：

```python
import os
from PIL import Image
tmp = os.path.join(os.environ['TEMP'], 'edge-ma-wilds-export')
root = r'C:\Users\43779\Desktop\board-game-app'
out = os.path.join(root, 'project', 'app', 'assets', 'art')
# 底图：屏幕在 880×1840 中的 (109,108)-(859,1732)
Image.open(os.path.join(tmp, 'wild-board-raw.png')).crop((109, 108, 859, 1732)).convert('RGB').save(os.path.join(out, 'backgrounds', 'ma_board_wild.png'))
# 特殊格：左上角 (0,0)，2× 内容区 160×160
for t in ('speed', 'trip', 'star', 'mud'):
    im = Image.open(os.path.join(tmp, f'special-{t}-raw.png')).convert('RGBA')
    im.crop((0, 0, 160, 160)).save(os.path.join(out, 'ma', f'special_{t}.png'))
    print(t, im.size, im.getchannel('A').getextrema())
```

### 新资产与规则类型映射

| 站表 `SPECIAL` 键 / 设计稿 | `rules_core` `SquareType` | 导出文件 | 说明 |
|---|---|---|---|
| `arrow`（加速垫） | `arrow` | `project/app/assets/art/ma/special_speed.png` | 160×160 RGBA；图面为双向箭头（原 `speedPad` 设计） |
| `trip`（香蕉皮） | `trip` | `project/app/assets/art/ma/special_trip.png` | 160×160 RGBA |
| `star`（蛋糕/星星） | `star` | `project/app/assets/art/ma/special_star.png` | 160×160 RGBA |
| `mud`（泥沼） | `mud` | `project/app/assets/art/ma/special_mud.png` | 160×160 RGBA；`SquareType.mud`（param 为负数移动值，如 `-1`）已接入规则层，wild 赛道按设计稿临时格位配置 |
| — | `normal` / `finish` | — | 无特殊贴图；终点用终点门与底图表现 |

- 底图：`project/app/assets/art/backgrounds/ma_board_wild.png`，750×1624 RGB，全不透明。
- 特殊格：`project/app/assets/art/ma/special_*.png`，均 160×160 RGBA，透明背景、内容居中不裁切。
- 游戏内摆法：底图按 375×812 逻辑铺满；特殊图标按站表 `(COL_X[col], ROW_Y[row])` 居中叠加（建议约 44–48 逻辑 px）；站点数字/圆点与棋子由 Flutter 侧绘制，不烘焙进底图。
- `project/app/pubspec.yaml` 的 assets 已补 `- assets/art/ma/` 一行（`assets/art/backgrounds/` 原已覆盖）。

## 边界

- 只覆盖 375×812 基准；未做 1.3 字号缩放/小屏自适应（沿用现有 Flutter 代码的缩放边界）。
- 跳格三帧只演示 28→27 一步；不是完整移动过程。
- 特殊格数值是预览假设，未写入 `tracks.json`；本轮没有改任何规则/引擎/Flutter 代码。
- `mud` 已扩展为 rules_core 的 `SquareType.mud`（param 为负数移动值），`special_mud.png` 已由棋盘组件按站表叠加；格位沿用设计稿临时位置，官方图定稿后同步 `tracks.json`。
- 导出底图保留了起点/终点门上的文字和路面脚印；站点数字、圆点、特殊格物件、棋子、骰子与全部 HUD 均未烘焙。
- 2026-12-16 起 `preview-main.png` 已按 31 格重生成（终点宽两格）；`wheel` 与一朵花分别移到 `(92,404)` / `(182,396)` 避让终点门。
- 棋子与贴图为内联 SVG 占位，落地时替换为素材库角色立绘。
- 骰子点击交互仅在预览页内演示，不代表线上状态机。

## 重新截图（Windows / Edge）

```powershell
$edge='C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$dir='C:\Users\43779\Desktop\board-game-app\docs\05-design\mockups\p2-ma-wilds-diorama'
$url='file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/mockups/p2-ma-wilds-diorama/index.html'
& $edge --headless --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="$env:TEMP\edge-wilds-m" --force-device-scale-factor=2 --window-size=440,920 --virtual-time-budget=6000 --screenshot="$dir\_raw-main.png" $url
& $edge --headless --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="$env:TEMP\edge-wilds-h" --force-device-scale-factor=2 --window-size=1240,460 --virtual-time-budget=6000 --screenshot="$dir\preview-hop-strip.png" "$url#hop"
& $edge --headless --disable-gpu --hide-scrollbars --no-first-run --user-data-dir="$env:TEMP\edge-wilds-d" --force-device-scale-factor=2 --window-size=1240,380 --virtual-time-budget=6000 --screenshot="$dir\preview-dice-roll.png" "$url#dice"
```

主预览需裁出纯屏幕（Edge headless 截图会把 375 宽手机框右移，实测屏幕在 880×1840 中的 `(109,108)-(859,1732)`）；`preview-main.png` 已按 31 格重生成。在该目录下运行：

```python
from PIL import Image
im = Image.open('_raw-main.png')
im.crop((109, 108, 859, 1732)).save('preview-main.png')
```

浏览器直接打开 `index.html` 可交互查看（`#hop` 跳格三帧、`#dice` 骰子分解，主视图点击骰子会播放 13 帧动效）。
