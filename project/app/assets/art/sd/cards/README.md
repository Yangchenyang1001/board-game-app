# SD 卡面贴图（真 PNG 覆盖目录）

把 PNG 放进本目录即自动覆盖程序化占位卡面（`lib/ui/gem_sprite.dart` 的 `SdCardArt`
通过 `Image.asset` 加载，缺图时 `errorBuilder` 回退占位卡面），无需改代码。

- 文件名 = 卡 ID（`assets/rules/splendor_duel/cards.json`），建议 **240×320**。
- 共 67 张：`Carte_5` … `Carte_71`。

## L1（30 张）

Carte_5, Carte_6, Carte_7, Carte_8, Carte_9, Carte_10, Carte_11, Carte_12,
Carte_13, Carte_14, Carte_15, Carte_16, Carte_17, Carte_18, Carte_19, Carte_20,
Carte_21, Carte_22, Carte_23, Carte_24, Carte_25, Carte_26, Carte_27, Carte_28,
Carte_29, Carte_30, Carte_31, Carte_32, Carte_33, Carte_34

## L2（24 张）

Carte_35, Carte_36, Carte_37, Carte_38, Carte_39, Carte_40, Carte_41, Carte_42,
Carte_43, Carte_44, Carte_45, Carte_46, Carte_47, Carte_48, Carte_49, Carte_50,
Carte_51, Carte_52, Carte_53, Carte_54, Carte_55, Carte_56, Carte_57, Carte_58

## L3（13 张）

Carte_59, Carte_60, Carte_61, Carte_62, Carte_63, Carte_64, Carte_65, Carte_66,
Carte_67, Carte_68, Carte_69, Carte_70, Carte_71

风格建议：茶杯头漫画风卡面插画；左上/右上留白给程序叠加的声望/王冠/费用 UI。
