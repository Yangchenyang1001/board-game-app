# 璀璨宝石对决 · 两页主界面预览（宝石市场 / 公共筹码）

> 状态：**已实现**（两页“宝石市场 / 公共筹码 5×5”结构已接入 `project/app/lib/ui/sd_pages.dart`；规则说明文案已同步到 `project/app/lib/ui/rules_page.dart`）。本目录保留两页主界面的设计预览。

![宝石市场页](preview-market.png)

![公共筹码页](preview-tokens.png)

![规则页](preview-rules.png)

## 为什么是两页

原对局页是一条纵向 `ListView`：回合条 → 胜利进度 → 市场 → 筹码盘 → 自己的面板 → 对手面板 → 日志。拿筹码要先滚到筹码盘，再滚回下面确认；市场每行还要横向滚动；规则又藏在另一页。

这一版把最常用的两件事拆成两页，共用顶部标题、双方信息、胜利线和页签，屏幕不再上下滚动：

1. **宝石市场**（默认）：12 张卡按 5/4/3 横向排布，下面是双方预留、上一步日志；底部固定托盘的主按钮是“拿筹码”。
2. **公共筹码**：点页签或“拿筹码”切到这一页。5×5 公共筹码盘放大显示（每格约 57px），常驻三行拿取规则；底部固定托盘显示已选筹码、清空和“拿取 3 颗”。选中的 2 颗珍珠 + 1 颗蓝宝石在盘的中间偏右，构成一条斜线。
3. **规则页**（`?view=rules`）：从顶栏问号进入，内容与旧版相同，按引擎改成了准确文案。

切页不会丢失未提交的筹码选择；页签上的“已选 N”徽标始终可见。拿筹码确认后才回到宝石市场；购买/预留仍只在市场页完成，支付只用自己的持有筹码，不会从公共盘拿。

## 布局

375×812 画布（预览为 750×1624 @2x），固定高度、无滚动：

| 区域 | 宝石市场页 | 公共筹码页 |
|---|---|---|
| 顶栏 | 返回、标题、规则、菜单 | 同上 |
| 双方信息 | 声望/王冠、奖励宝石、特权/预留/筹码数，我的回合为黄色底 | 同上 |
| 胜利线 | 声望 20 / 王冠 10 / 单色声望 10 | 同上 |
| 页签 | 宝石市场 / 公共筹码 5×5（带已选数） | 同左 |
| 主体 | 5/4/3 市场卡（约 80×112）、预留卡、上一步日志 | “公共筹码”标题、盘面 18/共 25、5×5 棋盘、三行规则、已选说明 |
| 底部 | 托盘提示 + “拿筹码”主按钮 | 已选筹码 + 清空 + “拿取 3 颗” |

市场卡沿用真实 `project/app/assets/art/sd/cards/` 卡图；进度条、筹码和宝石图标来自 `assets/art/sd/gems/`；背景是 `sd_board.png`。

## 预览数据（与规则一致）

- 市场：一级 5 张、二级 4 张、三级 3 张；牌堆余 25/20/10。
- 筹码：盘面 18 枚 + 双方持有 7 枚 = 25 枚。五种基础各 4、珍珠 2、黄金 3；规则页的小棋盘用开局满盘 25 枚。
- 当前选中：2 珍珠 + 1 蓝宝石（位置 6/12/18），横竖斜斜线连续；拿 2 颗珍珠会给对手 +1 特权。
- 对手预留显示牌背；自己的预留 1 张（蓝·拿特权，2 声望）。

## 预览页的交互

`index.html` 是静态设计稿，但以下部分可点：

- 顶部两个页签切换市场/筹码；`?view=tokens` 直接打开筹码页；`?view=rules` 打开规则页。
- 市场页“拿筹码”按钮切到筹码页；筹码页的“清空/拿取 3 颗”目前只是样式占位（没有接引擎）。
- 规则页为只读展示。

真实实现时，`pending`（拿同色、偷筹码等）、`optional_privilege`、`optional_refill`、弃牌都用底部抽屉/弹层，关闭后回到同一页。

## 已同步的规则文案（代码）

`project/app/lib/ui/rules_page.dart`：

- `_sdRules`：特权从 5×5 筹码盘拿（不是布袋）；补牌把布袋筹码补入空位、随后对手 +1 特权；拿筹码是横/竖/斜连续 1–3 颗、可混色、黄金和空格打断、3 同色或 2 珍珠给对手特权；皇室按第 3/第 6 枚王冠触发；写明购买限制与手牌上限。
- `_abilityZh`：百搭改为“百搭奖励（叠放在带奖励的卡上，获得该色奖励）”；“获得筹码”改为“拿同色筹码”。

规则页内容按 `packages/rules_core/lib/sd/sd_engine.dart` 和 `docs/03-model/` 的规则资料整理。

## 已知边界

- 这是静态预览；对局页已按此两页结构实现，实际布局以 `sd_pages.dart` 为准。
- 规则页正文目前仍偏小（`.take-copy` 约 7.8px 的设计字号），实现时需要放大或改成滚动/抽屉；本稿优先保证一屏放下五张卡。
- 公共筹码是真实 5×5 网格（25 格），不是 7 种筹码堆；拿 3 颗同色给对手特权的例子在规则页小棋盘旁边说明。
- 宝石中文名在代码里有不一致：`sd_pages.dart` 用“黑宝石”，`gem_sprite.dart` 用“玛瑙”；预览暂按“黑宝石”。

## 文件

- `index.html`：两页预览 + 规则页；支持 `?view=tokens`、`?view=rules`。
- `preview-market.png`：宝石市场页 750×1624。
- `preview-tokens.png`：公共筹码页 750×1624。
- `preview-rules.png`：规则页 750×1624。
- `docs/screenshots/sd-board/`：上述三张图的归档副本。

## 重新导出

本机 Edge 的查询 URL 用 `Start-Process` 有时静默不出图，直接调用 `& $edge` 更稳；`--headless=new` 必带。

```powershell
$edge = 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$py   = 'C:\Users\43779\.dsh\dsh-runtimes\dsh-primary-runtime\dependencies\python\python.exe'
$dir  = 'C:\Users\43779\Desktop\board-game-app\docs\05-design\mockups\p2-sd-board-onepage'
$base = 'file:///' + ($dir -replace '\\','/') + '/index.html'
$tmp  = Join-Path $env:TEMP 'sd-preview'

foreach ($v in @(@('market',''), @('tokens','?view=tokens'), @('rules','?view=rules'))) {
  $name = $v[0]; $url = $base + $v[1]; $raw = Join-Path $tmp "raw-$name.png"
  & $edge --headless=new --disable-gpu --hide-scrollbars --no-first-run `
    "--user-data-dir=$tmp\profile-$name" --force-device-scale-factor=2 `
    --window-size=440,920 --virtual-time-budget=6000 "--screenshot=$raw" $url | Out-Null
}

& $py -c "from PIL import Image; import os; t=os.path.join(os.environ['TEMP'],'sd-preview'); d=r'$dir'; b=(109,108,859,1732); [Image.open(os.path.join(t,'raw-'+n+'.png')).crop(b).save(os.path.join(d,'preview-'+n+'.png')) for n in ('market','tokens','rules')]"
```

- Edge 最小布局宽度 484：手机在 484 中居中，440 视口只截到中间；880×1840 里裁 `(109,108,859,1732)` 得 750×1624。
- 带 query 的 URL 要拼接 `$base + $v[1]`；不要用 `$base?view=rules` 这种写法。
