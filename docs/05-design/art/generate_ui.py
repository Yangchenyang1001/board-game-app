#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Generate UI art for the board-game app (icons, chips, status, badges, backgrounds).

Outputs (all under project/app/assets/art/):
  icons/{back,close,home,rules,settings,leave,create,join,ready,start,search,network,
         dice,confirm,cancel,wait,reconnect,volume,info,legend,expand,sort,copy,refresh,
         again,lobby,help,menu,done,block}.png          30 x 48x48 transparent ink icons
  icons/chip_{gold,silver,bronze3,bronze1}.png        4 x 48x48 transparent
  icons/status_{scroll,crown,prestige}.png            3 x 48x48 transparent
  ui/avatar_player.png                                256x256 transparent
  ui/role_{host,ready,guest,offline}.png              4 x 96x96 transparent
  backgrounds/{home,lobby,rules,ma_board,sd_board,result}.png   6 x 750x1624 opaque PNG

Review sheets (docs/05-design/art/):
  contact-ui-icons.png, contact-ui-badges.png, contact-ui-backgrounds.png, contact-ui.png

Deterministic: fixed seed, re-runnable. Requires Pillow + numpy.
Run:
  <python> docs/05-design/art/generate_ui.py
"""
from __future__ import annotations

import math
import random
import zlib
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

SEED = 20261215
ROOT = Path(__file__).resolve().parents[3]
ART = ROOT / "project" / "app" / "assets" / "art"
ICON_DIR = ART / "icons"
UI_DIR = ART / "ui"
BG_DIR = ART / "backgrounds"
DOCS = ROOT / "docs" / "05-design" / "art"
FONT_DIR = ROOT / "project" / "app" / "assets" / "fonts"


def C(hexstr: str, a: int = 255):
    h = hexstr.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def mix(c1, c2, t):
    n = min(len(c1), len(c2))
    return tuple(int(round(c1[i] * (1 - t) + c2[i] * t)) for i in range(n))


INK = C("#141414")
INK_SOFT = C("#2B2620")
CREAM = C("#FBF7EC")
PAPER = C("#F7F2E6")
ORANGE = C("#FF5A1A")
ACCENT = C("#CC3E0A")
YELLOW = C("#FFD21E")
YELLOW_DEEP = C("#F2BE08")
RED = C("#E6392E")
BLUE = C("#1F44D9")
BLUE_DEEP = C("#1736B8")
GREEN = C("#2F7D5B")
SKIN = C("#F2B58B")
SKIN_DARK = C("#C97A4A")
SKIN_LIGHT = C("#F7C9A8")
BROWN = C("#6B4A2F")
SILVER = C("#C9C0AE")

ICON_NAMES = [
    "back", "close", "home", "rules", "settings", "leave", "create", "join", "ready", "start",
    "search", "network", "dice", "confirm", "cancel", "wait", "reconnect", "volume", "info", "legend",
    "expand", "sort", "copy", "refresh", "again", "lobby", "help", "menu", "done", "block",
]
CHIP_NAMES = ["chip_gold", "chip_silver", "chip_bronze3", "chip_bronze1"]
STATUS_NAMES = ["status_scroll", "status_crown", "status_prestige"]
ROLE_NAMES = ["role_host", "role_ready", "role_guest", "role_offline"]
BG_NAMES = ["home", "lobby", "rules", "ma_board", "sd_board", "result"]


def rng_for(name: str, salt: str = "") -> random.Random:
    return random.Random(SEED + zlib.crc32(f"{name}:{salt}".encode("utf-8")) % 1000003)


# ---------------------------------------------------------------------------
# geometry helpers (design coordinates, screen angles: 0=right, 90=down)
# ---------------------------------------------------------------------------
def dist(p, q):
    return math.hypot(p[0] - q[0], p[1] - q[1])


def lerp(p, q, t):
    return (p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t)


def arc(cx, cy, r, a0, a1, n=None, ry=None):
    """Screen-angle arc (clockwise when a1 > a0). Returns n+1 points."""
    ry = r if ry is None else ry
    if n is None:
        n = max(6, int(abs(a1 - a0) / 5) + 1)
    out = []
    for i in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * i / n)
        out.append((cx + r * math.cos(a), cy + ry * math.sin(a)))
    return out


def circle(cx, cy, r, n=72):
    return arc(cx, cy, r, 0, 360, n)[:-1]


def bez(p0, p1, p2, p3, n=18):
    out = []
    for i in range(n + 1):
        t = i / n
        u = 1 - t
        x = u**3 * p0[0] + 3 * u * u * t * p1[0] + 3 * u * t * t * p2[0] + t**3 * p3[0]
        y = u**3 * p0[1] + 3 * u * u * t * p1[1] + 3 * u * t * t * p2[1] + t**3 * p3[1]
        out.append((x, y))
    return out


def catmull(pts, closed=False, n=10):
    pts = list(pts)
    m = len(pts)
    if m < 3:
        return pts[:]
    out = []
    if closed:
        for i in range(m):
            p0, p1, p2, p3 = pts[(i - 1) % m], pts[i], pts[(i + 1) % m], pts[(i + 2) % m]
            for j in range(n):
                t = j / n
                t2 = t * t
                t3 = t2 * t
                x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
                y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
                out.append((x, y))
    else:
        ext = [pts[0]] + pts + [pts[-1]]
        for i in range(1, len(ext) - 2):
            p0, p1, p2, p3 = ext[i - 1], ext[i], ext[i + 1], ext[i + 2]
            for j in range(n):
                t = j / n
                t2 = t * t
                t3 = t2 * t
                x = 0.5 * ((2 * p1[0]) + (-p0[0] + p2[0]) * t + (2 * p0[0] - 5 * p1[0] + 4 * p2[0] - p3[0]) * t2 + (-p0[0] + 3 * p1[0] - 3 * p2[0] + p3[0]) * t3)
                y = 0.5 * ((2 * p1[1]) + (-p0[1] + p2[1]) * t + (2 * p0[1] - 5 * p1[1] + 4 * p2[1] - p3[1]) * t2 + (-p0[1] + 3 * p1[1] - 3 * p2[1] + p3[1]) * t3)
                out.append((x, y))
        out.append(pts[-1])
    return out


def resample(pts, step, closed=False):
    p = list(pts) + ([pts[0]] if closed else [])
    if len(p) < 2:
        return list(pts)
    cum = [0.0]
    for a, b in zip(p[:-1], p[1:]):
        cum.append(cum[-1] + dist(a, b))
    L = cum[-1]
    if L <= 1e-9:
        return list(pts)
    if closed:
        n = max(3, int(round(L / step)))
        targets = [L * i / n for i in range(n)]
    else:
        n = max(2, int(math.ceil(L / step)))
        targets = [L * i / n for i in range(n + 1)]
    out = []
    j = 0
    for target in targets:
        while j < len(cum) - 2 and cum[j + 1] < target:
            j += 1
        seg = cum[j + 1] - cum[j]
        t = 0.0 if seg < 1e-12 else (target - cum[j]) / seg
        out.append(lerp(p[j], p[j + 1], min(1.0, max(0.0, t))))
    return out


def wobble(pts, amp, rng, closed=False):
    n = len(pts)
    if n < 3 or amp <= 0:
        return pts
    if closed:
        L = sum(dist(pts[i], pts[(i + 1) % n]) for i in range(n))
    else:
        L = sum(dist(pts[i], pts[i + 1]) for i in range(n - 1))
    if L <= 1e-6:
        return pts
    f1 = max(1, int(round(L / rng.uniform(12, 18))))
    f2 = max(2, int(round(L / rng.uniform(5.5, 8.5))))
    ph1 = rng.uniform(0, 2 * math.pi)
    ph2 = rng.uniform(0, 2 * math.pi)
    out = []
    for i, (x, y) in enumerate(pts):
        if closed:
            a, b = pts[(i - 1) % n], pts[(i + 1) % n]
        else:
            a = pts[i - 1] if i > 0 else pts[i]
            b = pts[i + 1] if i < n - 1 else pts[i]
        tx, ty = b[0] - a[0], b[1] - a[1]
        tl = math.hypot(tx, ty)
        if tl < 1e-9:
            out.append((x, y))
            continue
        nx, ny = -ty / tl, tx / tl
        s = i / n if closed else i / (n - 1)
        off = amp * (0.65 * math.sin(2 * math.pi * f1 * s + ph1) + 0.35 * math.sin(2 * math.pi * f2 * s + ph2))
        out.append((x + nx * off, y + ny * off))
    return out


def rrect(x0, y0, x1, y1, r, n=8):
    pts = []
    corners = [(x1 - r, y0 + r, -90, 0), (x1 - r, y1 - r, 0, 90), (x0 + r, y1 - r, 90, 180), (x0 + r, y0 + r, 180, 270)]
    for cx, cy, a0, a1 in corners:
        pts += arc(cx, cy, r, a0, a1, n)
    return pts


def star_pts(cx, cy, ro, ri, n=5, rot=-90.0):
    pts = []
    for i in range(2 * n):
        a = math.radians(rot + i * 180.0 / n)
        r = ro if i % 2 == 0 else ri
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def rot_pts(pts, cx, cy, angle):
    a = math.radians(angle)
    ca, sa = math.cos(a), math.sin(a)
    return [(cx + x * ca - y * sa, cy + x * sa + y * ca) for x, y in pts]


def scale_pts(pts, s, c=(0.0, 0.0)):
    return [(c[0] + (x - c[0]) * s, c[1] + (y - c[1]) * s) for x, y in pts]


def fill_poly(draw, ss, pts, color):
    draw.polygon([(x * ss, y * ss) for x, y in pts], fill=color)


def fill_ellipse(draw, ss, cx, cy, rx, ry, color):
    draw.ellipse([(cx - rx) * ss, (cy - ry) * ss, (cx + rx) * ss, (cy + ry) * ss], fill=color)


def ink_stroke(draw, ss, pts, width, color=INK, closed=False, rng=None, wob=0.3, smooth=False, step=0.9, cap=True):
    if smooth:
        pts = catmull(pts, closed=closed, n=10)
    pts = resample(pts, step, closed=closed)
    if rng is not None and wob > 0:
        pts = wobble(pts, wob, rng, closed=closed)
    w = max(1, int(round(width * ss)))
    xy = [(x * ss, y * ss) for x, y in pts]
    if closed:
        xy = xy + [xy[0]]
    if len(xy) >= 2:
        draw.line(xy, fill=color, width=w, joint="curve")
    if cap and len(xy) >= 2:
        r = w / 2.0
        for x, y in (xy[0], xy[-1]):
            draw.ellipse([x - r, y - r, x + r, y + r], fill=color)
    return pts


def ink_ring(draw, ss, cx, cy, r, width, rng=None, color=INK, wob=0.3):
    pts = circle(cx, cy, r, 64)
    ink_stroke(draw, ss, pts, width, color=color, closed=True, rng=rng, wob=wob, cap=True)


def ink_ring_ellipse(draw, ss, cx, cy, rx, ry, width, rng=None, color=INK, wob=0.3):
    pts = arc(cx, cy, rx, 0, 360, 80, ry=ry)[:-1]
    ink_stroke(draw, ss, pts, width, color=color, closed=True, rng=rng, wob=wob, cap=True)


def ink_arrow(draw, ss, tip, direction, width, color=INK, size=6.0, spread=0.45, rng=None, wob=0.25):
    dx, dy = direction
    L = math.hypot(dx, dy) or 1.0
    ux, uy = dx / L, dy / L
    px, py = -uy, ux
    base = (tip[0] - ux * size, tip[1] - uy * size)
    for s in (1, -1):
        wpt = (base[0] + px * size * spread * s, base[1] + py * size * spread * s)
        ink_stroke(draw, ss, [tip, wpt], width, color=color, rng=rng, wob=wob, cap=True)


def arc_arrow(draw, ss, cx, cy, r, a0, a1, width, rng, head=5.5, color=INK, wob=0.28):
    while a1 < a0:
        a1 += 360
    pts = arc(cx, cy, r, a0, a1, max(14, int((a1 - a0) / 4) + 2))
    ink_stroke(draw, ss, pts, width, color=color, rng=rng, wob=wob, cap=True)
    end = pts[-1]
    ar = math.radians(a1)
    t = (-math.sin(ar), math.cos(ar))
    tip = (end[0] + t[0] * head, end[1] + t[1] * head)
    ink_arrow(draw, ss, tip, t, width, color=color, size=head, spread=0.45, rng=rng, wob=wob * 0.8)


# ---------------------------------------------------------------------------
# 30 ink icons (design space 48x48, ink #141414, thick hand-drawn strokes)
# ---------------------------------------------------------------------------
def ic_back(d, ss, r):
    ink_stroke(d, ss, [(38.4, 24.0), (11.6, 24.0)], 3.7, rng=r, wob=0.32)
    ink_stroke(d, ss, [(22.2, 12.4), (11.2, 24.0), (22.2, 35.6)], 3.7, rng=r, wob=0.3)


def ic_close(d, ss, r):
    ink_stroke(d, ss, [(12.6, 12.6), (35.4, 35.4)], 3.9, rng=r, wob=0.45)
    ink_stroke(d, ss, [(35.4, 12.6), (12.6, 35.4)], 3.9, rng=r, wob=0.45)


def ic_home(d, ss, r):
    ink_stroke(d, ss, [(8.4, 23.3), (24.0, 8.2), (39.6, 23.3)], 3.8, rng=r, wob=0.3)
    ink_stroke(d, ss, [(13.4, 20.6), (13.4, 39.0), (34.6, 39.0), (34.6, 20.6)], 3.8, rng=r, wob=0.3)
    ink_stroke(d, ss, [(20.8, 39.0), (20.8, 30.4), (22.2, 28.8), (25.8, 28.8), (27.2, 30.4), (27.2, 39.0)], 3.5, rng=r, wob=0.25)


def ic_rules(d, ss, r):
    left = [(23.5, 15.0), (18.5, 13.0), (13.5, 12.6), (9.4, 13.8), (9.4, 35.6), (13.5, 34.8), (18.5, 35.2), (23.5, 37.8)]
    right = [(48 - x, y) for x, y in left]
    ink_stroke(d, ss, left, 3.6, rng=r, wob=0.22, smooth=True)
    ink_stroke(d, ss, right, 3.6, rng=r, wob=0.22, smooth=True)
    ink_stroke(d, ss, [(24.0, 15.2), (24.0, 37.8)], 3.6, rng=r, wob=0.25)
    for y in (21.0, 26.8):
        ink_stroke(d, ss, [(13.6, y), (19.3, y + 0.9)], 2.3, rng=r, wob=0.2)
        ink_stroke(d, ss, [(28.7, y + 0.9), (34.4, y)], 2.3, rng=r, wob=0.2)


def ic_settings(d, ss, r):
    cx, cy = 24.0, 24.0
    pts = []
    for k in range(6):
        c = k * 60.0 - 90.0
        pts += [(cx + 16.5 * math.cos(math.radians(a)), cy + 16.5 * math.sin(math.radians(a))) for a in np.linspace(c - 10.5, c + 10.5, 5)]
        pts += [(cx + 11.5 * math.cos(math.radians(a)), cy + 11.5 * math.sin(math.radians(a))) for a in np.linspace(c + 15.5, c + 60.0 - 15.5, 6)]
    ink_stroke(d, ss, pts, 3.5, closed=True, rng=r, wob=0.25)
    ink_ring(d, ss, cx, cy, 5.1, 3.5, r, wob=0.25)


def ic_leave(d, ss, r):
    ink_stroke(d, ss, [(22.6, 9.2), (10.6, 9.2), (10.6, 38.8), (22.6, 38.8)], 3.7, rng=r, wob=0.3)
    ink_stroke(d, ss, [(16.8, 24.0), (38.6, 24.0)], 3.7, rng=r, wob=0.3)
    ink_arrow(d, ss, (40.4, 24.0), (1, 0), 3.7, size=7.2, spread=0.48, rng=r)


def ic_create(d, ss, r):
    ink_stroke(d, ss, rrect(8.8, 8.8, 39.2, 39.2, 7.6), 3.7, closed=True, rng=r, wob=0.3)
    ink_stroke(d, ss, [(15.2, 24.0), (32.8, 24.0)], 3.8, rng=r, wob=0.28)
    ink_stroke(d, ss, [(24.0, 15.2), (24.0, 32.8)], 3.8, rng=r, wob=0.28)


def ic_join(d, ss, r):
    ink_stroke(d, ss, [(25.2, 9.2), (37.4, 9.2), (37.4, 38.8), (25.2, 38.8)], 3.7, rng=r, wob=0.3)
    ink_stroke(d, ss, [(7.8, 24.0), (30.2, 24.0)], 3.7, rng=r, wob=0.3)
    ink_arrow(d, ss, (31.6, 24.0), (1, 0), 3.7, size=7.2, spread=0.48, rng=r)


def ic_ready(d, ss, r):
    # thumbs-up hand
    hand = [(13.4, 26.0), (13.2, 20.0), (13.8, 14.2), (15.5, 10.6), (18.3, 8.8), (21.0, 10.2), (21.6, 13.0),
            (21.6, 19.0), (21.6, 23.0), (27.5, 23.0), (33.0, 23.4), (36.8, 24.8), (38.8, 27.6), (39.2, 31.5),
            (38.8, 36.5), (37.0, 39.8), (33.5, 41.1), (24.0, 41.1), (14.0, 41.1)]
    ink_stroke(d, ss, hand, 3.6, closed=True, rng=r, wob=0.25, smooth=True)
    ink_stroke(d, ss, [(23.6, 29.2), (36.6, 29.5)], 2.8, rng=r, wob=0.25)
    ink_stroke(d, ss, [(23.6, 34.3), (37.0, 34.5)], 2.8, rng=r, wob=0.25)
    ink_stroke(d, ss, rrect(6.6, 25.6, 13.4, 41.0, 2.2), 3.5, closed=True, rng=r, wob=0.25)


def ic_start(d, ss, r):
    ink_ring(d, ss, 24, 24, 16.0, 3.7, r, wob=0.35)
    tri = [(19.4, 15.2), (34.2, 24.0), (19.4, 32.8)]
    tp = catmull(tri, closed=True, n=12)
    fill_poly(d, ss, tp, INK)
    ink_stroke(d, ss, tp, 2.0, closed=True, rng=None, wob=0.0, cap=True)


def ic_search(d, ss, r):
    ink_ring(d, ss, 20.6, 20.6, 11.4, 3.8, r, wob=0.3)
    ink_stroke(d, ss, [(29.0, 29.0), (39.0, 39.0)], 4.3, rng=r, wob=0.3)


def ic_network(d, ss, r):
    ox, oy = 24.0, 36.2
    fill_ellipse(d, ss, ox, oy, 3.0, 3.0, INK)
    for rad in (8.4, 15.2, 22.0):
        ink_stroke(d, ss, arc(ox, oy, rad, 225, 315, 18), 3.5, rng=r, wob=0.25)


def ic_dice(d, ss, r):
    ink_stroke(d, ss, rrect(8.8, 8.8, 39.2, 39.2, 7.6), 3.7, closed=True, rng=r, wob=0.3)
    for x, y in ((16.8, 16.8), (31.2, 16.8), (24.0, 24.0), (16.8, 31.2), (31.2, 31.2)):
        fill_ellipse(d, ss, x, y, 2.9, 2.9, INK)


def ic_confirm(d, ss, r):
    ink_ring(d, ss, 24, 24, 16.0, 3.7, r, wob=0.35)
    ink_stroke(d, ss, [(15.3, 25.0), (21.3, 31.4), (33.3, 17.3)], 3.9, rng=r, wob=0.3)


def ic_cancel(d, ss, r):
    ink_ring(d, ss, 24, 24, 16.0, 3.7, r, wob=0.35)
    ink_stroke(d, ss, [(17.0, 17.0), (31.0, 31.0)], 3.8, rng=r, wob=0.35)
    ink_stroke(d, ss, [(31.0, 17.0), (17.0, 31.0)], 3.8, rng=r, wob=0.35)


def ic_wait(d, ss, r):
    ink_stroke(d, ss, [(11.8, 8.6), (36.2, 8.6)], 3.9, rng=r, wob=0.3)
    ink_stroke(d, ss, [(11.8, 39.4), (36.2, 39.4)], 3.9, rng=r, wob=0.3)
    left = bez((14.8, 10.6), (14.8, 18.5), (22.6, 20.2), (23.2, 24.0), 16) + bez((23.2, 24.0), (22.6, 27.8), (14.8, 29.5), (14.8, 37.4), 16)[1:]
    right = bez((33.2, 10.6), (33.2, 18.5), (25.4, 20.2), (24.8, 24.0), 16) + bez((24.8, 24.0), (25.4, 27.8), (33.2, 29.5), (33.2, 37.4), 16)[1:]
    ink_stroke(d, ss, left, 3.6, rng=r, wob=0.22)
    ink_stroke(d, ss, right, 3.6, rng=r, wob=0.22)
    fill_poly(d, ss, [(19.6, 36.4), (28.4, 36.4), (24.0, 30.2)], INK)
    fill_ellipse(d, ss, 24.0, 26.6, 1.25, 1.25, INK)


def ic_reconnect(d, ss, r):
    arc_arrow(d, ss, 24, 24, 14.5, 205, 330, 3.6, r, head=5.3, wob=0.26)
    arc_arrow(d, ss, 24, 24, 14.5, 25, 150, 3.6, r, head=5.3, wob=0.26)


def ic_refresh(d, ss, r):
    arc_arrow(d, ss, 24, 24, 15.0, 20, 320, 3.7, r, head=5.8, wob=0.28)


def ic_volume(d, ss, r):
    spk = [(9.2, 19.0), (15.3, 19.0), (23.4, 12.2), (23.4, 35.8), (15.3, 29.0), (9.2, 29.0)]
    ink_stroke(d, ss, spk, 3.7, closed=True, rng=r, wob=0.22)
    ink_stroke(d, ss, arc(24.6, 24.0, 6.9, -47, 47, 14), 3.4, rng=r, wob=0.25)
    ink_stroke(d, ss, arc(24.6, 24.0, 12.4, -44, 44, 16), 3.4, rng=r, wob=0.25)


def ic_info(d, ss, r):
    ink_ring(d, ss, 24, 24.3, 16.0, 3.7, r, wob=0.35)
    fill_ellipse(d, ss, 24.0, 15.3, 2.5, 2.5, INK)
    ink_stroke(d, ss, [(24.0, 22.0), (24.0, 34.0)], 3.9, rng=r, wob=0.25)


def ic_legend(d, ss, r):
    for y in (14.5, 24.0, 33.5):
        ink_stroke(d, ss, [(21.6, y), (38.0, y)], 3.4, rng=r, wob=0.25)
    fill_ellipse(d, ss, 14.2, 14.5, 2.8, 2.8, INK)
    ink_stroke(d, ss, rrect(11.3, 21.3, 17.1, 26.8, 1.2), 2.6, closed=True, rng=None, wob=0.0)
    ink_stroke(d, ss, [(14.2, 30.4), (10.8, 36.6), (17.6, 36.6)], 2.6, closed=True, rng=None, wob=0.0)


def ic_expand(d, ss, r):
    # downward chevron with a short bar above (expand / collapse panel)
    ink_stroke(d, ss, [(12.2, 11.2), (35.8, 11.2)], 3.3, rng=r, wob=0.25)
    ink_stroke(d, ss, [(11.6, 20.4), (24.0, 33.6), (36.4, 20.4)], 3.9, rng=r, wob=0.3)


def ic_sort(d, ss, r):
    ink_stroke(d, ss, [(17.0, 37.0), (17.0, 11.8)], 3.7, rng=r, wob=0.3)
    ink_stroke(d, ss, [(11.3, 17.4), (17.0, 11.2), (22.7, 17.4)], 3.7, rng=r, wob=0.25)
    ink_stroke(d, ss, [(31.0, 11.0), (31.0, 36.2)], 3.7, rng=r, wob=0.3)
    ink_stroke(d, ss, [(25.3, 30.6), (31.0, 36.8), (36.7, 30.6)], 3.7, rng=r, wob=0.25)


def ic_copy(d, ss, r):
    back = [(30.0, 8.8), (14.0, 8.8)] + arc(13.8, 13.4, 4.6, 270, 180, 8) + [(9.2, 30.0)]
    ink_stroke(d, ss, back, 3.7, rng=r, wob=0.25)
    ink_stroke(d, ss, rrect(17.6, 17.6, 39.2, 39.2, 5.2), 3.7, closed=True, rng=r, wob=0.3)


def ic_again(d, ss, r):
    arc_arrow(d, ss, 24, 24, 15.6, 30, 330, 3.5, r, head=5.2, wob=0.26)
    tri = [(20.8, 17.6), (31.4, 24.0), (20.8, 30.4)]
    tp = catmull(tri, closed=True, n=12)
    fill_poly(d, ss, tp, INK)
    ink_stroke(d, ss, tp, 1.8, closed=True, rng=None, wob=0.0, cap=True)


def ic_lobby(d, ss, r):
    # back player
    ink_ring(d, ss, 35.8, 16.0, 4.6, 3.3, r, wob=0.25)
    back = bez((31.4, 40.6), (31.4, 35.0), (33.5, 30.8), (35.9, 30.8), 12) + bez((35.9, 30.8), (38.6, 30.8), (40.6, 35.0), (40.6, 40.6), 12)[1:]
    ink_stroke(d, ss, back, 3.4, rng=r, wob=0.22)
    # front player
    ink_ring(d, ss, 17.6, 17.8, 6.0, 3.5, r, wob=0.28)
    front = bez((6.4, 40.6), (6.4, 33.0), (11.2, 28.6), (17.6, 28.6), 12) + bez((17.6, 28.6), (24.0, 28.6), (29.8, 33.0), (29.8, 40.6), 12)[1:]
    ink_stroke(d, ss, front, 3.5, rng=r, wob=0.22)


def ic_help(d, ss, r):
    ink_ring(d, ss, 24, 24, 16.0, 3.7, r, wob=0.35)
    q = [(18.4, 19.0), (19.0, 15.8), (21.4, 13.2), (24.6, 12.6), (27.8, 13.6), (29.7, 16.2),
         (29.5, 19.0), (27.4, 21.5), (24.8, 23.4), (24.3, 25.2), (24.3, 27.4)]
    ink_stroke(d, ss, q, 3.5, rng=r, wob=0.2, smooth=True)
    fill_ellipse(d, ss, 24.3, 33.2, 2.5, 2.5, INK)


def ic_menu(d, ss, r):
    for y in (13.6, 24.0, 34.4):
        ink_stroke(d, ss, [(9.2, y), (38.8, y)], 3.9, rng=r, wob=0.35)


def ic_done(d, ss, r):
    ink_stroke(d, ss, [(7.6, 25.4), (14.0, 32.4), (25.3, 19.6)], 3.8, rng=r, wob=0.3)
    ink_stroke(d, ss, [(21.0, 32.4), (28.4, 25.6), (40.4, 12.0)], 3.8, rng=r, wob=0.3)


def ic_block(d, ss, r):
    ink_ring(d, ss, 24, 24, 16.0, 3.7, r, wob=0.35)
    ink_stroke(d, ss, [(12.6, 12.6), (35.4, 35.4)], 3.9, rng=r, wob=0.35)


ICON_DRAWERS = {
    "back": ic_back, "close": ic_close, "home": ic_home, "rules": ic_rules, "settings": ic_settings,
    "leave": ic_leave, "create": ic_create, "join": ic_join, "ready": ic_ready, "start": ic_start,
    "search": ic_search, "network": ic_network, "dice": ic_dice, "confirm": ic_confirm, "cancel": ic_cancel,
    "wait": ic_wait, "reconnect": ic_reconnect, "volume": ic_volume, "info": ic_info, "legend": ic_legend,
    "expand": ic_expand, "sort": ic_sort, "copy": ic_copy, "refresh": ic_refresh, "again": ic_again,
    "lobby": ic_lobby, "help": ic_help, "menu": ic_menu, "done": ic_done, "block": ic_block,
}


# ---------------------------------------------------------------------------
# grain helper
# ---------------------------------------------------------------------------
def add_grain(img: Image.Image, sigma: float, seed: int) -> Image.Image:
    arr = np.asarray(img).astype(np.float32)
    if arr.shape[-1] == 4:
        alpha = arr[..., 3]
        noise = np.random.default_rng(seed).normal(0.0, 1.0, arr.shape[:2])
        for c in range(3):
            arr[..., c] = np.where(alpha > 8, arr[..., c] + noise * sigma, arr[..., c])
        arr[..., :3] = np.clip(arr[..., :3], 0, 255)
        return Image.fromarray(arr.astype(np.uint8), "RGBA")
    noise = np.random.default_rng(seed).normal(0.0, 1.0, arr.shape[:2] + (1,))
    arr = np.clip(arr + noise * sigma, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGB")


# ---------------------------------------------------------------------------
# 4 MA chips (48x48 transparent, coloured hand-drawn coins)
# ---------------------------------------------------------------------------
CHIP_SPECS = {
    "chip_gold": dict(fill="#F2BE08", hi="#FFE36B", lo="#C99400", glyph="star"),
    "chip_silver": dict(fill="#C9C0AE", hi="#F2ECDF", lo="#9A907C", glyph="sparkle"),
    "chip_bronze3": dict(fill="#CC3E0A", hi="#F07845", lo="#932A05", glyph="three"),
    "chip_bronze1": dict(fill="#CC3E0A", hi="#F07845", lo="#932A05", glyph="one"),
}


def render_chip(name: str) -> Image.Image:
    spec = CHIP_SPECS[name]
    size, ss = 48, 4
    img = Image.new("RGBA", (size * ss, size * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = rng_for(name, "chip")
    fill, hi, lo = C(spec["fill"]), C(spec["hi"]), C(spec["lo"])
    cy = 24.3
    base = circle(24.0, cy, 18.8, 80)
    fill_poly(d, ss, base, fill)
    # painted rim highlight / shadow
    ink_stroke(d, ss, arc(24, cy, 16.5, 196, 250, 16), 2.3, color=hi, rng=rng, wob=0.2)
    ink_stroke(d, ss, arc(24, cy, 16.5, 22, 86, 18), 3.0, color=lo, rng=rng, wob=0.22)
    # inner medallion ring
    ink_ring(d, ss, 24, cy, 13.9, 1.7, rng, color=lo, wob=0.22)
    # glyphs
    g = spec["glyph"]
    if g == "star":
        sp = star_pts(24.0, cy + 0.2, 10.2, 4.5, 5, -90)
        fill_poly(d, ss, sp, INK)
        ink_stroke(d, ss, sp, 2.2, closed=True, color=INK, rng=rng, wob=0.14)
    elif g == "sparkle":
        sp = []
        for k in range(4):
            a0 = math.radians(0 + 90 * k)
            a1 = math.radians(45 + 90 * k)
            sp.append((24.0 + 11.0 * math.cos(a0), cy + 0.2 + 11.0 * math.sin(a0)))
            sp.append((24.0 + 3.4 * math.cos(a1), cy + 0.2 + 3.4 * math.sin(a1)))
        fill_poly(d, ss, sp, INK)
        ink_stroke(d, ss, sp, 1.9, closed=True, color=INK, rng=rng, wob=0.1)
    elif g == "three":
        path = (
            bez((19.4, 15.2), (25.2, 12.6), (30.2, 14.2), (29.4, 18.3), 14)
            + bez((29.4, 18.3), (28.9, 20.8), (26.2, 22.2), (23.2, 22.4), 12)[1:]
            + bez((23.2, 22.4), (26.9, 22.5), (30.3, 24.5), (29.9, 28.2), 14)[1:]
            + bez((29.9, 28.2), (29.4, 32.2), (23.8, 33.6), (19.0, 30.8), 14)[1:]
        )
        path = scale_pts(path, 0.9, (24.0, cy))
        ink_stroke(d, ss, path, 4.2, color=INK, rng=rng, wob=0.18)
    elif g == "one":
        flag = bez((19.6, 18.6), (22.2, 17.5), (24.6, 15.9), (26.0, 13.8), 12)
        stem = [flag[-1], (25.8, 32.6)]
        base_line = [(20.3, 32.6), (31.0, 32.6)]
        sc = lambda pts: scale_pts(pts, 0.9, (24.0, cy))
        ink_stroke(d, ss, sc(flag + stem[1:]), 4.2, color=INK, rng=rng, wob=0.16)
        ink_stroke(d, ss, sc(base_line), 3.6, color=INK, rng=rng, wob=0.16)
    # outer ink ring
    ink_ring(d, ss, 24.0, cy, 18.8, 3.5, rng, color=INK, wob=0.3)
    out = img.resize((size, size), Image.LANCZOS)
    return add_grain(out, 1.8, SEED + 11)


# ---------------------------------------------------------------------------
# 3 shared status icons (48x48 transparent, coloured)
# ---------------------------------------------------------------------------
def render_status(name: str) -> Image.Image:
    size, ss = 48, 4
    img = Image.new("RGBA", (size * ss, size * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = rng_for(name, "status")
    if name == "status_scroll":
        paper, paper_lo = C("#F8E9C6"), C("#E7CF9C")
        rod, rod_hi = C("#F2BE08"), C("#FFE06A")
        red = C("#E6392E")
        # parchment body
        body = [(12.4, 13.2), (35.6, 13.2), (36.0, 18.4), (35.2, 24.0), (35.8, 29.6), (35.0, 35.2),
                (13.0, 35.2), (12.2, 29.6), (12.8, 24.0), (12.0, 18.4)]
        fill_poly(d, ss, catmull(body, closed=True, n=10), paper)
        # side shading + outline
        ink_stroke(d, ss, [(33.3, 15.6), (33.7, 24.0), (33.2, 32.4)], 2.4, color=paper_lo, rng=rng, wob=0.2)
        ink_stroke(d, ss, [(12.6, 14.0), (12.7, 19.4), (12.1, 24.2), (12.8, 29.2), (12.9, 34.2)], 3.0, rng=rng, wob=0.25)
        ink_stroke(d, ss, [(35.4, 14.0), (35.7, 19.4), (35.1, 24.2), (35.7, 29.2), (35.1, 34.2)], 3.0, rng=rng, wob=0.25)
        # writing
        ink_stroke(d, ss, [(17.6, 20.4), (27.2, 20.6)], 2.2, rng=rng, wob=0.2)
        ink_stroke(d, ss, [(17.6, 25.0), (24.4, 25.2)], 2.2, rng=rng, wob=0.2)
        # wax seal
        fill_ellipse(d, ss, 30.6, 29.4, 4.4, 4.4, red)
        ink_ring(d, ss, 30.6, 29.4, 4.4, 2.0, rng, wob=0.2)
        fill_poly(d, ss, star_pts(30.6, 29.4, 2.3, 0.95, 5, -90), CREAM)
        # rods with end knobs
        for y0 in (9.0, 33.4):
            yc = y0 + 3.0
            bar = rrect(11.0, y0, 37.0, y0 + 6.0, 3.0, 10)
            fill_poly(d, ss, bar, rod)
            ink_stroke(d, ss, bar, 2.8, closed=True, rng=rng, wob=0.2)
            for kx in (10.0, 38.0):
                fill_ellipse(d, ss, kx, yc, 2.8, 2.8, rod)
                ink_ring(d, ss, kx, yc, 2.8, 2.6, rng, wob=0.2)
            ink_stroke(d, ss, [(15.0, y0 + 1.7), (25.0, y0 + 1.7)], 1.5, color=rod_hi, rng=rng, wob=0.15)
    elif name == "status_crown":
        yellow, ydeep = C("#FFD21E"), C("#F2BE08")
        accent = C("#CC3E0A")
        crown = [(11.2, 33.2), (9.6, 18.2), (17.2, 24.4), (24.0, 10.6), (30.8, 24.4), (38.4, 18.2), (36.8, 33.2)]
        fill_poly(d, ss, crown, yellow)
        fill_poly(d, ss, [(24.0, 10.6), (30.8, 24.4), (38.4, 18.2), (36.8, 33.2), (24.0, 33.2)], ydeep)
        ink_stroke(d, ss, crown, 3.0, closed=True, rng=rng, wob=0.24)
        # tip jewels
        for (jx, jy, jr, jc) in ((24.0, 10.5, 2.9, CREAM), (9.9, 18.3, 2.5, RED), (38.1, 18.3, 2.5, RED)):
            fill_ellipse(d, ss, jx, jy, jr, jr, jc)
            ink_ring(d, ss, jx, jy, jr, 1.9, rng, wob=0.18)
        # band
        band = rrect(9.8, 32.0, 38.2, 39.8, 3.2, 10)
        fill_poly(d, ss, band, accent)
        ink_stroke(d, ss, band, 3.0, closed=True, rng=rng, wob=0.22)
        ink_stroke(d, ss, [(13.6, 33.8), (20.0, 33.8)], 1.4, color=C("#F07845"), rng=rng, wob=0.15)
        for gx in (17.2, 24.0, 30.8):
            fill_ellipse(d, ss, gx, 36.0, 1.9, 1.9, CREAM)
            ink_ring(d, ss, gx, 36.0, 1.9, 1.2, rng, wob=0.12)
    elif name == "status_prestige":
        red = C("#E6392E")
        yellow, ydeep = C("#FFD21E"), C("#F2BE08")
        # ribbon tails
        for pts in (
            [(15.4, 26.8), (21.7, 28.2), (19.0, 42.0), (15.4, 38.4), (11.4, 41.4)],
            [(32.6, 26.8), (26.3, 28.2), (29.0, 42.0), (32.6, 38.4), (36.6, 41.4)],
        ):
            fill_poly(d, ss, catmull(pts, closed=True, n=8), red)
            ink_stroke(d, ss, pts, 2.8, closed=True, rng=rng, wob=0.2, smooth=True)
        # medallion
        fill_ellipse(d, ss, 24.0, 19.6, 12.6, 12.6, yellow)
        ink_stroke(d, ss, arc(24.0, 19.6, 11.4, 20, 86, 16), 2.4, color=ydeep, rng=rng, wob=0.2)
        ink_ring(d, ss, 24.0, 19.6, 10.2, 1.5, rng, color=C("#C99400"), wob=0.2)
        sp = star_pts(24.0, 19.6, 7.4, 3.2, 5, -90)
        fill_poly(d, ss, sp, CREAM)
        ink_stroke(d, ss, sp, 2.4, closed=True, rng=rng, wob=0.16)
        ink_ring(d, ss, 24.0, 19.6, 12.6, 3.1, rng, wob=0.28)
    out = img.resize((size, size), Image.LANCZOS)
    return add_grain(out, 1.8, SEED + 12)


# ---------------------------------------------------------------------------
# 4 role badges (96x96 transparent)
# ---------------------------------------------------------------------------
ROLE_SPECS = {
    "role_host": dict(color="#FFD21E", glyph="crown"),
    "role_ready": dict(color="#2F7D5B", glyph="check"),
    "role_guest": dict(color="#1F44D9", glyph="person"),
    "role_offline": dict(color="#5E5A54", glyph="power"),
}


def render_role(name: str) -> Image.Image:
    spec = ROLE_SPECS[name]
    size, ss = 96, 4
    img = Image.new("RGBA", (size * ss, size * ss), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    rng = rng_for(name, "role")
    col = C(spec["color"])
    cx = cy = 48.0
    # ink disc + coloured disc (leaves ~7.8px ink ring)
    fill_ellipse(d, ss, cx, cy, 43.0, 43.0, INK)
    cpts = circle(cx, cy, 35.2, 72)
    fill_poly(d, ss, cpts, col)
    # subtle painted highlight & shade
    ink_stroke(d, ss, arc(cx, cy, 30.0, 200, 242, 14), 2.6, color=mix(col, CREAM, 0.55), rng=rng, wob=0.2)
    ink_stroke(d, ss, arc(cx, cy, 30.0, 24, 78, 14), 2.4, color=mix(col, INK, 0.22), rng=rng, wob=0.2)
    g = spec["glyph"]
    if g == "crown":
        crown = [(25.5, 63.0), (21.5, 38.5), (35.2, 49.5), (48.0, 31.0), (60.8, 49.5), (74.5, 38.5), (70.5, 63.0)]
        fill_poly(d, ss, crown, INK)
        ink_stroke(d, ss, crown, 5.0, closed=True, color=INK, rng=rng, wob=0.0, cap=True)
        band = rrect(25.0, 59.5, 71.0, 69.5, 3.5, 8)
        fill_poly(d, ss, band, INK)
        ink_stroke(d, ss, band, 3.5, closed=True, color=INK, rng=rng, wob=0.0, cap=True)
    elif g == "check":
        ink_stroke(d, ss, [(29.0, 50.0), (42.5, 63.5), (69.5, 34.0)], 11.0, color=CREAM, rng=rng, wob=0.35)
    elif g == "person":
        fill_ellipse(d, ss, 48.0, 38.5, 10.5, 10.5, CREAM)
        body = bez((27.5, 68.5), (27.5, 56.0), (36.5, 49.5), (48.0, 49.5), 14) + bez((48.0, 49.5), (59.5, 49.5), (68.5, 56.0), (68.5, 68.5), 14)[1:] + [(27.5, 68.5)]
        fill_poly(d, ss, body, CREAM)
        ink_stroke(d, ss, body, 4.6, closed=True, color=CREAM, rng=rng, wob=0.0, cap=True)
    elif g == "power":
        ink_stroke(d, ss, arc(48.0, 51.0, 16.0, -48, 228, 24), 9.5, color=CREAM, rng=rng, wob=0.25)
        ink_stroke(d, ss, [(48.0, 29.5), (48.0, 52.0)], 9.5, color=CREAM, rng=rng, wob=0.25)
    out = img.resize((size, size), Image.LANCZOS)
    return add_grain(out, 1.8, SEED + 13)


# ---------------------------------------------------------------------------
# avatar_player.png (256x256 transparent, original rubber-hose poster mascot)
# ---------------------------------------------------------------------------
def render_avatar() -> Image.Image:
    size, ss = 256, 4
    W = size * ss
    c = 128.0
    rng = rng_for("avatar_player", "avatar")
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    def ell(cx, cy, rx, ry, fill):
        d.ellipse([(cx - rx) * ss, (cy - ry) * ss, (cx + rx) * ss, (cy + ry) * ss], fill=fill)

    def poly(pts, fill):
        d.polygon([(x * ss, y * ss) for x, y in pts], fill=fill)

    def stroke(pts, width, color=INK, closed=False, wob=0.0, smooth=False):
        ink_stroke(d, ss, pts, width, color=color, closed=closed, rng=rng, wob=wob, smooth=smooth, cap=True)

    # badge base: ink disc, orange backdrop
    fill_ellipse(d, ss, c, c, 114.0, 114.0, INK)
    fill_ellipse(d, ss, c, c, 107.2, 107.2, ORANGE)

    # backdrop art on overlay, clipped to r=106.5
    ov = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    od = ImageDraw.Draw(ov)
    # sunburst rays
    for k in range(0, 20, 2):
        a0 = k * 18.0
        a1 = a0 + 10.0
        pts = [(c, c)] + [(c + 160 * math.cos(math.radians(a)), c + 160 * math.sin(math.radians(a))) for a in (a0, (a0 + a1) / 2, a1)]
        od.polygon([(x * ss, y * ss) for x, y in pts], fill=(255, 228, 108, 78))
    # halftone ring of cream dots near the rim
    for row, y in enumerate(range(16, 246, 14)):
        for x in range(16 + (7 if row % 2 else 0), 246, 14):
            rr = math.hypot(x - c, y - c)
            if 70 < rr < 104:
                rad = 1.2 + (rr - 70) / 34.0 * 3.1
                od.ellipse([(x - rad) * ss, (y - rad) * ss, (x + rad) * ss, (y + rad) * ss], fill=(251, 247, 236, 105))
    mask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(mask).ellipse([(c - 106.5) * ss, (c - 106.5) * ss, (c + 106.5) * ss, (c + 106.5) * ss], fill=255)
    ov.putalpha(Image.composite(ov.getchannel("A"), Image.new("L", (W, W), 0), mask))
    img.alpha_composite(ov)

    # ---------------- character layer ----------------
    ch = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(ch)

    # right arm sleeve (behind torso)
    arm = catmull([(184, 220), (190, 200), (197, 180)], n=10)
    stroke(arm, 38.0, INK, wob=0.0)
    stroke(arm, 27.0, BLUE, wob=0.0)

    # neck
    poly(rrect(113, 152, 143, 192, 8), SKIN)
    stroke([(113.5, 160), (113.5, 188)], 6.0, INK)
    stroke([(142.5, 160), (142.5, 188)], 6.0, INK)

    # torso (blue jacket), clipped later by circle
    torso_top = [(36, 250), (40, 224), (54, 200), (82, 186), (128, 181), (174, 186), (202, 200), (216, 224), (220, 250)]
    torso_closed = torso_top + [(220, 280), (36, 280)]
    poly(catmull(torso_closed, closed=True, n=8), BLUE)
    poly([(34, 252), (40, 226), (54, 202), (70, 193), (64, 228), (66, 268), (48, 280), (34, 280)], BLUE_DEEP)
    stroke(torso_top, 6.2, INK, smooth=True)

    # shirt V + lapels
    shirt = [(106, 182), (150, 182), (128, 228)]
    poly(shirt, CREAM)
    stroke(shirt, 4.6, INK, closed=True)
    lap_l = [(84, 186), (110, 183), (128, 228), (100, 208)]
    lap_r = [(172, 186), (146, 183), (128, 228), (156, 208)]
    for lp in (lap_l, lap_r):
        poly(lp, BLUE_DEEP)
        stroke(lp, 4.2, INK, closed=True)

    # yellow bow tie
    wing_l = [(126, 180), (102, 168), (103, 193)]
    wing_r = [(130, 180), (154, 168), (153, 193)]
    for wg in (wing_l, wing_r):
        poly(wg, YELLOW)
        stroke(wg, 5.2, INK, closed=True, smooth=False)
    ell(128, 180.5, 6.6, 6.6, YELLOW_DEEP)
    ink_ring(d, ss, 128, 180.5, 6.4, 5.2, rng, wob=0.25)

    # ears + face
    ell(76, 122, 11, 11, SKIN)
    ink_ring(d, ss, 76, 122, 11, 6.0, rng, wob=0.3)
    ell(180, 122, 11, 11, SKIN)
    ink_ring(d, ss, 180, 122, 11, 6.0, rng, wob=0.3)
    stroke(arc(76, 122, 4.6, 120, 235, 8), 3.2, INK, wob=0.2)
    ell(128, 118, 52, 55, SKIN)
    ink_ring_ellipse(d, ss, 128, 118, 52, 55, 6.3, rng, wob=0.35)

    # hair quiff
    hair = [(74, 106), (70, 88), (76, 68), (92, 52), (114, 42), (134, 44), (150, 52), (162, 60),
            (176, 64), (185, 82), (183, 104), (172, 88), (154, 78), (134, 78), (112, 82), (94, 90), (84, 100)]
    poly(catmull(hair, closed=True, n=10), INK)
    stroke([(94, 64), (110, 53), (132, 49)], 5.0, BROWN, smooth=True)
    stroke([(146, 54), (158, 62), (167, 71)], 4.6, BROWN, smooth=True)

    # eyebrows
    stroke([(95, 101), (111, 96), (117, 97)], 5.2, INK, smooth=True)
    stroke([(139, 97), (145, 96), (161, 101)], 5.2, INK, smooth=True)

    # eyes: cream ovals + ink pupils + pie-cut wedges
    for ex, px in ((108.0, 111.0), (148.0, 151.0)):
        ell(ex, 118, 12.5, 15.5, CREAM)
        ink_ring_ellipse(d, ss, ex, 118, 12.5, 15.5, 5.5, rng, wob=0.28)
        ell(px, 120.5, 5.8, 5.8, INK)
        wedge = [(px, 120.5)] + arc(px, 120.5, 8.6, -64, -12, 12)
        poly(wedge, CREAM)

    # nose
    ell(128, 132.5, 7.5, 6.0, SKIN_LIGHT)
    ink_ring_ellipse(d, ss, 128, 132.5, 7.5, 6.0, 4.5, rng, wob=0.22)

    # blush + freckles
    ell(88, 140, 8.6, 6.2, mix(SKIN, RED, 0.28))
    ell(168, 140, 8.6, 6.2, mix(SKIN, RED, 0.28))
    for bx, by in ((83, 135), (88, 139), (93, 135), (163, 135), (168, 139), (173, 135)):
        ell(bx, by, 1.7, 1.7, INK)

    # mouth: big grin, cream teeth, red tongue
    m_top = bez((97, 142), (107, 150), (149, 150), (159, 142), 14)
    m_right = bez((159, 142), (160, 160), (149, 174), (128, 174), 16)
    m_left = bez((128, 174), (107, 174), (96, 160), (97, 142), 16)
    mouth = m_top + m_right[1:] + m_left[1:-1]
    poly(mouth, CREAM)
    ell(128, 162.0, 16.5, 9.2, RED)
    ink_stroke(d, ss, mouth, 5.5, color=INK, closed=True, rng=rng, wob=0.25, cap=True)
    ink_stroke(d, ss, arc(128, 162.0, 16.5, 180, 360, 16, ry=9.2), 4.2, color=INK, rng=rng, wob=0.2)

    # star sticker on the jacket
    star = star_pts(86, 204, 8.6, 3.8, 5, -84)
    poly(star, YELLOW)
    stroke(star, 3.4, INK, closed=True)

    # glove: cuff, fingers, palm
    stroke([(186, 174), (214, 167)], 15.0, INK)
    stroke([(186, 174), (214, 167)], 8.5, CREAM)
    fingers = [
        [(191, 143), (188, 133), (185, 124)],
        [(198, 139), (197, 127), (195, 115)],
        [(205, 139), (207, 127), (208, 116)],
        [(212, 146), (218, 140), (221, 133)],
    ]
    for fg in fingers:
        fp = catmull(fg, n=10)
        stroke(fp, 15.0, INK, wob=0.0)
        stroke(fp, 8.5, CREAM, wob=0.0)
    ell(200, 150, 16.5, 15.0, CREAM)
    ink_ring_ellipse(d, ss, 200, 150, 16.5, 15.0, 6.0, rng, wob=0.3)
    stroke(arc(200, 151.5, 8.2, 20, 110, 10), 3.2, INK, wob=0.2)

    # clip character to inner circle, composite
    cmask = Image.new("L", (W, W), 0)
    ImageDraw.Draw(cmask).ellipse([(c - 104.2) * ss, (c - 104.2) * ss, (c + 104.2) * ss, (c + 104.2) * ss], fill=255)
    ch_a = np.asarray(ch.getchannel("A")).astype(np.uint16)
    cm = np.asarray(cmask).astype(np.uint16)
    ch.putalpha(Image.fromarray(((ch_a * cm) // 255).astype(np.uint8), "L"))
    img.alpha_composite(ch)
    d = ImageDraw.Draw(img)

    # cream inner ring
    pts = circle(c, c, 104.8, 96)
    ink_stroke(d, ss, pts, 4.0, color=CREAM, closed=True, rng=rng, wob=0.35, cap=True)

    out = img.resize((size, size), Image.LANCZOS)
    return add_grain(out, 2.2, SEED + 14)


# ---------------------------------------------------------------------------
# backgrounds (750x1624, opaque, low contrast, calm centre, drawn at 2x)
# ---------------------------------------------------------------------------
BG_W, BG_H = 750, 1624


class BgCanvas:
    S = 2

    def __init__(self, base):
        self.img = Image.new("RGB", (BG_W * self.S, BG_H * self.S), base)
        self.d = ImageDraw.Draw(self.img)

    def rect(self, x0, y0, x1, y1, fill):
        s = self.S
        self.d.rectangle([x0 * s, y0 * s, x1 * s, y1 * s], fill=fill)

    def rrect(self, x0, y0, x1, y1, r, fill=None, outline=None, width=0):
        s = self.S
        self.d.rounded_rectangle([x0 * s, y0 * s, x1 * s, y1 * s], radius=r * s, fill=fill, outline=outline,
                                 width=int(round(width * s)) if width else 0)

    def circle(self, cx, cy, r, fill=None, outline=None, width=0, ry=None):
        s = self.S
        ry = r if ry is None else ry
        self.d.ellipse([(cx - r) * s, (cy - ry) * s, (cx + r) * s, (cy + ry) * s], fill=fill, outline=outline,
                       width=int(round(width * s)) if width else 0)

    def poly(self, pts, fill):
        s = self.S
        self.d.polygon([(x * s, y * s) for x, y in pts], fill=fill)

    def line(self, pts, fill, width):
        s = self.S
        self.d.line([(x * s, y * s) for x, y in pts], fill=fill, width=max(1, int(round(width * s))), joint="curve")

    def arc(self, cx, cy, r, a0, a1, fill, width, ry=None):
        s = self.S
        ry = r if ry is None else ry
        self.d.arc([(cx - r) * s, (cy - ry) * s, (cx + r) * s, (cy + ry) * s], a0, a1, fill=fill,
                   width=max(1, int(round(width * s))))


def bg_rot_rrect(b, cx, cy, w, h, angle, r, fill, outline=None, width=0):
    local = rrect(-w / 2, -h / 2, w / 2, h / 2, r, n=8)
    pts = rot_pts(local, cx, cy, angle)
    b.poly(pts, fill)
    if outline is not None:
        b.line(pts + [pts[0]], outline, width)


def bg_halftone(b, x0, y0, x1, y1, spacing, rfun, color, cond=None):
    row = 0
    y = y0
    while y <= y1:
        x = x0 + (spacing * 0.5 if row % 2 else 0)
        while x <= x1:
            if cond is None or cond(x, y):
                rr = rfun(x, y)
                if rr and rr > 0.3:
                    b.circle(x, y, rr, fill=color)
            x += spacing
        y += spacing * 0.866
        row += 1


def bg_gem(b, cx, cy, w, h, c_main, c_light, c_line):
    top_y = cy - 0.5 * h
    girdle = cy - 0.05 * h
    tip = (cx, cy + 0.5 * h)
    tl = (cx - 0.27 * w, top_y)
    tr = (cx + 0.27 * w, top_y)
    gl = (cx - 0.5 * w, girdle)
    gr = (cx + 0.5 * w, girdle)
    b.poly([tl, tr, gr, gl], c_main)
    b.poly([gl, gr, tip], c_main)
    b.poly([tl, (cx - 0.12 * w, girdle), gl], c_light)
    b.poly([(cx - 0.12 * w, girdle), tip, gl], c_light)
    b.poly([tr, (cx + 0.12 * w, girdle), gr], c_light)
    b.line([tl, tr, gr, tip, gl, tl], c_line, 4)
    b.line([(cx - 0.27 * w, top_y), (cx - 0.12 * w, girdle)], c_line, 3)
    b.line([(cx + 0.27 * w, top_y), (cx + 0.12 * w, girdle)], c_line, 3)
    b.line([gl, gr], c_line, 3)


def finish_bg(b: BgCanvas, seed: int, sigma: float = 2.6) -> Image.Image:
    img = b.img.resize((BG_W, BG_H), Image.LANCZOS).convert("RGB")
    arr = np.asarray(img).astype(np.float32)
    rng = np.random.default_rng(seed)
    fine = rng.normal(0.0, sigma, (BG_H, BG_W, 1)).astype(np.float32)
    small = rng.normal(0.0, 1.0, (BG_H // 26 + 2, BG_W // 26 + 2)).astype(np.float32)
    sm = np.clip((small - small.min()) / (small.max() - small.min() + 1e-6) * 255, 0, 255).astype(np.uint8)
    low = np.asarray(Image.fromarray(sm, "L").resize((BG_W, BG_H), Image.BICUBIC)).astype(np.float32)
    low = (low - 128.0) / 60.0 * (sigma * 0.9)
    arr = np.clip(arr + fine + low[..., None], 0, 255).astype(np.uint8)
    return Image.fromarray(arr, "RGB")


def bg_home() -> Image.Image:
    base = (251, 244, 228)
    y1, y2 = (255, 227, 150), (255, 239, 188)
    o1, o2, o3 = (250, 190, 146), (252, 208, 172), (247, 172, 120)
    cream, muted = (255, 250, 238), (206, 136, 90)
    b = BgCanvas(base)
    # top-right editorial sun
    b.circle(690, 10, 252, fill=y1)
    b.circle(690, 10, 160, fill=y2)
    b.circle(690, 10, 80, fill=cream)
    bg_halftone(b, 420, 20, 750, 268, 18, lambda x, y: 4.8, o2,
                cond=lambda x, y: 204 < math.hypot(x - 690, y - 10) < 246)
    # top-left dot patch + confetti
    bg_halftone(b, 30, 30, 210, 175, 21, lambda x, y: 4.6, o2, cond=lambda x, y: (x + y * 0.65) < 200)
    b.poly(star_pts(190, 70, 19, 8, 5, 12), y1)
    b.circle(232, 108, 7, fill=o2)
    bg_rot_rrect(b, 104, 206, 20, 44, -28, 5, o1)
    # side dashed strips
    for y in range(320, 1460, 28):
        b.rect(0, y, 32, y + 14, y1)
    for y in range(280, 1500, 28):
        b.rect(718, y, 750, y + 14, o2)
    # right ticket stub
    b.rrect(690, 820, 790, 1000, 14, fill=y2)
    for cy in range(842, 1000, 22):
        b.circle(690, cy, 5, fill=base)
    for yy in range(852, 970, 30):
        b.rect(708, yy, 764, yy + 12, cream)
    # left ticket stub
    b.rrect(-40, 1180, 48, 1320, 14, fill=o2)
    for cy in range(1202, 1320, 22):
        b.circle(48, cy, 4.5, fill=base)
    # left star
    b.poly(star_pts(6, 1240, 44, 19, 5, -80), y2)
    # bottom-left quarter sun
    b.circle(96, 1735, 322, fill=y1)
    b.circle(96, 1735, 226, fill=y2)
    b.circle(96, 1735, 130, fill=cream)
    bg_halftone(b, 0, 1370, 430, 1624, 18, lambda x, y: 5.2, o2,
                cond=lambda x, y: 230 < math.hypot(x - 96, y - 1735) < 290)
    # bottom-right stacked tickets
    bg_rot_rrect(b, 640, 1522, 218, 88, -8, 14, y2)
    bg_rot_rrect(b, 632, 1560, 218, 88, 5, 14, o2, outline=muted, width=3)
    for i, wd in enumerate([4, 2, 6, 2, 5, 2, 3, 6, 2, 4, 3]):
        x = 560 + i * 13
        b.poly(rot_pts([(x, 1548), (x + wd, 1548), (x + wd, 1582), (x, 1582)], 632, 1560, 5), muted)
    return finish_bg(b, SEED + 101)


def bg_lobby() -> Image.Image:
    base = (250, 241, 226)
    y1, y2 = (255, 228, 154), (255, 240, 192)
    o1, o2 = (250, 192, 148), (252, 206, 168)
    cream, muted = (255, 250, 238), (203, 130, 84)
    b = BgCanvas(base)
    # top striped awning with scallops
    for i in range(13):
        x0 = i * 60
        col = y1 if i % 2 == 0 else o1
        b.rect(x0, 0, x0 + 60, 66, col)
        b.circle(x0 + 30, 66, 30, fill=col)
    for i in range(13):
        if i % 2 == 1:
            b.circle(i * 60 + 30, 36, 6, fill=cream)
    # hanging room sign (top-right)
    b.line([(600, 100), (596, 132)], muted, 4)
    b.line([(690, 100), (694, 132)], muted, 4)
    bg_rot_rrect(b, 645, 166, 152, 68, 2, 12, y2, outline=muted, width=4)
    for dx in (-42, 0, 42):
        b.circle(645 + dx, 166, 10, fill=o2)
    # confetti top-left
    bg_rot_rrect(b, 92, 150, 18, 42, 26, 5, o2)
    b.circle(150, 130, 8, fill=y1)
    b.poly(star_pts(204, 158, 17, 7, 5, -76), y2)
    # side strips
    for y in range(190, 1420, 28):
        b.rect(0, y, 36, y + 14, y1)
    for y in range(170, 1300, 28):
        b.rect(714, y, 750, y + 14, o2)
    # left ticket stub
    bg_rot_rrect(b, 6, 590, 92, 150, 0, 10, o2)
    for cy in range(530, 670, 24):
        b.circle(50, cy, 4, fill=base)
    # right buttons column
    for cy in range(380, 1250, 84):
        b.circle(732, cy, 7, fill=cream)
    # left chevrons
    for y in (900, 1010):
        b.line([(4, y - 18), (22, y), (4, y + 18)], y1, 9)
        b.line([(18, y - 18), (36, y), (18, y + 18)], o2, 9)
    # bottom hills (player seats / tokens)
    b.circle(110, 1715, 300, fill=y1)
    b.circle(390, 1780, 330, fill=o2)
    b.circle(660, 1705, 300, fill=o1)
    bg_halftone(b, 180, 1430, 610, 1624, 18, lambda x, y: 4.8, base,
                cond=lambda x, y: 292 < math.hypot(x - 390, y - 1780) < 330)
    b.poly(star_pts(72, 1438, 30, 12, 5, -84), y2)
    # barcode over right hill
    for i, wd in enumerate([3, 2, 5, 2, 4, 2, 6, 2, 3, 5, 2, 4]):
        x = 536 + i * 13
        b.rect(x, 1578, x + wd, 1612, cream)
    # perforation line near bottom-left
    for x in range(64, 470, 28):
        b.circle(x, 1600, 4.2, fill=cream)
    return finish_bg(b, SEED + 102)


def bg_result() -> Image.Image:
    base = (251, 243, 228)
    y1, y2 = (255, 226, 148), (255, 240, 194)
    o1, o2, o3 = (250, 190, 148), (252, 210, 176), (247, 168, 116)
    coral, cream, muted = (243, 160, 130), (255, 250, 240), (203, 130, 84)
    b = BgCanvas(base)
    # top-left sunburst fan
    for k in range(0, 9, 2):
        pts = [(0, 0)] + arc(0, 0, 300, k * 10, (k + 1) * 10, 3)
        b.poly(pts, y1)
    b.arc(0, 0, 300, 0, 90, o2, 8)
    # top-right sunburst fan
    for k in range(0, 9, 2):
        pts = [(750, 0)] + arc(750, 0, 300, 90 + k * 10, 90 + (k + 1) * 10, 3)
        b.poly(pts, o1)
    b.arc(750, 0, 300, 90, 180, y1, 8)
    # side stripes
    for k, y in enumerate(range(320, 1460, 30)):
        if k % 2 == 0:
            b.rect(0, y, 30, y + 15, y1)
            b.rect(720, y, 750, y + 15, o2)
    # confetti along margins
    cr = random.Random(SEED + 4242)
    for i in range(26):
        side = i % 2
        x = cr.uniform(10, 42) if side == 0 else cr.uniform(708, 740)
        y = 290 + i * 41 + cr.uniform(-12, 12)
        col = cr.choice([y1, o1, coral, y2, o3])
        kind = i % 3
        if kind == 0:
            b.circle(x, y, cr.uniform(6.5, 10.5), fill=col)
        elif kind == 1:
            s = cr.uniform(14, 20)
            b.poly([(x, y - s * 0.6), (x + s * 0.62, y + s * 0.5), (x - s * 0.62, y + s * 0.5)], col)
        else:
            b.poly(rot_pts([(-5, -13), (5, -13), (5, 13), (-5, 13)], x, y, cr.uniform(-30, 30)), col)
    # bottom podium + medal
    for (x0, y0, x1, col) in ((150, 1524, 300, o2), (300, 1470, 440, y1), (440, 1512, 580, o1)):
        pts = rrect(x0, y0, x1, 1670, 16)
        b.poly(pts, col)
        b.line(pts + [pts[0]], muted, 3)
    b.circle(370, 1418, 88, fill=y2, outline=muted, width=5)
    b.circle(370, 1418, 62, fill=o2)
    b.poly(star_pts(370, 1418, 40, 17, 5, -90), cream)
    b.line(star_pts(370, 1418, 40, 17, 5, -90) + [star_pts(370, 1418, 40, 17, 5, -90)[0]], muted, 3)
    bg_halftone(b, 24, 1350, 270, 1500, 18, lambda x, y: 4.2, o2,
                cond=lambda x, y: x < 250 - (y - 1350) * 1.05)
    # corner dots
    bg_halftone(b, 20, 1540, 140, 1615, 17, lambda x, y: 4.4, o2, cond=lambda x, y: x < 120)
    return finish_bg(b, SEED + 103)


def bg_rules() -> Image.Image:
    base = (252, 246, 232)
    line, margin = (241, 221, 191), (240, 210, 175)
    ytint, otint = (255, 235, 180), (249, 208, 170)
    tape, tape2 = (252, 225, 176), (255, 241, 204)
    muted, corner, cream = (205, 140, 95), (250, 196, 152), (255, 251, 240)
    b = BgCanvas(base)
    # ruled lines + margin line (very low contrast)
    for y in range(190, 1480, 58):
        b.line([(86, y), (714, y)], line, 3)
    b.line([(86, 180), (86, 1480)], margin, 4)
    # side bands
    b.rect(0, 0, 22, 1624, ytint)
    b.rect(728, 0, 750, 1624, otint)
    for y in range(30, 1600, 36):
        b.circle(721, y, 4.5, fill=base)
    # binder holes
    for y in range(260, 1450, 126):
        b.circle(38, y, 8.5, fill=corner)
    # top-right ticket swatch
    b.rrect(540, 42, 716, 124, 14, fill=otint)
    for cy in range(62, 116, 18):
        b.circle(556, cy, 5, fill=base)
    for yy in (64, 80, 96):
        b.rect(574, yy, 694, yy + 7, cream)
    b.poly(star_pts(700, 108, 12, 5, 5, -90), cream)
    # top-left washi tape
    bg_rot_rrect(b, 78, 70, 142, 38, -8, 4, tape)
    for i in range(4):
        stripe = rot_pts([(28 + i * 26, 56), (36 + i * 26, 56), (36 + i * 26, 84), (28 + i * 26, 84)], 78, 70, -8)
        b.poly(stripe, tape2)
    # bottom-left quarter disc + halftone
    b.circle(0, 1624, 282, fill=corner)
    b.circle(0, 1624, 202, fill=otint)
    bg_halftone(b, 20, 1410, 290, 1612, 16, lambda x, y: 4.8, base,
                cond=lambda x, y: 58 < math.hypot(x, y - 1624) < 182)
    # bottom-right paper fold
    b.poly([(750, 1488), (750, 1624), (606, 1624)], ytint)
    b.line([(750, 1488), (606, 1624)], muted, 4)
    # right stamp
    b.rrect(682, 620, 750, 736, 10, fill=ytint)
    b.circle(716, 678, 22, fill=otint)
    b.poly(star_pts(716, 678, 14, 6, 5, -90), cream)
    # top-left confetti
    b.poly(star_pts(34, 148, 15, 6.5, 5, -84), otint)
    return finish_bg(b, SEED + 104)


def bg_ma() -> Image.Image:
    base = (238, 241, 222)
    s1 = (228, 235, 206)
    gy, gy2 = (246, 233, 178), (249, 240, 203)
    terra, terra2 = (239, 205, 176), (244, 220, 198)
    green, green2, green3 = (201, 216, 182), (216, 227, 199), (225, 233, 211)
    cream, muted = (250, 247, 236), (160, 178, 142)
    b = BgCanvas(base)
    # mowed field stripes (very low contrast)
    for i, x in enumerate(range(0, 750, 94)):
        if i % 2 == 1:
            b.rect(x, 0, x + 94, 1624, s1)
    # top-left running-track lanes
    for r, w, c in ((238, 34, terra), (204, 12, cream), (192, 34, gy), (158, 12, cream),
                    (146, 34, terra), (112, 12, cream), (100, 34, gy), (66, 12, cream)):
        b.arc(0, 0, r, 0, 90, c, w)
    # top-right finish flag
    b.rect(700, 38, 707, 156, green)
    b.rect(640, 52, 700, 106, cream)
    for rrow in range(2):
        for ccol in range(3):
            if (rrow + ccol) % 2 == 0:
                b.rect(640 + ccol * 20, 52 + rrow * 27, 640 + (ccol + 1) * 20, 52 + (rrow + 1) * 27, green2)
    b.line([(640, 52), (700, 52), (700, 106), (640, 106), (640, 52)], muted, 3)
    # side lane strips
    for k, y in enumerate(range(300, 1440, 76)):
        if k % 2 == 0:
            b.rect(0, y, 26, y + 38, gy)
            b.rect(724, y, 750, y + 38, green3 if k % 4 == 0 else gy2)
    # left chevrons (wild arrow echo)
    for y in (760, 900):
        b.line([(4, y - 22), (26, y), (4, y + 22)], gy, 10)
        b.line([(22, y - 22), (44, y), (22, y + 22)], terra2, 10)
    # right markers
    b.circle(737, 600, 9, fill=gy)
    b.poly(star_pts(737, 760, 12, 5, 5, -90), terra)
    b.circle(737, 1010, 8, fill=green2)
    # bottom-right track arcs
    for r, w, c in ((300, 18, terra), (268, 31, cream), (248, 18, gy), (216, 31, terra2), (196, 18, cream), (164, 31, gy2)):
        b.arc(750, 1624, r, 180, 270, c, w)
    # bottom-left podium + cone
    for (x0, y0, x1, col) in ((40, 1540, 130, gy2), (130, 1496, 220, gy), (220, 1554, 310, terra2)):
        pts = rrect(x0, y0, x1, 1670, 12)
        b.poly(pts, col)
        b.line(pts + [pts[0]], muted, 3)
    b.poly([(95, 1436), (72, 1500), (118, 1500)], terra)
    b.rect(64, 1500, 126, 1514, terra)
    b.line([(72, 1500), (118, 1500)], muted, 3)
    # bottom-centre chevrons + star
    for x in (340, 380, 420):
        b.line([(x, 1520), (x + 26, 1550), (x, 1580)], gy, 12)
        b.line([(x + 10, 1520), (x + 36, 1550), (x + 10, 1580)], terra2, 8)
    b.poly(star_pts(418, 1482, 24, 10, 5, -90), gy2)
    b.line(star_pts(418, 1482, 24, 10, 5, -90) + [star_pts(418, 1482, 24, 10, 5, -90)[0]], muted, 3)
    # halftone dots bottom-left above podium
    bg_halftone(b, 28, 1380, 280, 1480, 18, lambda x, y: 4.2, green2,
                cond=lambda x, y: x < 270 - (y - 1380) * 1.1)
    return finish_bg(b, SEED + 105)


def bg_sd() -> Image.Image:
    base = (246, 236, 226)
    b1, b2 = (238, 220, 214), (242, 228, 221)
    bur1, bur2, burd = (228, 196, 190), (216, 172, 166), (196, 142, 136)
    gy, gy2, cream = (247, 232, 176), (250, 239, 200), (252, 247, 236)
    b = BgCanvas(base)
    # faint diamond lattice
    for x in range(-BG_H, BG_W + BG_H, 148):
        b.line([(x, 0), (x + BG_H, BG_H)], b1, 3)
        b.line([(x, 0), (x - BG_H, BG_H)], b1, 3)
    # top valance: striped curtain + scallops + tassels
    b.rect(0, 0, 750, 74, bur1)
    for x in range(0, 750, 50):
        b.rect(x, 0, x + 25, 74, b2)
    for x in range(0, 750, 60):
        b.circle(x + 30, 78, 30, fill=bur1)
    for k in range(13):
        x = 30 + 60 * k
        b.line([(x, 98), (x, 112)], burd, 3)
        b.circle(x, 120, 6.5, fill=gy)
    # side harlequin strips
    for y in range(130, 1470, 60):
        col = bur1 if ((y - 130) // 60) % 2 == 0 else b1
        b.poly([(0, y + 30), (17, y), (34, y + 30), (17, y + 60)], col)
        b.poly([(716, y + 30), (733, y), (750, y + 30), (733, y + 60)], col)
    # dashed gold inner lines
    for y in range(180, 1420, 44):
        b.rect(42, y, 47, y + 22, gy)
        b.rect(703, y, 708, y + 22, gy)
    # gems at edges
    bg_gem(b, 88, 196, 72, 58, gy2, cream, bur2)
    bg_gem(b, 672, 190, 36, 30, gy2, cream, bur2)
    bg_gem(b, 88, 1378, 94, 78, gy2, cream, bur2)
    # pearl string
    def pearl_y(x):
        t = (x - 160) / 440.0
        return 1456 + 46 * math.sin(math.pi * min(1, max(0, t))) + 10 * t
    for x in range(160, 601, 34):
        b.circle(x, pearl_y(x), 11, fill=cream, outline=bur2, width=3)
    # tablecloth bottom
    b.rect(0, 1560, 750, 1624, bur1)
    for x in range(0, 750, 64):
        b.circle(x + 32, 1560, 32, fill=bur1)
    for x in range(20, 750, 48):
        b.line([(x, 1564), (x, 1624)], b2, 5)
    for x in range(32, 750, 64):
        b.circle(x, 1528, 4.5, fill=gy)
    # fan of cards (bottom-left)
    for ang, cx, cy, col in ((-21, 106, 1508, gy2), (-4, 128, 1500, cream), (14, 152, 1510, bur1)):
        bg_rot_rrect(b, cx, cy, 84, 112, ang, 10, col, outline=burd, width=3)
        dia = rot_pts([(0, -26), (17, 0), (0, 26), (-17, 0)], cx, cy, ang)
        b.poly(dia, gy if col == cream else cream)
        b.line(dia + [dia[0]], burd, 2.5)
    # crown motif (bottom-right)
    crown = [(575, 1522), (562, 1432), (588, 1460), (620, 1420), (652, 1460), (678, 1432), (665, 1522)]
    b.poly(crown, gy2)
    b.line(crown + [crown[0]], burd, 4)
    b.rrect(574, 1512, 666, 1538, 6, fill=gy, outline=burd, width=4)
    b.circle(620, 1420, 7, fill=bur1, outline=burd, width=3)
    return finish_bg(b, SEED + 106)


BG_BUILDERS = {
    "home": bg_home, "lobby": bg_lobby, "rules": bg_rules,
    "ma_board": bg_ma, "sd_board": bg_sd, "result": bg_result,
}


# ---------------------------------------------------------------------------
# contact sheet helpers
# ---------------------------------------------------------------------------
def load_font(size: int, bold: bool = True, kind: str = "en"):
    cands = []
    if kind == "en":
        cands = [Path("C:/Windows/Fonts/arialbd.ttf") if bold else Path("C:/Windows/Fonts/arial.ttf"),
                 Path("C:/Windows/Fonts/segoeuib.ttf") if bold else Path("C:/Windows/Fonts/segoeui.ttf"),
                 Path("C:/Windows/Fonts/arial.ttf")]
    elif kind == "cooper":
        cands = [FONT_DIR / "COOPBL.TTF", Path("C:/Windows/Fonts/georgiab.ttf"), Path("C:/Windows/Fonts/arialbd.ttf")]
    elif kind == "title_cn":
        cands = [FONT_DIR / "STHUPO.TTF", Path("C:/Windows/Fonts/msyhbd.ttc"), Path("C:/Windows/Fonts/msyh.ttc")]
    elif kind == "body_cn":
        cands = [Path("C:/Windows/Fonts/msyh.ttc"), Path("C:/Windows/Fonts/msyhbd.ttc"), FONT_DIR / "NotoSansSC-VF.ttf"]
    for p in cands:
        try:
            if p.exists():
                return ImageFont.truetype(str(p), size)
        except Exception:
            continue
    return ImageFont.load_default()


def open_icon(name: str) -> Image.Image:
    return Image.open(ICON_DIR / f"{name}.png").convert("RGBA")


def open_ui(name: str) -> Image.Image:
    return Image.open(UI_DIR / f"{name}.png").convert("RGBA")


def make_contact_icons() -> Image.Image:
    W, H = 1504, 1000
    sheet = Image.new("RGB", (W, H), (247, 242, 230))
    d = ImageDraw.Draw(sheet)
    ink = (20, 20, 20)
    f_title = load_font(28, kind="cooper")
    f_head = load_font(20, kind="cooper")
    f_name = load_font(14, True)
    f_small = load_font(12, False)
    d.text((36, 22), "UI ICONS  /  30 ink icons + 4 chips + 3 status", font=f_title, fill=ink)
    d.text((36, 60), "ink #141414 on transparent; sizes 64 · 32 · 24 · 20", font=f_small, fill=(110, 96, 82))
    cw, ch = 142, 160
    top = 100
    for idx, name in enumerate(ICON_NAMES):
        col, row = idx % 10, idx // 10
        x0, y0 = 36 + col * cw, top + row * ch
        icon = open_icon(name)
        big = icon.resize((64, 64), Image.LANCZOS)
        sheet.paste(big, (x0 + (cw - 64) // 2, y0 + 6), big)
        x = x0 + 12
        for sz in (32, 24, 20):
            sm = icon.resize((sz, sz), Image.LANCZOS)
            sheet.paste(sm, (x, y0 + 82 + (32 - sz) // 2), sm)
            x += sz + 8
        d.text((x0 + cw // 2, y0 + 130), name, font=f_name, fill=ink, anchor="ma")
    sec_y = top + 3 * ch + 16
    d.line([(36, sec_y - 10), (W - 36, sec_y - 10)], fill=(190, 172, 152), width=2)
    d.text((36, sec_y + 6), "MA CHIPS (4) + SHARED STATUS (3)  /  sizes 76 / 48 / 34", font=f_head, fill=ink)
    items = CHIP_NAMES + STATUS_NAMES
    for i, name in enumerate(items):
        x0 = 36 + i * 196
        y0 = sec_y + 50
        icon = open_icon(name)
        big = icon.resize((76, 76), Image.LANCZOS)
        sheet.paste(big, (x0 + 4, y0), big)
        for sz, xx in ((48, x0 + 96), (34, x0 + 152)):
            sm = icon.resize((sz, sz), Image.LANCZOS)
            sheet.paste(sm, (xx, y0 + (76 - sz) // 2), sm)
        d.text((x0 + 4, y0 + 88), name, font=f_name, fill=ink)
    # orange strip: icons at 24px on orange
    oy = sec_y + 178
    d.rounded_rectangle([36, oy, W - 36, oy + 70], radius=12, fill=(255, 90, 26))
    d.text((48, oy + 8), "30 icons at 24px on orange", font=f_small, fill=(60, 24, 8))
    x = 56
    for name in ICON_NAMES:
        icon = open_icon(name).resize((24, 24), Image.LANCZOS)
        sheet.paste(icon, (x, oy + 36), icon)
        x += 46
    d.text((W - 242, oy + 8), "chips at 18px (scoreboard size)", font=f_small, fill=(60, 24, 8), anchor="ra")
    # tiny coins on cream pill inside the orange strip
    d.rounded_rectangle([W - 226, oy + 34, W - 52, oy + 62], radius=6, fill=(251, 247, 236))
    x = W - 214
    for name in CHIP_NAMES:
        icon = open_icon(name).resize((18, 18), Image.LANCZOS)
        sheet.paste(icon, (x, oy + 39), icon)
        x += 30
    d.text((36, H - 34), "contact-ui-icons.png  ·  generated by docs/05-design/art/generate_ui.py", font=f_small, fill=(120, 106, 92))
    return sheet


def _avatar_with_badge(avatar: Image.Image, avatar_size: int, badge: Image.Image | None, badge_size: int, role: str) -> Image.Image:
    av = avatar.resize((avatar_size, avatar_size), Image.LANCZOS)
    # simulate ClipOval
    mask = Image.new("L", (avatar_size, avatar_size), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, avatar_size - 1, avatar_size - 1], fill=255)
    a = np.asarray(av).astype(np.uint16)
    m = np.asarray(mask).astype(np.uint16)
    a[..., 3] = (a[..., 3] * m) // 255
    av = Image.fromarray(a.astype(np.uint8), "RGBA")
    pad = badge_size + 14
    out = Image.new("RGBA", (avatar_size + pad, avatar_size + pad), (0, 0, 0, 0))
    ox, oy = 6, 14
    out.alpha_composite(av, (ox, oy))
    if badge is not None:
        b = badge.resize((badge_size, badge_size), Image.LANCZOS)
        if role == "role_host":
            bx = ox + avatar_size - badge_size + 8
            by = oy - 8
        else:
            bx = ox + avatar_size - badge_size + 8
            by = oy + avatar_size - badge_size + 8
        out.alpha_composite(b, (max(0, bx), max(0, by)))
    return out


def make_contact_badges() -> Image.Image:
    W, H = 1340, 930
    sheet = Image.new("RGB", (W, H), (247, 242, 230))
    d = ImageDraw.Draw(sheet)
    ink = (20, 20, 20)
    f_title = load_font(28, kind="cooper")
    f_head = load_font(18, kind="cooper")
    f_name = load_font(14, True)
    f_small = load_font(12, False)
    d.text((36, 22), "UI BADGES  /  avatar_player + role_host / ready / guest / offline", font=f_title, fill=ink)
    d.text((36, 60), "transparent PNG · avatar 256×256 · role badges 96×96 (shown on player badge at 32 / 20 / 16 px)", font=f_small, fill=(110, 96, 82))
    avatar = open_ui("avatar_player")
    roles = {n: open_ui(n) for n in ROLE_NAMES}
    # left: avatar sizes
    d.text((36, 98), "avatar_player.png", font=f_head, fill=ink)
    sheet.paste(avatar, (36, 132), avatar)
    d.text((36, 396), "256 (native)", font=f_name, fill=ink)
    x = 316
    for sz, cap in ((128, "128"), (96, "96"), (64, "64"), (46, "46"), (34, "34"), (28, "28")):
        im = avatar.resize((sz, sz), Image.LANCZOS)
        sheet.paste(im, (x, 140 + (128 - sz) // 2), im)
        d.text((x + sz // 2, 276), cap, font=f_small, fill=(90, 78, 64), anchor="ma")
        x += sz + 18
    # right: native role badges + small sizes
    rx = 760
    d.text((rx, 98), "role badges — native 96 / 20 / 16", font=f_head, fill=ink)
    for i, n in enumerate(ROLE_NAMES):
        bx = rx + i * 142
        bn = roles[n]
        sheet.paste(bn.resize((96, 96), Image.LANCZOS), (bx, 132), bn.resize((96, 96), Image.LANCZOS))
        sheet.paste(bn.resize((20, 20), Image.LANCZOS), (bx + 104, 150), bn.resize((20, 20), Image.LANCZOS))
        sheet.paste(bn.resize((16, 16), Image.LANCZOS), (bx + 104, 180), bn.resize((16, 16), Image.LANCZOS))
        d.text((bx, 236), n, font=f_name, fill=ink)
    # row: avatar 96 + badge 32 mocks
    d.text((36, 430), "PlayerBadge mock — avatar 96 with role badge 32 (top-right host, bottom-right others)", font=f_head, fill=ink)
    for i, n in enumerate(ROLE_NAMES):
        bx = 44 + i * 300
        comp = _avatar_with_badge(avatar, 96, roles[n], 32, n)
        sheet.paste(comp, (bx, 470), comp)
        d.text((bx + 4, 614), n.replace("role_", ""), font=f_name, fill=ink)
    # compact mocks: avatar 46 / badge 20, avatar 34 / badge 16
    d.text((36, 668), "Compact mocks: avatar 46 + badge 20, avatar 34 + badge 16", font=f_head, fill=ink)
    for i, n in enumerate(ROLE_NAMES):
        bx = 44 + i * 300
        c1 = _avatar_with_badge(avatar, 46, roles[n], 20, n)
        c2 = _avatar_with_badge(avatar, 34, roles[n], 16, n)
        sheet.paste(c1, (bx, 706), c1)
        sheet.paste(c2, (bx + 96, 712), c2)
        d.text((bx + 4, 790), n.replace("role_", ""), font=f_name, fill=ink)
    # on orange strip, 16px badges only
    d.rounded_rectangle([36, 822, W - 36, 876], radius=10, fill=(255, 90, 26))
    x = 52
    for n in ROLE_NAMES:
        for k in range(3):
            bm = roles[n].resize((16, 16), Image.LANCZOS)
            sheet.paste(bm, (x, 841), bm)
            x += 22
        x += 90
    d.text((1010, 840), "role badges at 16px on orange", font=f_small, fill=(60, 24, 8))
    d.text((36, H - 26), "contact-ui-badges.png  ·  generated by docs/05-design/art/generate_ui.py", font=f_small, fill=(120, 106, 92))
    return sheet


def make_mock(bg_img: Image.Image, tw: int, th: int) -> Image.Image:
    L = Image.new("RGB", (375, 812), (255, 90, 26))
    ld = ImageDraw.Draw(L)
    stripe = mix((255, 90, 26), (20, 20, 20), 0.055)
    for x in range(0, 375, 32):
        ld.rectangle([x + 28, 0, x + 31, 812], fill=stripe)
    arr = np.asarray(L).astype(np.float32)
    noise = np.random.default_rng(77).normal(0, 2.2, (812, 375, 1))
    L = Image.fromarray(np.clip(arr + noise, 0, 255).astype(np.uint8), "RGB")
    small_bg = bg_img.resize((375, 812), Image.LANCZOS)
    L = Image.blend(L, small_bg, 0.55)
    ld = ImageDraw.Draw(L)
    f_cn_small = load_font(11, kind="body_cn")
    f_title = load_font(42, kind="title_cn")
    f_body = load_font(13, kind="body_cn")
    f_en = load_font(22, kind="cooper")
    # topbar capsule
    ld.rounded_rectangle([24, 48, 142, 78], radius=8, fill=(20, 20, 20))
    ld.ellipse([34, 60, 41, 67], fill=(255, 45, 45))
    ld.text((48, 55), "本地联机", font=f_cn_small, fill=(251, 247, 236))
    # hero panel with hard shadow
    ld.rounded_rectangle([24 + 5, 96 + 6, 351 + 5, 400 + 6], radius=14, fill=(20, 20, 20))
    ld.rounded_rectangle([24, 96, 351, 400], radius=14, fill=(251, 247, 236), outline=(20, 20, 20), width=3)
    ld.text((44, 112), "局域网", font=f_title, fill=(20, 20, 20))
    ld.text((44, 160), "桌游", font=f_title, fill=(20, 20, 20))
    w1 = ld.textlength("桌游", font=f_title)
    ld.text((44 + w1, 160), "派对", font=f_title, fill=(204, 62, 10))
    ld.text((46, 228), "和朋友在同一张桌子上开一局。", font=f_body, fill=(43, 38, 32))
    ld.text((46, 250), "两分钟上手，随时重开。", font=f_body, fill=(43, 38, 32))
    ld.rounded_rectangle([44, 282, 152, 306], radius=6, fill=(255, 210, 30), outline=(20, 20, 20), width=2)
    ld.text((55, 286), "本地联机", font=f_cn_small, fill=(20, 20, 20))
    # ticket card
    ld.rounded_rectangle([24 + 4, 428 + 5, 351 + 4, 518 + 5], radius=14, fill=(20, 20, 20))
    ld.rounded_rectangle([24, 428, 351, 518], radius=14, fill=(247, 242, 230), outline=(20, 20, 20), width=3)
    ld.rounded_rectangle([24, 428, 94, 518], radius=14, fill=(255, 210, 30), outline=(20, 20, 20), width=3)
    ld.rectangle([78, 431, 92, 515], fill=(255, 210, 30))
    ld.line([(94, 428), (94, 518)], fill=(20, 20, 20), width=2)
    ld.text((38, 446), "MA", font=f_en, fill=(20, 20, 20))
    ld.text((110, 440), "胡闹运动会", font=load_font(22, kind="title_cn"), fill=(20, 20, 20))
    ld.text((110, 478), "冲刺、绊倒、抢第一。", font=f_body, fill=(62, 53, 44))
    # bottom ink dock
    ld.rectangle([0, 748, 375, 812], fill=(20, 20, 20))
    for i, t in enumerate(["首页", "规则", "设置"]):
        x = 24 + i * 114
        if i == 0:
            ld.rounded_rectangle([x, 758, x + 96, 804], radius=10, fill=(255, 210, 30))
        ld.text((x + 34, 768), t, font=load_font(16, kind="title_cn"), fill=(20, 20, 20) if i == 0 else (251, 247, 236))
    return L.resize((tw, th), Image.LANCZOS)


def make_contact_backgrounds(bgs: dict) -> Image.Image:
    tw = 300
    th = round(tw * BG_H / BG_W)
    gap = 14
    W = 24 * 2 + 6 * tw + 5 * gap
    H = 98 + th + 44 + th + 44 + 34
    sheet = Image.new("RGB", (W, H), (247, 242, 230))
    d = ImageDraw.Draw(sheet)
    ink = (20, 20, 20)
    f_title = load_font(28, kind="cooper")
    f_name = load_font(14, True)
    f_small = load_font(12, False)
    d.text((24, 20), "UI BACKGROUNDS  /  6 × 750×1624  —  raw (top) and on orange @ 0.55 + paper panel (bottom)", font=f_title, fill=ink)
    d.text((24, 58), "low-contrast editorial poster art, calm centre for text panels; backgrounds are blended over the orange page backdrop", font=f_small, fill=(110, 96, 82))
    y1 = 94
    y2 = y1 + th + 44
    for i, name in enumerate(BG_NAMES):
        x = 24 + i * (tw + gap)
        bg = bgs[name]
        thumb = bg.resize((tw, th), Image.LANCZOS)
        sheet.paste(thumb, (x, y1))
        d.rectangle([x - 1, y1 - 1, x + tw, y1 + th], outline=(90, 76, 62), width=1)
        d.text((x, y1 + th + 8), f"{name}.png — raw", font=f_name, fill=ink)
        mock = make_mock(bg, tw, th)
        sheet.paste(mock, (x, y2))
        d.rectangle([x - 1, y2 - 1, x + tw, y2 + th], outline=(90, 76, 62), width=1)
        d.text((x, y2 + th + 8), f"{name} — on orange @0.55 + UI", font=f_name, fill=ink)
    d.text((24, H - 26), "contact-ui-backgrounds.png  ·  generated by docs/05-design/art/generate_ui.py", font=f_small, fill=(120, 106, 92))
    return sheet


def make_contact_all(icons_sheet, badges_sheet, bg_sheet) -> Image.Image:
    target_w = 1500
    parts = []
    for im in (icons_sheet, badges_sheet, bg_sheet):
        if im.width != target_w:
            h = round(im.height * target_w / im.width)
            im = im.resize((target_w, h), Image.LANCZOS)
        parts.append(im)
    gap = 18
    H = sum(p.height for p in parts) + gap * (len(parts) + 1)
    out = Image.new("RGB", (target_w, H), (247, 242, 230))
    y = gap
    for p in parts:
        out.paste(p, (0, y))
        y += p.height + gap
    return out


# ---------------------------------------------------------------------------
# main
# ---------------------------------------------------------------------------
def main():
    for dpath in (ICON_DIR, UI_DIR, BG_DIR, DOCS):
        dpath.mkdir(parents=True, exist_ok=True)

    # 30 ink icons
    for name in ICON_NAMES:
        ss = 4
        img = Image.new("RGBA", (48 * ss, 48 * ss), (0, 0, 0, 0))
        d = ImageDraw.Draw(img)
        ICON_DRAWERS[name](d, ss, rng_for(name, "icon"))
        out = img.resize((48, 48), Image.LANCZOS)
        arr = np.asarray(out).copy()
        m = arr[..., 3] > 0
        arr[m, 0], arr[m, 1], arr[m, 2] = INK[0], INK[1], INK[2]
        Image.fromarray(arr, "RGBA").save(ICON_DIR / f"{name}.png", optimize=True)

    # chips + status
    for name in CHIP_NAMES:
        render_chip(name).save(ICON_DIR / f"{name}.png", optimize=True)
    for name in STATUS_NAMES:
        render_status(name).save(ICON_DIR / f"{name}.png", optimize=True)

    # role badges + avatar
    for name in ROLE_NAMES:
        render_role(name).save(UI_DIR / f"{name}.png", optimize=True)
    render_avatar().save(UI_DIR / "avatar_player.png", optimize=True)

    # backgrounds
    bgs = {}
    for name in BG_NAMES:
        bgs[name] = BG_BUILDERS[name]()
        bgs[name].save(BG_DIR / f"{name}.png", optimize=True)

    # contact sheets
    icons_sheet = make_contact_icons()
    badges_sheet = make_contact_badges()
    bg_sheet = make_contact_backgrounds(bgs)
    icons_sheet.save(DOCS / "contact-ui-icons.png", optimize=True)
    badges_sheet.save(DOCS / "contact-ui-badges.png", optimize=True)
    bg_sheet.save(DOCS / "contact-ui-backgrounds.png", optimize=True)
    make_contact_all(icons_sheet, badges_sheet, bg_sheet).save(DOCS / "contact-ui.png", optimize=True)

    print("icons (ink):", len(ICON_NAMES))
    print("chips:", len(CHIP_NAMES), "status:", len(STATUS_NAMES))
    print("role badges:", len(ROLE_NAMES), "+ avatar_player")
    print("backgrounds:", len(BG_NAMES))
    print("contact sheets:", "contact-ui-icons.png, contact-ui-badges.png, contact-ui-backgrounds.png, contact-ui.png")


if __name__ == "__main__":
    main()
