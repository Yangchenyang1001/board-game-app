# MA 狂野地图接入与测试：荒野狂野（2026-12-17）

## 0. 范围与环境

- 目标：把 `docs/05-design/mockups/p5-ma-wilds-desert` 的荒野方案接入 Flutter 游戏（MA 狂野赛道面），并测试。
- 设备：Android 模拟器 `emulator-5554`（房主，玩家813）、`emulator-5556`（客机，玩家44），1080×2400。
- 构建：`com.cuphead.boardgame.boardgame_app` v0.2.0（2026-12-17 19:46 由 `.sdk\update-app.ps1` 重建并 `adb install -r` 到两台模拟器）。
- 范围外：重跑完整 4 场比赛、iPad/横屏、iOS。

## 1. 实现内容

- 设计稿新增 `?export=gamebg` 导出模式：复用 `track_base.js` 的赛道几何，输出**无 HUD、无站号/特殊格/终点牌/棋子**的底图；`export-game-assets.ps1` 导出：
  - `project/app/assets/art/backgrounds/ma_board_wild.png`（750×1624）
  - `project/app/assets/art/ma/special_trip.png`（捕兽夹）、`special_star.png`（宝箱）、`special_mud.png`（流沙），均为 160×160 透明 PNG。
- `project/app/lib/ui/ma_race_board.dart`：wild 沿用既有背景加载入口 `assets/art/backgrounds/ma_board_wild.png`；新增 wild 专用终点木牌几何（`_finishBanner(..., wild: true)`，44×20 逻辑尺寸、随站点 scale 缩放、倾斜 1.2°、贴在石门上方），mild 保持原几何。原先的箭头木牌逻辑不变。
- `project/app/lib/ui/ma_pages.dart`（`_MaSelectState.build`）：派员页赛道面改为读取静态赛道定义 `store.assets?.ma.tracks[raceIdx].face`（视图快照兜底），修复第 2/4 场派员时本场 `MaRace` 尚未创建而误显示“温和赛道面”的问题。
- 测试：
  - 新增 `project/app/test/ma_board_assets_test.dart`：校验 wild 背景为 750×1624 PNG，三类特殊格贴图为 160×160 透明 PNG。
  - 更新 `project/app/test/ma_race_board_test.dart`：wild 终点木牌改用 `getSize`/`getCenter` 校验（旋转后 `getRect` 不是视觉矩形），新增 mild 回归断言。
  - 新增 `project/app/test/ma_multi_player_ui_test.dart` 回归用例：第 2 场派员且快照中本场对局为空时显示“狂野赛道面”。

## 2. 自动测试结果

- `flutter analyze lib`：**0 error**，24 条既有 info（exit 1 仅因 info）。
- `flutter test`：**69/69 通过**（2026-12-17 19:45，job bash-62c01370375d4fbb）。
- `flutter test test/ma_race_board_test.dart test/ma_board_assets_test.dart`：18/18 通过（终点几何修正后）。
- `flutter test test/ma_multi_player_ui_test.dart`：5/5 通过（含新增“第 2 场显示狂野”回归）。

## 3. 实机验证

### 3.1 构建/安装与恢复

- `.sdk\update-app.ps1`：APK 构建 30.3s，成功安装到 5554/5556（19:46:47 / 19:46:55）。
- 重新打开 App，两台首页均出现「上局未结束 · 胡闹运动会 / 第 2 场 · 进行中 · 玩家813 · 玩家44」+「继续上局」；两台先后点继续上局后自动恢复到第 2 场竞速，主机显示「轮到你 / 点我掷骰」，客机显示「等待 玩家813 行动…」。

### 3.2 狂野棋盘

- 第 2 场（wild）竞速界面正常显示新的荒野背景：赛道位置、30 个站点、4 行蛇形与第 1 场一致；遗址/石像/棕榈/狮虎/捕兽夹/宝箱/流沙布置在赛道周围；HUD、记分板、棋子与回合状态正常。
- 主机掷骰一次：状态栏显示「香蕉 前进到 2 格」/「玩家813 掷出 2 点」，客机同步显示同一播报并保持「等待 玩家813 行动…」；无异常、无红屏。
- 截图：
  - `docs/screenshots/ma-wild-integration-2026-12-17/wild-race2-host-start.png`（主机，wild 开局）
  - `docs/screenshots/ma-wild-integration-2026-12-17/wild-race2-guest-start.png`（客机，wild 开局）
  - `docs/screenshots/ma-wild-integration-2026-12-17/wild-race2-after-roll.png`（主机，掷骰移动后）

