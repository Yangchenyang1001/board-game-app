"""Rebuild packaged art, font subsets and Android music. Original artwork stays intact.
Run with Python 3, Pillow, FLUTTER_ROOT and ffmpeg on PATH (or FFMPEG).
"""
import os
import subprocess
from pathlib import Path

from PIL import Image

app = Path(__file__).resolve().parents[1]
assets = app / "assets"
design = app.parents[1] / "docs/05-design/mockups/double-bill-v2"
out = assets / "compact"
out.mkdir(exist_ok=True)


def encode(src, name, quality):
    with Image.open(src) as image:
        image.save(out / (name + ".webp"), quality=quality, method=6)


def pictures():
    for folder, quality in [("athletes", 89), ("sd/cards", 88)]:
        for f in (assets / "art" / folder).glob("*.png"):
            encode(f, f.stem, quality)
    for name in ["rules", "lobby", "result", "ma_board_mild", "ma_board_wild"]:
        encode(assets / "art/backgrounds" / (name + ".png"), name, 90 if name.startswith("ma_") else 78)
    for f in (design / "backgrounds").glob("*.png"):
        encode(f, f.stem, 80)


def fonts():
    # User-entered names outside this corpus fall back to platform fonts.
    tool = Path(os.environ["FLUTTER_ROOT"]) / "bin/cache/artifacts/engine/windows-x64/font-subset.exe"
    chars = set(range(32, 127))
    for root, pattern in [(app / "lib", "*.dart"), (app.parent / "packages", "*.dart"),
                          (assets / "rules", "*.json")]:
        for f in root.rglob(pattern):
            if any(d in f.parts for d in ["build", ".dart_tool", "test", "tool"]):
                continue
            chars.update(map(ord, f.read_text(encoding="utf-8")))
    points = " ".join("optional:" + str(c) for c in sorted(chars) if c >= 32)
    for name in ("STHUPO.TTF", "NotoSansSC-VF.ttf"):
        subprocess.run([tool, assets / "fonts" / ("ui-" + name), assets / "fonts" / name],
                       input=points + "\n", text=True, check=True)


def music():
    # Android raw resources expose seekable descriptors without a Flutter plugin.
    raw = app / "android/app/src/main/res/raw"
    raw.mkdir(exist_ok=True)
    for song in ["home", "race", "gems"]:
        subprocess.run([os.getenv("FFMPEG", "ffmpeg"), "-v", "error", "-y", "-i",
                        design / "music" / (song + ".wav"), "-map_metadata", "-1",
                        "-ac", "1", "-ar", "32000", "-c:a", "libvorbis", "-q:a", "2.5",
                        raw / ("bg_" + song + ".ogg")], check=True)


if __name__ == "__main__":
    pictures()
    fonts()
    music()
