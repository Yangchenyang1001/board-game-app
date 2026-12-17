# athletes/ — MA 运动员头像与棋子

规格：头像 512×512 透明 PNG（`<id>.png`）；棋子 64×64 透明 PNG（`token_<id>.png`，带底座阴影）。
代码入口：`ArtSlot(assetId: 'athletes/<id>')`、`ArtSlot(assetId: 'athletes/token_<id>')`；缺图自动显示海报风占位块 + 「占位」角标。

36 个 id（中文名见 `docs/05-design/redesign-brief.md` §2）：

alchemist, baba_yaga, banana, blimp, centaur, cheerleader, coach, copycat, dicemonger, duelist,
egg, flip_flop, genius, gunk, hare, heckler, huge_baby, hypnotist, inchworm, lackey,
leaptoad, legs, lovable_loser, magician, mastermind, mouth, party_animal, rocket_scientist,
romantic, scoocher, sisyphus, skipper, stickler, suckerfish, third_wheel, twin

每个 id 产出两张：`<id>.png`、`token_<id>.png`（共 72 张）。
