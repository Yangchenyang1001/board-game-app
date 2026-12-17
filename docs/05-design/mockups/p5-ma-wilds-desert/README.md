# MA 狂野赛道 · 荒野狂野（wilds-desert）设计预览

> 交互设计稿 + 游戏资源来源。wild 地图已按 `export=gamebg` 接入 Flutter App（背景与三类特殊格贴图，见「已接入游戏」）；本目录本身仍是独立设计稿，不打包进安装包。按用户反馈：**赛道形状、站点位置不变**（完全沿用内置 `track_base.js` 的固定赛道几何），只重画荒野背景与赛道周围的遗迹，画风对齐「温和赛道」的贴纸矢量风。

## 预览

| 图 | 说明 |
| --- | --- |
| `preview-main.png` | 带 HUD 的游戏内主界面，750×1624（375×812 @2x） |
| `preview-board.png` | 纯板面（`?export=board` 导出），750×1624 |

## 打开

直接用 Chrome / Edge 打开 `index.html`：

- 默认：主界面（可点击任意站点查看说明；点「点我掷骰」可掷骰）。
- `index.html?export=board`：纯棋盘导出模式（隐藏 HUD）。
- `index.html?export=gamebg`：游戏底图导出（隐藏 HUD；无站号/特殊格/终点牌/棋子，仅环境+纸纹+赛道+起终点门体）。
- `index.html?export=special&type=speed|trip|star|mud`：特殊格透明贴图导出（透明 PNG 底）。
- `index.html#hop` / `index.html#dice`：额外展示的跳格 / 骰子面板。

## 文件

- `index.html`：375×812 画面与 HUD 框架（沿用固定底稿并改主题；无场景代码）。
- `track_base.js`：赛道/站点/起点终点/棋子与骰子基础绘制；**赛道几何固定不变**。
- `desert_scene.js`：本次新增的纯矢量荒野场景（无 AI 底图、无第二条路）；包含背景、遗迹、植物、动物、前景与站点点击提示。
- `fonts/`：Noto Sans SC / STHupo / Cooper 字体（随 mockup 携带）。
- `preview-main.png` / `preview-board.png`：定稿截图。
- `export-game-assets.ps1`：从本设计稿离线导出游戏用背景与特殊格贴图到 `project/app/assets/`。

## 关键几何（固定不变）

- 站点中心：`COL_X = [26, 72, 118, 164, 210, 256.6, 302.6, 348]`，`ROW_Y = [162, 258, 354, 450]`；蛇形 0→30，`finish = (49, 450)`。
- 特殊格：3 = 兽径（→+2）；7 = 捕兽夹；11 = 宝箱；14 = 流沙（←-1）；18 = 宝箱；22 = 捕兽夹；26 = 兽径（←+3）。
- 主界面 HUD 覆盖 y=508–812；`?export=board` 只保留板面（含站点数字）。

## 画面设计

- 背景：奶油纸底 + 沙色渐变与细网格、沙丘纹理；远景大金字塔、小型金字塔群、台地、太阳、云与沙丘线。
- 赛道周围（只围绕这条固定赛道，不新增路线）：
  - 第 0 行上方：棕榈、方尖碑、石门、法老石像、塔门、秃鹫、仙人掌与岩石；
  - 第 1/2 行之间：青绿檐口的神龛、狮身人面像、方尖碑、断柱、拱门、枯树、仙人掌；
  - 第 2/3 行之间：卧姿斯芬克斯、阶梯神庙门廊（赭红山花 + 青绿压边）、石像、枯树、狮子、捕兽夹；
  - 第 3 行下方：终点门、棕榈、方尖碑、狮身人面像、枯树、仙人掌；
  - 前景（HUD 下方为主）：沙海金字塔要塞（中央金字塔 + 带翼日轮浮雕 + 青绿旗帜双塔门楼 + 金边双门与台阶，塔顶停秃鹫）、两侧棕榈与狮子、藤蔓仙人掌、陶罐兽骨、刻字石碑「荒野狂野 / WILD DESERT」；底部以多层沙丘、矮棕榈和遗迹铺满，不再使用人物巨像作为前景。
- 风格：粗墨线、平涂低饱和沙色、青绿/赭红/金色点缀、硬投影、纸纹与颗粒；不使用写实光影。

## 实现备注

