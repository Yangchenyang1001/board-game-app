# MA 温和赛道 · 城市街景棋盘设计稿

对应需求：狂野赛道已有设计稿，这里补一版**温和赛道**棋盘设计；要**城市的感觉**，赛道用**沥青/大理石**质感，不做狂野面那种土路；**只设计棋盘**，不含顶栏、丝带、图例、HUD、骰子、棋子等 UI。

## 文件

| 文件 | 说明 |
|---|---|
| `index.html` | 375×812 棋盘设计稿，单文件内联 SVG/CSS/JS，浏览器直接打开 |
| `preview-board.png` | 2× 渲染预览，750×1624 |
| `README.md` | 本说明 |
| `fonts/` | NotoSC、STHupo、Cooper 三个字体（从 `p2-ma-wilds-diorama/fonts` 复制，本目录自包含） |

## 棋盘内容

- **画布**：375×812 逻辑尺寸，2× 导出 750×1624。
- **站盘**：0–29 共 30 个普通圆形站盘，奶油底 + 墨线圈 + 金色内圈 + Cooper 数字；30 号终点用棋盘格终点线 + 终点牌楼表示，占最后一行最左两格。
- **蛇形路线**（与现有 Flutter `_TrackBoard` 及狂野赛道稿对位）：
  - 行 0：0→7 向右；行 1：8→15 向左；行 2：16→23 向右；行 3：24→29 向左；终点 30 在最左两格。
  - 站点坐标沿用狂野稿：`COL_X=[26,72,118,164,210,256.6,302.6,348]`，`ROW_Y=[162,258,354,450]`，终点中心 `(49,450)`。
- **规则口径**：`project/app/assets/rules/magical_athlete/tracks.json` 中 face=mild 的两条赛道均为 `length:30`、除 finish 外全部 `normal`（`placeholder:true`，特殊格待补），因此本稿**不添加**香蕉皮、加速垫、蛋糕、泥沼等狂野面特殊物件，只保留起点门、编号站盘和终点门。
- **赛道**：蓝灰沥青（#4a5059 / #5a616c 高光）+ 墨线描边 + 纸白色路缘石带 + 白色中心虚线；配斑马线、井盖、路缘接缝。
- **地面**：人行道与起终点广场用暖色大理石砖（#eae1cf / #ede4d2 + 砖缝纹样），保持平面海报感，不抢站盘。
- **城市街景**（2.5D 贴纸式，粗墨线 + 硬投影 + 纸张颗粒）：
  - 顶部：奶油色天空、云、太阳、远景楼群；沿街建筑咖啡/书店/面包房，中央钟楼“温和英里”，起点牌楼“起点”。
  - 行间：杂货、洗衣、报亭、甜品、旅店、图书馆、邮局、旅馆、咖啡，配路灯、行道树、消防栓。
  - 终点区：终点牌楼“终点 / FINISH”。
  - 底部小广场：喷泉（星星顶饰）、大理石纹地砖、行道树、长椅、花坛、遮阳伞咖啡座、路灯、街牌“MILD MILE / 温和英里”、鸽子、栏杆。
- **色盘**：奶油 `#f4ead6`、纸黄 `#e8d8b4`、明黄 `#e8b93f`、锈红 `#b3502f`、蓝 `#4a6da8`、青 `#3f7d7a`、草绿 `#3f6a3e`、墨 `#17130f`。

## 预览图生成

需要 Microsoft Edge（Windows 自带）。无头窗口最小布局宽度约 484 CSS px，375 宽页面会被水平居中，所以渲染窗口取 440×920（截图为 880×1840），再裁 `(109,0)-(859,1624)` 得到 750×1624：

```powershell
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$dir  = 'C:\Users\43779\Desktop\board-game-app\docs\05-design\mockups\p2-ma-mild-city'
$raw  = "$env:TEMP\mild-city-raw.png"
$url  = 'file:///' + ($dir -replace '\\','/') + '/index.html'
& $edge --headless --disable-gpu --hide-scrollbars --no-first-run `
  --user-data-dir="$env:TEMP\edge-mild-city" `
  --force-device-scale-factor=2 --window-size=440,920 `
  --virtual-time-budget=5000 --screenshot="$raw" $url