### 3.3 前景二次修改：人物巨像 → 沙海金字塔要塞（2026-12-17 20:20）

- 反馈：原前景中央大法老人物巨像观感差、下方留白多；改为无人物面孔的「沙海金字塔要塞」，底部以多层沙丘、棕榈、矮灌木与遗迹铺满。
- 设计稿：`docs/05-design/mockups/p5-ma-wilds-desert/desert_scene.js` 新增 `dsFortress()`（后方金字塔、带翼日轮浮雕、垛口城墙、青绿旗帜双塔、金边青绿双门、4 级台阶），替换 `dsForeground()` 的原巨像调用并删除未再使用的 `dsPharaohAnime`；重渲染 `preview-main.png` / `preview-board.png`、重导 `ma_board_wild.png`（750×1624）。
- 自动测试：`flutter test` 69/69 通过（20:20，job bash-35cfe8d11a5f4542）；`flutter analyze lib` 0 error、24 条既有 info。
- 构建/安装：`.sdk\update-app.ps1` 20:21:35 构建成功并安装到 5554/5556（20:21:51 完成，job bash-1c7a7bbb9e784566）。
- 实机确认（20:22–20:23）：两台首页出现“上局未结束 · 胡闹运动会 / 第 2 场 · 进行中”+“继续上局”，先后点击后恢复到 wild 第 2 场；主机“轮到你”、客机“等待 玩家813 行动”，棋盘下半部显示新金字塔要塞前景，无红屏/异常。截图：
  - `docs/screenshots/ma-wild-integration-2026-12-17/wild-race2-fortress-host.png`
  - `docs/screenshots/ma-wild-integration-2026-12-17/wild-race2-fortress-guest.png`

### 3.4 实机中发现并修复的问题

- **第 2 场派员页赛道面错误显示“温和”**（MILD）：派员时 `races[raceIdx]` 为 `null`，旧代码 `_m(_l(v['races'])[raceIdx])['face']` 取空值回退 mild；棋盘页另用静态赛道定义，因此开赛后变成 wild，派员页与棋盘不一致。已按 §1 修复，并用新增 widget 回归用例验证；旧构建上实机观察到了该错误，新构建未再重开一局走到第 2 场派员页复看，属本次遗留的实机复验缺口。
- `prev_race` 阶段（每场赛前选蛋等）不在本次改动范围。

## 4. 已知限制

- p5 设计稿是 375×812 固定逻辑舞台；背景在平板/横屏下仍依赖既有 `FittedBox`，未做宽屏重排。
- 游戏内不搬用设计稿的 HUD/图例/椭圆站号；特殊格图标由游戏 overlay 贴图渲染，战场环境由底图提供。若赛道数据（长度/终点）变化，背景需重新导出。
- `export-game-assets.ps1` 依赖本机 Windows Edge 与已安装字体；换环境重导需改 Edge 路径。
- 本轮实测验证了第 2 场 wild 棋盘显示与一次掷骰移动；第 3/4 场 wild 以及第 2 场完整跑到结算未在本轮重跑（此前完整 4 场实测记录见 `manual-playtest-2026-12-17.md`）。

## 5. 复现与重跑命令

```powershell
# 设计稿资源重拖（仓库根）
powershell -ExecutionPolicy Bypass -File .\docs\05-design\mockups\p5-ma-wilds-desert\export-game-assets.ps1

# 自动测试（project/app）
flutter test test/ma_board_assets_test.dart test/ma_race_board_test.dart test/ma_multi_player_ui_test.dart
flutter test

# 构建并安装两台模拟器（仓库根）
powershell -NoProfile -ExecutionPolicy Bypass -File .sdk\update-app.ps1
```
