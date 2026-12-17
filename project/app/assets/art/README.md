# 美术贴图统一目录（project/app/assets/art/）

**所有需要美术介入的贴图**按类别存放在本目录，业务代码只引用本目录下的相对 id（`ArtSlot(assetId: '<分类>/<名称>')` 或既有 `GemSprite`/`SdCardArt`），**不要把贴图散落在 `docs/`、`mockups/` 或代码目录**。设计稿、截图、需求清单放 `docs/05-design/`。

| 子目录 | 类别 | 命名 | 规格 | 数量 | 清单 |
|---|---|---|---|---|---|
| `athletes/` | MA 运动员头像 + 棋子 | `<id>.png`、`token_<id>.png` | 512×512 / 64×64 透明 PNG | 36 + 36 | [athletes/README.md](athletes/README.md) |
| `sd/cards/` | SD 珠宝卡 + 皇室卡 | `<cardId>.png`（`Carte_5…Carte_71`、`Carte_1…Carte_4`） | 300×420 | 67 + 4 | [sd/cards/README.md](sd/cards/README.md) |
| `sd/gems/` | SD 宝石/筹码 | `<color>.png`（white/blue/green/red/black/gold/pearl） | 128×128 透明 PNG | 7 | [sd/gems/README.md](sd/gems/README.md) |
| `icons/` | 能力/筹码/状态图标 | `sd_<ability>.png`、`chip_*.png`、`status_*.png` | 48×48 | 5 + 4 + 3 | [icons/README.md](icons/README.md) |
| `backgrounds/` | 棋盘/页面背景插画 | `<name>.png`（home/lobby/rules/ma_board/sd_board/result） | 750×1624 | 6 | [backgrounds/README.md](backgrounds/README.md) |
| `ui/` | 界面角色/徽章贴图 | `avatar_player.png`、`role_host.png`、`role_ready.png` 等 | 256×256 / 96×96 透明 PNG | 5 | [ui/README.md](ui/README.md) |

- 每个子目录含 README 清单；新目录必须同步在 `project/app/pubspec.yaml` 的 `assets:` 登记。
- 贴图位一律用 `ArtSlot` 占位（规范见 `docs/05-design/ui-style-spec.md` §6.2）：缺图显示海报风占位块 + 「占位」角标；美术把正式 PNG 放入对应目录即自动替换，不改代码。
- 完整数量口径（203 张）见 `docs/05-design/ui-redesign-inventory.md` §1；风格与交付要求见 `docs/05-design/redesign-brief.md`、`docs/05-design/art/STYLE.md`。
- **交付状态（2026-12-15）**：203 张已全部落地（MA 72、SD 71 卡 + 7 宝石、能力图标 5、筹码/状态 7、通用图标 30、UI 徽章 5、背景 6），全部经 `ArtSlot`/`PosterIcon`/`SdCardArt`/`AthleteToken` 接入；生成脚本与总览图见 `docs/05-design/art/`。
