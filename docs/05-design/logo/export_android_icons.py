"""Export the finalized 摆局 logo into Android launcher icons.

- Legacy (API < 26): mipmap-*/ic_launcher.png, transparent circle badge.
- Adaptive (API >= 26): yellow background + card/die foreground without
  the outer ink ring, so launchers can mask it freely.

Run: python export_android_icons.py
"""
from math import hypot
from pathlib import Path

from PIL import Image

HERE = Path(__file__).resolve().parent
APP = HERE.parents[2] / "project" / "app"
RES = APP / "android" / "app" / "src" / "main" / "res"
SRC = HERE / "card-die-circle.png"

LEGACY_SIZES = {
    "mdpi": 48,
    "hdpi": 72,
    "xhdpi": 96,
    "xxhdpi": 144,
    "xxxhdpi": 192,
}
FOREGROUND_SIZES = {
    "mdpi": 108,
    "hdpi": 162,
    "xhdpi": 216,
    "xxhdpi": 324,
    "xxxhdpi": 432,
}
YELLOW = (255, 210, 30)


def main() -> None:
    src = Image.open(SRC).convert("RGBA")
    assert src.size == (1024, 1024), src.size

    # Legacy icons keep the transparent circular badge untouched.
    for density, size in LEGACY_SIZES.items():
        out = RES / f"mipmap-{density}"
        out.mkdir(parents=True, exist_ok=True)
        src.resize((size, size), Image.LANCZOS).save(out / "ic_launcher.png")

    # Adaptive foreground: drop the yellow field and the outer ink ring.
    px = src.load()
    for y in range(src.height):
        for x in range(src.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if hypot(x - 512, y - 512) > 381:
                px[x, y] = (0, 0, 0, 0)
            elif (r - YELLOW[0]) ** 2 + (g - YELLOW[1]) ** 2 + (b - YELLOW[2]) ** 2 < 70 ** 2:
                px[x, y] = (0, 0, 0, 0)
    fg = src.crop(src.getbbox())
    # Keep the emblem inside the 66dp adaptive safe zone.
    max_side = 264
    scale = min(max_side / fg.width, max_side / fg.height)
    fg = fg.resize((round(fg.width * scale), round(fg.height * scale)), Image.LANCZOS)

    master = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    master.alpha_composite(
        fg, ((432 - fg.width) // 2, (432 - fg.height) // 2)
    )
    preview = Image.new("RGBA", (432, 432), YELLOW + (255,))
    preview.alpha_composite(master)
    preview.save(HERE / "android-adaptive-preview.png")

    for density, size in FOREGROUND_SIZES.items():
        out = RES / f"mipmap-{density}"
        master.resize((size, size), Image.LANCZOS).save(
            out / "ic_launcher_foreground.png"
        )

    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
""",
        encoding="utf-8",
    )

    values = RES / "values"
    values.mkdir(parents=True, exist_ok=True)
    (values / "colors.xml").write_text(
        """<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#FFD21E</color>
</resources>
""",
        encoding="utf-8",
    )

    print("legacy:", ", ".join(f"{k}={v}" for k, v in LEGACY_SIZES.items()))
    print("foreground content size:", fg.size)


if __name__ == "__main__":
    main()
