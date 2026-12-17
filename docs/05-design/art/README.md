# 美术交付索引（203 张）

本轮美术全部为项目内脚本生成的原创 PNG，视觉约束见 [STYLE.md](<STYLE.md>)。
按规范采用“界面编辑海报风 + 角色/道具橡皮管手绘风”，没有直接复制视频或官方卡面。

## 数量与落盘位置

| 类别 | 数量 | 规格 | 资产路径 |
|---|---:|---|---|
| MA 运动员头像 | 36 | 512×512 RGBA | `project/app/assets/art/athletes/<id>.png` |
| MA 运动员棋子 | 36 | 64×64 RGBA | `project/app/assets/art/athletes/token_<id>.png` |
| SD 宝石 | 7 | 128×128 RGBA | `project/app/assets/art/sd/gems/<color>.png` |
| SD 珠宝卡/皇室卡 | 71 | 300×420 RGBA | `project/app/assets/art/sd/cards/<card_id>.png` |
| 通用墨线图标 | 30 | 48×48 RGBA | `project/app/assets/art/icons/<name>.png` |
| 筹码与状态 | 7 | 48×48 RGBA | `project/app/assets/art/icons/{chip_*,status_*}.png` |
| SD 能力图标 | 5 | 48×48 RGBA | `project/app/assets/art/icons/sd_*.png` |
| 玩家头像/身份徽章 | 5 | 256/96 RGBA | `project/app/assets/art/ui/*.png` |
| 页面背景 | 6 | 750×1624 RGB | `project/app/assets/art/backgrounds/*.png` |
| **合计** | **203** | | `project/app/assets/art/` |

## 设计源文件与总览

- 规范：`docs/05-design/art/STYLE.md`
- 生成脚本（可重跑）：
  - `docs/05-design/art/generate_ma.py`
  - `docs/05-design/art/generate_sd.py`
  - `docs/05-design/art/generate_ui.py`
- 总览图（深色底、含尺寸对照）：
  - `docs/05-design/art/contact-ma.png`
  - `docs/05-design/art/contact-sd-gems.png`
  - `docs/05-design/art/contact-sd-cards.png`
  - `docs/05-design/art/contact-sd-cards-bases.png`
  - `docs/05-design/art/contact-sd-icons.png`
  - `docs/05-design/art/contact-ui-icons.png`
  - `docs/05-design/art/contact-ui-badges.png`
  - `docs/05-design/art/contact-ui-backgrounds.png`
  - `docs/05-design/art/contact-ui.png`

使用项目内的 Python 运行脚本：

```powershell
& 'C:\Users\43779\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe' docs\05-design\art\generate_ma.py
& 'C:\Users\43779\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe' docs\05-design\art\generate_sd.py
& 'C:\Users\43779\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe' docs\05-design\art\generate_ui.py
```

## 代码接入点

- 贴图加载/占位回退：`project/app/lib/ui/poster_ui.dart`（`ArtSlot`）、`project/app/lib/ui/poster_icons.dart`（30 个通用图标映射与回退）
- 运动员头像/棋子：`project/app/lib/ui/character_avatar.dart`（`CharacterAvatar`、`AthleteToken`）
- SD 宝石与卡牌：`project/app/lib/ui/gem_sprite.dart`（`GemSprite`、`SdCardArt`）
- SD 卡面信息层：`project/app/lib/ui/sd_pages.dart`（卡面图 + 折扣/声望/王冠/成本浮层；皇室卡、能力图标、状态条均已接入）
- MA 棋盘/棋子/背景：`project/app/lib/ui/ma_pages.dart`
- 页面背景：`project/app/lib/ui/game_shell.dart`（`GameScaffold.backgroundAsset`）及各页面传参
- 通用图标替换：`project/app/lib/ui/{home_page,join_page,lobby_page,rules_page,settings_page,widgets,athlete_icons}.dart`
- 对比度修正：`project/app/lib/theme/poster_theme.dart` 的 `PosterDecoration.panel` 对半透明面板底色做纸张底合成，避免透出硬投影后变成深底深字

字体不在 203 张内；当前 `STHupo`（标题）、`CooperBlack`（数字/英文）与 `NotoSansSC`（正文）已打包，字体说明见 `docs/05-design/ui-style-spec.md` §6 与 `project/app/assets/fonts/NOTICE.md`。

## 验收

- 双机启动脚本：`启动双机联调.bat`（内部 `.sdk/run-two.ps1`，模拟器 `emulator-5554`/`emulator-5556`）
- 已用该脚本构建安装并在两台模拟器完成 SD/MA 联调，产物为最新代码与全部 203 张资源。
- 运行截图：
  - `docs/screenshots/final-sd.png`（SD 对局）
  - `docs/screenshots/final-ma.png`（MA 竞速，含骰子移动与事件日志）
- `flutter test` 通过；`flutter analyze` 仅有 31 条 `prefer_const` info，无 error/warning。

## 待人工复核（不阻塞本轮）

1. MA 轮抽页模拟器点击头像区域偶发未打开详情，点击运动员名字可正常打开；需真机复核是否为点击坐标/模拟器输入问题。
2. SD 小卡（市场/保留区）在窄屏上的成本与声望数字字号偏小，建议后续做一轮小屏可读性调优。
3. 背景按文档契约交付 750×1624（非 1200×1800），代码使用 `BoxFit.cover`。
