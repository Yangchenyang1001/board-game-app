#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate 36 MA athlete avatars (512x512) + 36 tokens (64x64) + contact sheet.

Style: 1930s rubber-hose cartoon x wild-collage poster.
Run (from anywhere):
    python generate_ma.py
    python generate_ma.py --only alchemist,banana
    python generate_ma.py --no-contact
Outputs:
    project/app/assets/art/athletes/<id>.png
    project/app/assets/art/athletes/token_<id>.png
    docs/05-design/art/contact-ma.png
Fixed seed -> deterministic reruns. All art is procedural (Pillow + numpy).
"""
from __future__ import annotations

import argparse
import json
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ART_DIR = Path(__file__).resolve().parent
ROOT = ART_DIR.parents[2]
OUT_DIR = ROOT / "project" / "app" / "assets" / "art" / "athletes"
JSON_PATH = ROOT / "project" / "app" / "assets" / "rules" / "magical_athlete" / "athletes.json"
SHEET_PATH = ART_DIR / "contact-ma.png"
BASE_SEED = 1930

# ----------------------------------------------------------------------------
# palette (shared STYLE palette + close relatives)
# ----------------------------------------------------------------------------
PAL = {
    "ink": (20, 20, 20),
    "ink_soft": (43, 38, 32),
    "cream": (251, 247, 236),
    "paper": (247, 242, 230),
    "white": (255, 255, 255),
    "orange": (255, 90, 26),
    "accent": (204, 62, 10),
    "yellow": (255, 210, 30),
    "yellow_deep": (242, 190, 8),
    "red": (230, 57, 46),
    "blue": (31, 68, 217),
    "blue_deep": (23, 54, 184),
    "green": (47, 125, 91),
    "teal": (29, 138, 138),
    "skin": (242, 181, 139),
    "tan": (201, 122, 74),
    "umber": (140, 75, 46),
    "brown": (107, 74, 47),
    "burgundy": (122, 46, 46),
    "grey": (154, 154, 154),
    "silver": (201, 192, 174),
    "pink": (242, 147, 168),
    "rose": (232, 93, 122),
    "purple": (123, 75, 183),
    "violet": (91, 46, 143),
    "mint": (154, 219, 192),
    "sky": (143, 199, 234),
    "lime": (168, 216, 78),
    "navy": (27, 42, 107),
    "teal_deep": (17, 96, 100),
    "mouth": (92, 24, 24),
}


def C(c):
    if c is None:
        return None
    if isinstance(c, str):
        return (*PAL[c], 255)
    if len(c) == 3:
        return (*c, 255)
    return tuple(c)


INK = PAL["ink"]


def mix(a, b, t):
    a, b = C(a), C(b)
    return tuple(int(round(a[i] * (1 - t) + b[i] * t)) for i in range(3)) + (255,)


def light(c, t=0.3):
    return mix(c, "cream", t)


def dark(c, t=0.3):
    return mix(c, "ink", t)


# ----------------------------------------------------------------------------
# geometry helpers
# ----------------------------------------------------------------------------
def shift(pts, dx, dy):
    return [(x + dx, y + dy) for x, y in pts]


def rot_pt(x, y, cx, cy, a):
    dx, dy = x - cx, y - cy
    return (cx + dx * math.cos(a) - dy * math.sin(a), cy + dx * math.sin(a) + dy * math.cos(a))


def smooth(pts, n=12):
    """Catmull-Rom through pts -> dense polyline."""
    if len(pts) < 3:
        return list(pts)
    P = [pts[0]] + list(pts) + [pts[-1]]
    out = []
    for i in range(1, len(P) - 2):
        p0, p1, p2, p3 = P[i - 1], P[i], P[i + 1], P[i + 2]
        for j in range(n):
            t = j / n
            t2, t3 = t * t, t * t * t
            x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
            y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
            out.append((x, y))
    out.append(pts[-1])
    return out


def ellipse_pts(cx, cy, rx, ry, rot=0.0, n=32, a0=0.0, a1=2 * math.pi):
    full = abs((a1 - a0) - 2 * math.pi) < 1e-6
    pts = []
    div = n if full else max(1, n - 1)
    for i in range(n):
        t = a0 + (a1 - a0) * i / div
        x, y = rx * math.cos(t), ry * math.sin(t)
        if rot:
            x, y = x * math.cos(rot) - y * math.sin(rot), x * math.sin(rot) + y * math.cos(rot)
        pts.append((cx + x, cy + y))
    return pts


def blob_pts(cx, cy, rx, ry, wobble=0.05, n=24, rng=None, phase=0.0):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        k = 1.0 + wobble * math.sin(3 * t + phase) + wobble * 0.5 * math.sin(5 * t + phase * 2)
        if rng is not None:
            k += rng.uniform(-wobble * 0.35, wobble * 0.35)
        pts.append((cx + rx * k * math.cos(t), cy + ry * k * math.sin(t)))
    return pts


def star_pts(cx, cy, ro, ri, n, rot=0.0):
    pts = []
    for i in range(2 * n):
        rr = ro if i % 2 == 0 else ri
        a = rot + math.pi * i / n
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return pts


def heart_pts(cx, cy, s, rot=0.0, n=28):
    pts = []
    for i in range(n):
        t = 2 * math.pi * i / n
        x = 16 * math.sin(t) ** 3
        y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
        x, y = x * s / 16.0, y * s / 16.0
        if rot:
            x, y = x * math.cos(rot) - y * math.sin(rot), x * math.sin(rot) + y * math.cos(rot)
        pts.append((cx + x, cy + y))
    return pts


def torn_rect(cx, cy, hw, hh, rot=0.0, rng=None, jag=4.0, n=10):
    corners = [(-hw, -hh), (hw, -hh), (hw, hh), (-hw, hh)]
    pts = []
    for i in range(4):
        x0, y0 = corners[i]
        x1, y1 = corners[(i + 1) % 4]
        for k in range(n):
            t = k / n
            x = x0 + (x1 - x0) * t
            y = y0 + (y1 - y0) * t
            if rng is not None and k > 0:
                x += rng.uniform(-jag, jag)
                y += rng.uniform(-jag, jag)
            pts.append((cx + x * math.cos(rot) - y * math.sin(rot), cy + x * math.sin(rot) + y * math.cos(rot)))
    return pts


# ----------------------------------------------------------------------------
# drawing context: draws in 512x512 avatar coordinates via (ox, oy, s)
# ----------------------------------------------------------------------------
class Art:
    def __init__(self, size, ox=0.0, oy=0.0, s=1.0, seed=0):
        self.img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)
        self.ox, self.oy, self.s = ox, oy, s
        self.size = size
        self.rng = random.Random(seed)

    def P(self, x, y):
        return (self.ox + x * self.s, self.oy + y * self.s)

    def L(self, w):
        return max(1, int(round(w * self.s)))

    def ellipse(self, cx, cy, rx, ry, fill=None, outline=None, lw=8, rot=0.0):
        if rot:
            self.poly(ellipse_pts(cx, cy, rx, ry, rot), fill=fill, outline=outline, lw=lw)
            return
        x, y = self.P(cx, cy)
        ax, ay = rx * self.s, ry * self.s
        self.d.ellipse(
            [x - ax, y - ay, x + ax, y + ay],
            fill=C(fill),
            outline=C(outline),
            width=self.L(lw) if outline is not None else 0,
        )

    def circle(self, cx, cy, r, fill=None, outline=None, lw=8):
        self.ellipse(cx, cy, r, r, fill=fill, outline=outline, lw=lw)

    def poly(self, pts, fill=None, outline=None, lw=8):
        pp = [self.P(x, y) for x, y in pts]
        if fill is not None:
            self.d.polygon(pp, fill=C(fill))
        if outline is not None:
            w = self.L(lw)
            oc = C(outline)
            self.d.line(pp + [pp[0]], fill=oc, width=w, joint="curve")
            r = w / 2
            for x, y in pp:
                self.d.ellipse([x - r, y - r, x + r, y + r], fill=oc)

    def line(self, pts, fill, width, caps=True, joint="curve"):
        pp = [self.P(x, y) for x, y in pts]
        w = self.L(width)
        c = C(fill)
        if len(pp) >= 2:
            self.d.line(pp, fill=c, width=w, joint=joint)
        if caps:
            r = w / 2
            for x, y in (pp[0], pp[-1]):
                self.d.ellipse([x - r, y - r, x + r, y + r], fill=c)

    def tube(self, pts, width, color, ink=INK, ink_w=9, hi=None, n=12):
        """Rubber-hose limb: wide ink stroke, narrower colour stroke, round caps."""
        sp = smooth(pts, n)
        pp = [self.P(x, y) for x, y in sp]
        iw = self.L(width + 2 * ink_w)
        w = self.L(width)
        self.d.line(pp, fill=C(ink), width=iw, joint="curve")
        for x, y in (pp[0], pp[-1]):
            self.d.ellipse([x - iw / 2, y - iw / 2, x + iw / 2, y + iw / 2], fill=C(ink))
        self.d.line(pp, fill=C(color), width=w, joint="curve")
        for x, y in (pp[0], pp[-1]):
            self.d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=C(color))
        if hi is not None:
            hw = self.L(max(4, width * 0.2))
            hp = [(x - width * 0.18 * self.s, y - width * 0.2 * self.s) for x, y in pp]
            self.d.line(hp, fill=C(hi), width=hw, joint="curve")

    def eye(self, cx, cy, rx, ry=None, lw=7, look=(0.0, 0.0), pie=True, pie_dir=-0.9, pie_w=0.62,
            sclera="cream", pie_col=INK, pupil=0.30, spiral=False, highlight=True):
        ry = rx if ry is None else ry
        self.ellipse(cx, cy, rx, ry, fill=sclera, outline=INK, lw=lw)
        if spiral:
            for rr in (0.78, 0.56, 0.34):
                self.ellipse(cx, cy, rx * rr, ry * rr, outline=INK, lw=max(2.5, lw * 0.45))
            self.circle(cx, cy, min(rx, ry) * 0.14, fill=INK)
            return
        if pie:
            pts = [(cx, cy)] + [
                (cx + rx * math.cos(pie_dir + a), cy + ry * math.sin(pie_dir + a))
                for a in (-pie_w / 2 + pie_w * i / 7 for i in range(8))
            ]
            self.poly(pts, fill=pie_col)
        px, py = cx + look[0] * rx * 0.36, cy + look[1] * ry * 0.36
        pr = min(rx, ry) * pupil
        self.circle(px, py, pr, fill=INK)
        if highlight and pr > 2.5:
            self.circle(px - pr * 0.35, py - pr * 0.35, pr * 0.32, fill="cream")

    def glove(self, x, y, r, ang, color="cream", lw=8):
        c = C(color)
        # cuff
        bx = x - math.cos(ang) * r * 0.95
        by = y - math.sin(ang) * r * 0.95
        self.ellipse(bx, by, r * 0.52, r * 0.72, rot=ang, fill=c, outline=INK, lw=lw)
        # fingers
        for off in (-0.62, 0.0, 0.62):
            a = ang + off
            fx = x + math.cos(a) * r * 0.85
            fy = y + math.sin(a) * r * 0.85
            self.ellipse(fx, fy, r * 0.40, r * 0.62, rot=a, fill=c, outline=INK, lw=lw)
        # thumb
        ta = ang + 1.2
        self.ellipse(x + math.cos(ta) * r * 0.6, y + math.sin(ta) * r * 0.6, r * 0.30, r * 0.50, rot=ta, fill=c, outline=INK, lw=lw)
        # palm
        self.circle(x, y, r * 0.82, fill=c, outline=INK, lw=lw)
        # crease
        self.line([(x - math.cos(ang + 1.6) * r * 0.4, y - math.sin(ang + 1.6) * r * 0.4),
                   (x + math.cos(ang) * r * 0.25, y + math.sin(ang) * r * 0.25)], fill=INK, width=max(2.5, lw * 0.35), caps=False)


# ----------------------------------------------------------------------------
# small reusable figure helpers (512 avatar coordinates)
# ----------------------------------------------------------------------------
def shoe(a, x, y, length=32, height=18, ang=0.0, color="ink", lw=9):
    c = C(color)
    a.ellipse(x, y, length, height, rot=ang, fill=c, outline=INK, lw=lw)
    hi = mix(c, "cream", 0.45)
    a.ellipse(x - math.cos(ang) * length * 0.22, y - height * 0.42, length * 0.36, height * 0.22, rot=ang, fill=hi)


def leg(a, pts, color, width=28, shoe_color="ink", sock=None, shoe_ang=0.0, shoe_len=32, shoe_h=18, ink_w=9):
    a.tube(pts, width, color, ink_w=ink_w)
    if sock is not None:
        p0, p1 = pts[-2], pts[-1]
        sp = [(p0[0] + (p1[0] - p0[0]) * 0.5, p0[1] + (p1[1] - p0[1]) * 0.5), (p1[0], p1[1])]
        a.tube(sp, width + 2, sock, ink_w=max(4, ink_w - 1))
    px, py = pts[-1]
    fx = px + math.cos(shoe_ang) * shoe_len * 0.35
    fy = py + math.sin(shoe_ang) * shoe_len * 0.35 + 2
    shoe(a, fx, fy, shoe_len, shoe_h, shoe_ang, shoe_color, ink_w)


def arm(a, pts, color, width=26, glove_r=24, glove_color="cream", ink_w=9, glove_rot=0.0):
    a.tube(pts, width, color, ink_w=ink_w)
    ang = math.atan2(pts[-1][1] - pts[-2][1], pts[-1][0] - pts[-2][0]) + glove_rot
    a.glove(pts[-1][0], pts[-1][1], glove_r, ang, color=glove_color, lw=max(5, ink_w - 1))


def eyes_pair(a, cx, cy, sep, r, ry=None, look=(0.0, 0.0), lw=7, wedge=-0.9, pie=True, spiral=False, sclera="cream", pie_w=0.6):
    ry = r if ry is None else ry
    a.eye(cx - sep / 2, cy, r, ry, lw=lw, look=look, pie=pie, pie_dir=wedge, spiral=spiral, sclera=sclera, pie_w=pie_w)
    a.eye(cx + sep / 2, cy, r, ry, lw=lw, look=look, pie=pie, pie_dir=wedge, spiral=spiral, sclera=sclera, pie_w=pie_w)


def crescent_pts(cx, cy, w, h, n=22, up=0.12):
    top, bot = [], []
    for i in range(n + 1):
        t = i / n
        x = cx - w / 2 + w * t
        y0 = cy - up * h * math.sin(math.pi * t)
        y1 = cy + h * math.sin(math.pi * t)
        top.append((x, y0))
        bot.append((x, y1))
    return top + bot[::-1]


def grin(a, cx, cy, w, h, lw=8, fill="cream", teeth=True):
    pts = crescent_pts(cx, cy, w, h)
    a.poly(pts, fill=fill, outline=INK, lw=lw)
    if teeth:
        for k in (-0.25, 0.0, 0.25):
            a.line([(cx + w * k, cy + h * 0.18), (cx + w * k, cy + h * 0.75)], fill=INK, width=max(3, lw * 0.45), caps=False)


def open_mouth(a, cx, cy, rx, ry, lw=9, tongue=True, teeth=True, fill="mouth", tongue_col="red", rot=0.0):
    a.ellipse(cx, cy, rx, ry, fill=fill, outline=INK, lw=lw, rot=rot)
    if tongue:
        a.ellipse(cx, cy + ry * 0.32, rx * 0.55, ry * 0.36, fill=tongue_col, outline=INK, lw=max(3, lw * 0.4))
    if teeth:
        for k in (-0.3, 0.0, 0.3):
            tx = cx + rx * k
            a.ellipse(tx, cy - ry * 0.72, rx * 0.16, ry * 0.26, fill="cream", outline=INK, lw=max(3, lw * 0.35))


def halo_drip(a, x, y, r, color, lw=8):
    """teardrop / drip pointing down"""
    pts = [(x, y - r * 1.6), (x + r * 0.75, y), (x + r, y + r * 0.5), (x + r * 0.7, y + r * 1.1),
           (x, y + r * 1.3), (x - r * 0.7, y + r * 1.1), (x - r, y + r * 0.5), (x - r * 0.75, y)]
    a.poly(pts, fill=color, outline=INK, lw=lw)


# ----------------------------------------------------------------------------
# background collage (avatar only)
# ----------------------------------------------------------------------------
def cloud(a, x, y, w, fill="cream"):
    r1, r2, r3 = w * 0.20, w * 0.27, w * 0.18
    bumps = [(x - w * 0.22, y + r1 * 0.2, r1), (x, y - r2 * 0.25, r2), (x + w * 0.22, y + r1 * 0.2, r3)]
    base_rx, base_ry = w * 0.50, w * 0.16
    lw = 8
    for bx, by, rr in bumps:
        a.circle(bx, by, rr + lw, fill=INK)
    a.ellipse(x, y + base_ry * 0.35, base_rx + lw, base_ry + lw, fill=INK)
    for bx, by, rr in bumps:
        a.circle(bx, by, rr, fill=fill)
    a.ellipse(x, y + base_ry * 0.35, base_rx, base_ry, fill=fill)


def halftone_crescent(a, cx, cy, rr, color, spacing=16.0, dot_r=3.5, cut=(-42.0, -52.0), cut_r=1.0):
    ccx, ccy = cx + cut[0], cy + cut[1]
    cr = rr * cut_r
    y = cy - rr
    while y <= cy + rr:
        x = cx - rr
        while x <= cx + rr:
            if (x - cx) ** 2 + (y - cy) ** 2 <= rr * rr and (x - ccx) ** 2 + (y - ccy) ** 2 >= cr * cr:
                a.circle(x, y, dot_r, fill=color)
            x += spacing
        y += spacing


def draw_extra(a, e, rng, cx=252, cy=250, r=204):
    kind = e[0]
    if kind == "spark":
        _, x, y, rr, col = e
        pts = star_pts(x, y, rr, rr * 0.42, 4, 0.0)
        a.poly(shift(pts, 5, 6), fill=INK)
        a.poly(pts, fill=col, outline=INK, lw=6)
    elif kind == "dot":
        _, x, y, rr, col = e
        a.circle(x + 4, y + 5, rr, fill=INK)
        a.circle(x, y, rr, fill=col, outline=INK, lw=6)
    elif kind == "ring":
        _, x, y, rr, lw, col = e
        a.circle(x, y, rr, outline=INK, lw=lw + 8)
        a.circle(x, y, rr, outline=col, lw=lw)
    elif kind == "cloud":
        _, x, y, w, col = e
        cloud(a, x, y, w, col)
    elif kind == "heart":
        _, x, y, s, col, rot = e
        pts = heart_pts(x, y, s, rot)
        a.poly(shift(pts, 5, 6), fill=INK)
        a.poly(pts, fill=col, outline=INK, lw=6)
    elif kind == "confetti":
        cols = e[1] if len(e) > 1 else ["yellow", "cream", "red", "blue", "orange", "pink"]
        n = e[2] if len(e) > 2 else 16
        for i in range(n):
            ang = rng.uniform(0, 2 * math.pi)
            rad = rng.uniform(0.70, 0.94) * r
            x = cx + math.cos(ang) * rad
            y = cy + math.sin(ang) * rad * 0.94
            col = C(cols[i % len(cols)])
            rot = rng.uniform(0, math.pi)
            typ = i % 3
            if typ == 0:
                pts = torn_rect(x, y, 9, 5, rot, None, 0)
            elif typ == 1:
                pts = [(x, y - 9), (x + 9, y + 7), (x - 9, y + 7)]
                pts = [rot_pt(px, py, x, y, rot) for px, py in pts]
            else:
                a.circle(x, y, 8, fill=col, outline=INK, lw=4)
                continue
            a.poly(pts, fill=col, outline=INK, lw=4)
    elif kind == "wave":
        _, y, amp, col, lw = e
        pts = [(cx - r * 0.84 + 2 * r * 0.84 * (i / 30.0), y + amp * math.sin(i / 30.0 * math.pi * 3)) for i in range(31)]
        a.tube(pts, lw, col, ink_w=7, n=4)


def draw_bg(a, spec, seed=0):
    rng = random.Random(seed)
    cx, cy, r = spec.get("cx", 252), spec.get("cy", 250), spec.get("r", 204)
    main, sub = C(spec["main"]), C(spec.get("sub", "cream"))
    kind = spec.get("kind", "disc")

    # --- torn paper underlays behind the main shape ---
    under = spec.get("under")
    if under == "stripes":
        ang0 = spec.get("u_ang", 18)
        for ang, off, col in ((ang0, (-8, -10), sub), (-ang0, (12, 14), light(sub, 0.12))):
            pts = torn_rect(251 + off[0], 251 + off[1], 186, 36, math.radians(ang), rng, 4.0)
            a.poly(shift(pts, 9, 10), fill=INK)
            a.poly(pts, fill=col, outline=INK, lw=9)
    elif under == "star":
        pts = star_pts(251, 251, 198, 152, 10, rng.random() * 0.5)
        a.poly(shift(pts, 9, 10), fill=INK)
        a.poly(pts, fill=sub, outline=INK, lw=9)
    elif under == "blocks":
        for dx, dy, w, h, ang, col in spec.get("blocks", [(-118, -104, 88, 96, -14, sub), (116, 112, 92, 86, 12, light(sub, 0.2))]):
            pts = torn_rect(251 + dx, 251 + dy, w / 2, h / 2, math.radians(ang), rng, 3.5, 8)
            a.poly(shift(pts, 9, 10), fill=INK)
            a.poly(pts, fill=C(col), outline=INK, lw=9)

    # --- main shape + hard offset ink shadow ---
    if kind == "disc":
        pts = blob_pts(cx, cy, r, r * 0.99, 0.03, 28, rng)
        region = r * 0.93
    elif kind == "burst":
        n = spec.get("points", 20)
        inner = spec.get("inner", 0.86)
        pts = star_pts(cx, cy, r, r * inner, n, rng.random() * 0.2)
        region = r * inner * 0.98
    else:  # torn
        pts = torn_rect(cx, cy, r * 0.80, r * 0.80, math.radians(spec.get("rot", -6)), rng, 5.0, 12)
        region = r * 0.78
    a.poly(shift(pts, 9, 10), fill=INK)
    a.poly(pts, fill=main, outline=INK, lw=11)

    # --- screen-print texture inside main shape ---
    pattern = spec.get("pattern", "halftone")
    if pattern == "halftone":
        halftone_crescent(a, cx, cy, region, dark(main, 0.30), spacing=spec.get("spacing", 16), dot_r=spec.get("dot_r", 3.5),
                          cut=(-r * 0.22, -r * 0.27), cut_r=0.98)
    elif pattern == "dots":
        for dx, dy, rr in [(-0.5, -0.35, 8), (0.45, -0.5, 6), (0.55, 0.3, 9), (-0.55, 0.4, 7), (-0.1, -0.72, 5),
                           (0.2, 0.7, 6), (-0.7, 0.05, 5), (0.75, -0.1, 5)]:
            a.circle(cx + dx * region, cy + dy * region, rr, fill=light(main, 0.35))
    elif pattern == "rays":
        for k in range(8):
            ang = 2 * math.pi * k / 8
            tip = (cx + math.cos(ang) * region, cy + math.sin(ang) * region)
            a0, a1 = ang - 0.13, ang + 0.13
            p1 = (cx + math.cos(a0) * region * 0.3, cy + math.sin(a0) * region * 0.3)
            p2 = (cx + math.cos(a1) * region * 0.3, cy + math.sin(a1) * region * 0.3)
            a.poly([p1, tip, p2], fill=light(main, 0.22))

    # --- collage extras ---
    for e in spec.get("extras", []):
        draw_extra(a, e, rng, cx, cy, r)


# ===== CHAR FUNCTIONS =====
def pom(a, cx, cy, r, color, lobes=10, ink_w=9):
    ring = [(cx + r * 0.74 * math.cos(2 * math.pi * i / lobes), cy + r * 0.74 * math.sin(2 * math.pi * i / lobes)) for i in range(lobes)]
    lr = r * 0.40
    for (x, y) in ring:
        a.circle(x, y, lr + ink_w, fill=INK)
    a.circle(cx, cy, r * 0.82 + ink_w, fill=INK)
    for (x, y) in ring:
        a.circle(x, y, lr, fill=color)
    a.circle(cx, cy, r * 0.82, fill=color)
    for i in range(3):
        ang = -2.2 + i * 0.55
        a.ellipse(cx + math.cos(ang) * r * 0.35, cy + math.sin(ang) * r * 0.35, r * 0.24, r * 0.12, rot=ang, fill=light(color, 0.4))


def draw_die(a, cx, cy, size, color="cream", pips=6, rot=0.0, lw=9):
    h = size / 2.0
    pts = [rot_pt(cx - h, cy - h, cx, cy, rot), rot_pt(cx + h, cy - h, cx, cy, rot),
           rot_pt(cx + h, cy + h, cx, cy, rot), rot_pt(cx - h, cy + h, cx, cy, rot)]
    a.poly(shift(pts, 7, 8), fill=INK)
    a.poly(pts, fill=color, outline=INK, lw=lw)
    layouts = {
        1: [(0, 0)],
        2: [(-0.45, -0.45), (0.45, 0.45)],
        3: [(-0.5, -0.5), (0, 0), (0.5, 0.5)],
        4: [(-0.48, -0.48), (0.48, -0.48), (-0.48, 0.48), (0.48, 0.48)],
        5: [(-0.5, -0.5), (0.5, -0.5), (0, 0), (-0.5, 0.5), (0.5, 0.5)],
        6: [(-0.48, -0.55), (0.48, -0.55), (-0.48, 0.0), (0.48, 0.0), (-0.48, 0.55), (0.48, 0.55)],
    }
    for (px, py) in layouts.get(pips, layouts[6]):
        x, y = rot_pt(cx + px * size * 0.62, cy + py * size * 0.62, cx, cy, rot)
        a.circle(x, y, size * 0.085, fill="ink")
    a.line([rot_pt(cx - h * 0.7, cy - h * 0.68, cx, cy, rot), rot_pt(cx + h * 0.1, cy - h * 0.7, cx, cy, rot)],
           fill=light(C(color), 0.7), width=5)


def char_alchemist(a, mode="avatar"):
    # legs / shoes
    leg(a, [(222, 360), (210, 402), (202, 448)], "blue_deep", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(292, 360), (304, 402), (316, 448)], "blue_deep", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # lab coat body
    a.ellipse(258, 304, 76, 82, fill="cream", outline=INK, lw=11)
    # green apron
    a.poly([(228, 256), (292, 256), (302, 386), (212, 386)], fill="green", outline=INK, lw=9)
    a.line([(260, 260), (260, 380)], fill=dark("green", 0.35), width=5, caps=False)
    for by in (288, 320, 352):
        a.circle(260, by, 6, fill="yellow", outline=INK, lw=3)
    # bubbles from flask
    for (bx, by, br) in [(350, 104, 15), (392, 84, 20), (428, 112, 12), (372, 62, 9)]:
        a.circle(bx, by, br, fill="lime", outline=INK, lw=6)
        a.circle(bx - br * 0.3, by - br * 0.3, br * 0.25, fill="cream")
    # flask
    a.poly([(380, 140), (402, 140), (438, 222), (344, 222)], fill="cream", outline=INK, lw=9)
    a.poly([(352, 190), (430, 190), (438, 222), (344, 222)], fill="lime")
    a.poly([(395, 195), (405, 212), (385, 212)], fill="yellow")
    a.poly([(380, 140), (402, 140), (438, 222), (344, 222)], fill=None, outline=INK, lw=9)
    a.ellipse(391, 140, 11, 6, fill="brown", outline=INK, lw=6)
    a.line([(388, 138), (388, 126)], fill="cream", width=6)
    # test tube
    a.poly([(122, 300), (152, 296), (156, 346), (128, 352)], fill="cream", outline=INK, lw=7)
    a.poly([(127, 324), (153, 320), (156, 342), (130, 347)], fill="lime")
    a.poly([(122, 300), (152, 296), (156, 346), (128, 352)], fill=None, outline=INK, lw=7)
    # left arm + glove
    arm(a, [(196, 278), (150, 300), (140, 330)], "cream", width=26, glove_r=22, ink_w=9)
    # right arm + glove gripping flask neck
    arm(a, [(320, 280), (372, 252), (392, 206)], "cream", width=26, glove_r=22, ink_w=9, glove_rot=-0.3)
    # wild orange hair behind head
    hair = []
    for i in range(14):
        ang = math.pi + math.pi * i / 13
        rr = 118 if i % 2 == 0 else 88
        hair.append((262 + math.cos(ang) * rr, 170 + math.sin(ang) * rr * 0.92))
    hair += [(352, 205), (172, 205)]
    a.poly(hair, fill="orange", outline=INK, lw=10)
    # ears, head
    a.circle(184, 196, 17, fill="skin", outline=INK, lw=8)
    a.circle(340, 192, 17, fill="skin", outline=INK, lw=8)
    a.ellipse(262, 190, 80, 76, fill="skin", outline=INK, lw=11)
    # goggle straps + lenses
    a.line([(186, 166), (252, 160)], fill=INK, width=10, caps=False)
    a.line([(272, 160), (336, 162)], fill=INK, width=10, caps=False)
    for (ex, ey) in [(234, 174), (294, 171)]:
        a.circle(ex, ey, 34, fill="sky", outline=INK, lw=10)
        a.eye(ex, ey, 23, 25, lw=6, look=(-0.2, 0.35), pie=True, pie_dir=-0.85)
        a.ellipse(ex - 12, ey - 18, 9, 5, rot=-0.5, fill="cream")
    a.ellipse(264, 206, 14, 11, fill="tan", outline=INK, lw=6)
    a.tube([(238, 218), (258, 212), (280, 218)], 12, "orange", ink_w=4)
    grin(a, 266, 234, 58, 20, lw=7, fill="cream", teeth=True)


def char_baba_yaga(a, mode="avatar"):
    # shawl body
    a.poly(blob_pts(246, 300, 130, 112, 0.06, 18, a.rng), fill="purple", outline=INK, lw=11)
    # hood behind face
    a.ellipse(232, 158, 88, 72, fill="violet", outline=INK, lw=10)
    a.circle(170, 108, 22, fill="purple", outline=INK, lw=8)
    a.poly([(160, 118), (120, 150), (146, 160), (174, 134)], fill="purple", outline=INK, lw=8)
    # mortar bowl
    bowl = [(158, 356), (356, 356), (340, 442), (302, 462), (238, 460), (188, 436)]
    a.poly(bowl, fill="grey", outline=INK, lw=11)
    a.ellipse(257, 356, 99, 24, fill=mix("grey", "ink", 0.35), outline=INK, lw=10)
    a.line([(184, 380), (198, 436)], fill=light("grey", 0.4), width=10, caps=False)
    a.line([(226, 388), (232, 446)], fill=light("grey", 0.4), width=8, caps=False)
    # pestle
    a.tube([(300, 348), (350, 262), (392, 160)], 30, "brown", ink_w=10, hi=light("brown", 0.35))
    # face
    a.ellipse(232, 190, 56, 58, fill=mix("skin", "mint", 0.45), outline=INK, lw=10)
    # hood rim across forehead
    a.poly([(158, 176), (196, 132), (236, 122), (276, 130), (306, 168), (296, 132), (250, 100), (202, 108), (166, 142)],
           fill="purple", outline=INK, lw=9)
    # hooked nose
    a.poly([(262, 176), (340, 208), (304, 226), (258, 206)], fill=mix("skin", "mint", 0.45), outline=INK, lw=9)
    a.circle(338, 209, 9, fill="green", outline=INK, lw=5)
    # eyes
    a.eye(248, 178, 17, 14, lw=6, look=(0.6, 0.1), pie=True, pie_dir=-1.0)
    a.eye(208, 184, 15, 13, lw=6, look=(0.6, 0.1), pie=True, pie_dir=-1.0)
    a.line([(228, 160), (268, 164)], fill=INK, width=7, caps=False)
    a.line([(190, 166), (220, 166)], fill=INK, width=6, caps=False)
    # mouth + fang
    open_mouth(a, 242, 232, 26, 15, lw=7, tongue=True, teeth=False, fill="mouth")
    a.poly([(254, 218), (268, 220), (264, 238)], fill="cream", outline=INK, lw=4)
    # hands
    arm(a, [(186, 292), (158, 330), (168, 352)], "purple", width=24, glove_r=20, ink_w=9)
    arm(a, [(296, 292), (320, 296), (338, 284)], "purple", width=24, glove_r=20, ink_w=9)


def char_banana(a, mode="avatar"):
    # body crescent
    pts = [(256 + 220 * math.cos(t), 128 + 220 * math.sin(t)) for t in [0.62 + (2.52 - 0.62) * i / 12 for i in range(13)]]
    a.tube(pts, 70, "yellow", ink_w=11, hi=light("yellow", 0.45), n=10)
    for (tx, ty) in (pts[0], pts[-1]):
        a.circle(tx, ty, 28, fill="umber", outline=INK, lw=9)
    # side peel arms
    a.tube([(150, 306), (112, 252), (118, 200)], 24, "yellow_deep", ink_w=9, hi=light("yellow", 0.35))
    a.tube([(362, 306), (402, 252), (398, 200)], 24, "yellow_deep", ink_w=9, hi=light("yellow", 0.35))
    a.glove(118, 188, 21, -1.3, lw=8)
    a.glove(398, 188, 21, -1.8, lw=8)
    # bottom peel legs
    leg(a, [(190, 382), (158, 418), (142, 446)], "yellow_deep", width=24, shoe_color="red", shoe_ang=0.12, shoe_len=32, shoe_h=17)
    leg(a, [(322, 382), (344, 408), (350, 430)], "yellow_deep", width=24, shoe_color="red", shoe_ang=0.1, shoe_len=30, shoe_h=16)
    # face
    a.eye(224, 330, 24, 26, lw=7, look=(-0.2, 0.3), pie=True, pie_dir=-0.85)
    a.eye(288, 328, 24, 26, lw=7, look=(-0.2, 0.3), pie=True, pie_dir=-0.85)
    a.line([(202, 300), (236, 306)], fill=INK, width=7, caps=False)
    a.line([(276, 304), (308, 298)], fill=INK, width=7, caps=False)
    grin(a, 256, 372, 72, 26, lw=8, fill="cream", teeth=True)
    # slipping peel on the ground
    a.tube([(262, 448), (224, 438), (202, 450)], 18, "yellow_deep", ink_w=8, n=8)
    a.tube([(262, 448), (258, 468)], 18, "yellow_deep", ink_w=8, n=4)
    a.tube([(262, 448), (298, 438), (320, 450)], 18, "yellow_deep", ink_w=8, n=8)
    a.circle(262, 448, 11, fill="brown", outline=INK, lw=5)
    # motion arcs + sweat
    a.line(smooth([(92, 412), (108, 428), (132, 434)], 8), fill="ink", width=7)
    a.line(smooth([(360, 420), (386, 428), (404, 424)], 8), fill="ink", width=7)
    for (sx, sy) in [(330, 268), (352, 252)]:
        a.ellipse(sx, sy, 8, 12, fill="sky", outline=INK, lw=5, rot=0.5)


def char_blimp(a, mode="avatar"):
    cx, cy, rx, ry, rot = 238, 230, 186, 98, -0.2
    c_, s_ = math.cos(rot), math.sin(rot)

    def tp(lx, ly):
        return (cx + lx * c_ - ly * s_, cy + lx * s_ + ly * c_)

    # fins
    a.poly([(98, 178), (52, 122), (122, 146), (154, 186)], fill="red", outline=INK, lw=10)
    a.poly([(96, 286), (48, 348), (124, 306), (156, 272)], fill="red", outline=INK, lw=10)
    # propeller
    a.tube([(96, 232), (64, 226)], 14, "brown", ink_w=8)
    a.ellipse(58, 222, 10, 32, rot=0.25, fill="silver", outline=INK, lw=8)
    # body
    a.ellipse(cx, cy, rx, ry, rot=rot, fill="cream", outline=INK, lw=11)
    # red nose cone
    nose = [tp(rx * math.cos(t), ry * math.sin(t)) for t in [-0.82 + 1.64 * i / 14 for i in range(15)]]
    a.poly(nose, fill="red", outline=INK, lw=8)
    # face on the nose
    ex1, ey1 = tp(104, -34)
    ex2, ey2 = tp(138, -32)
    a.eye(ex1, ey1, 22, 24, lw=7, look=(0.3, 0.2), pie=True, pie_dir=-0.9)
    a.eye(ex2, ey2, 18, 20, lw=7, look=(0.3, 0.2), pie=True, pie_dir=-0.9)
    gx, gy = tp(108, 22)
    grin(a, gx, gy, 58, 22, lw=7, fill="cream", teeth=True)
    # gondola
    a.ellipse(268, 354, 64, 34, fill="orange", outline=INK, lw=10)
    for wx in (236, 268, 300):
        a.circle(wx, 348, 11, fill="sky", outline=INK, lw=6)
    a.line([(212, 368), (324, 368)], fill=INK, width=6, caps=False)
    # dangling legs + shoes
    a.tube([(248, 384), (244, 410), (246, 424)], 16, "orange", ink_w=8)
    a.tube([(292, 384), (296, 410), (298, 424)], 16, "orange", ink_w=8)
    shoe(a, 250, 432, 24, 14, 0.0, "ink", 8)
    shoe(a, 304, 432, 24, 14, 0.0, "ink", 8)
    # arms waving
    arm(a, [(214, 322), (170, 302), (140, 282)], "orange", width=20, glove_r=20, ink_w=8)
    arm(a, [(326, 322), (378, 308), (404, 278)], "orange", width=20, glove_r=20, ink_w=8)


def char_centaur(a, mode="avatar"):
    # tail
    a.tube([(150, 336), (96, 306), (70, 248), (96, 212)], 30, dark("brown", 0.15), ink_w=9, hi=light("brown", 0.3))
    # back legs
    leg(a, [(182, 388), (152, 418), (132, 446)], "brown", width=30, shoe_color="ink", shoe_ang=0.05, shoe_len=24, shoe_h=14)
    leg(a, [(318, 388), (350, 418), (374, 440)], "brown", width=30, shoe_color="ink", shoe_ang=-0.05, shoe_len=24, shoe_h=14)
    # horse body
    a.ellipse(250, 344, 128, 72, fill="brown", outline=INK, lw=11)
    a.ellipse(250, 360, 104, 42, fill=light("brown", 0.3))
    # front legs
    leg(a, [(206, 384), (176, 416), (160, 444)], "brown", width=30, shoe_color="ink", shoe_ang=0.0, shoe_len=24, shoe_h=14)
    leg(a, [(300, 386), (336, 416), (360, 442)], "brown", width=30, shoe_color="ink", shoe_ang=0.0, shoe_len=24, shoe_h=14)
    # human torso
    a.ellipse(268, 250, 55, 64, fill="cream", outline=INK, lw=10, rot=0.12)
    a.poly([(220, 284), (312, 270), (316, 292), (224, 306)], fill="yellow", outline=INK, lw=7)
    # horseshoe + sword arm
    hs = [(374, 92), (362, 122), (372, 150), (392, 160), (412, 150), (422, 122), (410, 92)]
    a.tube(hs, 18, "silver", ink_w=8, n=8)
    arm(a, [(304, 222), (350, 184), (380, 146)], "cream", width=22, glove_r=19, ink_w=8, glove_rot=0.4)
    # waving arm
    arm(a, [(232, 224), (186, 224), (150, 194)], "cream", width=22, glove_r=20, ink_w=8)
    # hair, head
    a.poly(blob_pts(264, 124, 48, 30, 0.1, 12, a.rng), fill="brown", outline=INK, lw=9)
    a.circle(268, 172, 52, fill="skin", outline=INK, lw=10)
    a.circle(218, 176, 12, fill="skin", outline=INK, lw=7)
    a.circle(318, 174, 12, fill="skin", outline=INK, lw=7)
    # headband + tails
    a.poly([(219, 150), (316, 138), (318, 154), (222, 166)], fill="red", outline=INK, lw=6)
    a.tube([(222, 158), (184, 150), (162, 170)], 10, "red", ink_w=5)
    # face
    a.eye(250, 176, 15, 17, lw=6, look=(0.5, 0.2), pie=True, pie_dir=-0.9)
    a.eye(288, 172, 14, 16, lw=6, look=(0.5, 0.2), pie=True, pie_dir=-0.9)
    a.line([(230, 158), (258, 162)], fill=INK, width=6, caps=False)
    a.line([(278, 160), (304, 156)], fill=INK, width=6, caps=False)
    a.ellipse(272, 190, 10, 8, fill="tan", outline=INK, lw=5)
    grin(a, 270, 204, 38, 14, lw=6, fill="cream", teeth=True)


def char_cheerleader(a, mode="avatar"):
    # ponytail
    a.tube([(316, 142), (366, 126), (398, 168), (384, 222)], 36, "yellow", ink_w=10, hi=light("yellow", 0.4))
    a.circle(384, 226, 14, fill="pink", outline=INK, lw=7)
    # legs
    leg(a, [(228, 416), (214, 444), (206, 460)], "skin", width=22, shoe_color="white", sock="cream", shoe_ang=0.0, shoe_len=24, shoe_h=13)
    leg(a, [(284, 412), (322, 418), (346, 390)], "skin", width=22, shoe_color="white", sock="cream", shoe_ang=-0.5, shoe_len=24, shoe_h=13)
    # skirt
    a.poly([(196, 372), (316, 372), (346, 426), (166, 426)], fill="cream", outline=INK, lw=10)
    a.line([(182, 410), (332, 410)], fill="red", width=8, caps=False)
    for k in (0.25, 0.5, 0.75):
        a.line([(196 + 120 * k, 378), (166 + 180 * k, 420)], fill=INK, width=4, caps=False)
    # torso
    a.ellipse(256, 328, 60, 60, fill="red", outline=INK, lw=10)
    a.poly([(232, 274), (256, 310), (280, 274), (266, 270), (256, 288), (246, 270)], fill="cream", outline=INK, lw=6)
    a.line([(198, 364), (314, 364)], fill="cream", width=8, caps=False)
    # arms
    arm(a, [(208, 298), (160, 288), (140, 262)], "skin", width=20, glove_r=18, ink_w=8)
    arm(a, [(304, 298), (352, 284), (372, 258)], "skin", width=20, glove_r=18, ink_w=8)
    # pom-poms
    pom(a, 128, 224, 52, "orange")
    pom(a, 390, 212, 50, "yellow")
    # hair cap, face
    a.ellipse(256, 148, 82, 66, fill="yellow", outline=INK, lw=10)
    a.ellipse(252, 182, 68, 68, fill="skin", outline=INK, lw=10)
    # bangs
    a.poly([(186, 164), (206, 130), (228, 150), (250, 122), (272, 148), (296, 126), (318, 162), (306, 112), (256, 96), (208, 116)],
           fill="yellow", outline=INK, lw=8)
    # eyes + lashes + cheeks
    a.eye(226, 176, 21, 24, lw=6, look=(0.2, 0.2), pie=True, pie_dir=-0.9)
    a.eye(280, 172, 21, 24, lw=6, look=(0.2, 0.2), pie=True, pie_dir=-0.9)
    a.line([(206, 152), (198, 142)], fill=INK, width=5)
    a.line([(300, 148), (308, 138)], fill=INK, width=5)
    a.circle(198, 210, 12, fill="pink")
    a.circle(306, 206, 12, fill="pink")
    open_mouth(a, 254, 224, 28, 21, lw=8, tongue=True, teeth=True)


def char_coach(a, mode="avatar"):
    # legs
    leg(a, [(220, 396), (210, 432), (202, 456)], "blue", width=28, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=16)
    leg(a, [(294, 396), (304, 432), (314, 456)], "blue", width=28, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=16)
    # torso
    a.ellipse(256, 330, 86, 82, fill="blue", outline=INK, lw=11)
    a.line([(180, 300), (173, 340), (184, 382)], fill="cream", width=9, caps=False)
    a.line([(332, 300), (339, 340), (328, 382)], fill="cream", width=9, caps=False)
    a.line([(256, 258), (256, 406)], fill="cream", width=8, caps=False)
    for by in (292, 322, 352, 382):
        a.circle(256, by, 5, fill="yellow", outline=INK, lw=3)
    # clipboard (left) + arm/glove
    cb = torn_rect(118, 256, 33, 42, -0.12, None, 0, 6)
    a.poly(shift(cb, 6, 7), fill=INK)
    a.poly(cb, fill="cream", outline=INK, lw=9)
    a.ellipse(122, 222, 18, 9, rot=-0.12, fill="silver", outline=INK, lw=6)
    for k in (0, 1, 2):
        a.line([(102, 246 + k * 14), (136 - k * 4, 240 + k * 14)], fill=INK, width=4, caps=False)
    arm(a, [(188, 296), (142, 314), (118, 288)], "blue", width=26, glove_r=21, ink_w=9)
    # pointing arm
    arm(a, [(326, 296), (374, 302), (396, 258)], "blue", width=26, glove_r=22, ink_w=9, glove_rot=-0.1)
    # ears, head
    a.circle(180, 190, 16, fill="skin", outline=INK, lw=8)
    a.circle(332, 190, 16, fill="skin", outline=INK, lw=8)
    a.ellipse(256, 188, 78, 74, fill="skin", outline=INK, lw=11)
    # cap
    a.ellipse(256, 122, 80, 42, fill="blue_deep", outline=INK, lw=10)
    a.poly([(284, 122), (374, 136), (376, 154), (288, 146)], fill="blue", outline=INK, lw=9)
    a.circle(256, 82, 9, fill="yellow", outline=INK, lw=5)
    a.circle(256, 124, 13, fill="yellow", outline=INK, lw=5)
    # face
    a.eye(226, 184, 19, 20, lw=6, look=(0.3, 0.2), pie=True, pie_dir=-0.9)
    a.eye(286, 182, 19, 20, lw=6, look=(0.3, 0.2), pie=True, pie_dir=-0.9)
    a.line([(204, 162), (242, 168)], fill=INK, width=8, caps=False)
    a.line([(270, 166), (308, 158)], fill=INK, width=8, caps=False)
    a.ellipse(270, 204, 16, 13, fill="tan", outline=INK, lw=6)
    # moustache
    a.ellipse(236, 224, 26, 14, rot=0.25, fill="brown", outline=INK, lw=6)
    a.ellipse(286, 224, 26, 14, rot=-0.25, fill="brown", outline=INK, lw=6)
    # mouth + whistle
    a.ellipse(262, 238, 16, 10, fill="mouth", outline=INK, lw=6)
    a.ellipse(292, 238, 17, 11, fill="yellow", outline=INK, lw=6)
    a.line([(286, 250), (272, 266), (254, 274)], fill=INK, width=5)


def char_copycat(a, mode="avatar"):
    # tail + stripes
    a.tube([(190, 380), (130, 390), (85, 340), (95, 285), (140, 272)], 26, "blue", ink_w=10, hi=light("blue", 0.3))
    for (sx, sy, ang, ln) in [(118, 384, 1.45, 26), (88, 352, 0.55, 26), (88, 312, -0.35, 26), (108, 282, -1.2, 24)]:
        a.line([(sx - math.cos(ang) * ln / 2, sy - math.sin(ang) * ln / 2), (sx + math.cos(ang) * ln / 2, sy + math.sin(ang) * ln / 2)],
               fill=dark("blue", 0.4), width=10, caps=False)
    # body
    a.ellipse(228, 340, 74, 84, fill="blue", outline=INK, lw=11)
    a.ellipse(232, 360, 40, 52, fill="cream")
    a.ellipse(190, 444, 40, 20, fill="blue", outline=INK, lw=10)
    a.ellipse(268, 444, 40, 20, fill="blue", outline=INK, lw=10)
    a.ellipse(176, 450, 12, 7, fill="cream")
    a.ellipse(254, 450, 12, 7, fill="cream")
    # right arm on hip
    arm(a, [(172, 300), (128, 330), (158, 360)], "blue", width=22, glove_r=20, ink_w=9)
    # mirror arm
    arm(a, [(282, 300), (332, 272), (356, 232)], "blue", width=22, glove_r=20, ink_w=9, glove_rot=0.4)
    # mirror
    a.tube([(360, 228), (378, 205)], 14, "yellow_deep", ink_w=8)
    a.ellipse(388, 160, 52, 62, fill="yellow", outline=INK, lw=11)
    a.ellipse(388, 160, 38, 48, fill="sky", outline=INK, lw=8)
    a.ellipse(388, 172, 20, 22, fill="orange", outline=INK, lw=6)
    a.poly([(366, 152), (372, 132), (382, 145), (388, 126), (395, 145), (404, 132), (410, 152)], fill="yellow", outline=INK, lw=5)
    a.eye(382, 172, 6, 6, lw=3, pie=False, pupil=0.5, highlight=False)
    a.eye(395, 171, 6, 6, lw=3, pie=False, pupil=0.5, highlight=False)
    a.line([(370, 128), (382, 118)], fill="cream", width=6)
    # cat ears
    a.poly([(155, 150), (160, 82), (218, 120)], fill="blue", outline=INK, lw=10)
    a.poly([(172, 138), (176, 102), (204, 122)], fill="pink", outline=None)
    a.poly([(268, 118), (312, 78), (318, 150)], fill="blue", outline=INK, lw=10)
    a.poly([(286, 124), (306, 98), (310, 140)], fill="pink", outline=None)
    # head
    a.ellipse(218, 190, 78, 72, fill="blue", outline=INK, lw=11)
    a.ellipse(232, 216, 44, 32, fill="cream", outline=None)
    # eyes
    a.eye(195, 175, 24, 27, lw=6, look=(0.55, -0.1), pie=True, pie_dir=-0.9)
    a.eye(250, 170, 24, 27, lw=6, look=(0.55, -0.1), pie=True, pie_dir=-0.9)
    # nose + mouth + whiskers
    a.poly([(226, 206), (244, 206), (235, 218)], fill="pink", outline=INK, lw=5)
    a.line([(235, 218), (235, 228)], fill=INK, width=5, caps=False)
    grin(a, 232, 232, 58, 20, lw=7, fill="cream", teeth=True)
    for k, yy in enumerate((210, 222)):
        a.line([(200, yy), (166, yy - 8 + k * 14)], fill=INK, width=4)
        a.line([(262, yy - 6 + k * 10), (298, yy - 16 + k * 16)], fill=INK, width=4)


def char_dicemonger(a, mode="avatar"):
    # legs
    leg(a, [(220, 405), (208, 438), (198, 458)], "yellow", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(292, 405), (304, 438), (314, 458)], "yellow", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # money bag (right) and coins (left)
    a.poly(blob_pts(380, 400, 40, 36, 0.05, 14, a.rng), fill="brown", outline=INK, lw=10)
    a.poly([(356, 366), (404, 366), (392, 348), (368, 348)], fill="brown", outline=INK, lw=8)
    a.line([(362, 366), (398, 366)], fill="yellow", width=7, caps=False)
    a.circle(380, 402, 13, fill="yellow", outline=INK, lw=5)
    for (x, y) in [(134, 430), (164, 442), (108, 442)]:
        a.ellipse(x, y, 20, 9, fill="yellow", outline=INK, lw=7)
    # body
    a.ellipse(256, 340, 102, 92, fill="green", outline=INK, lw=11)
    a.ellipse(256, 356, 64, 62, fill="cream", outline=INK, lw=8)
    a.poly([(180, 290), (232, 330), (204, 396), (160, 340)], fill="green", outline=INK, lw=8)
    a.poly([(332, 290), (280, 330), (308, 396), (352, 340)], fill="green", outline=INK, lw=8)
    a.poly([(158, 372), (354, 372), (350, 394), (162, 394)], fill="yellow", outline=INK, lw=8)
    a.circle(256, 383, 15, fill="yellow_deep", outline=INK, lw=6)
    # dice
    draw_die(a, 132, 196, 76, "cream", 6, rot=-0.18)
    draw_die(a, 384, 186, 76, "cream", 5, rot=0.16)
    # arms
    arm(a, [(180, 300), (132, 300), (118, 250)], "green", width=28, glove_r=22, ink_w=9)
    arm(a, [(332, 300), (384, 300), (400, 240)], "green", width=28, glove_r=22, ink_w=9)
    # head
    a.circle(180, 186, 20, fill="skin", outline=INK, lw=8)
    a.circle(334, 186, 20, fill="skin", outline=INK, lw=8)
    a.ellipse(256, 190, 82, 80, fill="skin", outline=INK, lw=11)
    # fez
    a.poly([(212, 150), (300, 150), (288, 84), (224, 84)], fill="red", outline=INK, lw=10)
    a.ellipse(256, 86, 32, 10, fill="red", outline=INK, lw=8)
    a.tube([(286, 88), (306, 100), (310, 124)], 6, "yellow", ink_w=4, n=5)
    a.circle(310, 130, 9, fill="yellow", outline=INK, lw=5)
    # face
    a.eye(224, 180, 19, 20, lw=6, look=(-0.2, 0.2), pie=True, pie_dir=-0.9)
    a.eye(290, 178, 19, 20, lw=6, look=(-0.2, 0.2), pie=True, pie_dir=-0.9)
    a.line([(204, 158), (240, 164)], fill=INK, width=7, caps=False)
    a.line([(274, 162), (310, 156)], fill=INK, width=7, caps=False)
    a.ellipse(262, 204, 17, 14, fill="tan", outline=INK, lw=7)
    a.tube([(262, 224), (230, 234), (204, 218), (192, 198)], 16, "brown", ink_w=6, n=8)
    a.tube([(262, 224), (294, 234), (320, 218), (332, 200)], 16, "brown", ink_w=6, n=8)
    open_mouth(a, 258, 238, 24, 13, lw=7, tongue=True, teeth=True)


# ===== REGISTRY =====
def arrow(a, pts, width, color, head_len=32, head_w=42, ink_w=8):
    a.tube(pts, width, color, ink_w=ink_w, n=10)
    x, y = pts[-1]
    px, py = pts[-2]
    ang = math.atan2(y - py, x - px)
    tip = (x + math.cos(ang) * head_len, y + math.sin(ang) * head_len)
    base = (x + math.cos(ang) * 2, y + math.sin(ang) * 2)
    nx, ny = -math.sin(ang), math.cos(ang)
    p1 = (base[0] + nx * head_w / 2, base[1] + ny * head_w / 2)
    p2 = (base[0] - nx * head_w / 2, base[1] - ny * head_w / 2)
    a.poly([tip, p1, p2], fill=color, outline=INK, lw=ink_w)


def inner_ear(a, pts, width, color="pink"):
    a.tube(pts, width, color, ink_w=2, n=8)


def char_duelist(a, mode="avatar"):
    # cape flowing left
    a.poly([(230, 268), (170, 250), (80, 236), (100, 300), (70, 360), (150, 372), (240, 380)], fill="red", outline=INK, lw=11)
    a.line(smooth([(150, 262), (110, 300), (104, 344)], 8), fill=dark("red", 0.3), width=7)
    # legs in lunge
    leg(a, [(222, 384), (170, 420), (118, 436)], "navy", width=28, shoe_color="ink", sock="cream", shoe_ang=0.05, shoe_len=32, shoe_h=17)
    leg(a, [(280, 386), (330, 404), (376, 416)], "navy", width=28, shoe_color="ink", sock="cream", shoe_ang=0.08, shoe_len=30, shoe_h=16)
    # torso
    a.ellipse(252, 326, 56, 74, fill="navy", outline=INK, lw=11, rot=-0.2)
    a.poly([(250, 270), (282, 290), (270, 380), (238, 376)], fill="cream", outline=INK, lw=6)
    for by in (300, 326, 352):
        a.circle(262, by, 5, fill="ink")
    # ruff collar
    a.ellipse(250, 268, 62, 22, fill="cream", outline=INK, lw=9, rot=-0.12)
    for k in range(5):
        a.circle(200 + k * 25, 272 - k * 2, 10, fill="cream", outline=INK, lw=5)
    # thrown glove (upper left)
    a.glove(92, 158, 20, -1.1, lw=8)
    for (x0, y0, x1, y1) in [(68, 120, 58, 102), (112, 124, 124, 104)]:
        a.line([(x0, y0), (x1, y1)], fill=INK, width=6)
    # sword arm + rapier
    arm(a, [(300, 286), (362, 288), (420, 272)], "navy", width=24, glove_r=20, ink_w=9)
    a.tube([(440, 268), (478, 230)], 9, "cream", ink_w=5)
    a.ellipse(440, 268, 24, 16, rot=-0.35, fill="yellow", outline=INK, lw=9)
    # other arm bent up
    arm(a, [(214, 290), (160, 262), (140, 214)], "navy", width=24, glove_r=20, ink_w=9)
    # plume behind head
    a.tube([(252, 142), (220, 102), (180, 92)], 26, "red", ink_w=9, hi=light("red", 0.35))
    a.tube([(250, 138), (226, 110), (196, 100)], 10, "pink", ink_w=2)
    # head / mask
    a.circle(252, 196, 60, fill="cream", outline=INK, lw=11)
    a.eye(228, 190, 21, 19, lw=6, look=(-0.2, 0.2), pie=True, pie_dir=-0.9)
    a.eye(282, 186, 21, 19, lw=6, look=(-0.2, 0.2), pie=True, pie_dir=-0.9)
    a.line([(252, 140), (254, 252)], fill=INK, width=5, caps=False)
    a.line([(244, 224), (236, 216)], fill=INK, width=5)
    a.line([(264, 222), (272, 214)], fill=INK, width=5)
    a.tube([(250, 216), (226, 222), (208, 212)], 10, "brown", ink_w=4)
    a.tube([(262, 216), (286, 220), (302, 208)], 10, "brown", ink_w=4)
    for (x, y) in [(206, 166), (220, 150), (298, 160), (304, 184)]:
        a.circle(x, y, 5, fill="ink")


def char_egg(a, mode="avatar"):
    # legs
    leg(a, [(218, 396), (200, 432), (188, 456)], "cream", width=22, shoe_color="red", shoe_ang=0.05, shoe_len=32, shoe_h=17)
    leg(a, [(296, 396), (316, 432), (334, 456)], "cream", width=22, shoe_color="red", shoe_ang=-0.05, shoe_len=32, shoe_h=17)
    # card fan (left)
    for (cx, cy, ang, col) in [(94, 312, -0.45, "red"), (118, 300, -0.22, "blue"), (144, 292, 0.02, "yellow")]:
        pts = torn_rect(cx, cy, 24, 34, ang, None, 0, 6)
        a.poly(shift(pts, 5, 6), fill=INK)
        a.poly(pts, fill=col, outline=INK, lw=8)
        a.poly(torn_rect(cx, cy, 14, 22, ang, None, 0, 6), fill="cream")
        a.poly(star_pts(cx, cy, 10, 5, 4, ang), fill=col)
    # egg body
    a.ellipse(256, 250, 128, 158, fill="cream", outline=INK, lw=11)
    # cracked shell cap
    cap = [(256 + 128 * math.cos(t), 250 + 158 * math.sin(t)) for t in [-2.4 + 1.66 * i / 14 for i in range(15)]]
    cap += [(350, 143), (326, 168), (300, 146), (272, 174), (244, 150), (216, 176), (188, 150), (162, 143)]
    a.poly(cap, fill="paper", outline=INK, lw=9)
    a.line([(272, 174), (266, 196), (276, 212)], fill=INK, width=5)
    a.line([(188, 150), (180, 166)], fill=INK, width=5)
    # bottom crack
    a.line([(156, 380), (182, 392), (208, 382), (234, 394), (260, 382), (286, 394), (312, 382), (338, 392), (356, 380)],
           fill=INK, width=6)
    # face
    a.circle(190, 288, 14, fill="pink")
    a.circle(326, 284, 14, fill="pink")
    a.eye(224, 246, 30, 34, lw=7, look=(-0.2, 0.25), pie=True, pie_dir=-0.9)
    a.eye(290, 244, 30, 34, lw=7, look=(-0.2, 0.25), pie=True, pie_dir=-0.9)
    a.line([(198, 202), (236, 210)], fill=INK, width=7, caps=False)
    a.line([(274, 208), (312, 200)], fill=INK, width=7, caps=False)
    a.ellipse(258, 306, 20, 24, fill="mouth", outline=INK, lw=8)
    a.ellipse(258, 316, 12, 9, fill="red", outline=INK, lw=5)
    # arms: left holds cards, right waves
    arm(a, [(152, 276), (132, 290), (138, 302)], "cream", width=22, glove_r=20, ink_w=9)
    arm(a, [(370, 268), (414, 292), (424, 262)], "cream", width=22, glove_r=20, ink_w=9)


def char_flip_flop(a, mode="avatar"):
    # swap arrows (avatar only)
    if mode != "token":
        arrow(a, [(108, 212), (78, 300), (108, 386)], 16, "yellow", head_len=32, head_w=40, ink_w=8)
        arrow(a, [(412, 388), (444, 300), (412, 214)], 16, "yellow", head_len=32, head_w=40, ink_w=8)
    # hind legs + flip-flop sandals
    leg(a, [(176, 352), (104, 404), (138, 440)], "lime", width=30, shoe_color="pink", shoe_ang=0.1, shoe_len=42, shoe_h=17)
    leg(a, [(326, 348), (400, 382), (430, 344)], "lime", width=30, shoe_color="yellow", shoe_ang=-0.5, shoe_len=42, shoe_h=16)
    # sandal straps
    a.tube([(112, 430), (140, 414), (170, 430)], 9, "red", ink_w=5)
    a.tube([(418, 336), (436, 314), (456, 326)], 9, "red", ink_w=5)
    # arms
    arm(a, [(170, 300), (112, 272), (100, 312)], "lime", width=26, glove_r=22, ink_w=9)
    arm(a, [(330, 300), (388, 282), (422, 316)], "lime", width=26, glove_r=22, ink_w=9)
    # eye bumps
    a.circle(210, 190, 44, fill="lime", outline=INK, lw=11)
    a.circle(292, 184, 42, fill="lime", outline=INK, lw=11)
    # head/body
    a.ellipse(250, 292, 112, 82, fill="lime", outline=INK, lw=11)
    a.ellipse(258, 322, 76, 44, fill=light("lime", 0.55))
    # wide open mouth
    a.ellipse(252, 322, 74, 29, fill="mouth", outline=INK, lw=9)
    a.ellipse(252, 332, 40, 15, fill="red", outline=INK, lw=5)
    for (tx, ty) in [(218, 302), (250, 298), (282, 302)]:
        a.ellipse(tx, ty, 9, 7, fill="cream", outline=INK, lw=4)
    # eyes
    a.eye(212, 186, 28, 30, lw=7, look=(-0.25, 0.3), pie=True, pie_dir=-0.9)
    a.eye(292, 180, 27, 29, lw=7, look=(-0.25, 0.3), pie=True, pie_dir=-0.9)
    a.circle(228, 264, 5, fill="ink")
    a.circle(268, 262, 5, fill="ink")
    a.circle(188, 302, 13, fill="pink")
    a.circle(316, 280, 12, fill="pink")


def char_genius(a, mode="avatar"):
    # legs
    leg(a, [(226, 400), (214, 438), (204, 458)], "blue_deep", width=24, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=15)
    leg(a, [(288, 400), (300, 438), (312, 458)], "blue_deep", width=24, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=15)
    # coat body
    a.ellipse(256, 366, 68, 68, fill="cream", outline=INK, lw=11)
    # bow tie
    a.poly([(232, 308), (256, 318), (232, 328)], fill="red", outline=INK, lw=6)
    a.poly([(280, 308), (256, 318), (280, 328)], fill="red", outline=INK, lw=6)
    a.circle(256, 318, 7, fill="red", outline=INK, lw=4)
    # left arm pointing up
    arm(a, [(204, 352), (150, 338), (120, 296)], "cream", width=24, glove_r=20, ink_w=9, glove_rot=-0.4)
    # light rays around bulb
    for k in range(9):
        ang = -math.pi / 2 + (k - 4) * 0.36
        x0, y0 = 388 + math.cos(ang) * 48, 132 + math.sin(ang) * 48
        x1, y1 = 388 + math.cos(ang) * 60, 132 + math.sin(ang) * 60
        a.line([(x0, y0), (x1, y1)], fill="yellow", width=9)
    # bulb
    a.circle(388, 132, 48, fill="yellow", outline=INK, lw=10)
    a.ellipse(368, 108, 14, 8, rot=-0.6, fill="cream")
    a.line([(372, 150), (380, 126), (392, 142), (400, 124), (408, 144)], fill=INK, width=5)
    a.poly([(368, 174), (408, 174), (402, 200), (374, 200)], fill="silver", outline=INK, lw=9)
    a.line([(372, 184), (404, 184)], fill=INK, width=5, caps=False)
    a.line([(374, 194), (402, 194)], fill=INK, width=5, caps=False)
    # right arm raised to bulb
    arm(a, [(308, 352), (378, 320), (388, 238)], "cream", width=24, glove_r=21, ink_w=9)
    # ears, hair tufts
    a.circle(158, 224, 18, fill="skin", outline=INK, lw=8)
    a.circle(354, 220, 18, fill="skin", outline=INK, lw=8)
    a.poly(blob_pts(166, 186, 30, 24, 0.12, 12, a.rng), fill="silver", outline=INK, lw=8)
    a.poly(blob_pts(348, 184, 30, 24, 0.12, 12, a.rng), fill="silver", outline=INK, lw=8)
    # big head
    a.ellipse(256, 214, 96, 92, fill="skin", outline=INK, lw=11)
    # exposed brain
    a.poly(blob_pts(256, 122, 84, 46, 0.09, 20, a.rng), fill="pink", outline=INK, lw=9)
    a.line(smooth([(198, 124), (220, 110), (240, 128), (260, 112), (282, 128), (302, 112), (316, 124)], 8), fill=dark("pink", 0.45), width=6)
    a.line(smooth([(214, 142), (236, 132), (256, 146), (278, 132), (296, 142)], 8), fill=dark("pink", 0.45), width=6)
    # glasses
    a.circle(216, 222, 38, outline=INK, lw=10)
    a.circle(292, 220, 38, outline=INK, lw=10)
    a.line([(254, 220), (254, 220)], fill=INK, width=10)
    a.line([(178, 218), (160, 214)], fill=INK, width=8)
    a.line([(330, 216), (352, 210)], fill=INK, width=8)
    a.eye(216, 222, 25, 26, lw=6, look=(0.2, 0.15), pie=True, pie_dir=-0.9)
    a.eye(292, 220, 25, 26, lw=6, look=(0.2, 0.15), pie=True, pie_dir=-0.9)
    # nose + mouth
    a.ellipse(256, 254, 12, 9, fill="tan", outline=INK, lw=5)
    open_mouth(a, 258, 286, 34, 24, lw=8, tongue=True, teeth=True)


def char_gunk(a, mode="avatar"):
    # puddle
    a.ellipse(256, 442, 152, 24, fill="lime", outline=INK, lw=11)
    a.ellipse(230, 438, 60, 9, fill=light("lime", 0.4))
    # drips
    for (x, y, r) in [(180, 420, 20), (252, 430, 18), (330, 422, 22)]:
        halo_drip(a, x, y, r, "lime", lw=9)
    # main blob
    pts = blob_pts(256, 294, 136, 116, 0.07, 22, a.rng)
    a.poly(shift(pts, 9, 10), fill=INK)
    a.poly(pts, fill="lime", outline=INK, lw=11)
    for (x, y, r) in [(186, 218, 16), (330, 330, 19), (196, 350, 11)]:
        a.circle(x, y, r, fill=light("lime", 0.4), outline=INK, lw=5)
    # arms
    arm(a, [(146, 310), (92, 288), (82, 238)], "lime", width=28, glove_r=22, ink_w=9)
    arm(a, [(366, 310), (420, 284), (430, 232)], "lime", width=28, glove_r=22, ink_w=9)
    # goo drip from right glove
    a.tube([(448, 258), (454, 290)], 6, "lime", ink_w=4)
    halo_drip(a, 454, 308, 9, "lime", lw=6)
    # face
    a.eye(214, 266, 27, 30, lw=7, look=(-0.4, 0.3), pie=True, pie_dir=-0.9)
    a.eye(292, 262, 27, 30, lw=7, look=(-0.4, 0.3), pie=True, pie_dir=-0.9)
    a.line([(184, 236), (232, 248)], fill=INK, width=10, caps=False)
    a.line([(270, 246), (318, 232)], fill=INK, width=10, caps=False)
    grin(a, 256, 320, 132, 46, lw=10, fill="cream", teeth=True)
    a.ellipse(256, 356, 26, 12, fill="red", outline=INK, lw=6)


def char_hare(a, mode="avatar"):
    if mode != "token":
        for (y, x0, x1) in [(262, 46, 96), (302, 36, 88), (342, 50, 100)]:
            a.line([(x0, y), (x1, y)], fill="cream", width=9)
    # ears
    a.tube([(268, 150), (214, 96), (162, 78)], 24, "tan", ink_w=9, hi=light("tan", 0.35))
    a.tube([(300, 144), (250, 84), (196, 66)], 24, "tan", ink_w=9, hi=light("tan", 0.35))
    inner_ear(a, [(262, 142), (218, 100), (176, 84)], 9)
    inner_ear(a, [(294, 136), (252, 94), (208, 76)], 9)
    # legs (sprinting)
    leg(a, [(218, 400), (180, 428), (152, 418)], "tan", width=26, shoe_color="red", shoe_ang=0.05, shoe_len=34, shoe_h=17)
    leg(a, [(292, 400), (334, 438), (366, 424)], "tan", width=26, shoe_color="red", shoe_ang=-0.15, shoe_len=34, shoe_h=17)
    # tail
    a.circle(184, 356, 24, fill="cream", outline=INK, lw=9)
    # torso + shorts
    a.ellipse(255, 330, 60, 72, fill="cream", outline=INK, lw=11, rot=0.1)
    a.ellipse(240, 390, 68, 34, fill="blue", outline=INK, lw=10)
    a.line([(232, 266), (250, 356)], fill="red", width=7, caps=False)
    # arms pumping
    arm(a, [(205, 296), (160, 266), (128, 300)], "tan", width=20, glove_r=20, ink_w=8)
    arm(a, [(305, 296), (360, 252), (392, 286)], "tan", width=20, glove_r=20, ink_w=8)
    # head
    a.circle(290, 190, 68, fill="tan", outline=INK, lw=11)
    a.ellipse(326, 214, 44, 36, fill="cream", outline=INK, lw=8)
    a.eye(282, 176, 20, 22, lw=6, look=(0.5, 0.1), pie=True, pie_dir=-0.9)
    a.eye(330, 170, 19, 21, lw=6, look=(0.5, 0.1), pie=True, pie_dir=-0.9)
    a.poly([(350, 196), (370, 202), (350, 212)], fill="pink", outline=INK, lw=5)
    grin(a, 320, 232, 56, 20, lw=7, fill="cream", teeth=True)
    for (x0, y0, x1, y1) in [(352, 214, 392, 204), (352, 216, 392, 220), (350, 220, 386, 236)]:
        a.line([(x0, y0), (x1, y1)], fill=INK, width=4)
    for (sx, sy) in [(356, 126), (388, 132)]:
        a.ellipse(sx, sy, 8, 12, fill="sky", outline=INK, lw=5, rot=0.5)


def char_heckler(a, mode="avatar"):
    # legs
    leg(a, [(224, 394), (202, 432), (188, 456)], "brown", width=24, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(268, 394), (298, 432), (320, 456)], "brown", width=24, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # sound arcs
    for (x, y0, y1, col) in [(452, 174, 288, "red"), (468, 188, 274, "ink")]:
        arc = [(x + 9 * math.sin((y - y0) / (y1 - y0) * math.pi), y) for y in [y0 + (y1 - y0) * i / 10 for i in range(11)]]
        a.line(arc, fill=col, width=8)
    # torso
    a.ellipse(240, 330, 58, 78, fill="teal", outline=INK, lw=11, rot=-0.08)
    a.line([(232, 260), (228, 400)], fill="cream", width=7, caps=False)
    a.line([(212, 268), (214, 392)], fill="cream", width=6, caps=False)
    a.line([(258, 262), (248, 392)], fill="cream", width=6, caps=False)
    # head
    a.poly([(182, 150), (164, 120), (200, 136)], fill="orange", outline=INK, lw=8)
    a.poly([(276, 132), (304, 108), (300, 144)], fill="orange", outline=INK, lw=8)
    a.circle(166, 190, 14, fill="skin", outline=INK, lw=7)
    a.circle(232, 186, 66, fill="skin", outline=INK, lw=11)
    # newsboy cap
    a.ellipse(230, 140, 72, 38, fill="brown", outline=INK, lw=10)
    a.poly([(272, 142), (340, 150), (340, 166), (276, 160)], fill="brown", outline=INK, lw=8)
    a.circle(230, 102, 8, fill="brown", outline=INK, lw=5)
    # face
    a.eye(214, 182, 20, 18, lw=6, look=(0.55, 0.1), pie=True, pie_dir=-0.9)
    a.eye(264, 178, 20, 18, lw=6, look=(0.55, 0.1), pie=True, pie_dir=-0.9)
    a.line([(190, 158), (234, 168)], fill=INK, width=8, caps=False)
    a.line([(244, 164), (286, 154)], fill=INK, width=8, caps=False)
    a.ellipse(270, 200, 14, 11, fill="tan", outline=INK, lw=6)
    # shouting mouth
    a.ellipse(270, 226, 19, 17, fill="mouth", outline=INK, lw=7)
    a.ellipse(270, 232, 10, 7, fill="red", outline=INK, lw=4)
    # megaphone (in front of mouth, pointing right)
    a.poly([(282, 190), (430, 152), (436, 300), (282, 244)], fill="orange", outline=INK, lw=11)
    a.ellipse(434, 226, 18, 76, fill="yellow", outline=INK, lw=10)
    a.ellipse(434, 226, 8, 52, fill="ink", outline=INK, lw=4)
    a.line([(282, 190), (282, 244)], fill=INK, width=10, caps=False)
    a.tube([(332, 250), (340, 300)], 14, "brown", ink_w=8)
    # arms
    arm(a, [(200, 292), (160, 258), (130, 226)], "teal", width=22, glove_r=20, ink_w=9)
    arm(a, [(280, 292), (310, 286), (334, 268)], "teal", width=22, glove_r=20, ink_w=9, glove_rot=-0.6)


def char_huge_baby(a, mode="avatar"):
    # tiny racer pushed away (bottom right)
    a.circle(410, 400, 22, fill="blue", outline=INK, lw=8)
    a.eye(403, 398, 6, 7, lw=3, pie=False, pupil=0.5, highlight=False)
    a.eye(417, 396, 6, 7, lw=3, pie=False, pupil=0.5, highlight=False)
    a.ellipse(410, 430, 18, 14, fill="blue", outline=INK, lw=7)
    for (x0, y0, x1, y1) in [(432, 380, 446, 372), (432, 398, 448, 396), (430, 416, 444, 422)]:
        a.line([(x0, y0), (x1, y1)], fill=INK, width=6)
    # legs
    leg(a, [(204, 420), (186, 446), (174, 456)], "skin", width=34, shoe_color="white", shoe_ang=0.0, shoe_len=34, shoe_h=18)
    leg(a, [(306, 420), (326, 446), (338, 456)], "skin", width=34, shoe_color="white", shoe_ang=0.0, shoe_len=34, shoe_h=18)
    # diaper body
    a.ellipse(256, 352, 104, 84, fill="cream", outline=INK, lw=11)
    a.line([(164, 310), (348, 310)], fill=light("cream", 0.4), width=8, caps=False)
    a.poly([(236, 286), (276, 286), (276, 302), (236, 302)], fill="yellow", outline=INK, lw=6)
    a.circle(256, 294, 6, fill="cream", outline=INK, lw=4)
    # arms: left holds rattle, right waves
    arm(a, [(166, 302), (126, 272), (112, 236)], "skin", width=32, glove_r=24, ink_w=10)
    arm(a, [(346, 300), (400, 300), (424, 252)], "skin", width=32, glove_r=24, ink_w=10)
    # rattle
    a.tube([(112, 228), (96, 176)], 14, "brown", ink_w=8)
    a.circle(94, 146, 36, fill="yellow", outline=INK, lw=10)
    for (x, y) in [(82, 134), (104, 130), (96, 158)]:
        a.circle(x, y, 7, fill="cream")
    a.circle(60, 160, 12, fill="red", outline=INK, lw=7)
    a.circle(126, 164, 12, fill="red", outline=INK, lw=7)
    # bonnet behind head
    a.ellipse(256, 172, 100, 92, fill="pink", outline=INK, lw=11)
    # head
    a.ellipse(256, 196, 80, 84, fill="skin", outline=INK, lw=11)
    # frilly bonnet band
    for (x, y) in [(188, 130), (216, 116), (246, 110), (276, 114), (304, 128), (324, 146)]:
        a.circle(x, y, 14, fill="cream", outline=INK, lw=7)
    # hair curl
    a.tube([(252, 96), (262, 78), (282, 86), (274, 104)], 12, "brown", ink_w=8)
    # face
    a.eye(220, 196, 26, 29, lw=7, look=(0.2, 0.25), pie=True, pie_dir=-0.9)
    a.eye(292, 192, 26, 29, lw=7, look=(0.2, 0.25), pie=True, pie_dir=-0.9)
    a.circle(188, 232, 16, fill="pink")
    a.circle(326, 228, 16, fill="pink")
    # pacifier
    a.circle(256, 248, 26, fill="yellow", outline=INK, lw=9)
    a.circle(256, 248, 12, fill="cream", outline=INK, lw=6)
    a.tube([(236, 258), (246, 276), (266, 276), (278, 258)], 8, "pink", ink_w=6)


def char_hypnotist(a, mode="avatar"):
    # hypnotic rings (avatar only)
    if mode != "token":
        for rr, col in [(190, "yellow"), (146, "cream")]:
            a.circle(252, 272, rr, outline=INK, lw=20)
            a.circle(252, 272, rr, outline=col, lw=8)
    # cape
    a.poly([(200, 262), (150, 280), (92, 420), (160, 438), (256, 400), (352, 438), (420, 420), (362, 280), (312, 262)],
           fill="purple", outline=INK, lw=11)
    # shoes
    shoe(a, 196, 444, 30, 15, 0.0, "ink", 9)
    shoe(a, 316, 444, 30, 15, 0.0, "ink", 9)
    # torso
    a.ellipse(256, 340, 60, 72, fill="yellow", outline=INK, lw=10)
    a.line([(256, 280), (256, 400)], fill=dark("yellow", 0.35), width=6, caps=False)
    for by in (306, 334, 362):
        a.circle(256, by, 5, fill="ink")
    # arms
    arm(a, [(200, 306), (146, 300), (110, 262)], "yellow", width=24, glove_r=22, ink_w=9)
    arm(a, [(312, 306), (360, 290), (386, 250)], "yellow", width=24, glove_r=22, ink_w=9, glove_rot=0.2)
    # watch chain + pocket watch
    for (x, y) in [(392, 276), (398, 290), (402, 304)]:
        a.circle(x, y, 6, fill="yellow_deep", outline=INK, lw=4)
    a.circle(404, 312, 9, outline=INK, lw=7)
    a.circle(404, 346, 34, fill="yellow", outline=INK, lw=10)
    a.circle(404, 346, 22, fill="cream", outline=INK, lw=7)
    for k in range(4):
        ang = k * math.pi / 2
        a.line([(404 + math.cos(ang) * 15, 346 + math.sin(ang) * 15), (404 + math.cos(ang) * 20, 346 + math.sin(ang) * 20)], fill=INK, width=4)
    a.line([(404, 346), (404, 330)], fill=INK, width=5)
    a.line([(404, 346), (416, 351)], fill=INK, width=5)
    # head
    a.circle(184, 188, 14, fill="skin", outline=INK, lw=7)
    a.circle(328, 184, 14, fill="skin", outline=INK, lw=7)
    a.ellipse(256, 182, 74, 74, fill="skin", outline=INK, lw=11)
    # turban + feather
    a.tube([(300, 100), (342, 70), (368, 92)], 20, "pink", ink_w=8, n=8)
    a.tube([(304, 100), (338, 78), (358, 94)], 8, "cream", ink_w=2, n=8)
    a.poly(blob_pts(256, 128, 96, 58, 0.04, 18, a.rng), fill="purple", outline=INK, lw=11)
    a.line(smooth([(186, 132), (230, 112), (282, 118), (322, 136)], 8), fill="yellow", width=8)
    a.line(smooth([(196, 152), (238, 138), (284, 142), (314, 154)], 8), fill="yellow", width=8)
    a.poly([(164, 162), (348, 162), (342, 184), (170, 184)], fill="yellow", outline=INK, lw=8)
    a.circle(256, 172, 15, fill="red", outline=INK, lw=7)
    # spiral eyes
    a.eye(226, 192, 27, 29, lw=6, spiral=True)
    a.eye(288, 190, 27, 29, lw=6, spiral=True)
    a.line([(202, 160), (244, 164)], fill=INK, width=7, caps=False)
    a.line([(272, 164), (312, 158)], fill=INK, width=7, caps=False)
    # nose + moustache + mouth
    a.ellipse(256, 204, 11, 9, fill="tan", outline=INK, lw=5)
    a.tube([(244, 220), (228, 214), (214, 206)], 8, "ink", ink_w=3, n=6)
    a.tube([(268, 220), (284, 214), (298, 206)], 8, "ink", ink_w=3, n=6)
    a.ellipse(256, 228, 17, 10, fill="mouth", outline=INK, lw=6)


def char_inchworm(a, mode="avatar"):
    # tail raised behind
    a.tube([(96, 366), (74, 296), (96, 228)], 56, "lime", ink_w=11, hi=light("lime", 0.35))
    # arch body
    pts = [(100, 218)] + smooth([(100, 218), (140, 148), (220, 114), (300, 148), (332, 226)], 12)
    a.tube(pts, 62, "lime", ink_w=11, hi=light("lime", 0.35), n=10)
    belly = [(x, y + 18) for (x, y) in pts[2:-1]]
    a.tube(belly, 12, "cream", ink_w=5, n=10)
    for i in range(1, len(pts) - 1, 2):
        x, y = pts[i]
        a.line([(x - 7, y - 24), (x + 7, y + 24)], fill=dark("lime", 0.35), width=6, caps=False)
    # tiny legs with red shoes
    leg(a, [(160, 190), (154, 214), (150, 232)], "lime", width=16, shoe_color="red", shoe_ang=0.05, shoe_len=22, shoe_h=11)
    leg(a, [(238, 168), (236, 194), (234, 214)], "lime", width=16, shoe_color="red", shoe_ang=0.0, shoe_len=22, shoe_h=11)
    leg(a, [(306, 188), (314, 212), (320, 230)], "lime", width=16, shoe_color="red", shoe_ang=-0.05, shoe_len=22, shoe_h=11)
    # antennae
    a.tube([(382, 218), (404, 192)], 9, "lime", ink_w=6)
    a.circle(406, 190, 10, fill="yellow", outline=INK, lw=6)
    a.tube([(362, 210), (378, 178)], 9, "lime", ink_w=6)
    a.circle(380, 174, 10, fill="yellow", outline=INK, lw=6)
    # head
    a.circle(356, 262, 52, fill="lime", outline=INK, lw=11)
    a.circle(322, 280, 9, fill="pink")
    a.circle(394, 276, 9, fill="pink")
    a.eye(342, 254, 15, 17, lw=6, look=(0.35, 0.3), pie=True, pie_dir=-0.9)
    a.eye(378, 250, 15, 17, lw=6, look=(0.35, 0.3), pie=True, pie_dir=-0.9)
    a.line([(326, 232), (352, 236)], fill=INK, width=6, caps=False)
    a.line([(366, 234), (392, 228)], fill=INK, width=6, caps=False)
    grin(a, 360, 284, 52, 20, lw=7, fill="cream", teeth=True)


def char_lackey(a, mode="avatar"):
    # legs
    leg(a, [(220, 400), (204, 436), (192, 458)], "grey", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(300, 400), (320, 436), (336, 458)], "grey", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # coat body
    a.ellipse(268, 338, 74, 84, fill="grey", outline=INK, lw=11)
    a.line([(256, 262), (252, 410)], fill=dark("grey", 0.35), width=7, caps=False)
    for by in (292, 320, 348, 376):
        a.circle(236, by, 6, fill="yellow", outline=INK, lw=3)
    # apron
    a.poly([(196, 330), (322, 330), (330, 420), (190, 420)], fill="cream", outline=INK, lw=9)
    a.line([(196, 366), (326, 366)], fill=INK, width=6, caps=False)
    # tray arm (left)
    arm(a, [(206, 286), (150, 262), (114, 250)], "grey", width=24, glove_r=20, ink_w=9, glove_rot=-0.2)
    # tray + drinks + dice
    a.tube([(104, 242), (60, 234)], 12, "brown", ink_w=8)
    a.ellipse(90, 238, 46, 14, rot=-0.08, fill="yellow", outline=INK, lw=10)
    a.ellipse(90, 233, 40, 9, rot=-0.08, fill=light("yellow", 0.45))
    a.poly([(114, 188), (132, 188), (128, 224), (118, 224)], fill="sky", outline=INK, lw=6)
    a.poly([(117, 204), (129, 202), (127, 222), (119, 222)], fill="lime")
    draw_die(a, 94, 214, 36, "cream", 5, rot=0.1, lw=7)
    draw_die(a, 56, 218, 32, "cream", 3, rot=-0.15, lw=7)
    # towel arm (right)
    arm(a, [(330, 290), (372, 320), (374, 348)], "grey", width=24, glove_r=20, ink_w=9, glove_rot=0.6)
    a.poly([(352, 342), (410, 334), (422, 420), (366, 430)], fill="cream", outline=INK, lw=9)
    for k in range(3):
        a.line([(362 + k * 18, 352), (368 + k * 18, 424)], fill="red", width=6, caps=False)
    # head
    a.circle(192, 196, 14, fill="skin", outline=INK, lw=7)
    a.circle(332, 190, 14, fill="skin", outline=INK, lw=7)
    a.circle(262, 186, 70, fill="skin", outline=INK, lw=11)
    # bowl-cut hair
    a.poly([(190, 182), (196, 140), (226, 112), (262, 104), (300, 114), (326, 146), (332, 182),
            (310, 160), (286, 148), (262, 146), (236, 150), (212, 166)], fill="orange", outline=INK, lw=10)
    # face
    a.eye(236, 190, 18, 20, lw=6, look=(-0.3, 0.2), pie=True, pie_dir=-0.9)
    a.eye(290, 186, 18, 20, lw=6, look=(-0.3, 0.2), pie=True, pie_dir=-0.9)
    a.line([(212, 166), (244, 170)], fill=INK, width=7, caps=False)
    a.line([(274, 170), (308, 162)], fill=INK, width=7, caps=False)
    a.ellipse(266, 204, 12, 10, fill="tan", outline=INK, lw=6)
    a.circle(210, 222, 11, fill="pink")
    a.circle(318, 216, 11, fill="pink")
    grin(a, 262, 230, 50, 18, lw=8, fill="cream", teeth=True)
    for (sx, sy) in [(350, 152), (374, 170)]:
        a.ellipse(sx, sy, 7, 11, fill="sky", outline=INK, lw=5, rot=0.5)


def char_leaptoad(a, mode="avatar"):
    # jump arc dashes + tiny leaping kid (avatar only)
    if mode != "token":
        for (x, y, ang) in [(110, 190, -0.5), (150, 150, -0.25), (200, 128, -0.1), (250, 122, 0.05), (300, 130, 0.2), (380, 160, 0.4)]:
            a.line([(x - 18 * math.cos(ang), y - 18 * math.sin(ang)), (x + 18 * math.cos(ang), y + 18 * math.sin(ang))], fill="cream", width=9)
        a.circle(96, 398, 18, fill="orange", outline=INK, lw=8)
        a.eye(90, 396, 5, 6, lw=3, pie=False, pupil=0.5, highlight=False)
        a.eye(102, 395, 5, 6, lw=3, pie=False, pupil=0.5, highlight=False)
        a.ellipse(96, 422, 14, 12, fill="orange", outline=INK, lw=7)
    # kicked back legs
    a.tube([(206, 312), (148, 338), (120, 306)], 32, "lime", ink_w=10, hi=light("lime", 0.35))
    a.tube([(380, 312), (430, 334), (452, 296)], 32, "lime", ink_w=10, hi=light("lime", 0.35))
    # arms
    arm(a, [(196, 262), (140, 234), (112, 266)], "lime", width=26, glove_r=22, ink_w=9)
    arm(a, [(378, 262), (426, 244), (444, 282)], "lime", width=26, glove_r=22, ink_w=9)
    # eye bumps
    a.circle(238, 170, 42, fill="lime", outline=INK, lw=11)
    a.circle(322, 166, 42, fill="lime", outline=INK, lw=11)
    # head + belly
    a.ellipse(286, 252, 112, 78, fill="lime", outline=INK, lw=11)
    a.ellipse(292, 280, 74, 38, fill=light("lime", 0.55))
    # wide grin
    a.ellipse(292, 280, 62, 20, fill="mouth", outline=INK, lw=9)
    a.ellipse(292, 288, 34, 10, fill="red", outline=INK, lw=5)
    grin(a, 292, 266, 108, 26, lw=8, fill=None, teeth=False)
    # eyes look up
    a.eye(240, 166, 26, 28, lw=7, look=(0.25, -0.35), pie=True, pie_dir=-0.9)
    a.eye(324, 162, 26, 28, lw=7, look=(0.25, -0.35), pie=True, pie_dir=-0.9)
    a.line([(218, 128), (258, 136)], fill=INK, width=8, caps=False)
    a.line([(302, 134), (342, 124)], fill=INK, width=8, caps=False)
    a.circle(270, 232, 5, fill="ink")
    a.circle(310, 230, 5, fill="ink")
    for (sx, sy) in [(232, 260), (256, 284)]:
        a.ellipse(sx, sy, 7, 11, fill="cream", outline=INK, lw=4, rot=0.4)


def char_legs(a, mode="avatar"):
    # left giant leg (viewer left)
    a.tube([(190, 444), (186, 380), (200, 300), (196, 220), (206, 132)], 58, "skin", ink_w=11, hi=light("skin", 0.35))
    # right giant leg
    a.tube([(322, 444), (326, 376), (312, 300), (318, 226), (306, 150)], 58, "skin", ink_w=11, hi=light("skin", 0.35))
    # knee dimples / knee socks
    a.tube([(200, 176), (204, 140)], 60, "cream", ink_w=10)
    a.line([(175, 164), (225, 160)], fill="red", width=8, caps=False)
    a.tube([(310, 196), (306, 158)], 60, "cream", ink_w=10)
    a.line([(282, 186), (334, 180)], fill="red", width=8, caps=False)
    # shoes on top
    a.ellipse(202, 104, 30, 56, rot=-1.3, fill="red", outline=INK, lw=11)
    a.ellipse(304, 124, 30, 56, rot=-1.4, fill="red", outline=INK, lw=11)
    a.line([(190, 130), (214, 134)], fill="cream", width=7)
    a.line([(290, 148), (316, 152)], fill="cream", width=7)
    # shorts
    a.poly([(150, 430), (368, 430), (362, 476), (304, 476), (256, 450), (210, 476), (150, 476)], fill="blue", outline=INK, lw=11)
    a.line([(256, 436), (256, 456)], fill="cream", width=7, caps=False)
    a.circle(256, 438, 9, fill="cream", outline=INK, lw=5)
    # tiny athlete peeking from behind right leg
    a.circle(350, 236, 26, fill="skin", outline=INK, lw=9)
    a.ellipse(350, 214, 30, 14, fill="blue", outline=INK, lw=7)
    a.poly([(374, 216), (398, 224), (376, 230)], fill="blue", outline=INK, lw=6)
    a.eye(342, 238, 6, 7, lw=3, pie=False, pupil=0.5, highlight=False)
    a.eye(358, 236, 6, 7, lw=3, pie=False, pupil=0.5, highlight=False)


def char_lovable_loser(a, mode="avatar"):
    # legs
    leg(a, [(226, 410), (214, 444), (206, 462)], "tan", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=15)
    leg(a, [(288, 410), (300, 444), (310, 462)], "tan", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=15)
    # torso in striped jersey
    a.ellipse(256, 344, 80, 80, fill="sky", outline=INK, lw=11)
    for (x, w) in [(214, 14), (256, 18), (298, 14)]:
        a.line([(x, 286), (x - 4, 404)], fill="cream", width=w, caps=False)
    # arms
    arm(a, [(198, 308), (150, 292), (120, 264)], "tan", width=24, glove_r=21, ink_w=9)
    arm(a, [(314, 308), (366, 280), (388, 232)], "tan", width=24, glove_r=22, ink_w=9)
    # tiny silver cup
    a.ellipse(104, 240, 24, 20, fill="silver", outline=INK, lw=9)
    a.ellipse(104, 232, 16, 6, fill=light("silver", 0.4))
    a.tube([(84, 232), (76, 238), (84, 248)], 8, "silver", ink_w=5, n=5)
    a.tube([(124, 232), (132, 238), (124, 248)], 8, "silver", ink_w=5, n=5)
    a.line([(104, 260), (104, 272)], fill="silver", width=8)
    a.ellipse(104, 276, 16, 7, fill="silver", outline=INK, lw=7)
    # head
    a.circle(184, 200, 14, fill="skin", outline=INK, lw=7)
    a.circle(330, 196, 14, fill="skin", outline=INK, lw=7)
    a.circle(256, 196, 72, fill="skin", outline=INK, lw=11)
    # mop hair with cowlick
    a.poly(blob_pts(256, 130, 80, 42, 0.1, 16, a.rng), fill="brown", outline=INK, lw=10)
    a.tube([(258, 100), (270, 76), (292, 84)], 16, "brown", ink_w=8, n=6)
    # forehead bandage
    bpts = torn_rect(256, 148, 26, 8, -0.05, None, 0, 4)
    a.poly(bpts, fill="cream", outline=INK, lw=6)
    a.line([(250, 142), (262, 154)], fill=INK, width=4)
    a.line([(262, 142), (250, 154)], fill=INK, width=4)
    # face
    a.eye(226, 196, 22, 24, lw=6, look=(-0.25, 0.3), pie=True, pie_dir=-0.9)
    a.eye(288, 192, 22, 24, lw=6, look=(-0.25, 0.3), pie=True, pie_dir=-0.9)
    a.line([(204, 168), (240, 170)], fill=INK, width=7, caps=False)
    a.line([(274, 172), (310, 164)], fill=INK, width=7, caps=False)
    a.ellipse(256, 208, 12, 10, fill="tan", outline=INK, lw=5)
    a.circle(204, 228, 12, fill="pink")
    a.circle(308, 224, 12, fill="pink")
    # sad wavy mouth
    a.line(smooth([(224, 246), (240, 238), (260, 250), (280, 238), (298, 248)], 8), fill=INK, width=8)
    # cheek bandaid
    bb = torn_rect(306, 228, 16, 6, 0.45, None, 0, 4)
    a.poly(bb, fill="cream", outline=INK, lw=5)
    a.circle(304, 226, 2, fill="ink")
    a.circle(310, 230, 2, fill="ink")
    # sweat
    for (sx, sy) in [(336, 150), (360, 166)]:
        a.ellipse(sx, sy, 7, 11, fill="sky", outline=INK, lw=5, rot=0.5)


def char_magician(a, mode="avatar"):
    # cape
    a.poly([(196, 286), (140, 300), (88, 408), (160, 436), (256, 410), (352, 436), (424, 408), (372, 300), (316, 286)],
           fill="red", outline=INK, lw=11)
    # shoes
    a.ellipse(214, 450, 30, 14, fill="ink", outline=INK, lw=8)
    a.ellipse(298, 450, 30, 14, fill="ink", outline=INK, lw=8)
    # tuxedo torso
    a.ellipse(256, 352, 68, 82, fill="navy", outline=INK, lw=11)
    a.poly([(232, 288), (256, 342), (280, 288)], fill="cream", outline=INK, lw=6)
    a.poly([(230, 298), (256, 310), (230, 322)], fill="red", outline=INK, lw=6)
    a.poly([(282, 298), (256, 310), (282, 322)], fill="red", outline=INK, lw=6)
    a.circle(256, 310, 7, fill="red", outline=INK, lw=4)
    for by in (350, 376, 402):
        a.circle(248, by, 5, fill="yellow", outline=INK, lw=3)
    # arms
    arm(a, [(196, 330), (150, 300), (130, 266)], "navy", width=24, glove_r=21, ink_w=9)
    arm(a, [(316, 330), (372, 330), (390, 300)], "navy", width=24, glove_r=21, ink_w=9)
    # wand
    a.tube([(120, 268), (98, 202)], 12, "brown", ink_w=8)
    a.tube([(98, 202), (96, 168)], 12, "cream", ink_w=8)
    a.poly(star_pts(94, 144, 30, 14, 5, -0.2), fill="yellow", outline=INK, lw=8)
    # head
    a.circle(198, 214, 13, fill="skin", outline=INK, lw=7)
    a.circle(314, 210, 13, fill="skin", outline=INK, lw=7)
    a.circle(256, 210, 58, fill="skin", outline=INK, lw=11)
    # rabbit ears popping out of the hat
    a.tube([(234, 84), (224, 58), (206, 60)], 26, "cream", ink_w=9, hi=light("cream", 0.4), n=8)
    a.tube([(272, 84), (282, 56), (300, 60)], 26, "cream", ink_w=9, hi=light("cream", 0.4), n=8)
    a.tube([(232, 80), (224, 60), (210, 62)], 9, "pink", ink_w=2, n=6)
    a.tube([(274, 80), (282, 58), (294, 62)], 9, "pink", ink_w=2, n=6)
    # top hat
    a.poly([(190, 154), (322, 154), (328, 70), (184, 70)], fill="ink", outline=INK, lw=10)
    a.poly([(188, 132), (324, 132), (326, 106), (186, 106)], fill="purple", outline=INK, lw=7)
    a.ellipse(256, 154, 86, 20, fill="ink", outline=INK, lw=10)
    a.line([(204, 88), (198, 124)], fill="cream", width=6, caps=False)
    # face
    a.eye(232, 212, 18, 20, lw=6, look=(0.2, 0.2), pie=True, pie_dir=-0.9)
    a.eye(280, 208, 18, 20, lw=6, look=(0.2, 0.2), pie=True, pie_dir=-0.9)
    a.line([(178, 192), (226, 196)], fill=INK, width=8, caps=False)
    a.ellipse(256, 228, 13, 11, fill="tan", outline=INK, lw=6)
    a.tube([(256, 236), (236, 236), (220, 226)], 8, "brown", ink_w=3, n=6)
    a.tube([(256, 236), (276, 236), (292, 226)], 8, "brown", ink_w=3, n=6)
    a.ellipse(258, 254, 24, 11, fill="mouth", outline=INK, lw=6)
    a.ellipse(258, 258, 13, 5, fill="red")


def char_mastermind(a, mode="avatar"):
    # strategy board behind right
    bpts = torn_rect(384, 240, 62, 84, 0.06, None, 0, 8)
    a.poly(shift(bpts, 7, 8), fill=INK)
    a.poly(bpts, fill="cream", outline=INK, lw=9)
    for r in range(4):
        for c in range(3):
            x, y = rot_pt(384 - 32 + c * 26, 240 - 48 + r * 26, 384, 240, 0.06)
            col = ("navy", "cream", "red", "yellow")[(r + c) % 4]
            a.circle(x, y, 8, fill=col, outline=INK, lw=4)
    # legs
    leg(a, [(224, 402), (210, 438), (200, 460)], "navy", width=28, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(292, 402), (304, 438), (316, 460)], "navy", width=28, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # coat
    a.ellipse(250, 344, 78, 86, fill="navy", outline=INK, lw=11)
    a.poly([(224, 290), (276, 290), (284, 410), (216, 410)], fill="cream", outline=INK, lw=7)
    for by in (316, 346, 376):
        a.circle(250, by, 5, fill="ink")
    a.poly([(204, 280), (250, 330), (196, 344)], fill="navy", outline=INK, lw=8)
    a.poly([(296, 280), (250, 330), (304, 344)], fill="navy", outline=INK, lw=8)
    # arms
    arm(a, [(186, 316), (140, 300), (114, 264)], "navy", width=26, glove_r=21, ink_w=9)
    arm(a, [(322, 320), (374, 300), (392, 270)], "navy", width=26, glove_r=21, ink_w=9, glove_rot=0.3)
    # chess knight in left hand
    knight = [(106, 268), (84, 248), (78, 216), (90, 196), (106, 190), (100, 172), (112, 164), (124, 180),
              (138, 192), (136, 218), (132, 246), (122, 264)]
    a.poly(shift(knight, 5, 6), fill=INK)
    a.poly(knight, fill="cream", outline=INK, lw=8)
    a.eye(108, 206, 5, 6, lw=3, pie=False, pupil=0.5, highlight=False)
    # head
    a.circle(178, 198, 14, fill="skin", outline=INK, lw=7)
    a.circle(322, 194, 14, fill="skin", outline=INK, lw=7)
    a.circle(250, 192, 70, fill="skin", outline=INK, lw=11)
    # slick hair
    a.poly([(180, 184), (188, 140), (220, 118), (256, 110), (292, 120), (318, 148), (322, 186),
            (296, 152), (256, 140), (216, 154), (194, 176)], fill="navy", outline=INK, lw=9)
    a.line([(226, 128), (290, 128)], fill=light("navy", 0.4), width=6, caps=False)
    # monocle chain
    a.tube([(312, 200), (334, 232), (326, 262)], 5, "yellow", ink_w=2, n=6)
    # face
    a.eye(220, 196, 17, 19, lw=6, look=(-0.5, 0.1), pie=True, pie_dir=-0.9)
    a.circle(286, 190, 27, outline=INK, lw=9)
    a.eye(286, 190, 17, 19, lw=6, look=(-0.5, 0.1), pie=True, pie_dir=-0.9)
    a.line([(198, 172), (238, 178)], fill=INK, width=8, caps=False)
    a.line([(268, 176), (306, 166)], fill=INK, width=8, caps=False)
    a.ellipse(254, 212, 14, 11, fill="tan", outline=INK, lw=6)
    a.tube([(254, 226), (230, 232), (208, 220)], 9, "brown", ink_w=4, n=6)
    a.tube([(254, 226), (280, 232), (300, 218)], 9, "brown", ink_w=4, n=6)
    a.line([(238, 240), (270, 240)], fill=INK, width=7, caps=False)
    a.poly([(240, 248), (254, 268), (268, 248)], fill="brown", outline=INK, lw=6)


def char_mouth(a, mode="avatar"):
    # tiny legs
    leg(a, [(238, 372), (228, 420), (218, 448)], "sky", width=22, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(278, 372), (290, 420), (302, 448)], "sky", width=22, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # tiny arms
    arm(a, [(122, 300), (84, 316), (64, 340)], "sky", width=20, glove_r=20, ink_w=9)
    arm(a, [(390, 300), (430, 316), (446, 340)], "sky", width=20, glove_r=20, ink_w=9)
    # lips
    lp = blob_pts(256, 256, 152, 118, 0.04, 24, a.rng)
    a.poly(shift(lp, 9, 10), fill=INK)
    a.poly(lp, fill="red", outline=INK, lw=12)
    a.ellipse(256, 190, 86, 18, fill="pink")
    # inside of the mouth
    a.ellipse(256, 264, 118, 64, fill="mouth", outline=INK, lw=10)
    a.ellipse(256, 300, 56, 24, fill="red", outline=INK, lw=7)
    # top teeth
    a.poly([(152, 208), (362, 208), (342, 238), (306, 224), (268, 238), (230, 224), (190, 238)],
           fill="cream", outline=INK, lw=8)
    # bottom teeth
    a.poly([(198, 322), (316, 322), (302, 300), (268, 310), (232, 300)], fill="cream", outline=INK, lw=8)
    # eyes on the upper lip
    a.circle(206, 152, 32, fill="cream", outline=INK, lw=10)
    a.circle(306, 150, 32, fill="cream", outline=INK, lw=10)
    a.eye(206, 152, 30, 32, lw=8, look=(-0.25, 0.3), pie=True, pie_dir=-0.9)
    a.eye(306, 150, 30, 32, lw=8, look=(-0.25, 0.3), pie=True, pie_dir=-0.9)
    a.line([(172, 110), (238, 118)], fill=INK, width=9, caps=False)
    a.line([(274, 118), (340, 108)], fill=INK, width=9, caps=False)
    # sound accents
    a.line(smooth([(60, 250), (80, 264), (62, 280)], 6), fill="cream", width=9)
    a.line(smooth([(450, 254), (430, 268), (448, 284)], 6), fill="cream", width=9)
    a.ellipse(392, 190, 8, 12, fill="sky", outline=INK, lw=5, rot=0.5)


def char_party_animal(a, mode="avatar"):
    # legs
    leg(a, [(238, 404), (226, 438), (216, 458)], "brown", width=30, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(274, 404), (286, 438), (296, 458)], "brown", width=30, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # torso
    a.ellipse(256, 352, 92, 80, fill="brown", outline=INK, lw=11)
    a.ellipse(256, 366, 58, 58, fill="cream")
    # arms
    arm(a, [(178, 316), (128, 282), (110, 236)], "brown", width=28, glove_r=22, ink_w=9)
    arm(a, [(334, 316), (384, 300), (400, 258)], "brown", width=28, glove_r=22, ink_w=9)
    # noise roller in left hand
    a.tube([(110, 240), (100, 200)], 12, "yellow", ink_w=8)
    rpts = torn_rect(102, 170, 30, 46, -0.45, None, 0, 6)
    a.poly(shift(rpts, 5, 6), fill=INK)
    a.poly(rpts, fill="red", outline=INK, lw=9)
    for k in (-12, 0, 12):
        p1 = rot_pt(102 - 24, 170 + k, 102, 170, -0.45)
        p2 = rot_pt(102 + 24, 170 + k, 102, 170, -0.45)
        a.line([p1, p2], fill="yellow", width=6, caps=False)
    # balloon in right hand
    a.tube([(400, 256), (404, 220), (410, 190)], 5, "cream", ink_w=3, n=6)
    a.circle(410, 140, 44, fill="red", outline=INK, lw=10)
    a.ellipse(392, 122, 12, 7, rot=-0.6, fill="cream")
    a.poly(star_pts(418, 152, 14, 7, 5, 0.2), fill="yellow")
    a.poly([(400, 184), (420, 184), (410, 198)], fill="red", outline=INK, lw=6)
    # party hat
    a.poly([(214, 150), (300, 150), (256, 62)], fill="yellow", outline=INK, lw=10)
    a.circle(256, 58, 12, fill="pink", outline=INK, lw=7)
    for (x, y, col) in [(240, 118, "red"), (272, 108, "blue"), (252, 86, "red"), (286, 132, "blue")]:
        a.circle(x, y, 7, fill=col)
    # ears
    a.circle(180, 158, 34, fill="brown", outline=INK, lw=10)
    a.circle(332, 154, 34, fill="brown", outline=INK, lw=10)
    a.circle(180, 160, 18, fill="pink")
    a.circle(332, 156, 18, fill="pink")
    # head
    a.circle(256, 212, 78, fill="brown", outline=INK, lw=11)
    a.ellipse(256, 246, 44, 34, fill="cream", outline=None)
    a.ellipse(256, 232, 16, 12, fill="ink")
    a.ellipse(252, 228, 5, 3, fill="cream")
    a.eye(222, 198, 22, 24, lw=7, look=(0.2, 0.25), pie=True, pie_dir=-0.9)
    a.eye(290, 194, 22, 24, lw=7, look=(0.2, 0.25), pie=True, pie_dir=-0.9)
    a.line([(196, 168), (238, 176)], fill=INK, width=8, caps=False)
    a.line([(274, 174), (316, 164)], fill=INK, width=8, caps=False)
    a.circle(194, 238, 12, fill="pink")
    a.circle(318, 234, 12, fill="pink")
    a.ellipse(256, 264, 32, 20, fill="mouth", outline=INK, lw=8)
    a.ellipse(256, 272, 16, 8, fill="red", outline=INK, lw=4)
    a.poly([(242, 252), (250, 252), (246, 262)], fill="cream", outline=INK, lw=3)
    a.poly([(264, 252), (272, 252), (268, 262)], fill="cream", outline=INK, lw=3)


def flower(a, cx, cy, r, color, petals=5):
    for k in range(petals):
        ang = -math.pi / 2 + 2 * math.pi * k / petals
        px, py = cx + math.cos(ang) * r * 0.8, cy + math.sin(ang) * r * 0.8
        a.circle(px, py, r * 0.55 + 6, fill=INK)
    a.circle(cx, cy, r * 0.5 + 6, fill=INK)
    for k in range(petals):
        ang = -math.pi / 2 + 2 * math.pi * k / petals
        px, py = cx + math.cos(ang) * r * 0.8, cy + math.sin(ang) * r * 0.8
        a.circle(px, py, r * 0.55, fill=color)
    a.circle(cx, cy, r * 0.5, fill="yellow")
    a.circle(cx, cy, r * 0.26, fill="orange")


def wheel(a, cx, cy, r, spokes=8, hub="yellow", lw=14):
    a.circle(cx, cy, r, fill=None, outline=INK, lw=lw)
    a.circle(cx, cy, r - 11, fill=None, outline="cream", lw=5)
    for k in range(spokes):
        ang = math.pi * k / spokes
        a.line([(cx - math.cos(ang) * (r - 14), cy - math.sin(ang) * (r - 14)),
                (cx + math.cos(ang) * (r - 14), cy + math.sin(ang) * (r - 14))], fill=INK, width=4)
    a.circle(cx, cy, 10, fill=hub, outline=INK, lw=6)


def char_rocket_scientist(a, mode="avatar"):
    # launch smoke (avatar only)
    if mode != "token":
        cloud(a, 114, 378, 36)
        cloud(a, 152, 414, 28)
    # fins
    a.poly([(204, 260), (146, 298), (164, 374), (212, 352)], fill="red", outline=INK, lw=10)
    a.poly([(328, 260), (386, 298), (368, 374), (320, 352)], fill="red", outline=INK, lw=10)
    # rocket body
    right = smooth([(266, 100), (316, 180), (330, 280), (326, 372)], 8)
    left = smooth([(206, 372), (202, 280), (216, 180), (266, 100)], 8)
    a.poly(right + left, fill="cream", outline=INK, lw=11)
    # red nose cone
    nose = smooth([(266, 100), (298, 150), (306, 178)], 8) + smooth([(226, 178), (234, 150), (266, 100)], 8)
    a.poly(nose, fill="red", outline=INK, lw=10)
    # rivets
    for (x, y) in [(228, 316), (304, 316), (238, 344), (294, 344)]:
        a.circle(x, y, 6, fill="grey", outline=INK, lw=4)
    # face on the rocket
    a.eye(246, 230, 18, 20, lw=7, look=(0.2, 0.2), pie=True, pie_dir=-0.9)
    a.eye(286, 226, 18, 20, lw=7, look=(0.2, 0.2), pie=True, pie_dir=-0.9)
    a.line([(222, 200), (258, 206)], fill=INK, width=7, caps=False)
    a.line([(272, 204), (306, 196)], fill=INK, width=7, caps=False)
    a.circle(224, 260, 10, fill="pink")
    a.circle(308, 256, 10, fill="pink")
    grin(a, 266, 262, 52, 18, lw=8, fill="cream", teeth=True)
    # little scientist at lower left
    a.poly([(80, 420), (196, 420), (184, 386), (128, 370), (90, 388)], fill="cream", outline=INK, lw=10)
    a.poly([(112, 380), (136, 380), (132, 420), (116, 420)], fill="green", outline=INK, lw=6)
    for (x, y, r) in [(80, 334, 26), (172, 330, 26), (98, 306, 28), (152, 304, 28)]:
        a.circle(x, y, r, fill="silver", outline=INK, lw=9)
    a.circle(126, 340, 44, fill="skin", outline=INK, lw=10)
    a.circle(108, 340, 18, outline=INK, lw=8)
    a.circle(144, 338, 18, outline=INK, lw=8)
    a.eye(109, 340, 9, 11, lw=4, pie=False, pupil=0.6, look=(0.5, -0.6), highlight=False)
    a.eye(144, 338, 9, 11, lw=4, pie=False, pupil=0.6, look=(0.5, -0.6), highlight=False)
    a.ellipse(126, 356, 10, 8, fill="tan", outline=INK, lw=5)
    a.ellipse(126, 370, 13, 9, fill="mouth", outline=INK, lw=6)
    # tiny raised gloves
    a.ellipse(72, 394, 20, 22, fill="cream", outline=INK, lw=9)
    a.ellipse(180, 392, 20, 22, fill="cream", outline=INK, lw=9)
    for k in range(3):
        a.line([(58 + k * 9, 372), (54 + k * 9, 358)], fill=INK, width=5)


def char_romantic(a, mode="avatar"):
    # legs
    leg(a, [(226, 404), (212, 438), (202, 460)], "tan", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(286, 404), (300, 438), (312, 460)], "tan", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # torso
    a.ellipse(256, 348, 76, 80, fill="pink", outline=INK, lw=11)
    a.poly([(224, 290), (256, 330), (288, 290), (270, 284), (256, 302), (242, 284)], fill="cream", outline=INK, lw=6)
    a.line([(198, 384), (314, 384)], fill="red", width=9, caps=False)
    # arms
    arm(a, [(196, 312), (150, 292), (132, 262)], "tan", width=24, glove_r=21, ink_w=9)
    arm(a, [(316, 312), (362, 292), (380, 262)], "tan", width=24, glove_r=21, ink_w=9)
    # bouquet (left)
    for (x0, y0, x1, y1) in [(130, 250, 106, 222), (134, 250, 140, 216), (132, 250, 112, 228)]:
        a.tube([(x0, y0), ((x0 + x1) / 2 - 4, (y0 + y1) / 2), (x1, y1)], 8, "green", ink_w=5, n=5)
    a.poly([(110, 236), (152, 236), (132, 280)], fill="cream", outline=INK, lw=7)
    a.tube([(132, 278), (128, 302)], 8, "red", ink_w=5)
    flower(a, 88, 202, 25, "red")
    flower(a, 138, 188, 25, "yellow")
    flower(a, 94, 234, 21, "pink")
    # heart held high
    hpts = heart_pts(392, 160, 50, -0.12)
    a.poly(shift(hpts, 7, 8), fill=INK)
    a.poly(hpts, fill="red", outline=INK, lw=10)
    a.ellipse(374, 134, 10, 7, rot=-0.6, fill="pink")
    a.line(smooth([(346, 208), (360, 196), (376, 204)], 6), fill="cream", width=6)
    # head
    a.circle(186, 194, 14, fill="skin", outline=INK, lw=7)
    a.circle(326, 190, 14, fill="skin", outline=INK, lw=7)
    a.circle(256, 190, 70, fill="skin", outline=INK, lw=11)
    # hair
    a.poly(blob_pts(256, 128, 68, 34, 0.1, 16, a.rng), fill="brown", outline=INK, lw=10)
    a.tube([(310, 136), (336, 118), (340, 142)], 18, "brown", ink_w=8, n=6)
    # heart eyes
    for (hx, hy, hs) in [(226, 190, 17), (288, 186, 17)]:
        hp = heart_pts(hx, hy, hs, 0.0)
        a.poly(hp, fill="red", outline=INK, lw=6)
        a.circle(hx - hs * 0.3, hy - hs * 0.3, hs * 0.18, fill="pink")
    a.line([(204, 160), (242, 166)], fill=INK, width=8, caps=False)
    a.line([(270, 164), (306, 156)], fill=INK, width=8, caps=False)
    a.ellipse(256, 208, 11, 9, fill="tan", outline=INK, lw=5)
    a.circle(198, 224, 13, fill="pink")
    a.circle(314, 220, 13, fill="pink")
    grin(a, 256, 234, 60, 24, lw=8, fill="cream", teeth=True)
    for (sx, sy) in [(336, 146), (358, 128)]:
        hp = heart_pts(sx, sy, 10, 0.2)
        a.poly(hp, fill="pink", outline=INK, lw=5)


def char_scoocher(a, mode="avatar"):
    # back slab of the clamp
    slab = torn_rect(252, 296, 160, 130, -0.04, None, 0, 10)
    a.poly(slab, fill="grey", outline=INK, lw=11)
    for (x, y) in [(132, 212), (372, 210), (130, 382), (374, 376)]:
        a.circle(x, y, 13, fill=mix("grey", "ink", 0.35), outline=INK, lw=7)
    # pressed flat character
    body = blob_pts(252, 300, 150, 106, 0.03, 22, a.rng)
    a.poly(body, fill="sky", outline=INK, lw=11)
    # squeezed hair tufts on top
    for (x, y, rx, ry) in [(196, 196, 34, 13), (258, 186, 38, 15), (320, 192, 32, 13)]:
        a.poly(blob_pts(x, y, rx, ry, 0.1, 10, a.rng), fill="orange", outline=INK, lw=8)
    # squished face
    a.eye(210, 272, 27, 14, lw=7, look=(0.0, -0.6), pie=True, pie_dir=-0.9)
    a.eye(300, 268, 27, 14, lw=7, look=(0.0, -0.6), pie=True, pie_dir=-0.9)
    a.line([(178, 246), (232, 252)], fill=INK, width=8, caps=False)
    a.line([(272, 250), (324, 242)], fill=INK, width=8, caps=False)
    a.circle(176, 322, 13, fill="pink")
    a.circle(336, 316, 13, fill="pink")
    # flattened mouth with teeth
    a.ellipse(256, 328, 56, 18, fill="mouth", outline=INK, lw=8)
    a.poly([(206, 320), (306, 320), (296, 334), (264, 328), (230, 334)], fill="cream", outline=INK, lw=6)
    # hands poking out the sides
    a.tube([(154, 300), (130, 296)], 20, "sky", ink_w=7)
    a.tube([(350, 292), (376, 290)], 20, "sky", ink_w=7)
    a.glove(122, 296, 21, 3.1, lw=8)
    a.glove(384, 290, 21, 0.0, lw=8)
    # feet peeking under the slab
    shoe(a, 206, 404, 32, 16, 0.0, "red", 9)
    shoe(a, 306, 404, 32, 16, 0.0, "red", 9)
    # press rods
    for x in (190, 320):
        a.tube([(x, 100), (x, 212)], 22, "silver", ink_w=9)
        for yy in range(122, 204, 24):
            a.line([(x - 11, yy), (x + 11, yy + 4)], fill=INK, width=6)
    # upper bar
    bar = torn_rect(256, 90, 150, 28, 0.0, None, 0, 6)
    a.poly(shift(bar, 6, 7), fill=INK)
    a.poly(bar, fill="yellow", outline=INK, lw=10)
    for x in (190, 322):
        a.circle(x, 90, 10, fill="silver", outline=INK, lw=6)
    # pressure lines
    for k in range(3):
        a.line([(62 + k * 8, 256 + k * 26), (118, 262 + k * 26)], fill="cream", width=9)
        a.line([(394, 250 + k * 26), (448 - k * 8, 244 + k * 26)], fill="cream", width=9)
    # sweat
    for (sx, sy) in [(382, 232), (410, 252)]:
        a.ellipse(sx, sy, 8, 12, fill="sky", outline=INK, lw=5, rot=0.5)


def char_sisyphus(a, mode="avatar"):
    # ramp
    a.poly([(118, 440), (462, 372), (462, 396), (118, 464)], fill="brown", outline=INK, lw=10)
    a.line([(130, 448), (452, 382)], fill=light("brown", 0.35), width=6, caps=False)
    # legs braced on the slope
    leg(a, [(184, 356), (150, 396), (136, 420)], "skin", width=28, shoe_color="ink", sock="cream", shoe_ang=-0.18, shoe_len=34, shoe_h=17)
    leg(a, [(232, 350), (214, 388), (208, 410)], "skin", width=28, shoe_color="ink", sock="cream", shoe_ang=-0.18, shoe_len=34, shoe_h=17)
    # torso leaning forward into the rock
    a.ellipse(252, 300, 56, 74, fill="cream", outline=INK, lw=11, rot=0.35)
    a.poly([(218, 320), (288, 306), (292, 326), (222, 340)], fill="yellow", outline=INK, lw=7)
    # head
    a.poly(blob_pts(262, 172, 58, 28, 0.1, 14, a.rng), fill="silver", outline=INK, lw=9)
    a.circle(262, 218, 56, fill="skin", outline=INK, lw=10)
    a.circle(214, 224, 12, fill="skin", outline=INK, lw=7)
    # headband
    a.poly([(212, 200), (310, 186), (312, 202), (216, 216)], fill="red", outline=INK, lw=6)
    a.tube([(214, 208), (182, 200), (166, 216)], 10, "red", ink_w=5, n=6)
    # beard
    a.poly(blob_pts(258, 262, 46, 30, 0.08, 14, a.rng), fill="silver", outline=INK, lw=9)
    # face
    a.eye(240, 220, 15, 17, lw=6, look=(0.6, -0.25), pie=True, pie_dir=-0.9)
    a.eye(276, 214, 15, 17, lw=6, look=(0.6, -0.25), pie=True, pie_dir=-0.9)
    a.line([(218, 198), (252, 202)], fill=INK, width=8, caps=False)
    a.line([(264, 200), (298, 190)], fill=INK, width=8, caps=False)
    a.ellipse(264, 232, 13, 11, fill="tan", outline=INK, lw=6)
    # gritted mouth
    m = torn_rect(266, 250, 24, 9, 0.3, None, 0, 4)
    a.poly(m, fill="cream", outline=INK, lw=6)
    for k in range(3):
        x0 = 256 + k * 8
        a.line([(x0, 243 + k * 2), (x0 + 3, 256 + k * 2)], fill=INK, width=3)
    # rock
    rock = blob_pts(392, 298, 82, 78, 0.05, 22, a.rng)
    a.poly(shift(rock, 8, 9), fill=INK)
    a.poly(rock, fill="grey", outline=INK, lw=11)
    a.ellipse(362, 262, 26, 16, rot=-0.5, fill=light("grey", 0.4))
    a.line(smooth([(386, 250), (398, 276), (386, 294), (400, 318)], 8), fill=dark("grey", 0.35), width=7)
    a.ellipse(420, 340, 20, 10, rot=0.3, fill="lime")
    a.circle(406, 276, 7, fill="green", outline=INK, lw=4)
    # arms pushing
    arm(a, [(298, 264), (342, 250), (362, 276)], "skin", width=24, glove_r=22, ink_w=9)
    arm(a, [(292, 302), (330, 302), (350, 318)], "skin", width=24, glove_r=22, ink_w=9)
    # effort mark
    a.tube([(322, 170), (336, 160), (342, 174), (356, 166)], 7, "ink", ink_w=3, n=6)
    for (sx, sy) in [(300, 176), (322, 190)]:
        a.ellipse(sx, sy, 7, 11, fill="sky", outline=INK, lw=5, rot=0.5)


def char_skipper(a, mode="avatar"):
    # little sailboat (avatar only)
    if mode != "token":
        a.poly([(350, 392), (434, 392), (420, 412), (364, 412)], fill="brown", outline=INK, lw=8)
        a.line([(392, 392), (392, 328)], fill=INK, width=8)
        a.poly([(392, 334), (432, 384), (392, 384)], fill="cream", outline=INK, lw=7)
        for yy in (422, 434):
            a.line(smooth([(352, yy), (376, yy - 6), (400, yy), (424, yy - 6)], 6), fill="sky", width=8)
    # coat
    a.poly(blob_pts(256, 352, 96, 88, 0.04, 18, a.rng), fill="navy", outline=INK, lw=11)
    a.line([(256, 290), (256, 420)], fill="cream", width=8, caps=False)
    for by in (318, 346, 374):
        a.circle(232, by, 6, fill="yellow", outline=INK, lw=3)
    a.poly([(166, 396), (346, 396), (342, 418), (170, 418)], fill="brown", outline=INK, lw=8)
    a.ellipse(256, 407, 18, 14, fill="yellow", outline=INK, lw=7)
    # arms
    arm(a, [(180, 320), (136, 344), (166, 366)], "navy", width=26, glove_r=22, ink_w=9)
    arm(a, [(340, 330), (390, 336), (414, 300)], "navy", width=26, glove_r=22, ink_w=9)
    # ears + head
    a.circle(184, 196, 15, fill="skin", outline=INK, lw=7)
    a.circle(328, 192, 15, fill="skin", outline=INK, lw=7)
    a.circle(256, 192, 74, fill="skin", outline=INK, lw=11)
    # grey side hair
    for (x, y, rx, ry) in [(196, 172, 22, 34), (316, 168, 22, 34)]:
        a.poly(blob_pts(x, y, rx, ry, 0.1, 12, a.rng), fill="silver", outline=INK, lw=8)
    # captain cap
    a.ellipse(256, 112, 88, 42, fill="cream", outline=INK, lw=10)
    a.poly([(170, 132), (342, 132), (338, 158), (174, 158)], fill="navy", outline=INK, lw=9)
    a.ellipse(256, 168, 92, 22, fill="ink", outline=INK, lw=9)
    a.circle(256, 112, 17, fill="yellow", outline=INK, lw=7)
    a.poly(star_pts(256, 112, 10, 4, 5, 0.0), fill="navy")
    a.line([(190, 112), (322, 112)], fill="navy", width=6, caps=False)
    # face
    a.eye(232, 208, 17, 19, lw=6, look=(0.55, 0.0), pie=True, pie_dir=-0.9)
    a.eye(284, 204, 17, 19, lw=6, look=(0.55, 0.0), pie=True, pie_dir=-0.9)
    a.tube([(202, 188), (222, 182), (242, 190)], 12, "silver", ink_w=4, n=6)
    a.tube([(268, 190), (288, 182), (308, 184)], 12, "silver", ink_w=4, n=6)
    a.circle(258, 224, 17, fill="tan", outline=INK, lw=7)
    a.ellipse(250, 218, 6, 4, fill="cream")
    a.circle(202, 236, 12, fill="pink")
    a.circle(314, 230, 12, fill="pink")
    # beard
    a.poly(blob_pts(256, 284, 82, 42, 0.08, 16, a.rng), fill="silver", outline=INK, lw=10)
    a.line(smooth([(206, 286), (230, 302), (256, 292), (282, 302), (306, 284)], 8), fill=dark("silver", 0.25), width=6)
    # moustache + mouth
    a.tube([(254, 240), (230, 248), (208, 240)], 14, "silver", ink_w=5, n=6)
    a.tube([(254, 240), (278, 248), (300, 240)], 14, "silver", ink_w=5, n=6)
    open_mouth(a, 256, 256, 22, 13, lw=7, tongue=False, teeth=True)


def char_stickler(a, mode="avatar"):
    # ruler
    rm = smooth([(366, 334), (398, 244), (418, 174)], 8)
    a.tube(rm, 40, "yellow", ink_w=10, hi=light("yellow", 0.4))
    for i, t in enumerate([0.08, 0.26, 0.44, 0.62, 0.8, 0.96]):
        x, y = rm[int(t * (len(rm) - 1))]
        a.line([(x - 4, y - 8), (x - 20, y + 4)], fill=INK, width=5)
    # legs
    leg(a, [(222, 408), (208, 440), (198, 460)], "burgundy", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    leg(a, [(284, 408), (298, 440), (310, 460)], "burgundy", width=26, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=30, shoe_h=16)
    # torso
    a.ellipse(250, 356, 60, 80, fill="burgundy", outline=INK, lw=11)
    a.poly([(228, 292), (272, 292), (276, 424), (224, 424)], fill="cream", outline=INK, lw=7)
    for by in (322, 352, 382):
        a.circle(250, by, 5, fill="ink")
    a.poly([(226, 300), (250, 312), (226, 324)], fill="red", outline=INK, lw=6)
    a.poly([(274, 300), (250, 312), (274, 324)], fill="red", outline=INK, lw=6)
    a.circle(250, 312, 6, fill="red", outline=INK, lw=4)
    # arms
    arm(a, [(196, 324), (252, 350), (310, 340)], "burgundy", width=24, glove_r=21, ink_w=9)
    arm(a, [(302, 326), (350, 322), (370, 300)], "burgundy", width=24, glove_r=21, ink_w=9, glove_rot=0.5)
    # head
    a.circle(184, 202, 14, fill="skin", outline=INK, lw=7)
    a.circle(326, 198, 14, fill="skin", outline=INK, lw=7)
    a.circle(256, 196, 70, fill="skin", outline=INK, lw=11)
    # tall grey pompadour
    a.poly(blob_pts(256, 124, 66, 44, 0.08, 16, a.rng), fill="silver", outline=INK, lw=10)
    a.line(smooth([(212, 128), (236, 104), (262, 118), (288, 100), (306, 124)], 8), fill=light("silver", 0.5), width=7)
    # monocle
    a.circle(282, 196, 26, outline=INK, lw=9)
    a.tube([(306, 206), (322, 238), (314, 260)], 5, "yellow", ink_w=2, n=6)
    # face
    a.eye(226, 200, 18, 20, lw=6, look=(0.5, 0.0), pie=True, pie_dir=-0.9)
    a.eye(282, 196, 18, 20, lw=6, look=(0.5, 0.0), pie=True, pie_dir=-0.9)
    a.tube([(200, 166), (226, 158), (242, 170)], 10, "ink", ink_w=3, n=6)
    a.tube([(268, 168), (288, 156), (306, 164)], 10, "ink", ink_w=3, n=6)
    # long sharp nose
    a.poly([(256, 204), (274, 246), (242, 246)], fill="tan", outline=INK, lw=7)
    # pencil moustache
    a.tube([(254, 252), (230, 258), (212, 250)], 9, "ink", ink_w=4, n=6)
    a.tube([(254, 252), (278, 258), (296, 250)], 9, "ink", ink_w=4, n=6)
    # pursed frown
    a.line(smooth([(238, 268), (250, 264), (262, 268), (274, 264)], 6), fill=INK, width=8)
    a.line([(238, 268), (232, 274)], fill=INK, width=6)
    a.line([(274, 264), (280, 270)], fill=INK, width=6)
    a.circle(258, 286, 6, fill="ink")


def char_suckerfish(a, mode="avatar"):
    # bubbles (avatar only)
    if mode != "token":
        for (x, y, r) in [(120, 180, 14), (160, 140, 10), (100, 130, 8)]:
            a.circle(x, y, r, fill="sky", outline=INK, lw=6)
            a.circle(x - r * 0.3, y - r * 0.3, r * 0.25, fill="cream")
    # tail
    a.tube([(116, 312), (76, 302)], 44, "red", ink_w=10)
    a.poly([(84, 300), (38, 244), (58, 300), (40, 356), (84, 318)], fill="orange", outline=INK, lw=10)
    # arm-fins
    a.tube([(170, 310), (120, 350), (104, 384)], 34, "sky", ink_w=10, hi=light("sky", 0.4))
    a.tube([(374, 306), (408, 334), (422, 366)], 34, "sky", ink_w=10, hi=light("sky", 0.4))
    a.glove(98, 390, 22, 2.4, lw=9)
    a.glove(424, 370, 21, 0.6, lw=9)
    # dorsal fin
    a.poly([(232, 190), (272, 130), (300, 156), (336, 188)], fill="orange", outline=INK, lw=10)
    # body
    a.ellipse(272, 300, 150, 116, fill="sky", outline=INK, lw=11)
    a.ellipse(280, 346, 104, 60, fill=light("sky", 0.45))
    # suction disc
    a.ellipse(256, 196, 74, 30, rot=-0.15, fill="cream", outline=INK, lw=10)
    a.ellipse(256, 196, 48, 16, rot=-0.15, fill="pink", outline=INK, lw=6)
    for (x, y) in [(236, 194), (256, 188), (276, 196)]:
        a.circle(x, y, 4, fill="ink")
    # face
    a.eye(214, 298, 30, 34, lw=7, look=(0.2, 0.2), pie=True, pie_dir=-0.9)
    a.eye(320, 292, 30, 34, lw=7, look=(0.2, 0.2), pie=True, pie_dir=-0.9)
    a.line([(184, 262), (238, 268)], fill=INK, width=9, caps=False)
    a.line([(288, 266), (344, 254)], fill=INK, width=9, caps=False)
    a.circle(252, 326, 5, fill="ink")
    a.circle(288, 322, 5, fill="ink")
    a.circle(186, 350, 13, fill="pink")
    a.circle(354, 340, 13, fill="pink")
    # big sucker lips
    a.ellipse(266, 368, 54, 38, fill="pink", outline=INK, lw=10)
    a.ellipse(266, 368, 30, 20, fill="mouth", outline=INK, lw=8)
    a.ellipse(252, 352, 14, 6, rot=-0.4, fill="cream")


def char_third_wheel(a, mode="avatar"):
    # wheels
    wheel(a, 140, 402, 48)
    wheel(a, 384, 394, 44)
    wheel(a, 262, 402, 40, hub="red")
    # frame
    a.tube([(140, 402), (262, 402)], 10, "yellow_deep", ink_w=7)
    a.tube([(262, 402), (384, 394)], 10, "yellow_deep", ink_w=7)
    a.tube([(262, 402), (256, 336)], 10, "yellow_deep", ink_w=7)
    a.tube([(140, 402), (196, 362)], 10, "yellow_deep", ink_w=7)
    a.tube([(384, 394), (318, 360)], 10, "yellow_deep", ink_w=7)
    # legs on the pedals
    leg(a, [(226, 372), (200, 410), (178, 428)], "silver", width=22, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=26, shoe_h=14)
    leg(a, [(286, 372), (310, 410), (330, 422)], "silver", width=22, shoe_color="ink", sock="cream", shoe_ang=0.05, shoe_len=26, shoe_h=14)
    # filament hair springs
    a.tube([(256, 122), (246, 96), (262, 80), (250, 62)], 9, "silver", ink_w=5, n=6)
    a.tube([(256, 122), (272, 96), (258, 78), (274, 58)], 9, "silver", ink_w=5, n=6)
    # arms
    arm(a, [(206, 336), (160, 342), (132, 314)], "silver", width=24, glove_r=22, ink_w=9)
    arm(a, [(306, 336), (354, 336), (380, 308)], "silver", width=24, glove_r=22, ink_w=9)
    # bulb head
    a.circle(256, 214, 96, fill="yellow", outline=INK, lw=11)
    a.ellipse(214, 158, 22, 11, rot=-0.6, fill="cream")
    # screw base
    a.poly([(214, 296), (298, 296), (288, 340), (224, 340)], fill="silver", outline=INK, lw=10)
    a.poly([(232, 340), (280, 340), (292, 382), (220, 382)], fill="silver", outline=INK, lw=9)
    a.line([(220, 312), (292, 312)], fill=INK, width=6, caps=False)
    a.line([(224, 327), (288, 327)], fill=INK, width=6, caps=False)
    a.line([(224, 356), (288, 356)], fill=INK, width=6, caps=False)
    # face
    a.eye(222, 206, 26, 30, lw=7, look=(0.15, 0.25), pie=True, pie_dir=-0.9)
    a.eye(292, 200, 26, 30, lw=7, look=(0.15, 0.25), pie=True, pie_dir=-0.9)
    a.line([(190, 172), (242, 180)], fill=INK, width=9, caps=False)
    a.line([(274, 178), (326, 168)], fill=INK, width=9, caps=False)
    a.circle(180, 250, 14, fill="pink")
    a.circle(334, 244, 14, fill="pink")
    grin(a, 256, 268, 84, 30, lw=9, fill="cream", teeth=True)
    a.tube([(256, 196), (250, 206), (262, 208)], 6, "silver", ink_w=3, n=4)
    # sweat
    for (sx, sy) in [(368, 226), (394, 248)]:
        a.ellipse(sx, sy, 8, 12, fill="sky", outline=INK, lw=5, rot=0.5)


def char_twin(a, mode="avatar"):
    # four legs
    leg(a, [(208, 414), (190, 446), (178, 460)], "red", width=24, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=15)
    leg(a, [(240, 414), (232, 446), (226, 460)], "red", width=24, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=15)
    leg(a, [(274, 414), (282, 446), (290, 460)], "blue", width=24, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=15)
    leg(a, [(308, 414), (324, 446), (336, 460)], "blue", width=24, shoe_color="ink", sock="cream", shoe_ang=0.0, shoe_len=28, shoe_h=15)
    # two bodies stitched together
    a.ellipse(222, 350, 58, 66, fill="red", outline=INK, lw=11)
    a.ellipse(288, 350, 58, 66, fill="blue", outline=INK, lw=11)
    a.line([(256, 294), (256, 414)], fill=INK, width=7, caps=False)
    for yy in range(304, 412, 22):
        a.line([(247, yy), (265, yy + 3)], fill="ink", width=5)
    # outer arms
    arm(a, [(176, 322), (128, 302), (110, 270)], "red", width=22, glove_r=20, ink_w=9)
    arm(a, [(334, 322), (382, 302), (400, 270)], "blue", width=22, glove_r=20, ink_w=9)
    # inner hands held together
    arm(a, [(244, 330), (254, 346), (256, 348)], "red", width=20, glove_r=17, ink_w=8)
    arm(a, [(270, 330), (260, 346), (256, 348)], "blue", width=20, glove_r=17, ink_w=8)
    # necks
    a.tube([(220, 292), (224, 256)], 26, "skin", ink_w=9)
    a.tube([(292, 292), (288, 256)], 26, "skin", ink_w=9)
    # hair + heads: left first, right in front
    a.poly(blob_pts(218, 138, 60, 30, 0.08, 16, a.rng), fill="orange", outline=INK, lw=9)
    a.circle(218, 196, 58, fill="skin", outline=INK, lw=11)
    # left face: winking
    a.line(smooth([(188, 196), (200, 188), (214, 196)], 6), fill=INK, width=7)
    a.eye(240, 192, 15, 18, lw=6, look=(0.3, 0.1), pie=True, pie_dir=-0.9)
    a.line([(176, 170), (206, 174)], fill=INK, width=7, caps=False)
    a.line([(228, 172), (258, 168)], fill=INK, width=7, caps=False)
    a.circle(222, 212, 11, fill="tan", outline=INK, lw=5)
    a.circle(184, 226, 10, fill="pink")
    grin(a, 224, 230, 42, 17, lw=7, fill="cream", teeth=True)
    # right head + spiky dark hair
    spikes = [(240, 152), (252, 110), (268, 132), (284, 96), (300, 128), (316, 100), (330, 134), (346, 112), (352, 158)]
    a.poly(spikes, fill="ink", outline=INK, lw=9)
    a.circle(296, 194, 58, fill="skin", outline=INK, lw=11)
    a.eye(272, 190, 15, 18, lw=6, look=(-0.3, 0.1), pie=True, pie_dir=-0.9)
    a.eye(314, 188, 15, 18, lw=6, look=(-0.3, 0.1), pie=True, pie_dir=-0.9)
    a.line([(250, 170), (282, 164)], fill=INK, width=7, caps=False)
    a.line([(304, 164), (336, 170)], fill=INK, width=7, caps=False)
    a.circle(294, 208, 11, fill="tan", outline=INK, lw=5)
    a.circle(330, 224, 10, fill="pink")
    open_mouth(a, 296, 226, 23, 15, lw=7, tongue=True, teeth=True)
    a.poly(star_pts(218, 160, 11, 5, 5, 0.2), fill="yellow", outline=INK, lw=4)
    a.poly(star_pts(322, 152, 10, 4, 5, -0.2), fill="yellow", outline=INK, lw=4)


CHAR_SPECS = {
    "alchemist": dict(focus=(155, 55, 450, 350), bg=dict(main="green", sub="yellow", kind="disc", under="stripes", u_ang=16, pattern="halftone", extras=[("dot", 116, 140, 18, "yellow"), ("spark", 412, 188, 24, "yellow")])),
    "baba_yaga": dict(focus=(108, 80, 420, 395), bg=dict(main="purple", sub="orange", kind="burst", points=18, inner=0.84, under="star", pattern="halftone", extras=[("dot", 116, 150, 16, "yellow"), ("spark", 408, 120, 22, "cream")])),
    "banana": dict(focus=(65, 140, 440, 485), bg=dict(main="blue", sub="yellow", kind="disc", under="star", pattern="dots", extras=[("spark", 120, 170, 24, "cream"), ("dot", 408, 150, 16, "pink")])),
    "blimp": dict(focus=(165, 35, 460, 335), bg=dict(main="sky", sub="orange", kind="disc", under="stripes", u_ang=22, pattern="halftone", extras=[("cloud", 112, 150, 110, "cream"), ("cloud", 404, 324, 80, "cream"), ("spark", 416, 150, 20, "yellow")])),
    "centaur": dict(focus=(110, 50, 440, 385), bg=dict(main="orange", sub="cream", kind="torn", rot=-5, under="blocks", pattern="halftone", extras=[("cloud", 130, 386, 72, "cream"), ("dot", 414, 126, 16, "yellow")])),
    "cheerleader": dict(focus=(55, 95, 455, 365), bg=dict(main="pink", sub="yellow", kind="burst", points=22, inner=0.88, under="stripes", u_ang=-20, pattern="dots", extras=[("confetti",), ("spark", 398, 92, 20, "cream")])),
    "coach": dict(focus=(75, 48, 432, 382), bg=dict(main="sky", sub="red", kind="torn", rot=4, under="star", pattern="dots", extras=[("spark", 112, 120, 22, "yellow"), ("dot", 428, 388, 18, "cream")])),
    "copycat": dict(focus=(112, 62, 455, 405), bg=dict(main="mint", sub="purple", kind="disc", under="blocks", pattern="halftone", extras=[("spark", 118, 150, 22, "yellow"), ("dot", 438, 300, 14, "pink")])),
    "dicemonger": dict(focus=(68, 70, 442, 442), bg=dict(main="teal", sub="yellow", kind="disc", under="stripes", u_ang=12, pattern="halftone", extras=[("spark", 410, 88, 22, "yellow"), ("dot", 112, 384, 18, "red")])),
    "duelist": dict(focus=(105, 68, 482, 445), bg=dict(main="burgundy", sub="cream", kind="burst", points=20, inner=0.85, under="star", pattern="dots", extras=[("spark", 430, 140, 22, "yellow"), ("spark", 100, 320, 16, "cream")])),
    "egg": dict(focus=(44, 78, 426, 460), bg=dict(main="orange", sub="cream", kind="disc", under="blocks", pattern="dots", extras=[("dot", 112, 140, 18, "yellow"), ("spark", 404, 392, 20, "cream")])),
    "flip_flop": dict(focus=(80, 132, 422, 475), bg=dict(main="lime", sub="blue", kind="burst", points=24, inner=0.85, under="star", pattern="rays", extras=[("spark", 112, 122, 20, "yellow"), ("dot", 420, 128, 16, "pink")])),
    "genius": dict(focus=(95, 42, 462, 350), bg=dict(main="blue", sub="yellow", kind="burst", points=20, inner=0.84, under="stripes", u_ang=-15, pattern="dots", extras=[("spark", 120, 380, 22, "cream"), ("dot", 430, 92, 16, "pink")])),
    "gunk": dict(focus=(88, 168, 418, 442), bg=dict(main="navy", sub="lime", kind="disc", under="blocks", pattern="dots", extras=[("spark", 112, 120, 22, "yellow"), ("dot", 414, 404, 16, "pink")])),
    "hare": dict(focus=(118, 38, 442, 362), bg=dict(main="mint", sub="orange", kind="burst", points=20, inner=0.86, under="stripes", u_ang=15, pattern="halftone", extras=[("spark", 400, 120, 20, "cream"), ("dot", 108, 340, 14, "yellow")])),
    "heckler": dict(focus=(94, 58, 476, 388), bg=dict(main="yellow", sub="blue", kind="torn", rot=-4, under="star", pattern="dots", extras=[("spark", 110, 380, 20, "cream"), ("dot", 428, 90, 16, "pink")])),
    "huge_baby": dict(focus=(38, 78, 382, 422), bg=dict(main="pink", sub="sky", kind="burst", points=22, inner=0.86, under="blocks", pattern="dots", extras=[("spark", 410, 120, 22, "yellow"), ("dot", 110, 398, 16, "cream")])),
    "hypnotist": dict(focus=(78, 52, 452, 428), bg=dict(main="violet", sub="yellow", kind="disc", under="star", pattern="halftone", extras=[("spark", 112, 368, 20, "yellow"), ("spark", 420, 116, 22, "cream")])),
    "inchworm": dict(focus=(52, 82, 426, 422), bg=dict(main="orange", sub="lime", kind="disc", under="blocks", pattern="dots", extras=[("cloud", 388, 140, 96, "cream"), ("spark", 116, 140, 18, "cream")])),
    "lackey": dict(focus=(28, 58, 400, 402), bg=dict(main="burgundy", sub="cream", kind="disc", under="stripes", u_ang=20, pattern="dots", extras=[("spark", 408, 100, 20, "cream"), ("dot", 116, 392, 14, "yellow")])),
    "leaptoad": dict(focus=(78, 112, 422, 378), bg=dict(main="blue", sub="lime", kind="burst", points=24, inner=0.85, under="star", pattern="dots", extras=[("spark", 410, 360, 18, "yellow"), ("dot", 110, 110, 14, "cream")])),
    "legs": dict(focus=(140, 60, 390, 480), bg=dict(main="orange", sub="blue", kind="burst", points=16, inner=0.8, under="stripes", u_ang=10, pattern="halftone", extras=[("spark", 112, 300, 16, "cream"), ("dot", 112, 150, 14, "blue"), ("spark", 396, 160, 20, "cream")])),
    "lovable_loser": dict(focus=(68, 58, 436, 362), bg=dict(main="sky", sub="orange", kind="disc", under="blocks", pattern="dots", extras=[("spark", 414, 116, 22, "yellow"), ("dot", 112, 392, 16, "cream")])),
    "magician": dict(focus=(58, 88, 432, 392), bg=dict(main="purple", sub="yellow", kind="burst", points=20, inner=0.84, under="stripes", u_ang=-24, pattern="halftone", extras=[("spark", 408, 112, 22, "yellow"), ("dot", 118, 398, 16, "pink")])),
    "mastermind": dict(focus=(58, 88, 462, 362), bg=dict(main="burgundy", sub="yellow", kind="disc", under="blocks", pattern="halftone", extras=[("spark", 110, 150, 18, "cream"), ("dot", 426, 398, 14, "yellow")])),
    "mouth": dict(focus=(88, 98, 432, 402), bg=dict(main="yellow", sub="red", kind="burst", points=22, inner=0.86, under="star", pattern="dots", extras=[("spark", 110, 390, 20, "cream"), ("dot", 420, 90, 14, "pink")])),
    "party_animal": dict(focus=(62, 32, 472, 378), bg=dict(main="teal", sub="pink", kind="burst", points=20, inner=0.86, under="blocks", pattern="dots", extras=[("confetti",), ("spark", 416, 96, 18, "yellow")])),
    "rocket_scientist": dict(focus=(55, 130, 385, 420), bg=dict(main="navy", sub="orange", kind="torn", rot=5, under="stripes", u_ang=28, pattern="dots", extras=[("spark", 120, 112, 20, "yellow"), ("dot", 414, 96, 14, "cream")])),
    "romantic": dict(focus=(50, 78, 446, 386), bg=dict(main="pink", sub="purple", kind="disc", under="star", pattern="dots", extras=[("heart", 100, 150, 22, "red", -0.2), ("heart", 420, 380, 16, "pink", 0.2), ("spark", 408, 104, 18, "cream")])),
    "scoocher": dict(focus=(68, 58, 446, 396), bg=dict(main="yellow", sub="purple", kind="torn", rot=-5, under="blocks", pattern="halftone", extras=[("spark", 110, 352, 20, "cream"), ("dot", 420, 120, 14, "pink")])),
    "sisyphus": dict(focus=(112, 148, 480, 432), bg=dict(main="sky", sub="brown", kind="disc", under="blocks", pattern="dots", extras=[("spark", 120, 120, 20, "yellow"), ("cloud", 400, 120, 100, "cream")])),
    "skipper": dict(focus=(74, 44, 446, 402), bg=dict(main="teal", sub="cream", kind="burst", points=18, inner=0.84, under="star", pattern="dots", extras=[("wave", 416, 8, "sky", 8)])),
    "stickler": dict(focus=(68, 58, 452, 362), bg=dict(main="burgundy", sub="silver", kind="disc", under="stripes", u_ang=8, pattern="halftone", extras=[("spark", 112, 110, 18, "yellow"), ("dot", 416, 398, 14, "silver")])),
    "suckerfish": dict(focus=(84, 178, 446, 426), bg=dict(main="orange", sub="sky", kind="disc", under="blocks", pattern="dots", extras=[("spark", 404, 100, 20, "yellow"), ("cloud", 110, 394, 84, "cream")])),
    "third_wheel": dict(focus=(68, 38, 452, 472), bg=dict(main="lime", sub="red", kind="burst", points=20, inner=0.85, under="stripes", u_ang=-12, pattern="halftone", extras=[("spark", 404, 100, 20, "cream"), ("dot", 110, 390, 14, "pink")])),
    "twin": dict(focus=(72, 72, 442, 372), bg=dict(main="yellow", sub="blue", kind="burst", points=20, inner=0.85, under="star", pattern="dots", extras=[("confetti",), ("spark", 408, 96, 18, "cream")])),
}
CHAR_DRAW = {cid: globals()["char_" + cid] for cid in CHAR_SPECS}
# @@REGISTRY@@


# ----------------------------------------------------------------------------
# rendering
# ----------------------------------------------------------------------------
def add_grain(img, seed):
    arr = np.asarray(img).astype(np.float32)
    rng = np.random.default_rng(seed)
    h, w = arr.shape[:2]
    noise = rng.normal(0.0, 4.0, (h, w, 1))
    mask = (arr[..., 3] > 40)[..., None]
    arr[..., :3] = arr[..., :3] + noise * mask
    nsp = int(h * w * 0.004)
    ys = rng.integers(0, h, nsp)
    xs = rng.integers(0, w, nsp)
    signs = rng.integers(0, 2, nsp)
    for y, x, sg in zip(ys, xs, signs):
        if arr[y, x, 3] > 100:
            d = 9.0 if sg else -8.0
            arr[y, x, :3] = np.clip(arr[y, x, :3] + d, 0, 255)
    arr[..., :3] = np.clip(arr[..., :3], 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def render_avatar(index, cid, spec, draw_fn):
    W = 1024
    seed = BASE_SEED + index * 131
    a = Art(W, 0, 0, W / 512.0, seed=seed)
    if spec.get("bg") is not None:
        draw_bg(a, spec["bg"], seed + 7)
    ch = Art(W, 0, 0, W / 512.0, seed=seed + 13)
    draw_fn(ch, "avatar")
    a.img.alpha_composite(ch.img)
    img = a.img.resize((512, 512), Image.LANCZOS)
    return add_grain(img, seed + 21)


def render_token(index, cid, spec, draw_fn):
    W = 512  # 8x working canvas for 64x64
    s = W / 64.0
    seed = BASE_SEED + index * 131
    bg = spec.get("bg") or {}
    bgcol = C(bg.get("main", "yellow"))
    sub = C(bg.get("sub", "cream"))
    a = Art(W, 0, 0, s, seed=seed + 5)
    # ground shadow
    a.ellipse(32, 60.6, 23.0, 2.9, fill=INK)
    # pedestal (cylinder coin base)
    deep = dark(bgcol, 0.38)
    a.ellipse(32, 55.8, 22.5, 5.9, fill=deep, outline=INK, lw=2.3)
    a.ellipse(32, 53.4, 20.5, 4.7, fill=sub, outline=INK, lw=2.0)
    a.ellipse(32 - 5.5, 52.3, 8.5, 1.5, fill=light(sub, 0.5))
    # backdrop disc
    a.circle(32, 27.6, 23.0, fill=bgcol, outline=INK, lw=2.5)
    # small halftone crescent inside the disc (token coordinate space)
    dotc = dark(bgcol, 0.30)
    for yy in np.arange(6.0, 52.0, 4.4):
        for xx in np.arange(8.0, 57.0, 4.4):
            if (xx - 32) ** 2 + (yy - 27.6) ** 2 <= 21.4 ** 2 and (xx - 27.5) ** 2 + (yy - 22.0) ** 2 >= 23.6 ** 2:
                a.circle(float(xx), float(yy), 0.85, fill=dotc)
    # character layer, focal box -> token box
    fx0, fy0, fx1, fy1 = spec["focus"]
    fw, fh = max(1.0, fx1 - fx0), max(1.0, fy1 - fy0)
    bx, by, bw, bh = 5.0, 2.0, 54.0, 53.5
    ss = min(bw / fw, bh / fh) * s  # working-pixel per avatar-unit
    ox = (bx + (bw - fw * ss / s) / 2.0) * s - fx0 * ss
    oy = (by + (bh - fh * ss / s) / 2.0) * s - fy0 * ss
    ch = Art(W, ox, oy, ss, seed=seed + 11)
    draw_fn(ch, "token")
    a.img.alpha_composite(ch.img)
    img = a.img.resize((64, 64), Image.LANCZOS)
    return add_grain(img, seed + 23)


# ----------------------------------------------------------------------------
# contact sheet
# ----------------------------------------------------------------------------
def _font(size, bold=True):
    names = ("arialbd.ttf", "segoeuib.ttf", "impact.ttf") if bold else ("arial.ttf", "segoeui.ttf")
    for n in names:
        try:
            return ImageFont.truetype("C:/Windows/Fonts/" + n, size)
        except Exception:
            pass
    try:
        return ImageFont.load_default(size=size)
    except Exception:
        return ImageFont.load_default()


def circle_crop(img, size):
    im = img.resize((size, size), Image.LANCZOS)
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, size - 1, size - 1], fill=255)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(im, (0, 0), mask)
    return out


def make_contact_sheet(ids, names_en, out_path):
    W = 1900
    margin = 50
    cols = 6
    cell_w = 300
    av = 260
    card_pad = 20
    card_h_A = 298
    card_h_B = 196
    x0 = (W - cols * cell_w) // 2

    y = 24
    header_h = 78
    n_rows = (len(ids) + cols - 1) // cols
    y_after_header = y + header_h + 26
    secA_title_h = 46
    gridA_y = y_after_header + secA_title_h
    y = gridA_y + n_rows * card_h_A + 24
    secB_title_h = 46
    gridB_y = y + secB_title_h
    H = gridB_y + n_rows * card_h_B + 44

    sheet = Image.new("RGBA", (W, H), (247, 242, 230, 255))
    d = ImageDraw.Draw(sheet)
    ink = (20, 20, 20, 255)
    cream = (251, 247, 236, 255)
    yellow = (255, 210, 30, 255)

    # header band
    d.rounded_rectangle([30, 22, W - 30, 22 + header_h], radius=16, fill=ink)
    d.text((60, 34), "MAGICAL ATHLETE  -  36 AVATARS + 36 TOKENS", font=_font(36), fill=cream)
    d.text((62, 78), "rubber-hose x wild collage  |  avatars 512x512 RGBA  |  tokens 64x64 RGBA  |  contact sheet",
           font=_font(16, False), fill=yellow)

    # section A title
    ta = "A. AVATARS  -  shown at 260px, 56px circular-crop preview (CharacterAvatar ClipOval)"
    d.rectangle([x0 - 8, gridA_y - secA_title_h + 6, x0 - 8 + 14, gridA_y - 10], fill=ink)
    d.text((x0 + 16, gridA_y - secA_title_h + 6), ta, font=_font(22), fill=ink)

    for i, cid in enumerate(ids):
        r, c = divmod(i, cols)
        cx = x0 + c * cell_w
        cy = gridA_y + r * card_h_A
        d.rounded_rectangle([cx + 6, cy + 4, cx + cell_w - 6, cy + card_h_A - 6], radius=14, fill=(253, 250, 242, 255), outline=ink, width=2)
        with Image.open(OUT_DIR / f"{cid}.png") as im:
            im = im.convert("RGBA")
        sheet.alpha_composite(im.resize((av, av), Image.LANCZOS), (cx + card_pad, cy + 10))
        # circular crop preview
        cc = circle_crop(im, 56)
        px, py = cx + card_pad + av - 56 - 4, cy + 10 + av - 56 - 4
        d.ellipse([px - 4, py - 4, px + 56 + 4, py + 56 + 4], fill=ink)
        sheet.alpha_composite(cc, (px, py))
        label = f"{i + 1:02d}  {cid}"
        f1 = _font(18)
        tw = d.textlength(label, font=f1)
        d.text((cx + cell_w / 2 - tw / 2, cy + 268), label, font=f1, fill=ink)
        en = names_en.get(cid, "")
        f2 = _font(13, False)
        # second line squeezed into 2-line label zone? card only 298 high -> put en after id
        if en and tw < 200:
            d.text((cx + cell_w / 2 - tw / 2 + tw + 6, cy + 271), en, font=f2, fill=(90, 80, 70, 255))

    # section B title
    tb = "B. TOKENS  -  per athlete: 160px enlarged / 64px original / 20px in-game size"
    d.rectangle([x0 - 8, gridB_y - secB_title_h + 6, x0 - 8 + 14, gridB_y - 10], fill=ink)
    d.text((x0 + 16, gridB_y - secB_title_h + 6), tb, font=_font(22), fill=ink)

    for i, cid in enumerate(ids):
        r, c = divmod(i, cols)
        cx = x0 + c * cell_w
        cy = gridB_y + r * card_h_B
        d.rounded_rectangle([cx + 6, cy + 4, cx + cell_w - 6, cy + card_h_B - 6], radius=14, fill=(238, 231, 214, 255), outline=ink, width=2)
        with Image.open(OUT_DIR / f"token_{cid}.png") as im:
            im = im.convert("RGBA")
        big = im.resize((160, 160), Image.LANCZOS)
        sheet.alpha_composite(big, (cx + 14, cy + 10))
        sheet.alpha_composite(im, (cx + 186, cy + 40))
        tiny = im.resize((20, 20), Image.LANCZOS)
        sheet.alpha_composite(tiny, (cx + 262, cy + 62))
        label = f"{i + 1:02d}  token_{cid}"
        f1 = _font(15)
        tw = d.textlength(label, font=f1)
        d.text((cx + (cell_w - 12) / 2 + 6 - tw / 2, cy + 174), label, font=f1, fill=ink)

    sheet.convert("RGB").save(out_path, "PNG", optimize=True)
    return out_path


# ----------------------------------------------------------------------------
# validation / CLI
# ----------------------------------------------------------------------------
def load_ids():
    data = json.loads(JSON_PATH.read_text(encoding="utf-8"))
    return [row["id"] for row in data], {row["id"]: row.get("name_en", "") for row in data}


def validate(ids, only=None):
    target = list(only) if only else list(ids)
    problems = []
    for cid in target:
        for fn, size in ((f"{cid}.png", 512), (f"token_{cid}.png", 64)):
            p = OUT_DIR / fn
            if not p.exists():
                problems.append(f"missing {fn}")
                continue
            im = Image.open(p)
            if im.size != (size, size):
                problems.append(f"{fn}: size {im.size} != {(size, size)}")
            if im.mode != "RGBA":
                problems.append(f"{fn}: mode {im.mode} != RGBA")
            a = np.asarray(im.convert("RGBA"))[..., 3]
            corners = [a[0, 0], a[0, -1], a[-1, 0], a[-1, -1]]
            if any(int(c) != 0 for c in corners):
                problems.append(f"{fn}: corners not transparent {corners}")
            ys, xs = np.where(a > 16)
            if len(xs) == 0:
                problems.append(f"{fn}: empty")
                continue
            bbox = (int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max()))
            if size == 512:
                margin = min(bbox[0], bbox[1], 511 - bbox[2], 511 - bbox[3])
                if margin < 20:
                    problems.append(f"{fn}: margin {margin}px < 20")
                yy, xx = np.where(a > 16)
                rad = float(np.sqrt((xx - 255.5) ** 2 + (yy - 255.5) ** 2).max())
                if rad > 255.5:
                    problems.append(f"{fn}: opaque pixel outside circle r={rad:.1f}")
    if only is None:
        pngs = sorted(p.name for p in OUT_DIR.glob("*.png"))
        exp = sorted([f"{i}.png" for i in ids] + [f"token_{i}.png" for i in ids])
        if pngs != exp:
            problems.append(f"PNG set mismatch: on disk {len(pngs)} vs expected {len(exp)}; "
                            f"extra={sorted(set(pngs) - set(exp))[:5]} missing={sorted(set(exp) - set(pngs))[:5]}")
    return problems


def main(argv=None):
    ap = argparse.ArgumentParser(description="Generate MA athlete avatars/tokens/contact sheet")
    ap.add_argument("--only", default="", help="comma separated ids to regenerate (sheet refresh uses all on disk)")
    ap.add_argument("--no-contact", action="store_true", help="do not rebuild contact-ma.png")
    args = ap.parse_args(argv)

    ids, names_en = load_ids()
    missing_specs = [i for i in ids if i not in CHAR_SPECS or i not in CHAR_DRAW]
    if missing_specs:
        print("ERROR: missing character specs/functions for:", missing_specs)
        return 2
    only = [x.strip() for x in args.only.split(",") if x.strip()] or None
    if only:
        bad = [x for x in only if x not in CHAR_SPECS]
        if bad:
            print("ERROR: unknown ids:", bad)
            return 2

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    targets = only or ids
    for cid in targets:
        index = ids.index(cid)
        spec = CHAR_SPECS[cid]
        draw_fn = CHAR_DRAW[cid]
        spec["focus"] = spec.get("focus") or (120, 50, 392, 322)
        av = render_avatar(index, cid, spec, draw_fn)
        av.save(OUT_DIR / f"{cid}.png", "PNG", optimize=True)
        tk = render_token(index, cid, spec, draw_fn)
        tk.save(OUT_DIR / f"token_{cid}.png", "PNG", optimize=True)
        print(f"rendered {cid:16s} avatar + token")

    problems = validate(ids, only=only)
    if problems:
        print("VALIDATION PROBLEMS:")
        for p in problems:
            print("  -", p)
        return 1

    if only is None and not args.no_contact:
        make_contact_sheet(ids, names_en, SHEET_PATH)
        print(f"contact sheet -> {SHEET_PATH}")

    # summary
    if only is None:
        n_av = sum(1 for i in ids if (OUT_DIR / f"{i}.png").exists())
        n_tk = sum(1 for i in ids if (OUT_DIR / f"token_{i}.png").exists())
        print(f"OK: avatars={n_av}/36 tokens={n_tk}/36 png={n_av + n_tk}")
    else:
        print(f"OK: regenerated {len(only)} ids")
    return 0


if __name__ == "__main__":
    sys.exit(main())
