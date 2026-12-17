# P2 狂野荒野 · 荒野营地改版预览

> 状态：已落地到 `project/`（新背景 `ma_board_wild.png`、圆角路牌/归属吊牌、终点木牌、36 条中文文案）。`index.html?view=map` 是主预览，`?view=arrows` 是对比图，`?view=bg` 输出纯背景。Mild（温和地图）及其喷泉保持原样。

## 预览

![狂野荒野地图预览](preview-map.png)

![箭头语言对比：圆角小吊牌 / 圆角路牌](preview-arrows.png)

## 设计结论

1. **Wild 面下半幅补成荒野营地**
   - 在赛道最后一排与底部 HUD 之间的留白（逻辑 y≈500–690）放入：峡谷岩拱、营火、烟、探险帐篷、补给马车、仙人掌、岩石、木牌、远处台地与剪影。
   - 中心焦点是岩拱与营火。拱门内透出火光与烟，营火落在地图几何中心附近。
   - 画面最下方再被 6 人计分板与操作条收住，形成「远山 → 赛道 → 营地 → 操作区」四段。
2. **赛道不动**
   - 仍为 8 列 × 4 排的 31 站蛇形路径（第 0–29 格 + 终点），站距、站点编号和起终点门的位置不变。
   - 只增加站点之间的地表密度（骨头、蘑菇、灌木、岩石、花），不盖住数字。
   - 示例特殊格沿用现有数据位置：3 为前进 +2、7 为香蕉、11/18 为星、14 为泥潭、22 为香蕉、26 为前进 +3。主预览里 26 画成后退牌只是为了同时展示两种牌型；实现按 `SquareDef.param` 正负决定前进/后退，当前数据 26 的 param 为正，所以游戏内显示前进牌，两种牌型见箭头对比图。
3. **箭头从「尖三角」换成圆角指示牌**
   - **玩家归属**：棋子头顶改为圆角小吊牌，座位色填充、粗墨线、奶油内线、硬投影、钝圆尾巴。六个座位颜色与 App 的 `ma_seat_colors.dart` 完全一致。
   - **赛道特殊箭头**：改为立在格子旁的圆角木牌路牌，青绿底表示前进、赤陶底表示后退；粗圆角箭头 + 黄色数字胶囊。
   - 两类牌子共用「粗墨线 + 奶油内描边 + 硬投影 + 钝圆角」的造型语言，和木牌、帐篷、马车统一。
4. **双人/多人布局**
   - 预览底栏直接展示 6 人计分板（3 列 × 2 行）与操作条，确认 6 人时文字和筹码不挤。
   - 地图与棋子示例用 4 个座位（蓝/红/绿/橙）；箭头对比图展示全部 6 色。

## 视觉规范

| 用途 | 色值 |
|---|---|
| 墨线 | `#17110C` |
| 奶油 | `#FFF4DE` |
| 纸色 | `#F7E8CC` |
| 沙地 / 高光 / 暗部 | `#E5B071` / `#F1C98E` / `#C58444` |
| 峡谷 / 亮 / 暗 | `#B95834` / `#DD7B4A` / `#82351F` |
| 仙人掌 / 暗 | `#3D8C68` / `#296049` |
| 前进路牌青绿 | `#1D8A8A` |
| 黄 / 橙 | `#FFD21E` / `#FF6B2C` |
| 六座位色（0→5） | `#1F44D9` `#FF2D2D` `#2E8B57` `#7A3EB1` `#E07B1A` `#D81B7A` |

- 黄色只留给「当前行动」环和操作按钮，不作为座位色。
- 吊牌：高 22、宽约 29（随名字略伸缩），圆角 5，尾尖在底部中点；内部不用文字，不写玩家名。
- 路牌：青绿/赤陶底，圆角 6，主体约 48×38；竖杆 + 地面硬投影；箭头为粗圆角形，数字放右侧胶囊里。
- 底栏：6 人时 3 列 × 2 行，座位点 r=3.6，筹码 r=3.4；两人时仍可退回旧的大字号布局。

## 文件

- `index.html`：自包含预览页（仅引用 `fonts/` 与 App 内棋手 PNG），`?view=arrows` 切换箭头对比图，`?view=bg` 只渲染纯背景（用于导出 `ma_board_wild.png`）
- `preview-map.png`：750×1624 主预览
- `preview-arrows.png`：1240×800 箭头语言对比图
- `fonts/`：从旧 mockup 复制的 STHUPO / COOPBL / NotoSansSC

## 重新导出

```powershell
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$dir  = 'C:\Users\43779\Desktop\board-game-app\docs\05-design\mockups\p2-ma-wilds-camp'
$base = 'file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/mockups/p2-ma-wilds-camp/index.html'

& $edge --headless --disable-gpu --hide-scrollbars --no-first-run `
  --user-data-dir="$env:TEMP\edge-wilds-camp-map" `
  --force-device-scale-factor=2 --window-size=440,920 --virtual-time-budget=8000 `
  --screenshot="$dir\_raw-map.png" $base

& $edge --headless --disable-gpu --hide-scrollbars --no-first-run `
  --user-data-dir="$env:TEMP\edge-wilds-camp-arrows" `
  --force-device-scale-factor=2 --window-size=620,400 --virtual-time-budget=8000 `
  --screenshot="$dir\_raw-arrows.png" "$base`?view=arrows"

python -c "from PIL import Image; d=r'$dir'; Image.open(d+r'\_raw-map.png').crop((109,108,859,1732)).save(d+r'\preview-map.png'); Image.open(d+r'\_raw-arrows.png').save(d+r'\preview-arrows.png')"
```

- 地图使用 440×920 窗口（Edge 最小布局宽度 484，手机在 484 中居中，因此画布为 880×1840，裁剪框 `(109,108,859,1732)`）。
- 箭头对比图 620×400 逻辑尺寸，2× 后为 1240×800，无需裁剪。
- 背景导出用 `?view=bg`，同样 440×920 窗口、2×、裁剪 `(109,108,859,1732)` 后覆盖 `project/app/assets/art/backgrounds/ma_board_wild.png`。背景里不画站点数字、特殊道具、棋子、终点木牌和 HUD；Flutter 只叠可交互元素。

## 落地记录（已完成）

- 背景：`project/app/assets/art/backgrounds/ma_board_wild.png` 已换成营地下半幅；起点门、终点柱/格子/终点圆盘烘在背景，终点木牌由 Flutter 叠放。
- 归属箭头：`project/app/lib/ui/ma_race_board.dart` 的 `MaOwnerArrowPainter` 已改为圆角吊牌，命中框与当前位置黄环保留。
- 特殊箭头：`ma_race_board.dart` 按 `SquareDef.param` 正负绘制青绿前进牌/赤陶后退牌；`special_speed.png` 只在兼容分支保留，trip/star/mud 仍是原贴图。
- 终点木牌：`_finishBanner` 改为 60×19 的小木牌，位置与背景终点柱/格子对齐。
- 坐标、站点数、`tracks.json`、规则引擎不受本次视觉调整影响。