- 主界面/棋盘导出渲染命令（本地验证用）：

  ```powershell
  $edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
  $url  = 'file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/mockups/p5-ma-wilds-desert/index.html'
  & $edge --headless=new --disable-gpu --hide-scrollbars --no-first-run `
    --user-data-dir="$env:TEMP\edge-p5-desert\prof" `
    --force-device-scale-factor=2 --window-size=440,920 --virtual-time-budget=6000 `
    --screenshot="$env:TEMP\edge-p5-desert\raw-main.png" "$url"
  & $edge --headless=new --disable-gpu --hide-scrollbars --no-first-run `
    --user-data-dir="$env:TEMP\edge-p5-desert\prof" `
    --force-device-scale-factor=2 --window-size=440,920 --virtual-time-budget=6000 `
    --screenshot="$env:TEMP\edge-p5-desert\raw-board.png" "${url}?export=board"
  ```

  再把 880×1840 原图裁切 `(109,108)-(859,1732)` 得到 750×1624。
- `index.html` 顶边有一条 8px 纸色压条（`.screen::before`）：Chrome/Edge 无头截图时 SVG 顶边会出现 1px 拼接杂边，用于盖住该渲染瑕疵；主界面中它位于顶栏上方，不影响 HUD。
- 站点热区由 `desert_scene.js` 在非导出模式追加为透明圆；点击后显示站点/特殊格说明（只用于设计稿交互演示）。
- 旧版 qwen 生成图（AI 风格参考、A/B 底图）已从本目录清理；最终场景完全由 HTML/SVG 绘制。

## 已接入游戏（2026-12-17）

- `?export=gamebg`：用 `track_base.js` 的 `finishGate(t, withSign = false)`（去掉奶油「终点」牌与吊挂件）输出纯底图；由 `export-game-assets.ps1` 导出：
  - `project/app/assets/art/backgrounds/ma_board_wild.png`（750×1624）
  - `project/app/assets/art/ma/special_trip.png`（捕兽夹）、`special_star.png`（宝箱）、`special_mud.png`（流沙）：160×160 透明 PNG。
- 游戏内**不搬**本稿的 HUD、图例、椭圆站号徽章和站点点击说明；继续使用 Flutter 既有的 HUD、圆形站点、号牌、箭头路牌与棋子。wild 终点木牌在 Flutter 中按本稿石门坐标叠放（mild 保持旧几何）。
- 重导命令：`powershell -ExecutionPolicy Bypass -File .\export-game-assets.ps1`；随后运行 `flutter test test/ma_board_assets_test.dart test/ma_race_board_test.dart`。
- 验证记录（2026-12-17）：`flutter test` 69/69 通过，`flutter analyze lib` 0 error；实机在 5554/5556 上验证了第 2 场（wild）棋盘显示、恢复对局与一次掷骰移动（截图在 `docs/screenshots/ma-wild-integration-2026-12-17/`）。同时修复派员页赛道面误取快照 `races[race]` 导致第 2 场显示“温和”的问题，改为读取静态赛道定义并补 widget 回归测试。
- 详细测试与验证：`docs/06-testing/ma-wild-integration-2026-12-17.md`。
- 2026-12-17 20:20 按反馈把前景中央人物巨像替换为「沙海金字塔要塞」（中央金字塔 + 带翼日轮浮雕 + 青绿旗帜双塔门楼 + 金边双门与台阶），底部用多层沙丘与遗迹填满，并删除了不再使用的人物巨像绘制函数；随后重渲染 `preview-main.png` / `preview-board.png`、重导 `ma_board_wild.png`。`flutter test` 69/69 通过、`flutter analyze lib` 0 error；重建安装后恢复 wild 第 2 场，实机确认新前景显示（截图：`docs/screenshots/ma-wild-integration-2026-12-17/wild-race2-fortress-host.png`、`wild-race2-fortress-guest.png`）。

## 限制

- 这是交互设计稿，不是 Flutter 页面；已接入的是背景与特殊格贴图，游戏 overlay 以 Flutter 现有实现为准（见上节）。
- 站点说明文案为预览占位内容；正式规则文案应按游戏内规则表接入。
- 背景与前景是固定 375×812 视角，未做平板/横屏适配。
- 背景按当前 wild 的 30 格布局、终点 (49,450) 导出；若规则数据调整赛道长度或终点位置，需要重新导出背景（并同步终点木牌的几何）。
- `export-game-assets.ps1` 使用本机 Windows Edge（`C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe`）与已安装字体；换环境重导需要先调整 Edge 路径。
