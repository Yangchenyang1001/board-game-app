# 摆局 · TableUp · App 图标（定稿）

2026-12-18 定稿：采用概念 **04「卡牌与骰子 / Card & Die」**，取原图中间的**圆形主体**，去掉外部橙色方底与圆点背景，输出透明底圆徽章作为 app logo。

![App 图标定稿](<card-die-circle.png>)

## 定稿文件

| 文件 | 说明 |
|---|---|
| `card-die-circle.png` | **最终资产**：1024×1024 RGBA，透明底；可见图形外接框 (99,99)–(925,925)，圆环外缘直径约 826px；四角 alpha=0 |
| `card-die-circle.html` | 透明底矢量源文件（SVG）；圆内元素按 r=400 裁切，墨线圆环最后压在最上层 |
| `card-die.png` / `card-die.html` | 原始概念图（带橙色背景与左上角星芒），仅作来源记录，**不用于 app 图标** |
| `sheet.png` / `sheet.html` | 4 个候选方向总览，保留作选型记录 |
| `render.cmd` | Edge headless 批量出图脚本；圆徽章使用 `--default-background-color=00000000` 输出透明底 |

## 图形构成

- 保留：`#FFD21E` 黄色圆底、`#141414` 墨线圆环（26px）、`#1F44D9` 蓝色卡牌、`#FF2D2D` 红色骰子、`#FBF7EC` 卡背内框/骰点；硬投影与粗墨线语言不变。
- 去掉：外部 `#FF5A1A` 橙色方底、背景圆点、左上角星芒（星芒原本在圆外，不属于圆徽章）。
- 不额外加圆角、底框或外描边；圆环本身即边界。

## 使用约定

- 作为 app 图标时直接使用 `card-die-circle.png`；透明区域由系统图标遮罩处理，不要回填橙色方底。
- 小尺寸（≥32px）可只用圆徽章本体；启动页/海报等场景保留透明安全区，避免裁切到墨线圆环。
- Android 启动器图标已导出（2026-12-18）：`export_android_icons.py` 生成
  `project/app/android/app/src/main/res/mipmap-*/ic_launcher.png`（API < 26 圆徽章）
  与 `mipmap-anydpi-v26/ic_launcher.xml` 自适应图标（黄色底 + 去掉外环的卡牌骰子前景）。
  效果预览：`android-adaptive-preview.png`。iOS 启动器图标未做。

## 相关文档

- 界面规范：[ui-style-spec.md](../ui-style-spec.md) §7.1
- 设计选型总览：[sheet.png](<sheet.png>)
