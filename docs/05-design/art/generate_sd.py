#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""璀璨宝石对决（Splendor Duel）美术资源生成脚本。

生成并覆盖（不触碰 README / 其它目录 / 代码）：
  - project/app/assets/art/sd/gems/{white,blue,green,red,black,gold,pearl}.png  128x128 RGBA
  - project/app/assets/art/sd/cards/Carte_1.png ... Carte_71.png                300x420 RGB
  - project/app/assets/art/icons/sd_{extra_turn,joker,gain_token,gain_privilege,steal_token}.png
    48x48 RGBA（RGB 固定 #141414，仅 alpha 抗锯齿）
  - docs/05-design/art/sd-bases/*.png          18 套珠宝底图 + 4 张皇室底图（供审阅）
  - docs/05-design/art/contact-sd-gems.png
  - docs/05-design/art/contact-sd-cards.png
  - docs/05-design/art/contact-sd-cards-bases.png
  - docs/05-design/art/contact-sd-icons.png

风格：原创手绘 / 粗墨线 / 歪斜切面 / 半调网点 / 纸张颗粒 / 有限高饱和色。
固定随机种子，可重复运行。仅依赖 Pillow 与 numpy。
"""
from __future__ import annotations

import json
import math
import random
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFont

SEED = 20261215
TAU = math.tau

ROOT = Path(__file__).resolve().parents[3]
ART_ROOT = ROOT / "project" / "app" / "assets" / "art"
GEM_DIR = ART_ROOT / "sd" / "gems"
CARD_DIR = ART_ROOT / "sd" / "cards"
ICON_DIR = ART_ROOT / "icons"
DOC_ART = ROOT / "docs" / "05-design" / "art"
BASES_DIR = DOC_ART / "sd-bases"
CARDS_JSON = ROOT / "project" / "app" / "assets" / "rules" / "splendor_duel" / "cards.json"

# ---------------------------------------------------------------------------
# 色盘
# ---------------------------------------------------------------------------
INK = (20, 20, 20)            # #141414
INK_SOFT = (43, 38, 32)
CREAM = (251, 247, 236)
PAPER = (247, 242, 230)
BAR_COL = (251, 247, 236)
ORANGE = (255, 90, 26)
ACCENT = (204, 62, 10)
YELLOW = (255, 210, 30)
GOLD = (255, 210, 30)
GOLD_LT = (255, 240, 140)
GOLD_DK = (206, 140, 8)
GOLD_DP = (140, 88, 0)
RED = (230, 57, 46)
BLUE = (31, 68, 217)
GREEN = (47, 125, 91)
TEAL = (29, 138, 138)
BROWN = (107, 74, 47)
BURGUNDY = (122, 46, 46)
SILVER = (224, 230, 238)


def darken(col, t=0.3):
    return mix(col, INK, t)


def lighten(col, t=0.3):
    return mix(col, CREAM, t)


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


GEM_PAL = {
    "white": dict(base=(226, 232, 238), light=(255, 255, 252), dark=(160, 182, 206),
                  deep=(100, 126, 160), accent=(214, 226, 238)),
    "blue": dict(base=(36, 76, 220), light=(128, 176, 255), dark=(18, 42, 150),
                 deep=(10, 24, 92), accent=(90, 140, 250)),
    "green": dict(base=(28, 150, 100), light=(120, 224, 166), dark=(14, 88, 64),
                  deep=(8, 50, 40), accent=(70, 196, 136)),
    "red": dict(base=(228, 42, 54), light=(255, 136, 112), dark=(156, 20, 38),
                deep=(96, 10, 26), accent=(250, 88, 72)),
    "black": dict(base=(48, 44, 62), light=(150, 136, 186), dark=(24, 22, 34),
                  deep=(10, 9, 16), accent=(110, 98, 150)),
    "gold": dict(base=(255, 200, 26), light=(255, 240, 140), dark=(206, 140, 8),
                 deep=(140, 88, 0), accent=(255, 224, 80)),
    "pearl": dict(base=(244, 234, 222), light=(255, 252, 246), dark=(210, 178, 192),
                  deep=(150, 140, 165), accent=(170, 206, 214)),
}

GEM_ORDER = ["white", "blue", "green", "red", "black", "gold", "pearl"]

THEMES = {
    "white": dict(
        bg=(226, 211, 182), bg_deep=(190, 168, 128), glow=(242, 231, 208), glow2=(250, 244, 230),
        cloth=(96, 130, 158), cloth_dark=(60, 88, 116),
        cushion=(70, 104, 138), cushion_dark=(42, 68, 98),
        frame=(120, 146, 172), frame_deep=(64, 86, 112), accent=(70, 104, 140), accent2=CREAM),
    "blue": dict(
        bg=(26, 44, 126), bg_deep=(14, 24, 78), glow=(42, 74, 178), glow2=(64, 104, 216),
        cloth=(34, 84, 150), cloth_dark=(18, 50, 104),
        cushion=(52, 88, 196), cushion_dark=(26, 48, 122),
        frame=(32, 58, 164), frame_deep=(16, 28, 88), accent=GOLD, accent2=CREAM),
    "green": dict(
        bg=(16, 68, 56), bg_deep=(8, 42, 36), glow=(28, 104, 82), glow2=(44, 132, 100),
        cloth=(40, 106, 82), cloth_dark=(20, 68, 54),
        cushion=(152, 76, 48), cushion_dark=(100, 44, 28),
        frame=(24, 104, 78), frame_deep=(10, 50, 42), accent=GOLD, accent2=CREAM),
    "red": dict(
        bg=(92, 26, 36), bg_deep=(50, 12, 20), glow=(134, 38, 44), glow2=(170, 56, 44),
        cloth=(112, 32, 40), cloth_dark=(68, 16, 24),
        cushion=(64, 18, 38), cushion_dark=(36, 8, 20),
        frame=(126, 38, 42), frame_deep=(66, 14, 22), accent=GOLD, accent2=CREAM),
    "black": dict(
        bg=(38, 32, 50), bg_deep=(18, 14, 28), glow=(66, 52, 86), glow2=(90, 70, 112),
        cloth=(52, 42, 70), cloth_dark=(28, 20, 38),
        cushion=(46, 112, 114), cushion_dark=(22, 66, 72),
        frame=(60, 46, 82), frame_deep=(26, 18, 42), accent=GOLD, accent2=(198, 180, 224)),
    "null": dict(
        bg=(64, 40, 104), bg_deep=(34, 20, 64), glow=(96, 60, 142), glow2=(130, 84, 168),
        cloth=(214, 162, 46), cloth_dark=(150, 104, 22),
        cushion=(44, 124, 116), cushion_dark=(22, 74, 70),
        frame=(84, 50, 132), frame_deep=(38, 22, 72), accent=GOLD, accent2=CREAM),
    "royal": dict(
        bg=(92, 22, 34), bg_deep=(48, 8, 18), glow=(140, 34, 42), glow2=(178, 52, 44),
        cloth=(112, 30, 38), cloth_dark=(66, 14, 24),
        cushion=(56, 12, 32), cushion_dark=(30, 4, 16),
        frame=(112, 26, 38), frame_deep=(52, 8, 16), accent=GOLD, accent2=GOLD_LT),
}

# 卡面固定版式（300x420）
CARD_W, CARD_H = 300, 420
BAR_TOP = (10, 10, 290, 66)
BAR_BOT = (10, 354, 290, 410)
PANEL_X, PANEL_Y, PANEL_W, PANEL_H = 12, 70, 276, 280


# ---------------------------------------------------------------------------
# 几何 / 手绘助手
# ---------------------------------------------------------------------------
def rect_pts(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


def round_rect_pts(x0, y0, x1, y1, r, n=5):
    r = max(0.0, min(r, (x1 - x0) / 2.0, (y1 - y0) / 2.0))
    pts = []
    corners = [(x1 - r, y0 + r, -90), (x1 - r, y1 - r, 0), (x0 + r, y1 - r, 90), (x0 + r, y0 + r, 180)]
    for cx, cy, a0 in corners:
        for i in range(n + 1):
            a = math.radians(a0 + 90.0 * i / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def ellipse_pts(cx, cy, rx, ry, n=32, rot=0.0, a0=0.0, a1=TAU):
    full = abs((a1 - a0) - TAU) < 1e-6
    m = n if full else n + 1
    pts = []
    for i in range(m):
        t = a0 + (a1 - a0) * i / n
        pts.append((cx + rx * math.cos(t), cy + ry * math.sin(t)))
    if rot:
        pts = rot_pts(pts, cx, cy, rot)
    return pts


def circle_pts(cx, cy, r, n=24):
    return ellipse_pts(cx, cy, r, r, n=n)


def arc_pts(cx, cy, rx, ry, a0_deg, a1_deg, n=16):
    return ellipse_pts(cx, cy, rx, ry, n=n, a0=math.radians(a0_deg), a1=math.radians(a1_deg))


def rot_pts(pts, cx, cy, deg):
    if not deg:
        return [(x, y) for x, y in pts]
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    out = []
    for x, y in pts:
        dx, dy = x - cx, y - cy
        out.append((cx + dx * ca - dy * sa, cy + dx * sa + dy * ca))
    return out


def scale_about(pts, cx, cy, s):
    return [(cx + (x - cx) * s, cy + (y - cy) * s) for x, y in pts]


def loc(cx, cy, pts, rot=0.0):
    return rot_pts([(cx + x, cy + y) for x, y in pts], cx, cy, rot)


def diamond_pts(cx, cy, rx, ry):
    return [(cx, cy - ry), (cx + rx, cy), (cx, cy + ry), (cx - rx, cy)]


def star_pts(cx, cy, r_out, r_in, n=5, rot_deg=-90):
    pts = []
    for i in range(n * 2):
        a = math.radians(rot_deg + i * 180.0 / n)
        r = r_out if i % 2 == 0 else r_in
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def chaikin(pts, closed=True, iters=1):
    P = [tuple(p) for p in pts]
    for _ in range(iters):
        Q = []
        n = len(P)
        if closed:
            for i in range(n):
                a, b = P[i], P[(i + 1) % n]
                Q.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
                Q.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
        else:
            Q.append(P[0])
            for i in range(n - 1):
                a, b = P[i], P[i + 1]
                Q.append((a[0] * 0.75 + b[0] * 0.25, a[1] * 0.75 + b[1] * 0.25))
                Q.append((a[0] * 0.25 + b[0] * 0.75, a[1] * 0.25 + b[1] * 0.75))
            Q.append(P[-1])
        P = Q
    return P


def resample(pts, spacing, closed=False):
    P = [tuple(p) for p in pts] + ([tuple(pts[0])] if closed else [])
    dists = [0.0]
    for i in range(1, len(P)):
        dists.append(dists[-1] + math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1]))
    total = dists[-1]
    if total <= 0 or spacing <= 0:
        return [P[0]]
    n = max(1, int(round(total / spacing)))
    out = []
    count = n if closed else n + 1
    for k in range(count):
        d = (k / n) * total if closed else (k / (count - 1)) * total
        j = 1
        while j < len(dists) - 1 and dists[j] < d:
            j += 1
        seg = dists[j] - dists[j - 1]
        t = 0.0 if seg <= 0 else (d - dists[j - 1]) / seg
        out.append((P[j - 1][0] + (P[j][0] - P[j - 1][0]) * t,
                    P[j - 1][1] + (P[j][1] - P[j - 1][1]) * t))
    return out


def jitter_pts(pts, rng, amp, closed=True, step=20.0):
    if rng is None or amp <= 0:
        return [tuple(p) for p in pts]
    out = []
    n = len(pts)
    segs = n if closed else n - 1
    for i in range(segs):
        a = pts[i]
        b = pts[(i + 1) % n]
        dx, dy = b[0] - a[0], b[1] - a[1]
        L = math.hypot(dx, dy)
        if L < 1e-6:
            out.append((a[0], a[1]))
            continue
        k = max(1, int(L / step))
        nx, ny = -dy / L, dx / L
        for j in range(k):
            t = j / k
            off = rng.uniform(-amp, amp)
            out.append((a[0] + dx * t + nx * off, a[1] + dy * t + ny * off))
    if not closed:
        out.append((pts[-1][0], pts[-1][1]))
    return out


def point_in_poly(x, y, poly):
    inside = False
    n = len(poly)
    j = n - 1
    for i in range(n):
        xi, yi = poly[i]
        xj, yj = poly[j]
        if ((yi > y) != (yj > y)) and (x < (xj - xi) * (y - yi) / (yj - yi + 1e-12) + xi):
            inside = not inside
        j = i
    return inside


# ---------------------------------------------------------------------------
# Art 画布（超采样 + 手绘抖动 + 网点）
# ---------------------------------------------------------------------------
class Art:
    def __init__(self, w, h, scale=3, bg=(0, 0, 0, 0)):
        self.w, self.h, self.s = w, h, scale
        self.img = Image.new("RGBA", (w * scale, h * scale), bg)
        self.d = ImageDraw.Draw(self.img)

    def _sc(self, pts):
        s = self.s
        return [(x * s, y * s) for x, y in pts]

    def fill(self, pts, color, rng=None, jitter=0.6, closed=True):
        if rng is not None and jitter > 0:
            pts = jitter_pts(pts, rng, jitter, closed)
        if len(pts) >= 3:
            self.d.polygon(self._sc(pts), fill=color)

    def stroke(self, pts, width, color=INK, closed=False, rng=None, jitter=0.0, step=22.0):
        if rng is not None and jitter > 0:
            pts = jitter_pts(pts, rng, jitter, closed, step=step)
        sp = self._sc(pts)
        if closed and sp:
            sp = sp + [sp[0]]
        if len(sp) < 2:
            return
        w = max(1, int(round(width * self.s)))
        self.d.line(sp, fill=color, width=w, joint="curve")
        r = w / 2.0
        for x, y in sp:
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=color)

    def shape(self, pts, fill, ink=3.0, ink_col=INK, rng=None, jitter=0.8, ink_jitter=0.35, closed=True):
        sp = jitter_pts(pts, rng, jitter, closed) if (rng is not None and jitter > 0) else [tuple(p) for p in pts]
        if len(sp) >= 3:
            self.d.polygon(self._sc(sp), fill=fill)
        if ink and ink > 0:
            self.stroke(sp, ink, ink_col, closed=closed, rng=rng, jitter=ink_jitter)

    def ellipse(self, cx, cy, rx, ry, fill, ink=3.0, ink_col=INK, rng=None, rot=0.0, n=30, jitter=0.8, ink_jitter=0.35):
        pts = ellipse_pts(cx, cy, rx, ry, n=n, rot=rot)
        self.shape(pts, fill, ink=ink, ink_col=ink_col, rng=rng, jitter=jitter, ink_jitter=ink_jitter)
        return pts

    def dot(self, x, y, r, fill, ink=0.0, ink_col=INK, rng=None):
        if ink and ink > 0:
            self.ellipse(x, y, r + ink * 0.5, r + ink * 0.5, ink_col, ink=0, n=16, jitter=0, rng=None)
        self.ellipse(x, y, r, r, fill, ink=0, n=16, jitter=0.25 if rng is not None else 0, rng=rng)

    def halftone(self, poly_pts, color, spacing=6.0, r_max=2.6, r_min=0.6, rng=None, gradient="down", alpha=255):
        xs = [p[0] for p in poly_pts]
        ys = [p[1] for p in poly_pts]
        x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
        layer = Image.new("RGBA", self.img.size, (0, 0, 0, 0))
        ld = ImageDraw.Draw(layer)
        y = y0 + spacing * 0.5
        row = 0
        while y < y1:
            x = x0 + (spacing * 0.5 if row % 2 == 0 else spacing)
            while x < x1:
                if point_in_poly(x, y, poly_pts):
                    if gradient == "down":
                        t = (y - y0) / max(1e-6, (y1 - y0))
                    elif gradient == "up":
                        t = 1 - (y - y0) / max(1e-6, (y1 - y0))
                    else:
                        t = 0.5
                    r = r_min + (r_max - r_min) * t
                    if rng is not None:
                        r *= rng.uniform(0.82, 1.18)
                    cx, cy = x * self.s, y * self.s
                    rr = r * self.s
                    ld.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], fill=tuple(color) + (alpha,))
                x += spacing
            y += spacing * 0.866
            row += 1
        mask = Image.new("L", self.img.size, 0)
        ImageDraw.Draw(mask).polygon(self._sc(poly_pts), fill=255)
        r, g, b, al = layer.split()
        al = ImageChops.multiply(al, mask)
        layer = Image.merge("RGBA", (r, g, b, al))
        self.img.alpha_composite(layer)
        self.d = ImageDraw.Draw(self.img)


def fit_center(img, scale, ink_rgb=None):
    """把已有 RGBA 内容按比例缩小并居中，保证透明图 6–10% 安全边距。

    使用预乘 alpha（RGBa）缩放避免透明边缘发黑；ink_rgb 非 None 时强制 RGB 为单色。
    """
    w, h = img.size
    nw, nh = max(1, int(round(w * scale))), max(1, int(round(h * scale)))
    small = img.convert("RGBa").resize((nw, nh), Image.LANCZOS).convert("RGBA")
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.paste(small, ((w - nw) // 2, (h - nh) // 2), small)
    if ink_rgb is not None:
        alpha = out.getchannel("A")
        out = Image.new("RGBA", (w, h), tuple(ink_rgb) + (0,))
        out.putalpha(alpha)
    return out


def finalize(a, grain=0.0, seed=1, mottle=0.0, mask=None, icon=False, rgb=False):
    """缩回目标尺寸，叠加纸纹颗粒 / 低频斑驳；icon 模式输出纯 #141414 + alpha。"""
    img = a.img.resize((a.w, a.h), Image.LANCZOS)
    if icon:
        alpha = img.getchannel("A")
        out = Image.new("RGBA", img.size, INK + (0,))
        out.putalpha(alpha)
        return out
    if grain > 0 or mottle > 0:
        arr = np.asarray(img).astype(np.float32)
        h, w = arr.shape[:2]
        rng = np.random.default_rng(seed)
        noise = rng.normal(0.0, 1.0, (h, w)).astype(np.float32) * 0.72
        if mottle > 0:
            sw, sh = max(2, w // 14), max(2, h // 14)
            small = rng.normal(0.0, 1.0, (sh, sw)).astype(np.float32)
            up = np.asarray(Image.fromarray(small).resize((w, h), Image.BICUBIC))
            noise = noise + up * (mottle * 0.9)
        if mask is not None:
            noise = noise * mask
        if img.mode == "RGBA":
            alpha = arr[..., 3:4] / 255.0
            arr[..., :3] = np.clip(arr[..., :3] + noise[..., None] * grain * alpha, 0, 255)
        else:
            arr[..., :3] = np.clip(arr[..., :3] + noise[..., None] * grain, 0, 255)
        img = Image.fromarray(arr.astype(np.uint8), img.mode)
    if rgb:
        img = img.convert("RGB")
    return img


# ---------------------------------------------------------------------------
# 宝石切面
# ---------------------------------------------------------------------------
GEM_SHAPES = {
    "oct": dict(outer=[(-0.5, -1), (0.5, -1), (1, -0.5), (1, 0.5), (0.5, 1), (-0.5, 1), (-1, 0.5), (-1, -0.5)], inner=0.54),
    "emerald": dict(outer=[(-0.64, -1), (0.64, -1), (1, -0.66), (1, 0.66), (0.64, 1), (-0.64, 1), (-1, 0.66), (-1, -0.66)], inner=0.56),
    "round": dict(outer=circle_pts(0, 0, 1.0, n=16), inner=0.52),
    "pear": dict(outer=[(0, -1), (0.36, -0.76), (0.64, -0.2), (0.8, 0.36), (0.56, 0.86), (0, 1),
                        (-0.56, 0.86), (-0.8, 0.36), (-0.64, -0.2), (-0.36, -0.76)], inner=0.52),
    "hex": dict(outer=[(0, -1), (0.86, -0.5), (0.86, 0.5), (0, 1), (-0.86, 0.5), (-0.86, -0.5)], inner=0.52),
    "diamond": dict(outer=[(0, -1), (0.72, -0.45), (1, 0.05), (0.6, 0.7), (0, 1), (-0.6, 0.7), (-1, 0.05), (-0.72, -0.45)], inner=0.52),
}


def draw_gem(a, cx, cy, rx, ry, key, shape="oct", rot=0.0, ink=2.6, rng=None, ink_col=INK, glint=True, wobble=1.0):
    pal = GEM_PAL[key]
    geo = GEM_SHAPES[shape]
    outer = geo["outer"]
    inner = scale_about(outer, 0.0, 0.0, geo["inner"])

    def TR(pts):
        return rot_pts([(cx + x * rx, cy + y * ry) for x, y in pts], cx, cy, rot)

    O = TR(outer)
    I = TR(inner)
    j = wobble
    a.fill(O, pal["base"], rng=rng, jitter=0.5 * j)
    n = len(outer)
    la = math.radians(-135.0)
    for i in range(n):
        o1, o2 = outer[i], outer[(i + 1) % n]
        mx, my = (o1[0] + o2[0]) / 2.0, (o1[1] + o2[1]) / 2.0
        ang = math.atan2(my, mx)
        k = math.cos(ang - la)
        if k > 0.05:
            col = mix(pal["base"], pal["light"], min(0.95, k * 1.05))
        elif k < -0.05:
            t = min(0.95, -k * 1.05)
            col = mix(pal["base"], pal["dark"] if t < 0.55 else pal["deep"], t)
        else:
            col = pal["base"]
        a.fill(TR([o1, o2, inner[(i + 1) % n], inner[i]]), col, rng=rng, jitter=0.35 * j)
    a.fill(I, mix(pal["base"], pal["light"], 0.4), rng=rng, jitter=0.45 * j)
    inner_lw = max(1.0, ink * 0.42)
    for i in range(n):
        p1 = TR([outer[i]])[0]
        p2 = TR([inner[i]])[0]
        a.stroke([p1, p2], inner_lw, ink_col, rng=rng, jitter=0.2 * j)
    a.stroke(I, inner_lw, ink_col, closed=True, rng=rng, jitter=0.3 * j)
    a.stroke(O, ink, ink_col, closed=True, rng=rng, jitter=0.4 * j)
    if glint and rx >= 5:
        gx, gy = cx - rx * 0.34, cy - ry * 0.36
        gl = rot_pts([(gx, gy - ry * 0.22), (gx + rx * 0.10, gy), (gx, gy + ry * 0.16), (gx - rx * 0.10, gy)], cx, cy, rot)
        a.fill(gl, mix(pal["light"], CREAM, 0.65))


def draw_coin(a, cx, cy, r, rng, ink=2.4, rot=0.0):
    pal = GEM_PAL["gold"]
    a.ellipse(cx, cy + r * 0.06, r * 1.02, r * 0.98, pal["deep"], ink=ink, rng=rng, rot=rot, jitter=0.5)
    a.ellipse(cx, cy - r * 0.02, r * 0.9, r * 0.86, pal["base"], ink=ink * 0.8, rng=rng, rot=rot, jitter=0.5)
    a.shape(diamond_pts(cx, cy - r * 0.02, r * 0.34, r * 0.42), pal["dark"], ink=ink * 0.6, rng=rng, jitter=0.3)
    a.stroke(arc_pts(cx, cy - r * 0.02, r * 0.62, r * 0.6, 200, 265, n=8), ink * 0.5, pal["light"], rng=rng, jitter=0.2)


def draw_pearl(a, cx, cy, r, rng, ink=2.4):
    pal = GEM_PAL["pearl"]
    a.ellipse(cx, cy, r, r * 0.97, pal["base"], ink=0, rng=rng, jitter=0.4, n=24)
    a.stroke(arc_pts(cx, cy, r * 0.66, r * 0.64, 15, 140, n=12), r * 0.26, pal["dark"], rng=rng, jitter=0.3)
    a.stroke(arc_pts(cx, cy, r * 0.78, r * 0.76, 120, 195, n=8), r * 0.10, pal["accent"], rng=rng, jitter=0.2)
    a.ellipse(cx - r * 0.32, cy - r * 0.34, r * 0.22, r * 0.16, pal["light"], ink=0, rng=rng, rot=-25, n=12, jitter=0.2)
    a.dot(cx - r * 0.46, cy - r * 0.16, r * 0.07, pal["light"])
    a.stroke(circle_pts(cx, cy, r, 24), ink, INK, closed=True, rng=rng, jitter=0.35)


def sparkle(a, x, y, r, color, ink=0.0, rng=None):
    pts = [(x, y - r), (x + r * 0.26, y - r * 0.26), (x + r, y), (x + r * 0.26, y + r * 0.26),
           (x, y + r), (x - r * 0.26, y + r * 0.26), (x - r, y), (x - r * 0.26, y - r * 0.26)]
    a.fill(pts, color, rng=rng, jitter=0.25 if rng is not None else 0)
    if ink and ink > 0:
        a.stroke(pts, ink, INK, closed=True, rng=rng, jitter=0.3)


def bead_chain(a, pts, rng, bead_r=3.2, spacing=8.0, fill=GOLD, ink=1.3, closed=False, add_beads=True, highlight=True):
    a.stroke(pts, ink * 2.1, INK, closed=closed, rng=rng, jitter=0.25)
    a.stroke(pts, ink * 0.95, fill, closed=closed, rng=None, jitter=0)
    if add_beads:
        for (x, y) in resample(pts, spacing, closed=closed):
            a.ellipse(x, y, bead_r, bead_r, fill, ink=ink, rng=rng, n=12, jitter=0.25)
            if highlight:
                a.dot(x - bead_r * 0.32, y - bead_r * 0.32, bead_r * 0.3, mix(fill, CREAM, 0.75))


def draw_shaft(a, p0, p1, w, rng, color=GOLD, ink=3.0):
    dx, dy = p1[0] - p0[0], p1[1] - p0[1]
    L = math.hypot(dx, dy)
    nx, ny = -dy / L, dx / L
    quad = [(p0[0] + nx * w, p0[1] + ny * w), (p1[0] + nx * w, p1[1] + ny * w),
            (p1[0] - nx * w, p1[1] - ny * w), (p0[0] - nx * w, p0[1] - ny * w)]
    a.shape(quad, color, ink=ink, rng=rng, jitter=0.6, ink_jitter=0.35)
    a.stroke([(p0[0] + nx * w * 0.35, p0[1] + ny * w * 0.35), (p1[0] + nx * w * 0.35, p1[1] + ny * w * 0.35)],
             max(1.8, w * 0.35), mix(color, CREAM, 0.6), rng=rng, jitter=0.3)
    return dx, dy, nx, ny, L


# ---------------------------------------------------------------------------
# 场景部件
# ---------------------------------------------------------------------------
def cushion(a, cx, cy, rx, ry, col, rng, thickness=14, shadow=None, trim=GOLD, fringe=True, ink=3.0):
    dcol = mix(col, INK, 0.36)
    lcol = mix(col, CREAM, 0.3)
    if shadow:
        a.fill(ellipse_pts(cx + 4, cy + thickness + 4, rx * 1.04, ry * 0.95, n=36), shadow, rng=rng, jitter=1.2)
    a.fill(rect_pts(cx - rx, cy, cx + rx, cy + thickness), dcol, rng=rng, jitter=0.5)
    a.fill(ellipse_pts(cx, cy + thickness, rx, ry, n=36), dcol, rng=rng, jitter=1.0)
    a.stroke([(cx - rx * 0.72, cy + thickness * 0.5), (cx + rx * 0.7, cy + thickness * 0.5)],
             thickness * 0.3, mix(dcol, INK, 0.25), rng=rng, jitter=0.4)
    if fringe:
        for k in range(-7, 8):
            fx = cx + k * rx * 0.13
            fy = cy + thickness + ry * math.sqrt(max(0.0, 1 - (k * 0.13) ** 2)) * 0.98
            a.stroke([(fx, fy - 2), (fx, fy + 4)], 2.0, trim, rng=rng, jitter=0.3)
    top = ellipse_pts(cx, cy, rx, ry, n=40)
    a.fill(top, col, rng=rng, jitter=1.2)
    a.fill(ellipse_pts(cx - 3, cy - 1.5, rx * 0.82, ry * 0.72, n=36), lcol, rng=rng, jitter=0.9)
    crease = mix(col, INK, 0.5)
    for dx in (-0.55, 0.55):
        a.stroke([(cx, cy), (cx + dx * rx, cy - ry * 0.6)], 2.2, crease, rng=rng, jitter=0.4)
        a.stroke([(cx, cy), (cx + dx * rx, cy + ry * 0.55)], 2.2, crease, rng=rng, jitter=0.4)
    a.ellipse(cx, cy, 6.5, 5, trim, ink=2.0, rng=rng, n=16, jitter=0.3)
    a.stroke(top, ink, INK, closed=True, rng=rng, jitter=0.45)
    a.stroke(ellipse_pts(cx, cy + thickness, rx, ry, n=26, a0=0, a1=math.pi), ink, INK, rng=rng, jitter=0.4)
    a.stroke([(cx + rx, cy), (cx + rx, cy + thickness)], ink, INK, rng=rng, jitter=0.3)
    a.stroke([(cx - rx, cy), (cx - rx, cy + thickness)], ink, INK, rng=rng, jitter=0.3)
    for sx in (-1, 1):
        tx, ty = cx + sx * (rx + 1), cy + thickness * 0.45
        a.stroke([(tx, ty), (tx + sx * 8, ty + 3), (tx + sx * 7, ty + 13)], 3.2, INK, rng=rng, jitter=0.3)
        a.stroke([(tx, ty), (tx + sx * 8, ty + 3), (tx + sx * 7, ty + 13)], 1.6, trim, rng=rng, jitter=0.2)
        a.ellipse(tx + sx * 7, ty + 14, 4.5, 4.0, trim, ink=1.8, rng=rng, n=12, jitter=0.25)
        for k in (-3, 0, 3):
            a.stroke([(tx + sx * 7 + k, ty + 18), (tx + sx * 7 + k * 1.2, ty + 25)], 1.8, INK, rng=rng, jitter=0.2)


def draw_ring(a, cx, cy, rx, ry, band_w, key, hole_fill, rng, shape="oct", gem_r=(16, 18), band_col=GOLD, ink=3.0, rot=0.0):
    outer = ellipse_pts(cx, cy, rx, ry, n=40, rot=rot)
    inner = ellipse_pts(cx, cy, rx - band_w, ry - band_w * 0.92, n=36, rot=rot)
    a.shape(outer, band_col, ink=0, rng=rng, jitter=0.7)
    a.fill(inner, hole_fill, rng=rng, jitter=0.5)
    mid_rx, mid_ry = rx - band_w * 0.5, ry - band_w * 0.46
    a.stroke(arc_pts(cx, cy, mid_rx, mid_ry, 10, 110, n=14), band_w * 0.5, mix(band_col, INK, 0.34), rng=rng, jitter=0.25)
    a.stroke(arc_pts(cx, cy, mid_rx, mid_ry, 195, 255, n=10), band_w * 0.32, mix(band_col, CREAM, 0.65), rng=rng, jitter=0.2)
    a.stroke(outer, ink, INK, closed=True, rng=rng, jitter=0.4)
    a.stroke(inner, ink * 0.85, INK, closed=True, rng=rng, jitter=0.4)
    gx, gy = rot_pts([(cx, cy - ry + band_w * 0.25)], cx, cy, rot)[0]
    a.ellipse(gx, gy - gem_r[1] * 0.15, gem_r[0] * 1.28, gem_r[1] * 1.28, band_col, ink=ink * 0.85, rng=rng, n=28, jitter=0.5)
    gc_x, gc_y = gx, gy - gem_r[1] * 0.3
    draw_gem(a, gc_x, gc_y, gem_r[0], gem_r[1], key, shape=shape, rot=rot * 0.5, ink=ink * 0.9, rng=rng)
    for ang in (35, 145, 215, 325):
        ar = math.radians(ang)
        a.dot(gc_x + math.cos(ar) * gem_r[0] * 0.95, gc_y + math.sin(ar) * gem_r[1] * 0.95,
              max(2.0, ink * 0.9), band_col, ink=ink * 0.5, rng=rng)


def draw_bust(a, cx, cy, w, h, col, rng, ink=3.2, trim=GOLD):
    dcol = mix(col, INK, 0.32)
    lcol = mix(col, CREAM, 0.35)
    pts = [
        (cx - w * 0.17, cy - h * 0.5), (cx + w * 0.17, cy - h * 0.5),
        (cx + w * 0.20, cy - h * 0.28), (cx + w * 0.36, cy - h * 0.10),
        (cx + w * 0.47, cy + h * 0.06), (cx + w * 0.50, cy + h * 0.42),
        (cx + w * 0.34, cy + h * 0.5), (cx - w * 0.34, cy + h * 0.5),
        (cx - w * 0.50, cy + h * 0.42), (cx - w * 0.47, cy + h * 0.06),
        (cx - w * 0.36, cy - h * 0.10), (cx - w * 0.20, cy - h * 0.28),
    ]
    body = chaikin(pts, closed=True, iters=2)
    a.shape(body, col, ink=0, rng=rng, jitter=1.4)
    shade = chaikin([(cx + w * 0.18, cy - h * 0.30), (cx + w * 0.36, cy - h * 0.10), (cx + w * 0.47, cy + h * 0.06),
                     (cx + w * 0.50, cy + h * 0.42), (cx + w * 0.34, cy + h * 0.5), (cx + w * 0.2, cy + h * 0.48),
                     (cx + w * 0.26, cy + h * 0.2), (cx + w * 0.22, cy - h * 0.05)], closed=True, iters=2)
    a.fill(shade, dcol, rng=rng, jitter=1.0)
    a.stroke([(cx - w * 0.26, cy - h * 0.28), (cx - w * 0.38, cy), (cx - w * 0.40, cy + h * 0.34)], w * 0.08, lcol, rng=rng, jitter=0.8)
    a.ellipse(cx, cy - h * 0.5 + 2, w * 0.17, 6, lcol, ink=2.6, rng=rng)
    a.stroke([(cx - w * 0.5, cy + h * 0.42), (cx - w * 0.34, cy + h * 0.5), (cx + w * 0.34, cy + h * 0.5), (cx + w * 0.5, cy + h * 0.42)],
             3.0, trim, rng=rng, jitter=0.4)
    a.stroke(body, ink, INK, closed=True, rng=rng, jitter=0.5)


def draw_tiara(a, cx, cy, s, metal, key, rng, ink=3.0, trim=GOLD):
    def T(x, y):
        return (cx + x * s, cy + y * s)

    top = [(-86, 8), (-74, -22), (-68, -10), (-52, -50), (-40, -20), (-24, -68), (-12, -34), (0, -90),
           (12, -34), (24, -68), (40, -20), (52, -50), (68, -10), (74, -22), (86, 8)]
    bot = [(86, 22), (58, 30), (0, 34), (-58, 30), (-86, 22)]
    outline = [T(x, y) for x, y in top + bot]
    a.shape(outline, metal, ink=ink, rng=rng, jitter=0.8, ink_jitter=0.35)
    band = [T(x, y) for x, y in [(-86, 8), (0, 18), (86, 8), (86, 22), (58, 30), (0, 34), (-58, 30), (-86, 22)]]
    a.fill(band, mix(metal, INK, 0.22), rng=rng, jitter=0.6)
    a.stroke(outline, ink, INK, closed=True, rng=rng, jitter=0.4)
    a.stroke([T(-86, 8), T(-44, 14), T(0, 17), T(44, 14), T(86, 8)], 2.0, INK, rng=rng, jitter=0.3)
    for (x, y, rx, ry, shape) in [(0, -54, 11, 13, "round"), (-24, -46, 8, 9, "oct"), (24, -46, 8, 9, "oct"),
                                  (-52, -30, 6, 7, "oct"), (52, -30, 6, 7, "oct")]:
        gx, gy = T(x, y)
        a.ellipse(gx, gy, rx * s + 3, ry * s + 3, trim, ink=2.0, rng=rng, n=18, jitter=0.35)
        draw_gem(a, gx, gy, rx * s, ry * s, key, shape=shape, ink=2.2, rng=rng)
    for x in (-62, -32, 0, 32, 62):
        y = 8 + 10 * (1 - (x / 86.0) ** 2) + 5
        gx, gy = T(x, y)
        draw_gem(a, gx, gy, 6.5 * s, 7 * s, key, shape="round" if x == 0 else "oct", ink=2.0, rng=rng)
    for (x, y) in [(-74, -22), (-52, -50), (-24, -68), (0, -90), (24, -68), (52, -50), (74, -22)]:
        px, py = T(x, y - 4)
        a.ellipse(px, py, 5.2 * s, 5.2 * s, GOLD_LT, ink=2.2, rng=rng, n=14, jitter=0.3)
        a.dot(px - 1.5 * s, py - 1.5 * s, 1.4 * s, CREAM)


def draw_crown(a, cx, cy, w, h, key, rng, cap_col=(110, 28, 40), ink=3.2, cap=True):
    def T(x, y):
        return (cx + x, cy + y)

    half = w / 2.0
    if cap:
        cap_pts = [(-half * 0.9, -30), (-half * 0.72, -h * 0.52), (-half * 0.38, -h * 0.58), (-half * 0.1, -h * 0.84),
                   (0, -h * 0.9), (half * 0.1, -h * 0.84), (half * 0.38, -h * 0.58), (half * 0.72, -h * 0.52), (half * 0.9, -30)]
        cap_pts = chaikin(cap_pts, closed=True, iters=2)
        a.shape([T(x, y) for x, y in cap_pts], cap_col, ink=ink * 0.85, rng=rng, jitter=1.0, ink_jitter=0.35)
        a.stroke([T(-half * 0.4, -h * 0.5), T(-half * 0.2, -h * 0.62), T(-half * 0.05, -h * 0.76)], ink * 0.8,
                 mix(cap_col, CREAM, 0.4), rng=rng, jitter=0.4)
        a.stroke([T(half * 0.3, -h * 0.72), T(half * 0.5, -h * 0.58), T(half * 0.64, -h * 0.5)], ink * 0.7,
                 mix(cap_col, INK, 0.4), rng=rng, jitter=0.4)
    top = [(-half, -28), (-half, -h * 0.5), (-half * 0.68, -h * 0.33), (-half * 0.48, -h * 0.78), (-half * 0.2, -h * 0.36),
           (0, -h), (half * 0.2, -h * 0.36), (half * 0.48, -h * 0.78), (half * 0.68, -h * 0.33), (half, -h * 0.5), (half, -28)]
    gold = top + [(half, 0), (-half, 0)]
    a.shape([T(x, y) for x, y in gold], GOLD, ink=0, rng=rng, jitter=1.0)
    shade = [T(half * 0.18, -h * 0.40), T(half * 0.48, -h * 0.78), T(half * 0.68, -h * 0.33), T(half, -h * 0.5),
             T(half, -2), T(half * 0.2, -2), T(half * 0.26, -h * 0.18)]
    a.fill(shade, GOLD_DK, rng=rng, jitter=0.7)
    a.stroke([T(-half * 0.86, -h * 0.42), T(-half * 0.66, -h * 0.31), T(-half * 0.5, -h * 0.68)], ink * 1.4, GOLD_LT, rng=rng, jitter=0.4)
    a.stroke([T(x, y) for x, y in top], ink, INK, closed=False, rng=rng, jitter=0.45)
    a.stroke([T(-half, -28), T(-half, 0), T(half, 0), T(half, -28)], ink * 0.8, INK, rng=rng, jitter=0.3)
    band = round_rect_pts(cx - half, cy - 30, cx + half, cy + 1, 6, 4)
    a.shape(band, mix(GOLD, GOLD_LT, 0.25), ink=ink, rng=rng, jitter=0.7, ink_jitter=0.3)
    a.stroke([T(-half * 0.94, -8), T(0, -5), T(half * 0.94, -8)], 1.8, mix(GOLD, INK, 0.4), rng=rng, jitter=0.3)
    for gx, gr in [(-half * 0.55, 9), (0, 11), (half * 0.55, 9)]:
        a.ellipse(cx + gx, cy - 15, gr + 3, gr + 3, GOLD_DP, ink=1.8, rng=rng, n=16, jitter=0.3)
        draw_gem(a, cx + gx, cy - 15, gr, gr * 1.05, key, shape="oct", ink=2.2, rng=rng)
    for gx in (-half * 0.32, half * 0.32):
        draw_pearl(a, cx + gx, cy - 15, 5.5, rng, ink=1.8)
    for (x, y) in [(-half, -h * 0.5), (-half * 0.48, -h * 0.78), (0, -h * 1.0), (half * 0.48, -h * 0.78), (half, -h * 0.5)]:
        bx, by = T(x, y)
        a.ellipse(bx, by, 8, 8, GOLD_LT, ink=2.4, rng=rng, n=16, jitter=0.3)
        a.dot(bx - 2.5, by - 2.5, 2.6, CREAM)
        a.dot(bx + 2.5, by + 2.5, 2.0, GOLD_DK)


def open_lid(a, cx, bottom_y, top_y, w_bottom, w_top, outer_col, lining_col, trim_col, rng, ink=3.0):
    outer = [(cx - w_bottom / 2, bottom_y), (cx - w_top / 2, top_y), (cx + w_top / 2, top_y), (cx + w_bottom / 2, bottom_y)]
    a.shape(outer, outer_col, ink=ink, rng=rng, jitter=0.8)
    i = 9
    inner = [(cx - w_bottom / 2 + i, bottom_y - 4), (cx - w_top / 2 + i, top_y + i),
             (cx + w_top / 2 - i, top_y + i), (cx + w_bottom / 2 - i, bottom_y - 4)]
    a.shape(inner, lining_col, ink=ink * 0.8, rng=rng, jitter=0.7)
    mid_y = (top_y + bottom_y) / 2 + 6
    for dx in (-30, 0, 30):
        a.dot(cx + dx, mid_y + (6 if dx else -8), 3.0, mix(lining_col, INK, 0.45))
    a.stroke([(inner[0][0] + 8, inner[0][1] - 10), (inner[1][0] + 8, inner[1][1] + 10)], 2.2,
             mix(lining_col, CREAM, 0.35), rng=rng, jitter=0.4)


# ---------------------------------------------------------------------------
# 场景背景
# ---------------------------------------------------------------------------
def scene_bg(a, th, level, rng, null=False):
    W, H = PANEL_W, PANEL_H
    a.fill(rect_pts(0, 0, W, H), th["bg"], rng=rng, jitter=0)
    if null:
        dcol = mix(th["bg"], th["bg_deep"], 0.42)
        step = 46
        for row in range(-1, 9):
            for col in range(-1, 8):
                cx = col * step + (step if row % 2 else 0)
                cy = row * step * 0.62
                pts = [(cx, cy - step * 0.5), (cx + step * 0.5, cy), (cx, cy + step * 0.5), (cx - step * 0.5, cy)]
                if (row + col) % 2 == 0:
                    a.fill(pts, dcol, rng=rng, jitter=0.6)
        if level >= 2:
            conf = [(40, 80, "red"), (236, 92, "green"), (58, 150, "blue"), (224, 162, "red"),
                    (30, 200, "gold"), (250, 210, "blue"), (104, 70, "green"), (176, 76, "red")]
            for (x, y, k) in conf:
                a.shape(diamond_pts(x, y, 5.5, 7), GEM_PAL[k]["base"], ink=1.6, rng=rng, jitter=0.35)
    if level >= 2:
        n = 16
        for k in range(n):
            if k % 2 == 0:
                ang = k * TAU / n + 0.18
                ww = 0.06
                pts = [(138, 126), (138 + 330 * math.cos(ang - ww), 126 + 330 * math.sin(ang - ww)),
                       (138 + 330 * math.cos(ang + ww), 126 + 330 * math.sin(ang + ww))]
                a.fill(pts, th["glow2"])
    a.shape(ellipse_pts(138, 124, 114, 98, n=44), th["glow"], ink=0, rng=rng, jitter=2.0)
    a.halftone([(0, 0), (74, 0), (0, 96)], th["bg_deep"], spacing=6.0, r_max=2.8, r_min=0.6, rng=rng)
    a.halftone([(W, 0), (W - 74, 0), (W, 96)], th["bg_deep"], spacing=6.0, r_max=2.8, r_min=0.6, rng=rng)
    for (x, y, r, col) in [(36, 116, 5, th["accent2"]), (242, 122, 6, th["accent2"]),
                           (28, 176, 4, CREAM), (250, 186, 5, CREAM)]:
        sparkle(a, x, y, r, col, 1.2, rng)
    top = 224
    wave = [(0, top + 4), (30, top - 3), (64, top + 4), (98, top - 1), (132, top + 5),
            (166, top - 1), (200, top + 5), (236, top - 2), (276, top + 4)]
    a.fill(wave + [(W, H), (0, H)], th["cloth"], rng=rng, jitter=0.6)
    a.fill([(0, 268), (40, 260), (96, 270), (150, 262), (206, 272), (250, 262), (W, 268), (W, H), (0, H)],
           th["cloth_dark"], rng=rng, jitter=0.8)
    for (fx, fy, dx, dy) in [(30, top - 3, 8, 40), (98, top - 1, -6, 36), (166, top - 1, 7, 42), (236, top - 2, -7, 38)]:
        a.stroke([(fx, fy + 4), (fx + dx * 0.5, fy + dy * 0.5), (fx + dx, min(H - 6, fy + dy))], 2.4,
                 mix(th["cloth"], INK, 0.4), rng=rng, jitter=0.5)
    for (fx, fy) in [(64, top + 4), (132, top + 5), (200, top + 5)]:
        a.stroke([(fx, fy + 3), (fx + 6, fy + 18), (fx + 2, fy + 32)], 2.2, mix(th["cloth"], CREAM, 0.3), rng=rng, jitter=0.4)
    a.stroke(wave, 3.6, INK, rng=rng, jitter=0.4)
    a.halftone([(0, 250), (56, 250), (0, H)], th["cloth_dark"], spacing=5.6, r_max=3.2, r_min=0.7, rng=rng)
    a.halftone([(W, 250), (W - 56, 250), (W, H)], th["cloth_dark"], spacing=5.6, r_max=3.2, r_min=0.7, rng=rng)


# ---------------------------------------------------------------------------
# 18 套珠宝卡插画
# ---------------------------------------------------------------------------
def comp_red_l1(a, th, rng):
    cushion(a, 138, 230, 100, 23, th["cushion"], rng, thickness=15, shadow=darken(th["cloth"], 0.45))
    hole = mix(th["cushion"], CREAM, 0.3)
    draw_ring(a, 138, 172, 58, 52, 16, "red", hole, rng, shape="round", gem_r=(26, 28), ink=3.3)
    draw_gem(a, 74, 222, 12, 14, "red", shape="oct", rot=-15, ink=2.4, rng=rng)
    draw_gem(a, 204, 226, 10, 12, "red", shape="oct", rot=12, ink=2.4, rng=rng)
    sparkle(a, 82, 128, 10, CREAM, 1.6, rng)
    sparkle(a, 196, 108, 7, GOLD, 1.4, rng)
    sparkle(a, 214, 150, 4.5, CREAM, 0, rng)


def comp_green_l1(a, th, rng):
    cx, cy, rot = 138, 160, -4
    a.fill(ellipse_pts(cx + 6, 250, 78, 16, n=28), darken(th["cloth"], 0.5), rng=rng, jitter=1.2)
    card_pts = loc(cx, cy, round_rect_pts(-62, -76, 62, 80, 12, 6), rot)
    a.shape(card_pts, mix(CREAM, (232, 214, 176), 0.35), ink=3.2, rng=rng, jitter=1.0, ink_jitter=0.4)
    inner = loc(cx, cy, round_rect_pts(-53, -67, 53, 71, 9, 5), rot)
    a.stroke(inner, 1.8, mix(BROWN, CREAM, 0.25), closed=True, rng=rng, jitter=0.4)
    for (dx, dy) in [(-44, -59), (44, -59), (-44, 63), (44, 63)]:
        px, py = loc(cx, cy, [(dx, dy)], rot)[0]
        a.dot(px, py, 3.2, mix(th["cushion"], CREAM, 0.3), ink=1.4, rng=rng)
    chain = loc(cx, cy, [(-34, -70), (-28, -30), (-16, 4), (0, 20), (16, 4), (28, -30), (34, -70)], rot)
    bead_chain(a, chain, rng, bead_r=3.0, spacing=7.5, fill=GOLD, ink=1.25)
    for (dx, dy) in [(-16, 4), (16, 4)]:
        gx, gy = loc(cx, cy, [(dx, dy)], rot)[0]
        a.ellipse(gx, gy, 8.5, 8.5, GOLD_DP, ink=2.0, rng=rng, n=14, jitter=0.3)
        draw_gem(a, gx, gy, 6.0, 6.5, "green", shape="oct", ink=1.9, rng=rng)
    bail = loc(cx, cy, [(0, 22)], rot)[0]
    a.ellipse(bail[0], bail[1], 7, 7, GOLD, ink=2.0, rng=rng, n=14, jitter=0.3)
    pcenter = loc(cx, cy, [(0, 58)], rot)[0]
    a.ellipse(pcenter[0], pcenter[1], 26, 32, GOLD_DP, ink=2.8, rng=rng, n=26, jitter=0.5, rot=rot)
    draw_gem(a, pcenter[0], pcenter[1], 19, 25, "green", shape="emerald", rot=rot, ink=2.9, rng=rng)
    sparkle(a, 80, 116, 9, CREAM, 1.5, rng)
    sparkle(a, 198, 110, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 210, 190, 5, CREAM, 0, rng)


def comp_white_l1(a, th, rng):
    bar_y = 92
    for px in (84, 192):
        a.stroke([(px, bar_y + 2), (px, 244)], 8.0, INK, rng=rng, jitter=0.3)
        a.stroke([(px, bar_y + 2), (px, 244)], 4.4, GOLD, rng=rng, jitter=0.2)
        a.ellipse(px, 246, 14, 6, GOLD_DK, ink=2.4, rng=rng, n=16, jitter=0.3)
    a.stroke([(78, bar_y), (198, bar_y)], 8.4, INK, rng=rng, jitter=0.3)
    a.stroke([(78, bar_y), (198, bar_y)], 4.6, GOLD, rng=rng, jitter=0.2)
    for px in (78, 198):
        a.ellipse(px, bar_y, 7, 7, GOLD_LT, ink=2.2, rng=rng, n=14, jitter=0.3)
    for ex in (113, 163):
        draw_gem(a, ex, bar_y + 22, 9.5, 9.5, "white", shape="oct", rot=8, ink=2.5, rng=rng)
        bead_chain(a, [(ex, bar_y + 32), (ex, bar_y + 58)], rng, bead_r=2.6, spacing=7, fill=GOLD, ink=1.2)
        dcx, dcy = ex, bar_y + 92
        draw_gem(a, dcx, dcy, 24, 33, "gold", shape="pear", ink=2.4, rng=rng)
        draw_gem(a, dcx, dcy, 18, 26, "white", shape="pear", ink=2.7, rng=rng)
        a.dot(dcx, dcy + 34, 3.2, CREAM, ink=1.4, rng=rng)
    sparkle(a, 88, 126, 8, CREAM, 1.5, rng)
    sparkle(a, 194, 152, 7, CREAM, 1.4, rng)
    sparkle(a, 138, 112, 6, GOLD_LT, 1.2, rng)


def comp_black_l1(a, th, rng):
    cloth = rot_pts(round_rect_pts(58, 84, 218, 244, 20, 6), 138, 164, -3)
    a.fill(ellipse_pts(142, 252, 86, 16, n=30), darken(th["cloth"], 0.5), rng=rng, jitter=1.2)
    a.shape(cloth, th["cushion"], ink=3.2, rng=rng, jitter=1.4, ink_jitter=0.45)
    for (x0, y0, x1, y1) in [(84, 104, 96, 234), (196, 100, 188, 234)]:
        a.stroke([(x0, y0), (x1, y1)], 2.0, darken(th["cushion"], 0.35), rng=rng, jitter=0.6)
    cx, cy = 138, 160
    n = 14
    for k in range(n):
        ang = k * TAU / n + 0.12
        L = 56 if k % 2 == 0 else 44
        tip = (cx + math.cos(ang) * L, cy + math.sin(ang) * L)
        b1 = (cx + math.cos(ang - 0.17) * 22, cy + math.sin(ang - 0.17) * 22)
        b2 = (cx + math.cos(ang + 0.17) * 22, cy + math.sin(ang + 0.17) * 22)
        a.shape([b1, tip, b2], GOLD if k % 2 == 0 else GOLD_DK, ink=2.4, rng=rng, jitter=0.5, ink_jitter=0.3)
        if k % 2 == 0:
            a.dot(tip[0], tip[1], 4.6, GOLD_LT, ink=1.6, rng=rng)
    a.ellipse(cx, cy, 40, 44, GOLD, ink=2.8, rng=rng, n=30, jitter=0.5)
    draw_gem(a, cx, cy, 31, 35, "black", shape="round", rot=10, ink=2.9, rng=rng)
    draw_pearl(a, cx, cy - 54, 7, rng, ink=2.0)
    sparkle(a, 76, 118, 8, th["accent2"], 1.4, rng)
    sparkle(a, 200, 204, 7, GOLD_LT, 1.4, rng)


def comp_blue_l1(a, th, rng):
    cushion(a, 138, 230, 100, 23, th["cushion"], rng, thickness=15, shadow=darken(th["cloth"], 0.45))
    cx, cy, rx, ry = 138, 176, 64, 42
    inner_rx, inner_ry = rx - 20, ry - 18
    hole = mix(th["cushion"], CREAM, 0.3)
    outer = ellipse_pts(cx, cy, rx, ry, n=44)
    inner = ellipse_pts(cx, cy, inner_rx, inner_ry, n=36)
    a.shape(outer, GOLD, ink=0, rng=rng, jitter=0.7)
    a.fill(inner, hole, rng=rng, jitter=0.5)
    a.stroke(arc_pts(cx, cy, (rx + inner_rx) / 2, (ry + inner_ry) / 2, 8, 110, n=18), 8.0, GOLD_DK, rng=rng, jitter=0.3)
    a.stroke(arc_pts(cx, cy, (rx + inner_rx) / 2, (ry + inner_ry) / 2, 195, 255, n=12), 5.0, GOLD_LT, rng=rng, jitter=0.25)
    a.stroke(outer, 3.3, INK, closed=True, rng=rng, jitter=0.4)
    a.stroke(inner, 2.8, INK, closed=True, rng=rng, jitter=0.4)
    for ang_deg, gr in [(25, 8), (55, 9), (90, 14), (125, 9), (155, 8)]:
        ang = math.radians(ang_deg)
        gx = cx + math.cos(ang) * (rx + inner_rx) / 2
        gy = cy + math.sin(ang) * (ry + inner_ry) / 2
        a.ellipse(gx, gy, gr + 3.5, gr + 3.5, GOLD_DP, ink=1.8, rng=rng, n=16, jitter=0.3)
        draw_gem(a, gx, gy, gr, gr * 1.05, "blue", shape="oct", ink=2.2, rng=rng)
    draw_gem(a, cx - 30, cy - 25, 7, 8, "blue", shape="oct", ink=2.0, rng=rng)
    sparkle(a, 78, 122, 9, CREAM, 1.5, rng)
    sparkle(a, 202, 114, 7, GOLD_LT, 1.4, rng)


def comp_null_l1(a, th, rng):
    bx, by = 118, 168
    body = chaikin([(bx - 56, by - 8), (bx - 58, by + 34), (bx - 36, by + 68), (bx, by + 78), (bx + 36, by + 68),
                    (bx + 58, by + 34), (bx + 56, by - 8), (bx + 30, by - 34), (bx - 30, by - 34)], closed=True, iters=2)
    a.fill(ellipse_pts(bx + 8, by + 78, 70, 15, n=28), darken(th["cloth"], 0.45), rng=rng, jitter=1.2)
    ruffle = [(bx - 30, by - 34), (bx - 34, by - 52), (bx - 18, by - 46), (bx - 14, by - 62), (bx, by - 50),
              (bx + 14, by - 62), (bx + 18, by - 46), (bx + 34, by - 52), (bx + 30, by - 34)]
    a.shape(ruffle, mix(CREAM, (224, 196, 150), 0.35), ink=3.0, rng=rng, jitter=1.0, ink_jitter=0.35)
    a.shape(body, mix(CREAM, (226, 198, 152), 0.3), ink=3.2, rng=rng, jitter=1.4, ink_jitter=0.4)
    for (px, py, pr, key) in [(bx - 26, by + 20, 13, "red"), (bx + 22, by + 34, 15, "blue"), (bx + 2, by + 58, 10, "green")]:
        a.shape(diamond_pts(px, py, pr, pr * 1.2), GEM_PAL[key]["base"], ink=2.2, rng=rng, jitter=0.6)
    for (x0, y0, x1, y1) in [(bx - 42, by + 2, bx - 32, by + 8), (bx - 42, by + 2, bx - 34, by - 4)]:
        a.stroke([(x0, y0), (x1, y1)], 1.8, INK, rng=rng, jitter=0.3)
    a.stroke([(bx - 30, by - 32), (bx, by - 26), (bx + 30, by - 32)], 7.0, INK, rng=rng, jitter=0.3)
    a.stroke([(bx - 30, by - 32), (bx, by - 26), (bx + 30, by - 32)], 3.6, GOLD, rng=rng, jitter=0.2)
    a.stroke([(bx + 30, by - 32), (bx + 44, by - 22), (bx + 46, by - 12)], 3.0, INK, rng=rng, jitter=0.3)
    a.dot(bx + 46, by - 10, 4.5, GOLD, ink=1.6, rng=rng)
    pile = [(166, 232, 13, 15, "red", "oct", -10), (190, 220, 12, 14, "blue", "oct", 8),
            (214, 232, 11, 13, "green", "emerald", -6), (180, 244, 10, 12, "white", "oct", 5),
            (202, 244, 9, 11, "black", "hex", 0)]
    for gx, gy, grx, gry, key, shape, rot in pile:
        draw_gem(a, gx, gy, grx, gry, key, shape=shape, rot=rot, ink=2.2, rng=rng)
    draw_coin(a, 154, 248, 10, rng, ink=2.0)
    draw_pearl(a, 232, 244, 9, rng, ink=2.0)
    sparkle(a, 68, 116, 9, CREAM, 1.5, rng)
    sparkle(a, 212, 130, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 234, 174, 5, CREAM, 0, rng)


def comp_red_l2(a, th, rng):
    cushion(a, 138, 244, 104, 20, th["cushion"], rng, thickness=12, shadow=darken(th["cloth"], 0.45), fringe=False)
    bust_col = mix((232, 168, 150), CREAM, 0.15)
    draw_bust(a, 138, 162, 166, 170, bust_col, rng, trim=GOLD)
    s1 = [(90, 138), (102, 162), (120, 184), (138, 194), (156, 184), (174, 162), (186, 138)]
    s2 = [(104, 128), (116, 148), (138, 166), (160, 148), (172, 128)]
    bead_chain(a, s1, rng, bead_r=3.2, spacing=8.5, fill=GOLD, ink=1.3)
    bead_chain(a, s2, rng, bead_r=2.8, spacing=8.5, fill=mix(GOLD, CREAM, 0.3), ink=1.2)
    a.ellipse(138, 200, 8, 8, GOLD, ink=2.2, rng=rng, n=16, jitter=0.3)
    draw_gem(a, 138, 232, 27, 35, "gold", shape="pear", ink=2.4, rng=rng)
    draw_gem(a, 138, 232, 21, 28, "red", shape="pear", ink=2.8, rng=rng)
    for (gx, gy) in [(116, 180), (160, 180)]:
        a.ellipse(gx, gy, 8.5, 8.5, GOLD, ink=2.0, rng=rng, n=14, jitter=0.3)
        draw_gem(a, gx, gy, 6.5, 6.5, "red", shape="oct", ink=1.9, rng=rng)
    sparkle(a, 72, 108, 9, CREAM, 1.5, rng)
    sparkle(a, 206, 100, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 214, 190, 5, CREAM, 0, rng)


def comp_green_l2(a, th, rng):
    a.fill(ellipse_pts(144, 262, 86, 14, n=28), darken(th["cloth"], 0.48), rng=rng, jitter=1.2)
    open_lid(a, 138, 196, 96, 136, 120, GOLD_DP, (52, 140, 102), GOLD, rng, ink=3.2)
    a.fill(ellipse_pts(138, 196, 68, 16, n=30), (30, 50, 44), rng=rng, jitter=0.8)
    chain = [(98, 196), (104, 162), (122, 140), (138, 134), (154, 140), (172, 162), (178, 196)]
    bead_chain(a, chain, rng, bead_r=3.2, spacing=8.0, fill=GOLD, ink=1.3)
    a.ellipse(138, 150, 7, 7, GOLD, ink=2.0, rng=rng, n=14, jitter=0.25)
    draw_gem(a, 138, 182, 24, 30, "gold", shape="emerald", ink=2.4, rng=rng)
    draw_gem(a, 138, 182, 18, 24, "green", shape="emerald", ink=2.8, rng=rng)
    body = [(64, 200), (212, 200), (204, 260), (72, 260)]
    a.shape(body, (30, 78, 62), ink=3.4, rng=rng, jitter=0.9, ink_jitter=0.4)
    a.fill([(74, 208), (202, 208), (196, 230), (80, 230)], (42, 100, 78), rng=rng, jitter=0.6)
    a.stroke([(64, 200), (212, 200)], 8.0, INK, rng=rng, jitter=0.3)
    a.stroke([(65, 200), (211, 200)], 4.4, GOLD, rng=rng, jitter=0.2)
    for (x, y) in [(72, 260), (204, 260), (64, 200), (212, 200)]:
        a.dot(x, y, 5.5, GOLD, ink=1.9, rng=rng)
    a.ellipse(138, 244, 11, 13, GOLD, ink=2.2, rng=rng, n=16, jitter=0.3)
    a.dot(138, 244, 3.2, INK)
    draw_gem(a, 96, 196, 10, 11, "green", shape="oct", rot=-8, ink=2.2, rng=rng)
    draw_gem(a, 186, 194, 9, 10, "green", shape="oct", rot=10, ink=2.2, rng=rng)
    sparkle(a, 78, 126, 8, CREAM, 1.4, rng)
    sparkle(a, 204, 148, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 138, 96, 6, CREAM, 1.2, rng)


def comp_white_l2(a, th, rng):
    cushion(a, 138, 238, 106, 22, th["cushion"], rng, thickness=14, shadow=darken(th["cloth"], 0.45))
    draw_tiara(a, 138, 230, 1.0, (224, 230, 238), "white", rng, ink=3.0, trim=GOLD)
    draw_gem(a, 208, 246, 11, 13, "white", shape="oct", rot=10, ink=2.3, rng=rng)
    draw_gem(a, 66, 244, 9, 11, "white", shape="oct", rot=-12, ink=2.3, rng=rng)
    sparkle(a, 70, 120, 9, CREAM, 1.5, rng)
    sparkle(a, 212, 112, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 222, 174, 5, CREAM, 0, rng)


def comp_black_l2(a, th, rng):
    a.fill(ellipse_pts(142, 264, 72, 12, n=26), darken(th["cloth"], 0.5), rng=rng, jitter=1.0)
    open_lid(a, 138, 226, 140, 138, 126, GOLD_DP, th["cushion"], GOLD, rng, ink=3.2)
    hole = darken(th["cushion"], 0.55)
    a.fill(ellipse_pts(138, 228, 64, 14, n=28), hole, rng=rng, jitter=0.8)
    draw_ring(a, 114, 206, 30, 32, 9, "black", hole, rng, shape="oct", gem_r=(14, 15), ink=2.6)
    draw_ring(a, 166, 210, 27, 28, 8, "black", hole, rng, shape="oct", gem_r=(11, 12), ink=2.6)
    body = [(64, 226), (212, 226), (204, 268), (72, 268)]
    a.shape(body, (58, 40, 70), ink=3.4, rng=rng, jitter=0.9, ink_jitter=0.4)
    a.fill([(76, 236), (200, 236), (194, 256), (82, 256)], (86, 58, 100), rng=rng, jitter=0.6)
    a.stroke([(64, 226), (212, 226)], 8.0, INK, rng=rng, jitter=0.3)
    a.stroke([(65, 226), (211, 226)], 4.4, GOLD, rng=rng, jitter=0.2)
    for (x, y) in [(72, 268), (204, 268), (64, 226), (212, 226)]:
        a.dot(x, y, 5.5, GOLD, ink=1.9, rng=rng)
    a.ellipse(138, 250, 10, 12, GOLD, ink=2.2, rng=rng, n=16, jitter=0.3)
    a.dot(138, 250, 3.0, INK)
    sparkle(a, 76, 120, 8, th["accent2"], 1.4, rng)
    sparkle(a, 206, 150, 7, GOLD_LT, 1.3, rng)


def comp_blue_l2(a, th, rng):
    bar_y = 92
    a.stroke([(72, bar_y), (204, bar_y)], 9.0, INK, rng=rng, jitter=0.3)
    a.stroke([(72, bar_y), (204, bar_y)], 5.0, GOLD, rng=rng, jitter=0.2)
    for px in (80, 196):
        a.stroke([(px, bar_y + 2), (px, 250)], 8.0, INK, rng=rng, jitter=0.3)
        a.stroke([(px, bar_y + 2), (px, 250)], 4.2, GOLD, rng=rng, jitter=0.2)
        a.ellipse(px, 252, 14, 6, GOLD_DK, ink=2.4, rng=rng, n=16, jitter=0.3)
    for px in (72, 204):
        a.ellipse(px, bar_y, 7, 7, GOLD_LT, ink=2.4, rng=rng, n=14, jitter=0.3)
    for ex in (114, 162):
        a.ellipse(ex, bar_y + 16, 10, 10, GOLD, ink=2.4, rng=rng, n=16, jitter=0.3)
        draw_gem(a, ex, bar_y + 16, 7, 8, "blue", shape="oct", ink=2.2, rng=rng)
        for (sx, my, big) in [(-1, 56, False), (0, 70, True), (1, 56, False)]:
            start = (ex + sx * 4, bar_y + 26)
            end = (ex + sx * 12 if sx else ex, bar_y + 26 + my)
            bead_chain(a, [start, end], rng, bead_r=2.4, spacing=7, fill=GOLD, ink=1.15)
            if big:
                a.ellipse(end[0], end[1] + 14, 17, 21, GOLD_DP, ink=2.4, rng=rng, n=22, jitter=0.4)
                draw_gem(a, end[0], end[1] + 14, 13.5, 17.5, "blue", shape="pear", ink=2.5, rng=rng)
            else:
                a.ellipse(end[0], end[1] + 8, 9.5, 11, GOLD_DP, ink=2.2, rng=rng, n=16, jitter=0.3)
                draw_gem(a, end[0], end[1] + 8, 7, 8.5, "blue", shape="oct", ink=2.1, rng=rng)
    sparkle(a, 86, 150, 8, CREAM, 1.4, rng)
    sparkle(a, 190, 172, 7, GOLD_LT, 1.3, rng)
    sparkle(a, 228, 152, 5, CREAM, 0, rng)


def comp_null_l2(a, th, rng):
    left = chaikin([(86, 200), (68, 172), (55, 136), (58, 96), (73, 104), (84, 140), (100, 168), (121, 198)], closed=True, iters=2)
    center = chaikin([(116, 200), (106, 164), (112, 116), (128, 64), (142, 112), (150, 158), (161, 200)], closed=True, iters=2)
    right = chaikin([(157, 200), (180, 164), (205, 132), (216, 96), (219, 132), (202, 172), (192, 200)], closed=True, iters=2)
    a.shape(left, GEM_PAL["red"]["base"], ink=3.2, rng=rng, jitter=1.2, ink_jitter=0.4)
    a.shape(center, GOLD, ink=3.2, rng=rng, jitter=1.2, ink_jitter=0.4)
    a.shape(right, GEM_PAL["blue"]["base"], ink=3.2, rng=rng, jitter=1.2, ink_jitter=0.4)
    for (px, py, pr, col) in [(78, 156, 9, CREAM), (86, 182, 7, GEM_PAL["green"]["base"]),
                              (128, 116, 9, GEM_PAL["red"]["base"]), (128, 146, 7, CREAM),
                              (130, 176, 8, GEM_PAL["blue"]["base"]), (196, 156, 9, CREAM),
                              (190, 182, 7, GEM_PAL["green"]["base"])]:
        a.shape(diamond_pts(px, py, pr, pr * 1.15), col, ink=2.0, rng=rng, jitter=0.4, ink_jitter=0.3)
    for (bx, by) in [(57, 92), (128, 60), (217, 92)]:
        a.ellipse(bx, by, 11.5, 11.5, GOLD, ink=3.0, rng=rng, n=22, jitter=0.5)
        a.ellipse(bx - 3.5, by - 4, 4.0, 3.0, GOLD_LT, ink=0, rng=None, rot=-20, n=10)
        a.stroke([(bx - 5, by + 5), (bx + 5, by + 5)], 2.0, GOLD_DK, rng=rng, jitter=0.2)
        a.dot(bx, by + 10.5, 3.0, GOLD_DK, ink=1.6, rng=rng)
    band = round_rect_pts(82, 196, 194, 228, 10, 5)
    a.shape(band, mix(CREAM, GOLD_LT, 0.35), ink=3.3, rng=rng, jitter=0.8, ink_jitter=0.35)
    cols = [GEM_PAL["red"]["base"], GEM_PAL["blue"]["base"], GEM_PAL["green"]["base"], GEM_PAL["red"]["base"], GEM_PAL["blue"]["base"]]
    for i, gx in enumerate((100, 122, 144, 166, 178)):
        if i < 4:
            a.shape(diamond_pts(gx, 212, 6.5, 8), cols[i], ink=1.8, rng=rng, jitter=0.35, ink_jitter=0.25)
        else:
            draw_pearl(a, gx, 212, 5.0, rng, ink=1.6)
    for (gx, gy) in [(88, 202), (188, 202), (88, 222), (188, 222)]:
        a.dot(gx, gy, 2.6, GOLD_DK, ink=1.4, rng=rng)
    for (x, y, k, r) in [(40, 80, "red", 5), (228, 72, "green", 5), (230, 150, "red", 4.5), (44, 150, "blue", 4.5),
                         (104, 70, "green", 4), (160, 80, "red", 4), (238, 200, "gold", 4)]:
        a.shape(diamond_pts(x, y, r, r * 1.2), GEM_PAL[k]["base"], ink=1.6, rng=rng, jitter=0.4)
    sparkle(a, 84, 78, 8, CREAM, 1.4, rng)
    sparkle(a, 200, 110, 7, GOLD_LT, 1.3, rng)


def comp_red_l3(a, th, rng):
    cushion(a, 138, 240, 104, 20, th["cushion"], rng, thickness=14, shadow=darken(th["cloth"], 0.45))
    draw_crown(a, 138, 238, 176, 102, "red", rng, cap_col=(112, 28, 40), ink=3.2)
    draw_gem(a, 74, 250, 11, 13, "red", shape="oct", rot=-12, ink=2.3, rng=rng)
    draw_gem(a, 206, 250, 10, 12, "red", shape="oct", rot=10, ink=2.3, rng=rng)
    draw_pearl(a, 62, 232, 7, rng, ink=2.0)
    draw_pearl(a, 216, 230, 7, rng, ink=2.0)
    sparkle(a, 68, 132, 10, CREAM, 1.6, rng)
    sparkle(a, 214, 122, 9, GOLD_LT, 1.5, rng)
    sparkle(a, 224, 184, 5, CREAM, 0, rng)


def comp_green_l3(a, th, rng):
    cushion(a, 138, 244, 104, 20, th["cushion"], rng, thickness=12, shadow=darken(th["cloth"], 0.45), fringe=False)
    bust_col = mix((232, 220, 192), CREAM, 0.25)
    draw_bust(a, 138, 160, 170, 172, bust_col, rng, trim=GOLD)
    s1 = [(84, 140), (94, 164), (110, 186), (138, 200), (166, 186), (182, 164), (192, 140)]
    s2 = [(98, 128), (110, 150), (122, 166), (138, 174), (154, 166), (166, 150), (178, 128)]
    s3 = [(112, 118), (120, 132), (138, 144), (156, 132), (164, 118)]
    bead_chain(a, s1, rng, bead_r=3.4, spacing=8.5, fill=GOLD, ink=1.3)
    bead_chain(a, s2, rng, bead_r=3.2, spacing=8.5, fill=GOLD, ink=1.3)
    bead_chain(a, s3, rng, bead_r=2.8, spacing=8.5, fill=mix(GOLD, CREAM, 0.25), ink=1.2)
    for (gx, gy, grx, gry, shape) in [(138, 212, 21, 27, "emerald"), (104, 194, 13, 17, "pear"), (172, 194, 13, 17, "pear")]:
        a.ellipse(gx, gy, grx + 5, gry + 5, GOLD_DP, ink=2.4, rng=rng, n=24, jitter=0.4)
        draw_gem(a, gx, gy, grx, gry, "green", shape=shape, ink=2.7, rng=rng)
    for (gx, gy) in [(120, 180), (156, 180), (130, 160), (146, 160)]:
        a.ellipse(gx, gy, 6.5, 6.5, GOLD, ink=1.8, rng=rng, n=12, jitter=0.25)
        draw_gem(a, gx, gy, 4.5, 4.5, "green", shape="oct", ink=1.6, rng=rng)
    sparkle(a, 72, 112, 9, CREAM, 1.5, rng)
    sparkle(a, 208, 104, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 216, 196, 5, CREAM, 0, rng)


def comp_white_l3(a, th, rng):
    a.fill(ellipse_pts(144, 258, 92, 14, n=28), darken(th["cloth"], 0.48), rng=rng, jitter=1.0)
    board = chaikin([(48, 254), (46, 116), (58, 78), (96, 60), (138, 54), (180, 60), (218, 78), (230, 116), (228, 254)],
                    closed=True, iters=2)
    a.shape(board, (40, 86, 112), ink=3.4, rng=rng, jitter=1.2, ink_jitter=0.4)
    inner = chaikin([(60, 244), (58, 122), (68, 92), (100, 76), (138, 70), (176, 76), (208, 92), (218, 122), (216, 244)],
                    closed=True, iters=2)
    a.stroke(inner, 2.0, GOLD, closed=True, rng=rng, jitter=0.5)
    for (x, y) in [(60, 246), (216, 246), (52, 140), (224, 140)]:
        a.dot(x, y, 3.5, GOLD, ink=1.5, rng=rng)
    path = [(80, 100), (88, 138), (104, 172), (124, 190), (138, 196), (152, 190), (172, 172), (188, 138), (196, 100)]
    bead_chain(a, path, rng, bead_r=2.6, spacing=7.5, fill=mix(GOLD, CREAM, 0.35), ink=1.1)
    pts = resample(path, 15.0)
    n = len(pts)
    for i, (x, y) in enumerate(pts):
        t = 1 - abs((i / (n - 1)) * 2 - 1)
        if abs(x - 138) < 9 and y > 186:
            continue
        size = 5.0 + 8.0 * t
        a.ellipse(x, y, size + 2.5, size + 2.5, GOLD, ink=1.8, rng=rng, n=14, jitter=0.3)
        draw_gem(a, x, y, size, size * 1.1, "white", shape="round" if i % 2 else "oct", ink=2.0, rng=rng)
    a.ellipse(138, 200, 8, 8, GOLD, ink=2.2, rng=rng, n=16, jitter=0.3)
    draw_gem(a, 138, 232, 23, 30, "gold", shape="pear", ink=2.4, rng=rng)
    draw_gem(a, 138, 232, 17, 24, "white", shape="pear", ink=2.7, rng=rng)
    sparkle(a, 70, 100, 9, CREAM, 1.5, rng)
    sparkle(a, 208, 110, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 138, 90, 6, CREAM, 1.2, rng)
    sparkle(a, 216, 196, 5, CREAM, 0, rng)


def comp_black_l3(a, th, rng):
    a.fill(ellipse_pts(142, 254, 64, 14, n=28), darken(th["cloth"], 0.5), rng=rng, jitter=1.0)
    a.ellipse(138, 246, 54, 14, GOLD, ink=3.2, rng=rng, n=30, jitter=0.7)
    a.ellipse(138, 242, 44, 10, GOLD_LT, ink=2.0, rng=rng, n=24, jitter=0.5)
    a.ellipse(138, 257, 50, 8, GOLD_DK, ink=3.0, rng=rng, n=26, jitter=0.5)
    stem = [(129, 244), (131, 214), (127, 200), (149, 200), (145, 214), (147, 244)]
    a.shape(stem, GOLD, ink=3.0, rng=rng, jitter=0.6, ink_jitter=0.35)
    a.fill([(138, 204), (145, 214), (147, 244), (140, 246)], GOLD_DK, rng=rng, jitter=0.4)
    a.ellipse(138, 213, 15, 15, GOLD_DP, ink=2.4, rng=rng, n=20, jitter=0.4)
    draw_gem(a, 138, 213, 11, 11, "black", shape="round", ink=2.2, rng=rng)
    bowl = chaikin([(88, 120), (188, 120), (186, 150), (170, 182), (148, 198), (138, 204), (128, 198), (106, 182), (90, 150)],
                   closed=True, iters=2)
    a.shape(bowl, GOLD, ink=0, rng=rng, jitter=1.0)
    shade = chaikin([(140, 122), (188, 122), (186, 150), (170, 182), (148, 198), (140, 202), (160, 176), (172, 148), (170, 124)],
                    closed=True, iters=2)
    a.fill(shade, GOLD_DK, rng=rng, jitter=0.8)
    a.stroke([(104, 132), (98, 152), (106, 172), (118, 186)], 7.0, GOLD_LT, rng=rng, jitter=0.5)
    a.stroke(bowl, 3.2, INK, closed=True, rng=rng, jitter=0.45)
    rim = round_rect_pts(82, 104, 194, 132, 10, 5)
    a.shape(rim, mix(GOLD, GOLD_LT, 0.25), ink=3.2, rng=rng, jitter=0.7, ink_jitter=0.35)
    for gx, gr in [(102, 8), (138, 10), (174, 8)]:
        a.ellipse(gx, 118, gr + 3, gr + 3, GOLD_DP, ink=1.9, rng=rng, n=16, jitter=0.3)
        draw_gem(a, gx, 118, gr, gr, "black", shape="round", ink=2.1, rng=rng)
    for gx in (120, 156):
        draw_pearl(a, gx, 118, 4.5, rng, ink=1.6)
    a.ellipse(130, 162, 30, 34, GOLD_DP, ink=2.8, rng=rng, n=26, jitter=0.5)
    draw_gem(a, 130, 162, 23, 27, "black", shape="round", rot=8, ink=2.8, rng=rng)
    draw_gem(a, 160, 178, 9, 10, "black", shape="hex", ink=2.0, rng=rng)
    draw_gem(a, 98, 178, 8, 9, "black", shape="hex", ink=2.0, rng=rng)
    sparkle(a, 72, 108, 9, th["accent2"], 1.5, rng)
    sparkle(a, 210, 136, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 206, 206, 5, th["accent2"], 0, rng)


def comp_blue_l3(a, th, rng):
    cushion(a, 138, 246, 100, 20, th["cushion"], rng, thickness=12, shadow=darken(th["cloth"], 0.45))
    p0, p1 = (90, 250), (182, 118)
    dx, dy, nx, ny, L = draw_shaft(a, p0, p1, 7.0, rng, ink=3.2)
    a.ellipse(p0[0], p0[1] + 4, 13, 9, GOLD, ink=3.0, rng=rng, n=18, jitter=0.4, rot=-58)
    for t in (0.22, 0.46, 0.7):
        bx, by = p0[0] + dx * t, p0[1] + dy * t
        a.stroke([(bx + nx * 10, by + ny * 10), (bx - nx * 10, by - ny * 10)], 7.0, INK, rng=rng, jitter=0.3)
        a.stroke([(bx + nx * 10, by + ny * 10), (bx - nx * 10, by - ny * 10)], 4.0, th["accent"], rng=rng, jitter=0.2)
        a.ellipse(bx, by, 9, 9, GOLD_DP, ink=2.0, rng=rng, n=14, jitter=0.3)
        draw_gem(a, bx, by, 6.5, 6.5, "blue", shape="oct", ink=1.9, rng=rng)
    hx, hy = 190, 86
    a.ellipse(hx, hy, 36, 36, GOLD_DP, ink=3.2, rng=rng, n=30, jitter=0.5)
    a.ellipse(hx, hy, 30, 30, GOLD, ink=2.4, rng=rng, n=28, jitter=0.4)
    draw_gem(a, hx, hy, 26, 26, "blue", shape="oct", rot=12, ink=3.0, rng=rng)
    for ang_deg in range(0, 360, 60):
        ang = math.radians(ang_deg + 15)
        p1_ = (hx + math.cos(ang - 0.22) * 34, hy + math.sin(ang - 0.22) * 34)
        tip = (hx + math.cos(ang) * 27, hy + math.sin(ang) * 27)
        p2_ = (hx + math.cos(ang + 0.22) * 34, hy + math.sin(ang + 0.22) * 34)
        a.shape([p1_, tip, p2_], GOLD, ink=2.2, rng=rng, jitter=0.3, ink_jitter=0.25)
    a.stroke([(hx - 26, hy + 28), (hx - 40, hy + 58), (hx - 34, hy + 74)], 5.0, INK, rng=rng, jitter=0.4)
    a.stroke([(hx - 26, hy + 28), (hx - 40, hy + 58), (hx - 34, hy + 74)], 3.0, th["accent"], rng=rng, jitter=0.3)
    sparkle(a, 68, 110, 9, CREAM, 1.5, rng)
    sparkle(a, 224, 150, 7, GOLD_LT, 1.3, rng)
    sparkle(a, 58, 186, 5, CREAM, 0, rng)


def comp_null_l3(a, th, rng):
    a.fill(ellipse_pts(142, 264, 96, 14, n=28), darken(th["cloth"], 0.5), rng=rng, jitter=1.0)
    lid_outer = [(54, 182), (64, 108), (212, 108), (222, 182)]
    a.shape(lid_outer, (110, 62, 34), ink=3.4, rng=rng, jitter=1.0, ink_jitter=0.4)
    lid_in = [(68, 172), (76, 118), (200, 118), (208, 172)]
    a.shape(lid_in, (126, 36, 56), ink=2.6, rng=rng, jitter=0.8, ink_jitter=0.35)
    a.shape(diamond_pts(138, 146, 20, 24), GOLD, ink=2.2, rng=rng, jitter=0.5)
    a.shape(diamond_pts(138, 146, 10, 12), (126, 36, 56), ink=1.8, rng=rng, jitter=0.4)
    heap = [(96, 166, 15, 17, "red", "oct", -10), (132, 156, 17, 19, "blue", "oct", 6),
            (170, 162, 15, 17, "green", "emerald", -6), (112, 180, 13, 15, "white", "oct", 8),
            (150, 178, 14, 16, "gold", "oct", -8), (188, 178, 12, 14, "red", "oct", 10),
            (82, 184, 10, 12, "black", "hex", 0), (208, 168, 10, 12, "blue", "oct", 12)]
    for gx, gy, grx, gry, key, shape, rot in heap:
        draw_gem(a, gx, gy, grx, gry, key, shape=shape, rot=rot, ink=2.3, rng=rng)
    draw_coin(a, 120, 168, 11, rng, ink=2.1)
    draw_coin(a, 186, 158, 10, rng, ink=2.0)
    draw_pearl(a, 102, 152, 8, rng, ink=2.0)
    draw_pearl(a, 204, 188, 8, rng, ink=2.0)
    body = [(56, 186), (220, 186), (212, 250), (64, 250)]
    a.shape(body, (120, 68, 36), ink=3.4, rng=rng, jitter=0.9, ink_jitter=0.4)
    a.fill([(60, 192), (216, 192), (214, 204), (62, 204)], GOLD, rng=rng, jitter=0.5)
    a.stroke([(60, 198), (216, 198)], 2.0, mix(GOLD, INK, 0.4), rng=rng, jitter=0.3)
    for sx in (86, 190):
        a.fill([(sx, 204), (sx + 12, 204), (sx + 11, 248), (sx + 1, 248)], GOLD, rng=rng, jitter=0.5)
        a.stroke([(sx, 204), (sx + 1, 248)], 2.2, INK, rng=rng, jitter=0.3)
        a.stroke([(sx + 12, 204), (sx + 11, 248)], 2.2, INK, rng=rng, jitter=0.3)
        for dy in (212, 226, 240):
            a.dot(sx + 6, dy, 2.4, GOLD_DP, ink=1.2, rng=rng)
    a.ellipse(138, 214, 17, 18, GOLD, ink=2.6, rng=rng, n=22, jitter=0.4)
    a.ellipse(138, 211, 5, 5, INK, ink=0, rng=rng, n=12, jitter=0.2)
    a.fill([(135, 214), (141, 214), (143, 226), (133, 226)], INK, rng=rng, jitter=0.2)
    for (x0, y0, x1, y1) in [(100, 210, 100, 244), (170, 210, 172, 244), (114, 230, 126, 232), (152, 232, 166, 230)]:
        a.stroke([(x0, y0), (x1, y1)], 1.8, (74, 36, 18), rng=rng, jitter=0.5)
    for fx in (78, 198):
        a.ellipse(fx, 252, 12, 6, GOLD_DK, ink=2.4, rng=rng, n=14, jitter=0.3)
    for gx, gy, grx, gry, key, shape in [(72, 258, 10, 12, "blue", "oct"), (212, 258, 9, 11, "red", "oct"), (196, 266, 8, 9, "green", "oct")]:
        draw_gem(a, gx, gy, grx, gry, key, shape=shape, ink=2.2, rng=rng)
    sparkle(a, 76, 92, 9, CREAM, 1.5, rng)
    sparkle(a, 204, 86, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 228, 140, 5, CREAM, 0, rng)
    sparkle(a, 50, 150, 5, GOLD_LT, 0, rng)


# ---------------------------------------------------------------------------
# 4 张皇室卡插画（酒红 / 金 / 王冠 / 权杖 / 宝石）
# ---------------------------------------------------------------------------
def royal_crown(a, th, rng):
    dx, dy, nx, ny, L = draw_shaft(a, (212, 252), (150, 88), 5.0, rng, ink=2.8)
    a.ellipse(148, 80, 15, 15, GOLD, ink=2.8, rng=rng, n=20, jitter=0.4)
    draw_gem(a, 148, 80, 10, 11, "red", shape="oct", ink=2.2, rng=rng)
    t = 0.45
    bx, by = 212 + dx * t, 252 + dy * t
    a.stroke([(bx + nx * 9, by + ny * 9), (bx - nx * 9, by - ny * 9)], 6.0, INK, rng=rng, jitter=0.3)
    a.stroke([(bx + nx * 9, by + ny * 9), (bx - nx * 9, by - ny * 9)], 3.4, GOLD_DK, rng=rng, jitter=0.2)
    cushion(a, 138, 240, 104, 20, th["cushion"], rng, thickness=14, shadow=darken(th["cloth"], 0.45))
    draw_crown(a, 134, 238, 166, 98, "red", rng, cap_col=(132, 28, 40), ink=3.2)
    draw_gem(a, 74, 250, 10, 12, "red", shape="oct", rot=-10, ink=2.2, rng=rng)
    draw_gem(a, 204, 250, 9, 11, "red", shape="oct", rot=8, ink=2.2, rng=rng)
    sparkle(a, 68, 132, 9, CREAM, 1.5, rng)
    sparkle(a, 208, 124, 8, GOLD_LT, 1.4, rng)


def royal_scepter_orb(a, th, rng):
    cushion(a, 138, 244, 104, 20, th["cushion"], rng, thickness=12, shadow=darken(th["cloth"], 0.45))
    dx, dy, nx, ny, L = draw_shaft(a, (66, 250), (188, 104), 5.5, rng, ink=3.0)
    a.ellipse(191, 96, 19, 19, GOLD, ink=3.0, rng=rng, n=22, jitter=0.4)
    draw_gem(a, 191, 96, 13, 14, "red", shape="oct", rot=10, ink=2.4, rng=rng)
    for ang_deg in (200, 250, 300, 350):
        ang = math.radians(ang_deg)
        a.dot(191 + math.cos(ang) * 19, 96 + math.sin(ang) * 19, 4.0, GOLD_LT, ink=1.8, rng=rng)
    for t in (0.3, 0.62):
        bx, by = 66 + dx * t, 250 + dy * t
        a.stroke([(bx + nx * 10, by + ny * 10), (bx - nx * 10, by - ny * 10)], 7.0, INK, rng=rng, jitter=0.3)
        a.stroke([(bx + nx * 10, by + ny * 10), (bx - nx * 10, by - ny * 10)], 4.0, GOLD_DK, rng=rng, jitter=0.2)
    ox, oy, orr = 132, 192, 48
    a.ellipse(ox, oy, orr, orr, GOLD, ink=3.4, rng=rng, n=36, jitter=0.7)
    a.stroke(arc_pts(ox, oy, orr - 8, orr - 8, 15, 110, n=16), 12, GOLD_DK, rng=rng, jitter=0.4)
    a.stroke(arc_pts(ox, oy, orr - 12, orr - 12, 195, 255, n=10), 8, GOLD_LT, rng=rng, jitter=0.35)
    for pts in [[(ox - orr + 3, oy), (ox + orr - 3, oy)], [(ox, oy - orr + 3), (ox, oy + orr - 3)]]:
        a.stroke(pts, 9.0, INK, rng=rng, jitter=0.4)
        a.stroke(pts, 5.0, GOLD_DK, rng=rng, jitter=0.3)
    for (gx, gy) in [(ox, oy - 32), (ox - 32, oy), (ox + 32, oy), (ox, oy + 32)]:
        a.ellipse(gx, gy, 9.5, 9.5, GOLD_LT, ink=2.2, rng=rng, n=16, jitter=0.3)
        draw_gem(a, gx, gy, 6.5, 6.5, "red", shape="oct", ink=1.9, rng=rng)
    a.ellipse(ox, oy, 10, 10, GOLD_LT, ink=2.2, rng=rng, n=14, jitter=0.3)
    for pts in [[(ox, oy - orr - 2), (ox, oy - orr - 26)], [(ox - 9, oy - orr - 14), (ox + 9, oy - orr - 14)]]:
        a.stroke(pts, 9.5, INK, rng=rng, jitter=0.3)
        a.stroke(pts, 5.0, GOLD, rng=rng, jitter=0.2)
    draw_gem(a, ox, oy - orr - 14, 5.5, 6, "red", shape="oct", ink=1.8, rng=rng)
    sparkle(a, 68, 118, 9, CREAM, 1.5, rng)
    sparkle(a, 222, 146, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 60, 200, 5, CREAM, 0, rng)


def royal_seal(a, th, rng):
    for pts, col in [([(92, 196), (84, 268), (100, 258), (112, 270), (118, 204)], (150, 36, 46)),
                     ([(158, 204), (164, 270), (176, 258), (192, 268), (184, 196)], (112, 24, 34))]:
        a.shape(pts, col, ink=3.0, rng=rng, jitter=0.9, ink_jitter=0.35)
        sgn = 1 if pts[0][0] < 138 else -1
        a.stroke([(pts[0][0] + 7 * sgn, pts[0][1] + 10), (pts[1][0] + 7 * sgn, pts[1][1] - 12)], 2.2, GOLD, rng=rng, jitter=0.4)
    cx, cy = 138, 148
    a.ellipse(cx, cy, 80, 80, GOLD, ink=3.6, rng=rng, n=44, jitter=0.8)
    a.ellipse(cx, cy, 67, 67, mix(GOLD, GOLD_DK, 0.5), ink=2.4, rng=rng, n=40, jitter=0.6)
    for k in range(24):
        ang = k * TAU / 24
        a.dot(cx + math.cos(ang) * 73.5, cy + math.sin(ang) * 73.5, 2.8,
              GOLD_LT if k % 2 == 0 else GOLD_DK, ink=1.2, rng=rng)
    a.ellipse(cx, cy, 60, 60, (104, 24, 36), ink=2.8, rng=rng, n=38, jitter=0.6)
    cw = 72.0
    pts = [(cx - cw / 2, cy + 18), (cx - cw / 2, cy - 4), (cx - cw * 0.3, cy + 4), (cx - cw * 0.14, cy - 18),
           (cx, cy - 2), (cx + cw * 0.14, cy - 18), (cx + cw * 0.3, cy + 4), (cx + cw / 2, cy - 4), (cx + cw / 2, cy + 18)]
    a.shape(pts, GOLD, ink=2.8, rng=rng, jitter=0.6, ink_jitter=0.35)
    a.shape(round_rect_pts(cx - cw / 2 - 4, cy + 8, cx + cw / 2 + 4, cy + 24, 5, 4), mix(GOLD, GOLD_LT, 0.3),
            ink=2.6, rng=rng, jitter=0.5, ink_jitter=0.3)
    for gx, gr in [(cx - 18, 6), (cx, 7.5), (cx + 18, 6)]:
        a.ellipse(gx, cy + 16, gr + 2.4, gr + 2.4, GOLD_DP, ink=1.6, rng=rng, n=14, jitter=0.25)
        draw_gem(a, gx, cy + 16, gr, gr, "red", shape="oct", ink=1.8, rng=rng)
    for bx, by in [(cx - cw * 0.14, cy - 20), (cx + cw * 0.14, cy - 20), (cx - cw / 2, cy - 6), (cx + cw / 2, cy - 6)]:
        a.dot(bx, by, 4.2, GOLD_LT, ink=1.8, rng=rng)
    for ang_deg, key in [(45, "red"), (135, "red"), (225, "red"), (315, "red")]:
        ang = math.radians(ang_deg)
        gx, gy = cx + math.cos(ang) * 49, cy + math.sin(ang) * 49
        a.ellipse(gx, gy, 9, 9, GOLD, ink=2.0, rng=rng, n=14, jitter=0.3)
        draw_gem(a, gx, gy, 6.5, 6.5, key, shape="oct", ink=1.9, rng=rng)
    sparkle(a, 62, 96, 8, CREAM, 1.4, rng)
    sparkle(a, 210, 104, 7, GOLD_LT, 1.3, rng)
    sparkle(a, 222, 200, 5, CREAM, 0, rng)


def royal_mantle(a, th, rng):
    a.fill(ellipse_pts(142, 268, 84, 12, n=24), darken(th["cloth"], 0.5), rng=rng, jitter=1.0)
    cape = chaikin([(70, 262), (74, 208), (92, 176), (118, 160), (138, 154), (158, 160), (184, 176), (202, 208), (206, 262), (138, 270)],
                   closed=True, iters=2)
    a.shape(cape, (244, 238, 222), ink=3.4, rng=rng, jitter=1.2, ink_jitter=0.4)
    lining = chaikin([(112, 198), (138, 182), (164, 198), (180, 262), (138, 268), (96, 262)], closed=True, iters=1)
    a.shape(lining, (132, 28, 40), ink=2.8, rng=rng, jitter=0.9, ink_jitter=0.35)
    for (x, y) in [(86, 212), (94, 232), (82, 246), (190, 212), (182, 234), (194, 248), (100, 186), (176, 186)]:
        a.stroke([(x, y), (x + 4, y + 7), (x + 2, y + 13)], 4.0, INK, rng=rng, jitter=0.3)
        a.dot(x + 1, y - 1, 3.2, INK, rng=rng)
    for pts in [[(112, 198), (96, 262)], [(164, 198), (180, 262)]]:
        a.stroke(pts, 6.0, INK, rng=rng, jitter=0.4)
        a.stroke(pts, 3.2, GOLD, rng=rng, jitter=0.3)
    a.stroke([(76, 256), (108, 264), (138, 268), (170, 264), (200, 256)], 5.0, GOLD, rng=rng, jitter=0.4)
    draw_crown(a, 138, 186, 138, 82, "red", rng, cap_col=(132, 28, 40), ink=3.0)
    a.ellipse(138, 200, 14, 14, GOLD, ink=2.4, rng=rng, n=18, jitter=0.4)
    draw_gem(a, 138, 200, 9.5, 10, "red", shape="round", ink=2.0, rng=rng)
    sparkle(a, 68, 112, 9, CREAM, 1.5, rng)
    sparkle(a, 210, 106, 8, GOLD_LT, 1.4, rng)
    sparkle(a, 218, 196, 5, CREAM, 0, rng)


COMPOSITIONS = {
    ("red", 1): comp_red_l1, ("red", 2): comp_red_l2, ("red", 3): comp_red_l3,
    ("green", 1): comp_green_l1, ("green", 2): comp_green_l2, ("green", 3): comp_green_l3,
    ("white", 1): comp_white_l1, ("white", 2): comp_white_l2, ("white", 3): comp_white_l3,
    ("black", 1): comp_black_l1, ("black", 2): comp_black_l2, ("black", 3): comp_black_l3,
    ("blue", 1): comp_blue_l1, ("blue", 2): comp_blue_l2, ("blue", 3): comp_blue_l3,
    ("null", 1): comp_null_l1, ("null", 2): comp_null_l2, ("null", 3): comp_null_l3,
}
ROYAL_COMPS = [royal_crown, royal_scepter_orb, royal_seal, royal_mantle]


# ---------------------------------------------------------------------------
# 卡面装配
# ---------------------------------------------------------------------------
def draw_roman(a, text, cx, cy, height=13.5, width=2.8, color=INK, rng=None):
    cw = {"I": 4.5, "V": 9.5}
    gap = 3.0
    total = sum(cw[c] for c in text) + gap * (len(text) - 1)
    x = cx - total / 2
    for ch in text:
        w = cw[ch]
        if ch == "I":
            a.stroke([(x + w / 2, cy - height / 2), (x + w / 2, cy + height / 2)], width, color, rng=rng, jitter=0.25)
        else:
            a.stroke([(x, cy - height / 2), (x + w / 2, cy + height / 2), (x + w, cy - height / 2)], width, color, rng=rng, jitter=0.25)
        x += w + gap


def draw_plaque_crown(a, cx, cy, rng):
    w = 22.0
    top = [(-w / 2, 4), (-w / 2, -4), (-w * 0.26, 0.5), (0, -7.5), (w * 0.26, 0.5), (w / 2, -4), (w / 2, 4)]
    pts = [(cx + x, cy + y) for x, y in top]
    a.shape(pts, GOLD, ink=2.0, rng=rng, jitter=0.3, ink_jitter=0.2)
    for bx, by in [(cx - w / 2, cy - 4), (cx, cy - 7.5), (cx + w / 2, cy - 4)]:
        a.dot(bx, by, 1.8, GOLD_LT, ink=1.0, rng=rng)
    a.dot(cx - 4, cy + 1.5, 1.6, RED, ink=0.8, rng=rng)
    a.dot(cx + 4, cy + 1.5, 1.6, RED, ink=0.8, rng=rng)


def compose_card(theme, level, comp_fn, seed, royal=False, null=False):
    rng = random.Random(seed)
    card = Art(CARD_W, CARD_H, scale=3, bg=theme["bg_deep"])
    if royal:
        fc = theme["frame"]
    elif level == 1:
        fc = theme["frame"]
    elif level == 2:
        fc = GOLD
    else:
        fc = (214, 154, 16)
    # 方角外框 + 粗墨边
    card.shape(rect_pts(0, 0, CARD_W, CARD_H), fc, ink=4.5, rng=rng, jitter=0.0, ink_jitter=0.4)
    if level >= 2 or royal:
        card.stroke(round_rect_pts(6, 6, CARD_W - 6, CARD_H - 6, 13, 5), 2.0, GOLD if royal else INK,
                    closed=True, rng=rng, jitter=0.3)
    # 场景
    scene = Art(PANEL_W, PANEL_H, scale=3)
    scene_bg(scene, theme, level, rng, null=null)
    comp_fn(scene, theme, rng)
    ms = scene.s
    mask = Image.new("L", (PANEL_W * ms, PANEL_H * ms), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, PANEL_W * ms - 1, PANEL_H * ms - 1], radius=8 * ms, fill=255)
    card.img.paste(scene.img, (PANEL_X * ms, PANEL_Y * ms), mask)
    # 顶 / 底干净横栏（留给程序叠层）
    for (x0, y0, x1, y1) in (BAR_TOP, BAR_BOT):
        card.shape(round_rect_pts(x0, y0, x1, y1, 10, 6), BAR_COL, ink=3.2, rng=rng, jitter=0.5, ink_jitter=0.25)
    # 面板墨边
    card.stroke(round_rect_pts(PANEL_X, PANEL_Y, PANEL_X + PANEL_W, PANEL_Y + PANEL_H, 8, 6), 3.4, INK,
                closed=True, rng=rng, jitter=0.35)
    # 角饰
    if level >= 2 and not royal:
        for (x, y) in [(24, 82), (276, 82), (24, 338), (276, 338)]:
            card.dot(x, y, 3.4, GOLD_LT if level == 3 else GOLD, ink=1.8, rng=rng)
    if level == 3 or royal:
        for (sx, sy, cx0, cy0) in [(1, 1, 16, 74), (-1, 1, 284, 74), (1, -1, 16, 346), (-1, -1, 284, 346)]:
            for pts in ([(cx0, cy0), (cx0 + sx * 20, cy0)], [(cx0, cy0), (cx0, cy0 + sy * 20)]):
                card.stroke(pts, 6.6 if royal else 7.0, INK, rng=rng, jitter=0.25)
                card.stroke(pts, 3.2, GOLD, rng=rng, jitter=0.2)
            # 圆点放在角点，避免 L3/皇室角饰伸进顶/底留白横栏
            card.dot(cx0, cy0, 3.2, CREAM, ink=1.6, rng=rng)
    # 中央小牌：罗马数字 / 皇室王冠
    px0, py0, px1, py1 = 122, 72, 178, 98
    pfill = mix(CREAM, GOLD_LT, 0.45) if (level >= 2 or royal) else CREAM
    card.shape(round_rect_pts(px0, py0, px1, py1, 8, 5), pfill, ink=2.6, rng=rng, jitter=0.45, ink_jitter=0.25)
    card.stroke(round_rect_pts(px0 + 3, py0 + 3, px1 - 3, py1 - 3, 6, 4), 1.3, mix(theme["frame_deep"], INK, 0.2),
                closed=True, rng=rng, jitter=0.2)
    if royal:
        draw_plaque_crown(card, 150, 85, rng)
    else:
        draw_roman(card, "I" * level, 150, 85, height=13.5, width=2.8, rng=rng)
    # 纸纹颗粒（顶/底栏减弱）
    mask_g = np.ones((CARD_H, CARD_W), dtype=np.float32)
    mask_g[10:67, 10:291] = 0.42
    mask_g[353:411, 10:291] = 0.42
    img = finalize(card, grain=5.2, seed=seed + 777, mottle=0.55, mask=mask_g, rgb=True)
    return img


def make_base_card(key, seed):
    bonus, level = key
    th = THEMES[bonus]
    return compose_card(th, level, COMPOSITIONS[key], seed, royal=False, null=(bonus == "null"))


def make_royal_card(index, seed):
    return compose_card(THEMES["royal"], 2, ROYAL_COMPS[index - 1], seed, royal=True, null=False)


# ---------------------------------------------------------------------------
# 宝石精灵
# ---------------------------------------------------------------------------
def make_gem_image(key, seed):
    rng = random.Random(seed)
    a = Art(128, 128, scale=4)
    ink = 9.0
    if key == "white":
        R = 54.0
        cx, cy = 64.0, 62.0

        def P(pts):
            return rot_pts([(cx + x * R, cy + y * R) for x, y in pts], cx, cy, -8)

        pal = GEM_PAL["white"]
        girdle_l, girdle_r = (-0.88, -0.10), (0.88, -0.10)
        tab_l, tab_r = (-0.40, -0.78), (0.40, -0.78)
        tab_in_l, tab_in_r = (-0.62, -0.12), (0.62, -0.12)
        tip = (0.0, 0.98)
        outer = [tab_l, tab_r, girdle_r, tip, girdle_l]
        a.fill(P(outer), pal["base"], rng=rng, jitter=1.5)
        a.fill(P([tab_l, tab_r, tab_in_r, tab_in_l]), pal["light"], rng=rng, jitter=1.2)
        a.fill(P([girdle_l, tab_l, tab_in_l]), pal["dark"], rng=rng, jitter=1.2)
        a.fill(P([tab_r, girdle_r, tab_in_r]), mix(pal["base"], pal["light"], 0.55), rng=rng, jitter=1.2)
        a.fill(P([girdle_l, tab_in_l, tip]), mix(pal["base"], pal["dark"], 0.55), rng=rng, jitter=1.2)
        a.fill(P([tab_in_l, tab_in_r, tip]), pal["dark"], rng=rng, jitter=1.2)
        a.fill(P([girdle_r, tip, tab_in_r]), pal["deep"], rng=rng, jitter=1.2)
        for pts in [[tab_l, tab_in_l], [tab_r, tab_in_r], [girdle_l, tab_in_l], [girdle_r, tab_in_r],
                    [tab_in_l, tip], [tab_in_r, tip]]:
            a.stroke(P(pts), 4.0, INK, rng=rng, jitter=0.8)
        a.stroke(P(outer), ink, INK, closed=True, rng=rng, jitter=1.2)
        # 高光
        a.fill(P([(-0.24, -0.7), (0.1, -0.7), (0.02, -0.6), (-0.2, -0.58)]), CREAM, rng=rng, jitter=0.6)
        sparkle(a, 98, 28, 9, CREAM, 2.2, rng)
        sparkle(a, 30, 44, 6, GOLD_LT, 1.8, rng)
    elif key == "blue":
        draw_gem(a, 64, 64, 48, 48, "blue", shape="oct", rot=10, ink=ink, rng=rng, wobble=2.0)
        pal = GEM_PAL["blue"]
        a.fill([(44, 42), (58, 32), (64, 38), (48, 48)], mix(pal["light"], CREAM, 0.6), rng=rng, jitter=1.0)
        sparkle(a, 100, 28, 7, GOLD_LT, 2.0, rng)
    elif key == "green":
        draw_gem(a, 64, 64, 38, 51, "green", shape="emerald", rot=-5, ink=ink, rng=rng, wobble=2.0)
        pal = GEM_PAL["green"]
        a.fill(rot_pts([(46, 44), (58, 34), (62, 42), (50, 52)], 64, 64, -5), mix(pal["light"], CREAM, 0.55), rng=rng, jitter=1.0)
        sparkle(a, 100, 26, 7, CREAM, 2.0, rng)
    elif key == "red":
        draw_gem(a, 64, 64, 48, 50, "red", shape="round", rot=15, ink=ink, rng=rng, wobble=2.0)
        pal = GEM_PAL["red"]
        a.fill(rot_pts([(42, 44), (58, 33), (63, 40), (47, 51)], 64, 64, 15), mix(pal["light"], CREAM, 0.55), rng=rng, jitter=1.0)
        sparkle(a, 104, 30, 7, GOLD_LT, 2.0, rng)
    elif key == "black":
        draw_gem(a, 64, 64, 42, 50, "black", shape="hex", rot=8, ink=ink, rng=rng, wobble=2.0)
        pal = GEM_PAL["black"]
        a.stroke(rot_pts([(44, 48), (50, 36), (60, 30)], 64, 64, 8), 6.0, mix(pal["light"], CREAM, 0.35), rng=rng, jitter=0.8)
        a.fill(rot_pts([(70, 82), (80, 72), (82, 80), (74, 88)], 64, 64, 8), pal["accent"], rng=rng, jitter=0.8)
        sparkle(a, 102, 30, 7, (214, 200, 240), 2.0, rng)
    elif key == "gold":
        pal = GEM_PAL["gold"]
        draw_coin(a, 64, 64, 48, rng, ink=ink)
        a.ellipse(64, 62, 33, 32, GOLD, ink=4.0, rng=rng, n=28, jitter=0.9)
        a.shape(star_pts(64, 62, 19, 8), GOLD_DK, ink=3.6, rng=rng, jitter=0.7)
        a.stroke(arc_pts(64, 62, 38, 37, 205, 262, n=10), 7.0, GOLD_LT, rng=rng, jitter=0.7)
        sparkle(a, 100, 28, 8, GOLD_LT, 2.0, rng)
    elif key == "pearl":
        draw_pearl(a, 64, 64, 46, rng, ink=ink)
        a.stroke(arc_pts(64, 64, 30, 28, 205, 258, n=10), 6.0, CREAM, rng=rng, jitter=0.6)
        sparkle(a, 100, 30, 7, CREAM, 2.0, rng)
    img = finalize(a, grain=4.6, seed=seed + 99)
    return fit_center(img, 0.92)  # 留出约 6–8% 安全边距


# ---------------------------------------------------------------------------
# 图标（48x48，单色墨线）
# ---------------------------------------------------------------------------
def icon_extra_turn(a, rng):
    cx, cy, r = 24.0, 24.5, 13.8
    arc = ellipse_pts(cx, cy, r, r, n=32, a0=math.radians(-25), a1=math.radians(268))
    a.stroke(arc, 4.8, INK, rng=rng, jitter=0.22)
    ex, ey = cx + r * math.cos(math.radians(268)), cy + r * math.sin(math.radians(268))
    tip = (ex + 10.0, ey + 0.5)
    base1 = (ex - 2.2, ey - 5.8)
    base2 = (ex - 2.2, ey + 5.8)
    a.shape([tip, base1, base2], INK, ink=3.0, rng=rng, jitter=0.0, ink_jitter=0.0)
    tri = [(20.8, 18.2), (20.8, 30.8), (30.8, 24.5)]
    a.shape(tri, INK, ink=3.0, rng=rng, jitter=0.0, ink_jitter=0.0)


def icon_joker(a, rng):
    paths = [
        [(15.5, 30), (12.5, 25), (9.5, 20), (8.5, 14), (10.0, 10.5)],
        [(24, 30), (23.4, 24), (23.2, 18), (24.2, 13), (24.8, 9.8)],
        [(32.5, 30), (35.5, 25), (38.5, 20), (39.5, 14), (38.0, 10.5)],
    ]
    for p in paths:
        a.stroke(p, 4.6, INK, rng=rng, jitter=0.22)
    for (bx, by) in [(10.2, 7.4), (25.0, 6.6), (37.8, 7.4)]:
        a.ellipse(bx, by, 3.5, 3.5, INK, ink=0, rng=rng, n=12, jitter=0.2)
    band = round_rect_pts(11, 30, 37, 39, 4.5, 4)
    a.stroke(band, 3.8, INK, closed=True, rng=rng, jitter=0.2)
    for dx in (17.5, 24.0, 30.5):
        a.dot(dx, 34.5, 1.9, INK)


def icon_gain_token(a, rng):
    cx, rx, ry = 19.5, 12.8, 4.4
    top_y, bot_y = 25.0, 36.2
    a.stroke(ellipse_pts(cx, top_y, rx, ry, n=20), 3.8, INK, closed=True, rng=rng, jitter=0.2)
    a.stroke([(cx - rx, top_y), (cx - rx, bot_y)], 3.8, INK, rng=rng, jitter=0.2)
    a.stroke([(cx + rx, top_y), (cx + rx, bot_y)], 3.8, INK, rng=rng, jitter=0.2)
    a.stroke(ellipse_pts(cx, bot_y, rx, ry, n=14, a0=0, a1=math.pi), 3.8, INK, rng=rng, jitter=0.2)
    for yy in (top_y + 3.8, top_y + 7.6):
        a.stroke(ellipse_pts(cx, yy, rx, ry, n=12, a0=0, a1=math.pi), 3.2, INK, rng=rng, jitter=0.2)
    px, py = 36.0, 11.2
    a.stroke([(px - 6.2, py), (px + 6.2, py)], 4.8, INK, rng=rng, jitter=0.15)
    a.stroke([(px, py - 6.2), (px, py + 6.2)], 4.8, INK, rng=rng, jitter=0.15)


def icon_gain_privilege(a, rng):
    # 竖直卷轴：上下卷边 + 卷轴内卷 + 加号
    a.stroke([(11.5, 12.5), (11.5, 35.5)], 3.8, INK, rng=rng, jitter=0.15)
    a.stroke([(36.5, 12.5), (36.5, 35.5)], 3.8, INK, rng=rng, jitter=0.15)
    a.stroke(round_rect_pts(6.5, 7.0, 41.5, 15.5, 4.2, 4), 3.8, INK, closed=True, rng=rng, jitter=0.2)
    a.stroke(round_rect_pts(6.5, 32.5, 41.5, 41.0, 4.2, 4), 3.8, INK, closed=True, rng=rng, jitter=0.2)
    a.stroke(circle_pts(13.5, 11.25, 1.7, 10), 2.6, INK, closed=True, rng=rng, jitter=0.08)
    a.stroke(circle_pts(34.5, 36.75, 1.7, 10), 2.6, INK, closed=True, rng=rng, jitter=0.08)
    px, py = 24.0, 24.0
    a.stroke([(px - 6.2, py), (px + 6.2, py)], 4.4, INK, rng=rng, jitter=0.15)
    a.stroke([(px, py - 6.0), (px, py + 6.0)], 4.4, INK, rng=rng, jitter=0.15)


def icon_steal_token(a, rng):
    # 金币（右上）+ 伸出的手（左下，3 指 + 拇指）来够金币
    ccx, ccy, cr = 31.0, 15.0, 9.4
    a.stroke(circle_pts(ccx, ccy, cr, 24), 3.8, INK, closed=True, rng=rng, jitter=0.18)
    a.stroke(circle_pts(ccx, ccy, cr * 0.42, 16), 2.6, INK, closed=True, rng=rng, jitter=0.12)
    palm = round_rect_pts(9.0, 33.0, 30.0, 43.0, 4.5, 4)
    a.stroke(palm, 3.8, INK, closed=True, rng=rng, jitter=0.2)
    for (x0, y0, x1, y1) in [(13.0, 34.0, 12.0, 26.5), (19.0, 34.0, 18.2, 25.5), (25.0, 34.0, 24.6, 27.5)]:
        a.stroke([(x0, y0), (x1, y1)], 4.0, INK, rng=rng, jitter=0.12)
    a.stroke([(10.5, 37.5), (7.5, 33.0), (8.8, 28.8)], 4.0, INK, rng=rng, jitter=0.12)


ICONS = {
    "extra_turn": icon_extra_turn,
    "joker": icon_joker,
    "gain_token": icon_gain_token,
    "gain_privilege": icon_gain_privilege,
    "steal_token": icon_steal_token,
}
ICON_ZH = {
    "extra_turn": "再动",
    "joker": "万能",
    "gain_token": "拿筹码",
    "gain_privilege": "拿特权",
    "steal_token": "偷筹码",
}
GEM_ZH = {
    "white": "钻石", "blue": "蓝宝石", "green": "祖母绿", "red": "红宝石",
    "black": "黑玛瑙", "gold": "金块/金币", "pearl": "珍珠",
}


def make_icon_image(name, seed):
    rng = random.Random(seed)
    a = Art(48, 48, scale=4)
    ICONS[name](a, rng)
    return fit_center(finalize(a, icon=True), 0.88, ink_rgb=INK)  # 留出约 6% 安全边距


# ---------------------------------------------------------------------------
# Contact sheets
# ---------------------------------------------------------------------------
def load_font(size, bold=True):
    cands = ["C:/Windows/Fonts/msyhbd.ttc" if bold else "C:/Windows/Fonts/msyh.ttc",
             "C:/Windows/Fonts/arialbd.ttf", "C:/Windows/Fonts/arial.ttf"]
    for p in cands:
        try:
            return ImageFont.truetype(p, size)
        except Exception:
            continue
    return ImageFont.load_default()


def make_contact_gems():
    f_title = load_font(30, True)
    f_lab = load_font(15, True)
    f_small = load_font(13, False)
    W, H = 1240, 760
    img = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(img)
    d.text((28, 18), "SD 宝石贴图 · 7 种 · 128×128 透明 PNG（上：原尺寸 / 下：48–16px 小尺寸）", font=f_title, fill=INK)
    for i, key in enumerate(GEM_ORDER):
        x, y = 24 + i * 172, 76
        d.rounded_rectangle([x, y, x + 160, y + 250], radius=14, fill=CREAM, outline=INK, width=2)
        g = Image.open(GEM_DIR / f"{key}.png").convert("RGBA")
        img.paste(g, (x + 16, y + 14), g)
        d.text((x + 80, y + 158), f"{key}.png", font=f_lab, fill=INK, anchor="mm")
        d.text((x + 80, y + 186), GEM_ZH[key], font=f_small, fill=(80, 70, 60), anchor="mm")
        d.text((x + 80, y + 214), "128×128 RGBA", font=f_small, fill=(130, 120, 105), anchor="mm")
    py = 356
    d.text((28, py), "小尺寸检查：48 / 32 / 24 / 16 px（左：奶油底，右：深色底）", font=f_lab, fill=INK)
    sizes = [48, 32, 24, 16]
    for panel_i, bg in enumerate([CREAM, (38, 34, 44)]):
        px = 24 + panel_i * 608
        pw = 592
        d.rounded_rectangle([px, py + 30, px + pw, py + 30 + 4 * 54 + 40], radius=12, fill=bg, outline=INK, width=2)
        for r_i, sz in enumerate(sizes):
            yy = py + 40 + r_i * 54
            d.text((px + 12, yy + 24), f"{sz}px", font=f_small, fill=(INK if bg == CREAM else CREAM), anchor="lm")
            for j, key in enumerate(GEM_ORDER):
                g = Image.open(GEM_DIR / f"{key}.png").convert("RGBA").resize((sz, sz), Image.LANCZOS)
                xx = px + 70 + j * 74
                img.paste(g, (xx, int(yy + 24 - sz / 2)), g)
    img.save(DOC_ART / "contact-sd-gems.png")


def make_contact_icons():
    f_title = load_font(28, True)
    f_lab = load_font(15, True)
    f_small = load_font(13, False)
    W = 1180
    H = 664
    img = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(img)
    d.text((26, 16), "SD 能力图标 · 5 个 · 48×48 透明 PNG · 墨线单色 #141414", font=f_title, fill=INK)
    names = list(ICONS.keys())
    for i, name in enumerate(names):
        x, y = 24 + i * 230, 70
        d.rounded_rectangle([x, y, x + 214, y + 232], radius=14, fill=CREAM, outline=INK, width=2)
        ic = Image.open(ICON_DIR / f"sd_{name}.png").convert("RGBA")
        ic96 = ic.resize((96, 96), Image.LANCZOS)
        img.paste(ic96, (x + 59, y + 14), ic96)
        d.text((x + 107, y + 130), f"sd_{name}.png", font=f_lab, fill=INK, anchor="mm")
        d.text((x + 107, y + 158), ICON_ZH[name], font=f_small, fill=(80, 70, 60), anchor="mm")
        img.paste(ic, (x + 83, y + 170), ic)
    py = 320
    d.text((26, py), "小尺寸检查：48 / 36 / 24 / 16 px（左：奶油底，右：深色底）", font=f_lab, fill=INK)
    sizes = [48, 36, 24, 16]
    for panel_i, bg in enumerate([CREAM, (38, 34, 44)]):
        px = 24 + panel_i * 574
        pw = 558
        d.rounded_rectangle([px, py + 30, px + pw, py + 30 + 4 * 62 + 42], radius=12, fill=bg, outline=INK, width=2)
        for r_i, sz in enumerate(sizes):
            yy = py + 42 + r_i * 62
            d.text((px + 12, yy + 26), f"{sz}px", font=f_small, fill=(INK if bg == CREAM else CREAM), anchor="lm")
            for j, name in enumerate(names):
                ic = Image.open(ICON_DIR / f"sd_{name}.png").convert("RGBA").resize((sz, sz), Image.LANCZOS)
                xx = px + 76 + j * 94
                img.paste(ic, (xx, int(yy + 28 - sz / 2)), ic)
    img.save(DOC_ART / "contact-sd-icons.png")


BASE_ORDER = [(b, lv) for b in ("red", "green", "white", "black", "blue", "null") for lv in (1, 2, 3)]


def make_contact_cards(cards):
    f_title = load_font(26, True)
    f_lab = load_font(14, True)
    cols = 8
    tw, th = 160, 224
    gap_x, gap_y, lab_h = 14, 14, 22
    cw, ch = tw + gap_x, th + lab_h + gap_y
    margin = 20
    header = 66
    rows = 9
    W = margin * 2 + cols * cw - gap_x
    H = header + rows * ch + margin
    img = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(img)
    d.text((margin, 14), "SD 卡牌 71 张（Carte_1..4 皇室，Carte_5..71 珠宝）· 珠宝卡共用 18 套 bonus×level 底图", font=f_title, fill=INK)
    d.text((margin, 44), "缩略图 160×224（原图 300×420）；顶/底奶油色横栏为程序叠层留白", font=f_lab, fill=(105, 92, 76))
    card_map = {c["id"]: c for c in cards}
    labels = {}
    for i in range(1, 5):
        labels[f"Carte_{i}"] = f"皇室 {i}"
    for c in cards:
        labels[c["id"]] = f"{c['bonus'] or '万能'} · L{c['level']}"
    idx = 0
    for i in range(1, 72):
        cid = f"Carte_{i}"
        p = CARD_DIR / f"{cid}.png"
        if not p.exists():
            continue
        col, row = idx % cols, idx // cols
        x = margin + col * cw
        y = header + row * ch
        im = Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS)
        img.paste(im, (x, y))
        d.rectangle([x - 1, y - 1, x + tw, y + th], outline=INK, width=1)
        d.text((x + 2, y + th + 3), f"{cid} · {labels[cid]}", font=f_lab, fill=INK)
        idx += 1
    img.save(DOC_ART / "contact-sd-cards.png")


def make_contact_bases():
    f_title = load_font(26, True)
    f_lab = load_font(15, True)
    f_small = load_font(13, False)
    cols = 6
    cw, ch = 320, 462
    margin = 20
    header = 64
    rows = 4
    W = margin * 2 + cols * cw
    H = header + rows * ch + margin
    img = Image.new("RGB", (W, H), PAPER)
    d = ImageDraw.Draw(img)
    d.text((margin, 14), "SD 卡牌底图 22 套（18 套珠宝 bonus×level + 4 张皇室）· 原尺寸 300×420", font=f_title, fill=INK)
    names = [f"{b}_L{lv}.png" for b, lv in BASE_ORDER] + [f"royal_{i}.png" for i in range(1, 5)]
    for i, name in enumerate(names):
        col, row = i % cols, i // cols
        x = margin + col * cw
        y = header + row * ch
        p = BASES_DIR / name
        if not p.exists():
            continue
        im = Image.open(p).convert("RGB")
        img.paste(im, (x, y))
        d.text((x + 2, y + 424), name, font=f_lab, fill=INK)
        d.text((x + 150, y + 426), "皇室" if name.startswith("royal") else (name.split("_")[0] + " · L" + name.split("_L")[1][0]), font=f_small, fill=(105, 92, 76))
    img.save(DOC_ART / "contact-sd-cards-bases.png")


# ---------------------------------------------------------------------------
# 主流程 + 校验
# ---------------------------------------------------------------------------
def main():
    GEM_DIR.mkdir(parents=True, exist_ok=True)
    CARD_DIR.mkdir(parents=True, exist_ok=True)
    ICON_DIR.mkdir(parents=True, exist_ok=True)
    BASES_DIR.mkdir(parents=True, exist_ok=True)

    cards = json.loads(CARDS_JSON.read_text(encoding="utf-8"))
    assert len(cards) == 67, len(cards)
    assert [c["id"] for c in cards] == [f"Carte_{i}" for i in range(5, 72)]

    # 1) 宝石
    for i, key in enumerate(GEM_ORDER):
        img = make_gem_image(key, SEED + 100 + i * 7)
        img.save(GEM_DIR / f"{key}.png", optimize=True)
    print("gems:", sorted(p.name for p in GEM_DIR.glob("*.png")))

    # 2) 18 套珠宝底图 + 4 张皇室底图
    base_imgs = {}
    for i, key in enumerate(BASE_ORDER):
        img = make_base_card(key, SEED + 1000 + i * 37)
        base_imgs[key] = img
        img.save(BASES_DIR / f"{key[0]}_L{key[1]}.png", optimize=True)
    royal_imgs = {}
    for i in range(1, 5):
        img = make_royal_card(i, SEED + 5000 + i * 41)
        royal_imgs[i] = img
        img.save(BASES_DIR / f"royal_{i}.png", optimize=True)

    # 3) 写入 71 张卡面（珠宝卡按 bonus×level 复制底图）
    for i in range(1, 5):
        shutil.copyfile(BASES_DIR / f"royal_{i}.png", CARD_DIR / f"Carte_{i}.png")
    used = {}
    for c in cards:
        key = (c["bonus"] or "null", c["level"])
        assert key in base_imgs, key
        used.setdefault(key, []).append(c["id"])
        shutil.copyfile(BASES_DIR / f"{key[0]}_L{key[1]}.png", CARD_DIR / f"{c['id']}.png")

    # 4) 图标
    for i, name in enumerate(ICONS):
        img = make_icon_image(name, SEED + 9000 + i * 53)
        img.save(ICON_DIR / f"sd_{name}.png", optimize=True)

    # 5) Contact sheets
    make_contact_gems()
    make_contact_icons()
    make_contact_cards(cards)
    make_contact_bases()

    # 6) 校验
    gem_files = sorted(p.name for p in GEM_DIR.glob("*.png"))
    assert gem_files == sorted(f"{k}.png" for k in GEM_ORDER), gem_files
    for k in GEM_ORDER:
        im = Image.open(GEM_DIR / f"{k}.png")
        assert im.size == (128, 128) and im.mode == "RGBA", (k, im.size, im.mode)
    card_files = sorted(p.name for p in CARD_DIR.glob("Carte_*.png"))
    assert len(card_files) == 71, len(card_files)
    assert card_files == sorted(f"Carte_{i}.png" for i in range(1, 72)), card_files
    for i in range(1, 72):
        im = Image.open(CARD_DIR / f"Carte_{i}.png")
        assert im.size == (300, 420), (i, im.size)
    icon_files = sorted(p.name for p in ICON_DIR.glob("sd_*.png"))
    assert icon_files == sorted(f"sd_{n}.png" for n in ICONS), icon_files
    for n in ICONS:
        im = Image.open(ICON_DIR / f"sd_{n}.png")
        assert im.size == (48, 48) and im.mode == "RGBA", (n, im.size, im.mode)
        arr = np.asarray(im)
        opaque = arr[..., 3] > 0
        assert np.all(arr[..., :3][opaque] == np.array(INK, dtype=np.uint8)), n
        assert (arr[..., 3] == 0).any(), f"{n}: no transparency?"

    print("cards:", len(card_files), "royal:", 4, "jewel:", len(card_files) - 4)
    print("icons:", icon_files)
    # 7) 附加校验：安全边距 + 顶/底叠层横栏干净
    for k in GEM_ORDER:
        im = Image.open(GEM_DIR / f"{k}.png")
        bb = im.getchannel("A").getbbox()
        margins = (bb[0], bb[1], 128 - bb[2], 128 - bb[3])
        assert min(margins) >= 7, (k, margins)
    for n in ICONS:
        im = Image.open(ICON_DIR / f"sd_{n}.png")
        bb = im.getchannel("A").getbbox()
        margins = (bb[0], bb[1], 48 - bb[2], 48 - bb[3])
        assert min(margins) >= 2, (n, margins)
    bar_bad = []
    for i in range(1, 72):
        arr = np.asarray(Image.open(CARD_DIR / f"Carte_{i}.png").convert("RGB")).astype(np.int16)
        for (x0, y0, x1, y1) in ((22, 20, 278, 56), (22, 364, 278, 400)):
            dev = int(np.abs(arr[y0:y1, x0:x1] - np.array(BAR_COL, dtype=np.int16)).max())
            if dev > 24:
                bar_bad.append((i, dev))
    assert not bar_bad, bar_bad
    uniq = {c for c in (p.read_bytes() for p in CARD_DIR.glob("Carte_*.png"))}
    assert len(uniq) == 22, len(uniq)
    print("margins & clean bars: OK; unique card images:", len(uniq))
    lv = {}
    for c in cards:
        lv.setdefault(c["level"], 0)
        lv[c["level"]] += 1
    print("jewel levels:", {k: lv[k] for k in sorted(lv)})
    print("base sets used:")
    for b, l in BASE_ORDER:
        print(f"  {b:5s} L{l}: {len(used.get((b, l), []))} cards -> {', '.join(used.get((b, l), []))}")
    for name in ("contact-sd-gems.png", "contact-sd-cards.png", "contact-sd-cards-bases.png", "contact-sd-icons.png"):
        p = DOC_ART / name
        print("contact:", p, p.stat().st_size, "bytes")
    print("OK")


if __name__ == "__main__":
    main()