# 用任意图像工具裁切 (109,0,859,1624) 覆盖 preview-board.png
```

## 游戏资产导出（2026-12-16）

本稿新增 `?export=board` 导出模式：渲染时跳过 `markersSVG()`，不画站点圆点与数字；道路、斑马线、井盖、建筑、喷泉、植被、起点牌楼、终点牌楼/格纹终点线、路面虚线全部保留。默认打开仍为原预览。因 `tracks.json` 里温和两条赛道当前全为 `normal/finish`，本稿不包含特殊格物件。

```powershell
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$dir  = 'C:\Users\43779\Desktop\board-game-app\docs\05-design\mockups\p2-ma-mild-city'
$url  = 'file:///' + ($dir -replace '\\','/') + '/index.html?export=board'
$raw  = "$env:TEMP\mild-board-raw.png"
& $edge --headless --disable-gpu --hide-scrollbars --no-first-run `
  --user-data-dir="$env:TEMP\edge-mild-board" `
  --force-device-scale-factor=2 --window-size=440,920 `
  --virtual-time-budget=5000 --screenshot="$raw" $url
```

裁切并写入游戏背景（DSH 自带 Python + Pillow）：

```python
import os
from PIL import Image
raw = os.path.join(os.environ['TEMP'], 'mild-board-raw.png')
out = r'C:\Users\43779\Desktop\board-game-app\project\app\assets\art\backgrounds\ma_board_mild.png'
Image.open(raw).crop((109, 0, 859, 1624)).convert('RGB').save(out)
```

- 输出：`project/app/assets/art/backgrounds/ma_board_mild.png`，750×1624 RGB，全不透明，1,808,255 字节。
- 站点坐标与 Flutter 对齐：`COL_X=[26,72,118,164,210,256.6,302.6,348]`、`ROW_Y=[162,258,354,450]`；0..29 为站点，30 终点中心 `(49,450)` 占最后一行第 0、1 列。

### 新资产映射

特殊格贴图统一由狂野稿导出，位于 `project/app/assets/art/ma/`（两个 mockup 共用；生成命令见 [`../p2-ma-wilds-diorama/README.md`](../p2-ma-wilds-diorama/README.md) 的「游戏资产导出」节）：

| `rules_core` `SquareType` | 设计稿类型 | 导出文件 | 说明 |
|---|---|---|---|
| `arrow` | 加速垫/箭头（`arrow`） | `special_speed.png` | 160×160 RGBA |
| `trip` | 香蕉皮（`trip`） | `special_trip.png` | 160×160 RGBA |
| `star` | 蛋糕/星星（`star`） | `special_star.png` | 160×160 RGBA |
| 无 | 泥沼（设计稿 `mud`） | `special_mud.png` | `SquareType` 仅有 `normal / arrow / trip / star / finish`，`mud` 待规则层扩展 |
| `normal` / `finish` | 普通/终点 | — | 无特殊贴图 |

- `project/app/pubspec.yaml` 已在 assets 列表补 `- assets/art/ma/`（`assets/art/backgrounds/` 原已覆盖）。
- 温和底图不含特殊格物件；`special_*.png` 供后续赛道接入特殊格时叠加使用。

## 变更范围

- 2026-12-16 资产导出：仅改本目录 `index.html`（加 `?export=board`）与 `README.md`，新增 `project/app/assets/art/backgrounds/ma_board_mild.png`，在 `project/app/pubspec.yaml` 补 `- assets/art/ma/` 一行。
- 特殊格贴图 `project/app/assets/art/ma/special_*.png` 由狂野稿导出，供两套棋盘共用。
- 未改 Flutter Dart、`tracks.json`、规则 schema、`p1-home-v7/`；狂野稿仅按 31 格要求调整并在其 README 记录。
