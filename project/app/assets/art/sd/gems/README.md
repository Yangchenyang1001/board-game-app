# SD 宝石贴图（真 PNG 覆盖目录）

把 PNG 放进本目录即自动覆盖程序化占位矢量（`lib/ui/gem_sprite.dart` 的 `GemSprite`
通过 `Image.asset` 加载，缺图时 `errorBuilder` 回退 `_ProceduralGem`），无需改代码。

## 清单（文件名 = TokenColor.name）

| 文件 | 宝石 | 建议规格 |
| --- | --- | --- |
| `white.png` | 钻石 | 128×128 透明底 |
| `blue.png` | 蓝宝石 | 128×128 透明底 |
| `green.png` | 祖母绿 | 128×128 透明底 |
| `red.png` | 红宝石 | 128×128 透明底 |
| `black.png` | 玛瑙 | 128×128 透明底 |
| `gold.png` | 黄金 | 128×128 透明底 |
| `pearl.png` | 珍珠 | 128×128 透明底 |

风格建议：茶杯头 1930s 漫画风——粗墨线描边、硬投影、切面提亮/压暗，
与 `Cup.gemColor`（`lib/theme/cuphead_theme.dart`）色板一致。
