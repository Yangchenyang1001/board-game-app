# P1 首页 v8 · 双面公告栏（预览稿）

> 2026-12-18 · 设计预览，尚未落地到 Flutter
> 交互稿：[index.html](index.html)　预览图：[preview-flip.png](preview-flip.png)

## 这版改了什么

- 把首页 Hero 左侧的「局域网 / 桌游派对」标题组，换成钉在海报上的双面公告栏。
- 公告栏由五条横向木板拼成，上下边平行、左右两侧参差；两侧不做竖向压条，木板上叠放直角矩形公告纸。正面只保留「公告」标签、**摆局** 大字、红色「开桌 OPEN」圆章、**TableUp** 贴纸和左上纸胶带；背面用彩旗串、PARTY! 贴纸、**桌游派对** 大字和「和好友在同一 Wi-Fi 下开局」。
- 去掉奶油色 Hero 底板，公告牌直接放在首页橙色背景上并放大到 306×214；「点击翻转」提示移到公告牌右上方。骰子和「点我掷骰」从右侧移进公告牌右下角，点击骰子会原地滚动、不触发翻面。牌宽接近下方两个主按钮的总宽，左右各留约 10px。
- 提亮木色，去掉右下胶带和星点；点击牌面翻转（约 0.56s，绕 Y 轴），图钉与骰子固定不翻；再次点击翻回正面。翻面时不再露出固定的黑色底块。

## 文件

| 文件 | 说明 |
|---|---|
| `index.html` | 可交互预览：两张 375×812 手机稿（正面 / 翻面）+ 右侧设计说明，可点击、Enter、Space 翻转，点击骰子原地滚动 |
| `preview-flip.png` | 2400×1800 合成预览图，给不打开浏览器的场景看 |
| `fonts/` | 复用 v7 的三套字体：STHupo、COOPBL、Noto Sans SC |

## 版式参数

- 画布 1200×900（2x 导出 2400×1800）；手机 375×812。
- 公告栏 306×214，直接置于首页橙色背景，无奶油色底板；五条横向木板上下边平行、左右两侧参差，无竖向压条；图钉钉在顶部正中，骰子固定在公告牌右下角，均与翻面分离。牌宽接近下方两个主按钮的总宽，左右各留约 10px。
- 主色沿用首页：墨黑 `#141414`、橙 `#FF5A1A`、黄 `#FFD21E`、奶油纸 `#FBF7EC`、橙红 `#CC3E0A`。
- 字体：中文标题 STHupo，英文/数字 COOPBL，正文 Noto Sans SC。
- 手机背景复用 `project/app/assets/art/backgrounds/home.png`，字体走本地 `fonts/`，离线可打开。

## 交互与落地备注

- 默认正面；点击牌面切换，约 0.56s，使用 `rotateY(180deg)` + `backface-visibility: hidden`，图钉和骰子单独定位不动；点击骰子只做滚动反馈，不触发翻转。
- 本稿只做设计预览，不改 `home_page.dart`；后续落地入口为 `project/app/lib/ui/home_page.dart` 的 `_HeroPanel`。
- 预览展示的是**无续局条**的默认首页；有续局时沿用现有续局条入口，不占用户这次给公告牌留出的空间。
- 本轮不包含首页其他待办（背景轮换、音效、应用改名、技能发光等）。

## 打开与重渲染

浏览器直接打开 `index.html` 即可看交互。重新导出静态图：

```powershell
$edge='C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
$url='file:///C:/Users/43779/Desktop/board-game-app/docs/05-design/mockups/p1-home-v8/index.html'
& $edge --headless=new --disable-gpu --hide-scrollbars --no-first-run `
  --user-data-dir="$env:TEMP\edge-home-v8" --force-device-scale-factor=2 `
  --window-size=1200,900 --virtual-time-budget=5000 `
  --screenshot="$PWD\preview-flip.png" $url
```

已用 Edge headless 渲染并检查 `preview-flip.png`：公告牌直接落在橙色背景上，未压到顶部栏或主操作按钮，正反面文字无截断，骰子与「点我掷骰」位于公告牌右下角且不遮挡正文，底部卡片与 dock 无重叠；右侧两枚特写同步显示木条拼接、纸张层叠、骰子和两侧无压条的状态，截图展示正面与翻面两种状态。另以 58° 中间态截图检查翻面过程，牌面后没有固定黑块。
