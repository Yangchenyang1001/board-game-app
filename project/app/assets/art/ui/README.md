# ui/ — 界面角色与徽章贴图（已交付）

所有界面里需要"用户角色 / 玩家身份 / 状态徽章"的贴图位都留在此目录，业务代码统一用
`ArtSlot(assetId: 'ui/<name>')` 占位（缺图显示海报风占位块 + 「占位」角标），美术放入 PNG 即自动替换。

| 文件 | 用途 | 规格 | 使用位置 |
|---|---|---|---|
| `avatar_player.png` | 玩家通用头像（房间大厅/对局玩家徽章） | 256×256 透明 PNG | `PlayerBadge`、大厅、对局页 |
| `role_host.png` | 房主徽章 | 96×96 透明 PNG | 房主标记 |
| `role_ready.png` | 已准备徽章 | 96×96 透明 PNG | 准备状态 |
| `role_guest.png` | 普通玩家徽章（可选） | 96×96 透明 PNG | 玩家列表 |
| `role_offline.png` | 离线/掉线徽章（可选） | 96×96 透明 PNG | 玩家列表 |

> 5 张 PNG 已全部交付（`docs/05-design/art/generate_ui.py` 生成，2026-12-15）；新增界面角色贴图仍先在本 README 登记，再在 `docs/05-design/ui-redesign-inventory.md` 数量口径里同步。
