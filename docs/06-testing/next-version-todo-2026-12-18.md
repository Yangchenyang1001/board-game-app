# 下一版本待办（2026-12-18 记录）

> **状态：待执行，先记录不实施**。用户明确要求“后面让你操作再操作”。
> 记录时基线：分支 `release/v0.2.0`，commit `8663873`（v0.2.0）。本次只做代码勘察与记录，未修改 App 代码。
> 目标版本号待定（v0.2.1 / v0.3.0 均可，实施前再确认）。

## T-01 主页声音按钮看不出静音状态

**用户反馈**：主页声音按钮点击会响、也会提示，但根本不知道当前是不是开着声音；静音时喇叭标志要加斜线表示关闭。

**代码现状与根因**

- `project/app/lib/ui/home_page.dart:264-272` 的 `PosterIconButton` 已按 `store.muted ? Icons.volume_off : Icons.volume_up` 切换图标，点击走 `setMutedWithFeedback(...)`（`project/app/lib/ui/poster_ui.dart:50-66`），静音/取消静音会弹“已静音 / 声音已开启”。
- 但 `project/app/lib/ui/poster_icons.dart:58-59` 把 `Icons.volume_up` 与 `Icons.volume_off` **同时映射到 `'volume'`**，所以界面永远显示 `project/app/app/assets/art/icons/volume.png`（48×48 喇叭+声波，没有斜线）。
- 当前 `assets/art/icons/` 下没有 `volume_off.png`。

**计划**

1. 新增海报风 `volume_off.png`（与 `volume.png` 同尺寸/同线条风格，喇叭加斜线；可程序生成后入库）。
2. `poster_icons.dart` 将 `Icons.volume_off` 映射到 `'volume_off'`，保证缺资源时仍能回退 Material 图标。
3. 保留现有点击音效与 toast 反馈。

**验收**

- 静音后主页按钮立即变为带斜线图标；取消静音恢复无声波/无斜线状态。
- 点击仍有声音与“已静音 / 声音已开启”提示。
- 增加/更新 widget 测试断言静音前后显示不同图标；截图确认。

**涉及文件**：`project/app/lib/ui/poster_icons.dart`、`project/app/assets/art/icons/volume_off.png`（新增）、`project/app/lib/ui/home_page.dart`、`project/app/test/home_page_test.dart`。

## T-02 设置页“保存”按钮点击没有反应

**用户反馈**：设置页保存按钮点击没一点反应。

**代码现状与根因**

- `project/app/lib/ui/settings_page.dart:243-253` 的 `PosterButton(onTap: () => store.setProfile(...))` 只是把异步方法“发起”出去，没有 `await`、没有收起键盘、没有成功提示。
- 实际保存逻辑 `AppStore.setProfile`（`project/app/lib/state/app_store.dart:273-291`）会写入 `nick/avatar_id/color_id` 到 SharedPreferences 并按需同步房间，但用户看不到任何完成反馈，因此体感是“没反应”。

**计划**

1. 保存改为 async 处理：`await store.setProfile(...)` 后收起键盘（`FocusScope.of(context).unfocus()`）。
2. 成功后调用 `posterToast(context, '已保存')`，并用 `context.mounted` 保护异步后的使用。
3. 必要时在保存进行中禁用按钮，防止连点（按需，不改变持久化语义）。

**验收**

- 点击保存后键盘收起、出现“已保存”轻提示，且昵称/头像/配色持久化、重启后仍生效。
- 房间内保存仍会同步资料；空昵称仍按现有规则回退。

**涉及文件**：`project/app/lib/ui/settings_page.dart`。

## T-03 大厅与各游戏 8-bit 背景音乐

**用户反馈**：需要添加大厅和各个游戏的背景音乐，8-bit 就行，并纳入新版本。

**当前现状**

- `project/app/lib/sfx/sfx.dart` 只有短音效 `SfxKind { tap, join, error, win, dice, card }`，通过 `MethodChannel('boardgame/sfx')` 调用原生短音，silent fallback；没有 BGM 轨道。
- `project/app/android/app/src/main/kotlin/com/cuphead/boardgame/boardgame_app/MainActivity.kt` 的 `playTone` 每次生成一个短 `AudioTrack` 播放，没有循环播放能力。
- `project/app/lib/ui/game_shell.dart` 的 `RootRouter._page` 会按 `store.inRoom / roomState / gameId` 切换到首页、大厅、SD、MA 页面；`RootRouter` 目前没有生命周期观察者，也没有 BGM 控制。
- `AppStore`（`project/app/lib/state/app_store.dart`）维护 `muted` 与 `sfx.muted`，`setMuted` 会持久化并通知 UI。

**目标**

- 八位机/8-bit 合成风格背景音乐，不依赖外部音频素材（避免版权与包体膨胀）。
- 至少三套循环曲目：**大厅**（首页+大厅）、**璀璨宝石对决**、**胡闹运动会**；进入对应界面自动切歌，回大厅/首页切回大厅曲，离开对局或页面销毁时停止/释放。
- 与现有静音开关联动：静音停止 BGM；取消静音在当前场景恢复 BGM。
- App 切到后台停止/暂停 BGM，回前台恢复；不得阻塞 UI、不得影响短音效。
- Android 原生合成优先（与现有 SFX 一致）；无原生通道时静默降级，测试/桌面不报错。

**建议实现路线**

1. `Sfx` 增加 BGM 轨道枚举/方法（如 `BgmTrack { lobby, sd, ma }` 与 `setBgm(...)`），并在静音/生命周期变化时同步原生状态；保留既有 `play` 短音接口。
2. `MainActivity.kt` 在 `boardgame/sfx` 通道增加 `bgm` 方法，用 `AudioTrack` 循环播放程序生成的 8-bit 音轨；切歌时停止并释放旧 `AudioTrack`。
3. `RootRouter` 根据 `store` 当前页面/游戏状态切换曲目，并监听 `AppLifecycleState` 处理前后台暂停/恢复。
4. 补测试与文档：切歌状态、静音联动、前后台状态；实机确认音质/音量不压过音效。

**验收**

- 首页/大厅播放大厅曲；进入 SD、MA 分别切到各自曲目；返回首页/大厅切回。
- 静音立即停 BGM，取消静音恢复；后台静音，回前台恢复；退出房间/页面销毁不残留声音。
- 全局短音效仍正常；测试与无原生环境静默降级；不引入外部音频文件。

**涉及文件（预计）**：`project/app/lib/sfx/sfx.dart`、`project/app/lib/ui/game_shell.dart`、`project/app/lib/state/app_store.dart`（如需状态钩子）、`project/app/android/app/src/main/kotlin/com/cuphead/boardgame/boardgame_app/MainActivity.kt`、相关测试与用户文档。

## 备注

- 以上三项截至记录时**均未开工**；当前 release/v0.2.0 的已提交内容不含这些改动。
- 其它长期优化项（王室卡官方文案校验、预留卡缩略图过小、真机自动发现、背景轮换等）仍见 `docs/06-testing/manual-playtest-2026-12-17.md` 与 `docs/04-spec/review-impl.md`，本文件只记录本轮用户新提出的三项。
