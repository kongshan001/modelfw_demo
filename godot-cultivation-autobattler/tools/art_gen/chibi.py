"""原创 chibi 角色绘制：沈砚秋 / 岑灼 / 桑小满.

3-head-tall paper-cut chibi, unified ink contour, amber under-light and
mint spirit rim. Idle 4 frames + attack/cast 4 frames, 512x512 per frame,
feet pivot at (256, 496). All shapes are original primitives.
"""
from __future__ import annotations

import math

from PIL import Image

from theme import (
    AMBER, AMBER_HI, AMBER_LO, ASH, BASALT, BASALT_2, BLACK, BONE, CHARCOAL,
    COPPER, EMBER, GOLD, GOLD_HI, HAIR_INK, INK, INK_2, INK_SOFT, INK_TEAL,
    INK_TEAL_HI, INK_TEAL_LO, JADE, MINT, MINT_HI, MINT_LO, MOSS, MOSS_HI,
    MOSS_LO, PAPER, PAPER_HI, PAPER_LO, SLATE, VERMILION, VERMILION_DEEP,
    VERMILION_HI, WHITE, Fig, finish_figure, glow_layer, mix, rgba, rotate_pts,
    save, shade_vertical,
)

CAN = 512
GROUND = 496
SKIN = (244, 211, 181, 255)
SKIN_SH = (214, 169, 141, 255)
BLUSH = (232, 148, 124, 255)
INK_FACE = (36, 29, 28, 255)


# ---------------------------------------------------------------------------
# shared anatomy helpers
# ---------------------------------------------------------------------------
def shadow(fig: Fig, cx=256, cy=GROUND, rx=118, ry=24, a=60):
    fig.ellipse(cx, cy, rx, ry, fill=(0, 0, 0, a))


def bez(p0, p1, p2, n=10):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t ** 2 * p2[0],
             (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t ** 2 * p2[1])
            for t in [i / (n - 1) for i in range(n)]]


def sleeve(fig: Fig, sx, sy, ex, ey, w0, w1, color, shade=None, cuff=None,
           cuff_w=12, inner=None):
    dx, dy = ex - sx, ey - sy
    L = max(1.0, math.hypot(dx, dy))
    nx, ny = -dy / L, dx / L
    pts = [(sx + nx * w0, sy + ny * w0), (ex + nx * w1, ey + ny * w1),
           (ex - nx * w1, ey - ny * w1), (sx - nx * w0, sy - ny * w0)]
    fig.poly(pts, fill=color)
    if shade is not None:
        got = [(sx - nx * w0 * 0.35, sy - ny * w0 * 0.35),
               (ex - nx * w1 * 0.5, ey - ny * w1 * 0.5),
               (ex - nx * w1, ey - ny * w1),
               (sx - nx * w0, sy - ny * w0)]
        fig.poly(got, fill=shade)
    if inner is not None:
        got2 = [(sx + nx * w0, sy + ny * w0),
                (ex + nx * w1, ey + ny * w1),
                (ex + nx * w1 * 0.55, ey + ny * w1 * 0.55),
                (sx + nx * w0 * 0.55, sy + ny * w0 * 0.55)]
        fig.poly(got2, fill=inner)
    if cuff is not None:
        cx, cy = ex - nx * 0, ey - ny * 0
        fig.poly([(ex + nx * (w1 + 2), ey + ny * (w1 + 2)),
                  (ex + nx * (w1 + 2) - dx / L * cuff_w,
                   ey + ny * (w1 + 2) - dy / L * cuff_w),
                  (ex - nx * (w1 + 2) - dx / L * cuff_w,
                   ey - ny * (w1 + 2) - dy / L * cuff_w),
                  (ex - nx * (w1 + 2), ey - ny * (w1 + 2))], fill=cuff)


def hand(fig: Fig, x, y, r=17, skin=SKIN, sleeve_cuff=None):
    fig.circle(x, y, r, fill=skin)
    fig.arc(x, y, r * 0.85, r * 0.85, 30, 150, fill=SKIN_SH, width=3)


def bent_arm(fig: Fig, sx, sy, hx, hy, bend=22.0, w0=33, w1=26, color=None,
             shade=None, cuff=None, cuff_w=11, elbow_up=1.0):
    """Two-segment sleeve with a visible elbow; bend>0 pushes elbow one way."""
    dx, dy = hx - sx, hy - sy
    L = max(1.0, math.hypot(dx, dy))
    nx, ny = -dy / L, dx / L
    ex = (sx + hx) / 2 + nx * bend * elbow_up
    ey = (sy + hy) / 2 + ny * bend * elbow_up
    sleeve(fig, sx, sy, ex, ey, w0, w1 * 1.08, color, shade=shade,
           cuff=None)
    sleeve(fig, ex, ey, hx, hy, w1 * 1.02, w1 * 0.82, color, shade=shade,
           cuff=cuff, cuff_w=cuff_w)
    return ex, ey


def eye(fig: Fig, cx, cy, w, h, iris, mood="calm", look=0.0):
    """Almond chibi eye; jewel iris, thick upper lash, two highlights."""
    if mood == "closed":
        fig.line([(cx - w * 0.92, cy + 1), (cx, cy + h * 0.3), (cx + w * 0.92, cy)],
                 fill=INK_FACE, width=4)
        fig.line([(cx - w * 0.62, cy - h * 0.5), (cx + w * 0.55, cy - h * 0.5)],
                 fill=INK_FACE, width=2)
        return
    # sclera almond (kept small; iris carries the expression)
    fig.poly([(cx - w, cy + h * 0.02), (cx - w * 0.5, cy - h * 0.66),
              (cx + w * 0.45, cy - h * 0.62), (cx + w, cy + h * 0.02),
              (cx + w * 0.5, cy + h * 0.5), (cx - w * 0.5, cy + h * 0.48)],
             fill=PAPER_HI)
    ix = cx + look * w * 0.3
    r = h * 0.66
    fig.circle(ix, cy + h * 0.02, r, fill=iris)
    fig.circle(ix, cy + h * 0.06, r * 0.72, fill=mix(iris, INK, 0.55))
    fig.circle(ix + r * 0.05, cy + h * 0.1, r * 0.32, fill=INK_FACE)
    fig.circle(ix - r * 0.3, cy - h * 0.16, r * 0.24, fill=PAPER_HI)
    fig.circle(ix + r * 0.34, cy + h * 0.3, r * 0.11, fill=WHITE)
    # upper lash: thick tapered stroke with an outer flick
    top = [(cx - w * 1.02, cy - h * 0.02), (cx - w * 0.52, cy - h * 0.72),
           (cx + w * 0.42, cy - h * 0.66), (cx + w * 1.04, cy - h * 0.02)]
    fig.line(top, fill=INK_FACE, width=max(4, int(h * 0.36)))
    fig.line([(cx + w * 0.9, cy - h * 0.18), (cx + w * 1.26, cy - h * 0.52)],
             fill=INK_FACE, width=4)
    # lower lid
    fig.line([(cx - w * 0.7, cy + h * 0.52), (cx + w * 0.45, cy + h * 0.48)],
             fill=mix(SKIN_SH, INK, 0.4), width=2)


def brows(fig: Fig, cx, cy, w, h, color, angle=0.0):
    pts = [(cx - w, cy + h * 0.8), (cx - w * 0.15, cy - h * 0.6),
           (cx + w, cy + h * 0.3)]
    pts = rotate_pts(pts, cx, cy, angle)
    fig.line(pts, fill=color, width=4)


def mouth(fig: Fig, cx, cy, kind="smile"):
    if kind == "smile":
        fig.line([(cx - 12, cy), (cx, cy + 7), (cx + 12, cy)], fill=INK_FACE, width=3)
    elif kind == "open":
        fig.ellipse(cx, cy + 3, 11, 8, fill=(120, 55, 50, 255))
        fig.ellipse(cx, cy + 6, 6, 4, fill=(198, 100, 90, 255))
    elif kind == "calm":
        fig.line([(cx - 10, cy), (cx + 10, cy - 1)], fill=INK_FACE, width=3)


def nose(fig: Fig, cx, cy):
    fig.line([(cx - 2, cy - 5), (cx + 3, cy + 2)], fill=SKIN_SH, width=3)


def cheek(fig: Fig, cx, cy, rx=13, ry=7, a=70):
    fig.ellipse(cx, cy, rx, ry, fill=rgba(BLUSH, a))


def hair_lock(fig: Fig, p0, p1, p2, w0, w1, color, steps=12):
    pts = bez(p0, p1, p2, steps)
    left, right = [], []
    for i, (x, y) in enumerate(pts):
        t = i / (len(pts) - 1)
        w = w0 + (w1 - w0) * t
        j = min(i + 1, len(pts) - 1)
        k = max(i - 1, 0)
        dx, dy = pts[j][0] - pts[k][0], pts[j][1] - pts[k][1]
        L = max(1.0, math.hypot(dx, dy))
        nx, ny = -dy / L, dx / L
        left.append((x + nx * w, y + ny * w))
        right.append((x - nx * w, y - ny * w))
    fig.poly(left + right[::-1], fill=color)
    return pts


def neck(fig: Fig, cx, y, w=24, color=SKIN, shade=SKIN_SH):
    fig.poly([(cx - w, y), (cx + w, y), (cx + w * 1.2, y + 34),
              (cx - w * 1.2, y + 34)], fill=color)
    fig.poly([(cx - w * 0.2, y), (cx + w, y), (cx + w * 1.2, y + 34),
              (cx - w * 0.2, y + 34)], fill=shade)


def boot(fig: Fig, x, y, w=26, h=52, color=INK_SOFT, sole=AMBER_LO):
    fig.rrect(x - w, y - h, x + w, y + 4, 12, fill=color)
    fig.rrect(x - w - 4, y - 8, x + w + 6, y + 6, 8, fill=mix(color, BLACK, 0.2))
    fig.line([(x - w - 2, y + 2), (x + w + 4, y + 2)], fill=sole, width=3)


def tassel(fig: Fig, x, y, length=46, color=VERMILION, sway=0.0):
    pts = [(x, y), (x + sway * 6, y + length * 0.5), (x + sway * 12, y + length)]
    fig.line(pts, fill=color, width=7)
    fig.circle(x, y, 7, fill=GOLD)
    fig.line([(x + sway * 12 - 6, y + length), (x + sway * 12 + 7, y + length - 3)],
             fill=color, width=5)


# ---------------------------------------------------------------------------
# 沈砚秋 · 剑修 / 护阵 / 宗主
# ---------------------------------------------------------------------------
def _shen_sword(fig, hx, hy, ang, scale=1.0, broken=True):
    """Broken greatsword. ang: blade direction (degrees, 90=down)."""
    a = math.radians(ang)
    dx, dy = math.cos(a), math.sin(a)
    nx, ny = -dy, dx
    bl = 182 * scale
    bw = 26 * scale
    guard = 36 * scale
    # pommel + grip behind hand
    fig.line([(hx - dx * 42, hy - dy * 42), (hx + dx * 6, hy + dy * 6)],
             fill=(58, 56, 52, 255), width=int(12 * scale))
    for i in range(3):
        t = i / 3.0
        px, py = hx - dx * (10 + t * 26), hy - dy * (10 + t * 26)
        fig.line([(px + nx * 8, py + ny * 8), (px - nx * 8, py - ny * 8)],
                 fill=AMBER_LO, width=int(4 * scale))
    fig.circle(hx - dx * 46, hy - dy * 46, 9 * scale, fill=GOLD)
    # guard
    fig.poly([(hx + nx * guard - dx * 6, hy + ny * guard - dy * 6),
              (hx + nx * guard + dx * 8, hy + ny * guard + dy * 8),
              (hx - nx * guard + dx * 8, hy - ny * guard + dy * 8),
              (hx - nx * guard - dx * 6, hy - ny * guard - dy * 6)],
             fill=AMBER_LO)
    # blade base
    p0 = (hx + dx * 10, hy + dy * 10)
    p1 = (hx + dx * bl, hy + dy * bl)
    # broken tip: last 22% is sheared with a notch
    cut = 0.78
    pc = (hx + dx * bl * cut, hy + dy * bl * cut)
    notch = (hx + dx * bl * (cut + 0.14) + nx * 8, hy + dy * bl * (cut + 0.14) + ny * 8)
    tip = (hx + dx * bl * 0.93 - nx * 14, hy + dy * bl * 0.93 - ny * 14)
    fig.poly([(p0[0] + nx * bw, p0[1] + ny * bw),
              (pc[0] + nx * bw * 0.92, pc[1] + ny * bw * 0.92),
              notch, tip,
              (pc[0] - nx * bw * 0.7, pc[1] - ny * bw * 0.7),
              (p0[0] - nx * bw, p0[1] - ny * bw)],
             fill=(116, 126, 128, 255))
    fig.poly([(p0[0] + nx * bw * 0.2, p0[1] + ny * bw * 0.2),
              (pc[0] + nx * bw * 0.2, pc[1] + ny * bw * 0.2),
              notch,
              (pc[0] - nx * bw * 0.45, pc[1] - ny * bw * 0.45),
              (p0[0] - nx * bw * 0.45, p0[1] - ny * bw * 0.45)],
             fill=(74, 84, 87, 255))
    # fuller line
    fig.line([(hx + dx * 34, hy + dy * 34), (pc[0], pc[1])],
             fill=(168, 177, 176, 255), width=int(3 * scale))
    # broken edge glows spirit mint (on-figure highlight; bloom added later)
    fig.line([pc, notch, tip], fill=MINT_HI, width=int(5 * scale))
    fig.line([(pc[0] + nx * 5, pc[1] + ny * 5), notch], fill=MINT, width=int(2 * scale))
    return (pc, notch, tip, (hx + dx * bl, hy + dy * bl))


def _shen_pose(frame, anim):
    """Return dict of pose params for 沈砚秋."""
    if anim == "attack":
        poses = [
            dict(lean=-3, bob=-4, hip=(262, 380), head=(260, 164),
                 r_shoulder=(318, 278), r_hand=(372, 232), sword=-62,
                 l_shoulder=(202, 280), l_hand=(150, 324), ponytail=-1,
                 hairsway=-8, glow=1.0),
            dict(lean=6, bob=2, hip=(254, 384), head=(250, 170),
                 r_shoulder=(312, 282), r_hand=(300, 286), sword=6,
                 l_shoulder=(198, 284), l_hand=(146, 344), ponytail=1,
                 hairsway=10, glow=1.0),
            dict(lean=12, bob=5, hip=(248, 388), head=(240, 176),
                 r_shoulder=(306, 286), r_hand=(224, 372), sword=82,
                 l_shoulder=(192, 288), l_hand=(142, 382), ponytail=1,
                 hairsway=15, glow=0.7),
            dict(lean=4, bob=0, hip=(256, 382), head=(252, 172),
                 r_shoulder=(312, 284), r_hand=(306, 360), sword=58,
                 l_shoulder=(200, 286), l_hand=(166, 372), ponytail=0,
                 hairsway=5, glow=0.4),
        ]
        return poses[frame]
    bob = [0, -3, 0, 2][frame]
    sway = [0, 1.6, 0, -1.6][frame]
    return dict(lean=0, bob=bob, hip=(256, 382 + bob * 0.4), head=(256, 168 + bob),
                r_shoulder=(312, 282 + bob), r_hand=(332, 354 + bob * 0.6),
                sword=52, l_shoulder=(200, 282 + bob), l_hand=(186, 368 + bob * 0.6),
                ponytail=sway, hairsway=sway * 3, glow=[0.45, 0.7, 0.9, 0.6][frame],
                arc=None, blink=(frame == 3))


def draw_shen(frame=0, anim="idle") -> Image.Image:
    p = _shen_pose(frame, anim)
    fig = Fig(CAN, CAN, 4)
    shadow(fig, 258, GROUND, 128, 26, 62)
    lean = p["lean"]
    hx, hy = p["head"]
    hipx, hipy = p["hip"]
    bob = p["bob"]

    # --- back: high ponytail (three tapered locks = captain silhouette)
    sway = p["ponytail"]
    sx0, sy0 = hx + 46, hy - 100
    hair_lock(fig, (sx0, sy0), (hx + 120, hy - 158 + sway * 3),
              (hx + 188 + sway * 9, hy - 16), 28, 3, HAIR_INK)
    hair_lock(fig, (sx0, sy0), (hx + 120, hy - 112),
              (hx + 174 + sway * 12, hy + 86), 26, 3, HAIR_INK)
    hair_lock(fig, (sx0, sy0), (hx + 102, hy - 36),
              (hx + 142 + sway * 14, hy + 162), 22, 2, HAIR_INK)
    hair_lock(fig, (sx0 + 4, sy0 + 4), (hx + 124, hy - 140 + sway * 3),
              (hx + 172 + sway * 8, hy - 40), 10, 1.2, (64, 94, 96, 255))
    hair_lock(fig, (sx0 + 2, sy0 + 6), (hx + 120, hy - 92),
              (hx + 156 + sway * 10, hy + 48), 8, 1.0, (56, 84, 86, 255))
    # amber tie at the tail root
    fig.circle(hx + 50, hy - 100, 12, fill=AMBER)
    fig.circle(hx + 50, hy - 100, 6, fill=VERMILION_DEEP)
    # mantle back
    fig.poly([(hipx - 96, hy + 96), (hipx + 96, hy + 96),
              (hipx + 122, hipy + 20), (hipx + 90, hipy + 40),
              (hipx - 90, hipy + 40), (hipx - 122, hipy + 20)],
             fill=INK_TEAL_LO)

    # --- legs
    boot(fig, hipx - 34, GROUND - 2, 24, 50)
    boot(fig, hipx + 38, GROUND - 2, 24, 50)
    fig.poly([(hipx - 52, hipy), (hipx - 16, hipy), (hipx - 22, GROUND - 44),
              (hipx - 50, GROUND - 44)], fill=INK_SOFT)
    fig.poly([(hipx + 20, hipy), (hipx + 56, hipy), (hipx + 54, GROUND - 44),
              (hipx + 26, GROUND - 44)], fill=INK_SOFT)

    # --- under robe (cream)
    fig.poly([(hx - 72, hy + 112), (hx + 72, hy + 112), (hipx + 86, hipy + 66),
              (hipx + 46, hipy + 78), (hipx, hipy + 50),
              (hipx - 46, hipy + 78), (hipx - 86, hipy + 66)],
             fill=PAPER)
    fig.poly([(hipx - 4, hipy + 50), (hipx + 46, hipy + 78), (hipx + 86, hipy + 66),
              (hipx + 82, hipy + 112), (hipx + 4, hipy + 112)],
             fill=PAPER_LO)
    # coat panels (ink teal)
    left_panel = [(hx - 82, hy + 108), (hx - 4, hy + 128), (hipx - 20, hipy + 92),
                  (hipx - 82, hipy + 56), (hipx - 104, hipy + 66)]
    right_panel = [(hx + 82, hy + 106), (hx + 8, hy + 128), (hipx + 22, hipy + 92),
                   (hipx + 86, hipy + 54), (hipx + 106, hipy + 64)]
    fig.poly(left_panel, fill=INK_TEAL)
    fig.poly(right_panel, fill=mix(INK_TEAL, INK, 0.18))
    # panel inner shade
    fig.poly([(hx - 72, hy + 116), (hx - 22, hy + 132), (hipx - 38, hipy + 94),
              (hipx - 74, hipy + 74)], fill=INK_TEAL_HI)
    fig.poly([(hx + 70, hy + 114), (hx + 26, hy + 132), (hipx + 40, hipy + 94),
              (hipx + 76, hipy + 72)], fill=mix(INK_TEAL_HI, INK, 0.25))
    # amber trim along lapels
    fig.line([(hx - 80, hy + 110), (hx - 4, hy + 130), (hipx - 22, hipy + 94)],
             fill=AMBER_LO, width=6)
    fig.line([(hx + 80, hy + 108), (hx + 8, hy + 130), (hipx + 24, hipy + 94)],
             fill=AMBER, width=6)
    # hem motif (ember ticks)
    for i in range(4):
        xx = hipx - 82 + i * 44
        fig.poly([(xx, hipy + 46), (xx + 14, hipy + 30), (xx + 28, hipy + 46)],
                 fill=AMBER_LO)
    # sash
    fig.poly([(hx - 86, hy + 166), (hx + 86, hy + 166), (hx + 92, hy + 200),
              (hx - 92, hy + 200)], fill=AMBER_LO)
    fig.poly([(hx - 86, hy + 166), (hx + 86, hy + 166), (hx + 88, hy + 182),
              (hx - 88, hy + 182)], fill=AMBER)
    fig.rrect(hx - 22, hy + 162, hx + 22, hy + 200, 8, fill=GOLD)
    fig.rrect(hx - 12, hy + 170, hx + 12, hy + 192, 5, fill=mix(GOLD, INK, 0.35))
    # hanging sash tails
    fig.poly([(hx - 66, hy + 196), (hx - 30, hy + 196), (hx - 36, hy + 270),
              (hx - 62, hy + 262)], fill=VERMILION_DEEP)
    fig.poly([(hx + 34, hy + 196), (hx + 66, hy + 196), (hx + 60, hy + 258),
              (hx + 38, hy + 266)], fill=VERMILION)
    # shoulder mantle + bronze disc
    fig.poly([(hx - 104, hy + 96), (hx - 46, hy + 84), (hx + 46, hy + 84),
              (hx + 104, hy + 96), (hx + 96, hy + 132), (hx + 52, hy + 122),
              (hx - 52, hy + 122), (hx - 96, hy + 132)], fill=INK_TEAL_HI)
    fig.poly([(hx - 104, hy + 96), (hx - 46, hy + 84), (hx + 4, hy + 86),
              (hx - 4, hy + 124), (hx - 52, hy + 122), (hx - 96, hy + 132)],
             fill=mix(INK_TEAL_HI, INK, 0.25))
    fig.line([(hx - 102, hy + 112), (hx - 52, hy + 126), (hx + 52, hy + 126),
              (hx + 102, hy + 114)], fill=AMBER_LO, width=5)
    fig.circle(hx - 66, hy + 108, 30, fill=AMBER_LO)
    fig.circle(hx - 66, hy + 108, 23, fill=GOLD)
    fig.circle(hx - 66, hy + 108, 14, fill=mix(GOLD, INK, 0.3))
    fig.line([(hx - 78, hy + 110), (hx - 54, hy + 106)], fill=PAPER_HI, width=4)
    # vermilion captain cord on shoulder
    fig.line([(hx + 68, hy + 96), (hx + 88, hy + 124), (hx + 76, hy + 156)],
             fill=VERMILION, width=6)
    tassel(fig, hx + 78, hy + 156, 34, VERMILION, sway * 0.5)

    # --- left arm (back arm, hand on hip)
    lsx, lsy = p["l_shoulder"]
    lhx, lhy = p["l_hand"]
    bent_arm(fig, lsx, lsy, lhx, lhy, bend=26, w0=34, w1=28,
             color=mix(INK_TEAL, INK, 0.12), shade=INK_TEAL_LO,
             cuff=AMBER_LO, cuff_w=12, elbow_up=-1.0)
    hand(fig, lhx, lhy, 15, SKIN, SKIN_SH)

    # --- right arm + broken sword
    rsx, rsy = p["r_shoulder"]
    rhx, rhy = p["r_hand"]
    sword_ang = p["sword"]
    bent_arm(fig, rsx, rsy, rhx, rhy, bend=20, w0=35, w1=27,
             color=mix(INK_TEAL, INK, 0.02), shade=INK_TEAL_LO,
             cuff=AMBER_LO, cuff_w=13, elbow_up=1.0)
    pc, notch, tip, bladeend = _shen_sword(fig, rhx, rhy, sword_ang, 1.0)
    hand(fig, rhx, rhy, 17, SKIN, SKIN_SH)
    fig.line([(rhx - 8, rhy - 8), (rhx + 10, rhy + 6)], fill=SKIN_SH, width=3)

    # --- neck / head
    neck(fig, hx, hy + 58, 25)
    # ears
    fig.circle(hx - 86, hy + 26, 18, fill=SKIN)
    fig.circle(hx + 86, hy + 26, 18, fill=SKIN)
    fig.circle(hx - 86, hy + 26, 9, fill=SKIN_SH)
    fig.circle(hx + 86, hy + 26, 9, fill=SKIN_SH)
    # head shape
    fig.ellipse(hx, hy + 2, 88, 84, fill=SKIN)
    fig.ellipse(hx, hy + 62, 58, 34, fill=SKIN)
    # cheek shade left
    fig.ellipse(hx - 50, hy + 44, 26, 16, fill=SKIN_SH)
    cheek(fig, hx - 58, hy + 48, 12, 6, 34)
    cheek(fig, hx + 58, hy + 48, 12, 6, 34)

    # back hair under head
    fig.poly([(hx - 92, hy - 38), (hx - 96, hy + 54), (hx - 70, hy + 44),
              (hx - 64, hy - 20)], fill=HAIR_INK)
    fig.poly([(hx + 92, hy - 38), (hx + 96, hy + 54), (hx + 70, hy + 44),
              (hx + 64, hy - 20)], fill=HAIR_INK)
    # bangs / hair cap
    cap = [(hx - 90, hy + 6), (hx - 92, hy - 36), (hx - 66, hy - 78),
           (hx - 24, hy - 96), (hx + 30, hy - 96), (hx + 74, hy - 74),
           (hx + 92, hy - 30), (hx + 88, hy + 2), (hx + 62, hy - 18),
           (hx + 54, hy - 44), (hx + 30, hy - 22), (hx + 20, hy - 50),
           (hx - 2, hy - 18), (hx - 20, hy - 48), (hx - 40, hy - 20),
           (hx - 56, hy - 40), (hx - 68, hy - 10), (hx - 82, hy - 24)]
    fig.poly(cap, fill=HAIR_INK)
    # hair highlight
    fig.line([(hx - 56, hy - 58), (hx - 28, hy - 76), (hx + 10, hy - 80)],
             fill=(63, 92, 92, 255), width=8)
    fig.line([(hx + 28, hy - 72), (hx + 58, hy - 56)], fill=(63, 92, 92, 255), width=6)
    # headband amber
    fig.line([(hx - 84, hy - 26), (hx - 30, hy - 42), (hx + 26, hy - 44),
              (hx + 84, hy - 22)], fill=AMBER_LO, width=9)
    fig.line([(hx - 84, hy - 30), (hx - 30, hy - 46), (hx + 26, hy - 48),
              (hx + 84, hy - 26)], fill=AMBER, width=4)
    fig.circle(hx + 66, hy - 40, 8, fill=GOLD)

    # side locks (short; keep cheeks and ears readable)
    fig.poly([(hx - 86, hy - 6), (hx - 96, hy + 64), (hx - 80, hy + 78),
              (hx - 70, hy + 16), (hx - 72, hy - 4)], fill=HAIR_INK)
    fig.poly([(hx + 86, hy - 8), (hx + 96, hy + 60), (hx + 80, hy + 74),
              (hx + 70, hy + 14), (hx + 72, hy - 6)], fill=HAIR_INK)

    # face
    blink = p.get("blink", False)
    eye(fig, hx - 38, hy + 26, 25, 14, AMBER, "closed" if blink else "calm", 0.1)
    eye(fig, hx + 38, hy + 26, 25, 14, AMBER, "closed" if blink else "calm", -0.1)
    brows(fig, hx - 39, hy - 18, 25, 7, HAIR_INK, angle=-8)
    brows(fig, hx + 39, hy - 18, 25, 7, HAIR_INK, angle=8)
    nose(fig, hx + 2, hy + 48)
    mouth(fig, hx + 2, hy + 66, "calm")
    # small old scar
    fig.line([(hx + 54, hy + 6), (hx + 62, hy + 20)], fill=SKIN_SH, width=3)

    # finishing
    base = fig.result(CAN, CAN)
    rims = [
        (AMBER_HI, 0.24, 3, 0.95, 0.0, 0.2, 0.0),
        (MINT, 0.14, 2, 0.0, 0.55, 0.0, 0.55),
    ]
    base = finish_figure(base, outline=6, top=1.05, bottom=0.82, rims=rims,
                         grain_amt=4)

    # spirit glow on sword break & eyes (post-outline)
    g = glow_layer((CAN, CAN), [
        (pc[0], pc[1], 34, MINT, int(70 * p["glow"])),
        (notch[0], notch[1], 24, MINT_HI, int(60 * p["glow"])),
        (hx - 38, hy + 22, 18, AMBER, 26),
        (hx + 38, hy + 22, 18, AMBER, 26),
    ], blur=12)
    base.alpha_composite(g)
    return base


# ---------------------------------------------------------------------------
# 岑灼 · 符修 / 焚阵 / 远程
# ---------------------------------------------------------------------------
def _talisman(fig: Fig, x, y, angle, w=26, h=50, glyph=True, scale=1.0):
    pts = [(x - w, y - h), (x + w, y - h), (x + w, y + h), (x - w, y + h)]
    pts = rotate_pts(pts, x, y, angle)
    fig.poly(pts, fill=PAPER)
    inner = [(x - w + 6 * scale, y - h + 6 * scale), (x + w - 6 * scale, y - h + 6 * scale),
             (x + w - 6 * scale, y + h - 6 * scale), (x - w + 6 * scale, y + h - 6 * scale)]
    inner = rotate_pts(inner, x, y, angle)
    fig.poly(inner, outline=VERMILION, width=2.5)
    if glyph:
        gpts = [(x, y - h * 0.6), (x, y + h * 0.55)]
        gpts = rotate_pts(gpts, x, y, angle)
        fig.line(gpts, fill=VERMILION, width=4)
        gpts2 = [(x - w * 0.45, y - h * 0.1), (x + w * 0.45, y - h * 0.1)]
        gpts2 = rotate_pts(gpts2, x, y, angle)
        fig.line(gpts2, fill=VERMILION, width=3)
        gpts3 = [(x - w * 0.35, y + h * 0.32), (x + w * 0.3, y + h * 0.38)]
        gpts3 = rotate_pts(gpts3, x, y, angle)
        fig.line(gpts3, fill=VERMILION_DEEP, width=3)


def _cen_pose(frame, anim):
    if anim == "attack":
        poses = [
            dict(bob=-3, head=(256, 162), lean=-2, hand=(300, 250), paper_r=0.2,
                 papers=[(150, 300, -16), (380, 244, 14), (356, 352, 24)],
                 glow=0.5, cast=0.1, blink=False),
            dict(bob=-5, head=(256, 158), lean=-3, hand=(280, 214), paper_r=0.55,
                 papers=[(206, 232, -40), (300, 210, -10), (350, 300, 36)],
                 glow=0.8, cast=0.45, blink=False),
            dict(bob=-2, head=(258, 164), lean=4, hand=(330, 254), paper_r=1.0,
                 papers=[(398, 208, 48), (420, 292, 60), (372, 348, 70)],
                 glow=1.0, cast=1.0, blink=False),
            dict(bob=0, head=(256, 168), lean=1, hand=(318, 300), paper_r=0.4,
                 papers=[(160, 280, -20), (386, 260, 18), (350, 360, 26)],
                 glow=0.4, cast=0.2, blink=False),
        ]
        return poses[frame]
    bob = [0, -3, 0, 2][frame]
    sway = [0, 1.0, 0, -1.0][frame]
    return dict(bob=bob, head=(256, 168 + bob), lean=0, hand=(316, 342 + bob * 0.6),
                paper_r=sway * 0.6,
                papers=[(160 + sway * 5, 300 - bob * 1.4, -14),
                        (386 - sway * 5, 250 + bob * 1.2, 12),
                        (356 + sway * 6, 356 - bob * 0.8, 22)],
                glow=[0.4, 0.65, 0.9, 0.55][frame], cast=None,
                blink=(frame == 3))


def draw_cen(frame=0, anim="idle") -> Image.Image:
    p = _cen_pose(frame, anim)
    fig = Fig(CAN, CAN, 4)
    shadow(fig, 256, GROUND, 112, 24, 58)
    hx, hy = p["head"]
    bob = p["bob"]
    hipx, hipy = 256, 384 + bob * 0.4 # noqa

    # back hair / topknot tail
    fig.poly([(hx + 30, hy - 92), (hx + 74, hy - 72), (hx + 84, hy + 10),
              (hx + 60, hy + 70), (hx + 48, hy - 12)], fill=COPPER)
    # back floating talismans (drawn behind body)
    for i, (x, y, a) in enumerate(p["papers"]):
        _talisman(fig, x, y, a + p["paper_r"] * 18, 22, 44, True, 0.9)

    # legs
    boot(fig, 224, GROUND - 2, 22, 48, color=(40, 34, 34, 255), sole=GOLD_HI)
    boot(fig, 290, GROUND - 2, 22, 48, color=(40, 34, 34, 255), sole=GOLD_HI)
    fig.poly([(228, 392), (252, 392), (248, GROUND - 44), (226, GROUND - 44)],
             fill=(60, 50, 46, 255))
    fig.poly([(264, 392), (288, 392), (290, GROUND - 44), (268, GROUND - 44)],
             fill=(60, 50, 46, 255))

    # robe skirt: cream under-layer + vermilion panels
    fig.poly([(hx - 66, hy + 100), (hx + 66, hy + 100), (hipx + 84, hipy + 58),
              (hipx + 30, hipy + 82), (hipx - 30, hipy + 82),
              (hipx - 84, hipy + 58)], fill=PAPER)
    fig.poly([(hipx - 4, hipy + 78), (hipx + 30, hipy + 82), (hipx + 84, hipy + 58),
              (hipx + 78, hipy + 110), (hipx + 4, hipy + 110)], fill=PAPER_LO)
    fig.poly([(hx - 74, hy + 96), (hx - 8, hy + 120), (hipx - 16, hipy + 92),
              (hipx - 82, hipy + 54), (hipx - 96, hipy + 62)],
             fill=VERMILION)
    fig.poly([(hx + 74, hy + 94), (hx + 8, hy + 120), (hipx + 18, hipy + 92),
              (hipx + 84, hipy + 52), (hipx + 98, hipy + 60)],
             fill=VERMILION_DEEP)
    fig.poly([(hx - 64, hy + 106), (hx - 24, hy + 122), (hipx - 34, hipy + 94),
              (hipx - 74, hipy + 72)], fill=VERMILION_HI)
    # gold hems
    fig.line([(hipx - 82, hipy + 56), (hipx - 18, hipy + 96), (hx - 8, hy + 120)],
             fill=GOLD_HI, width=5)
    fig.line([(hipx + 84, hipy + 54), (hipx + 20, hipy + 94), (hx + 8, hy + 120)],
             fill=GOLD, width=5)
    # cloud-pattern on hem
    for i, (xx, yy) in enumerate([(hipx - 74, hipy + 34), (hipx + 56, hipy + 30)]):
        fig.arc(xx, yy, 18, 10, 180, 360, fill=GOLD, width=3)
        fig.arc(xx + 16, yy + 2, 12, 8, 180, 360, fill=GOLD, width=3)
    # sash
    fig.poly([(hx - 70, hy + 160), (hx + 70, hy + 160), (hx + 76, hy + 190),
              (hx - 76, hy + 190)], fill=(64, 30, 28, 255))
    fig.line([(hx - 72, hy + 170), (hx + 72, hy + 170)], fill=GOLD, width=6)
    fig.circle(hx, hy + 176, 15, fill=GOLD)
    fig.circle(hx, hy + 176, 9, fill=VERMILION_DEEP)
    # bell at waist
    fig.line([(hx - 60, hy + 190), (hx - 70, hy + 226)], fill=VERMILION, width=4)
    fig.circle(hx - 72, hy + 240, 20, fill=GOLD)
    fig.circle(hx - 72, hy + 240, 13, fill=mix(GOLD, INK, 0.3))
    fig.circle(hx - 72, hy + 262, 6, fill=GOLD_HI)
    # shoulder stole (cream) + gold trim
    fig.poly([(hx - 84, hy + 94), (hx - 50, hy + 84), (hx + 50, hy + 84),
              (hx + 84, hy + 94), (hx + 76, hy + 122), (hx + 40, hy + 114),
              (hx - 40, hy + 114), (hx - 76, hy + 122)], fill=PAPER_LO)
    fig.line([(hx - 82, hy + 104), (hx - 40, hy + 116), (hx + 40, hy + 116),
              (hx + 82, hy + 104)], fill=GOLD, width=4)
    # high collar
    fig.poly([(hx - 34, hy + 74), (hx, hy + 86), (hx + 34, hy + 74),
              (hx + 30, hy + 108), (hx - 30, hy + 108)], fill=VERMILION_DEEP)
    fig.poly([(hx - 12, hy + 82), (hx + 12, hy + 82), (hx + 18, hy + 108),
              (hx - 18, hy + 108)], fill=PAPER)
    fig.line([(hx - 10, hy + 92), (hx + 10, hy + 92)], fill=GOLD, width=3)

    # left arm (wide cream sleeve) holding paper
    sleeve(fig, hx - 74, hy + 108, hx - 100, hy + 200, 30, 40, PAPER_LO,
           shade=PAPER, cuff=VERMILION, cuff_w=10)
    hand(fig, hx - 100, hy + 206, 14, SKIN, SKIN_SH)
    _talisman(fig, hx - 114, hy + 224, -8 + p["paper_r"] * 6, 18, 40, True, 0.8)

    # right arm — casting arm; hand position animated
    rhx, rhy = p["hand"]
    sleeve(fig, hx + 74, hy + 108, rhx, rhy, 32, 36, PAPER_LO,
           shade=PAPER, cuff=VERMILION, cuff_w=10)
    hand(fig, rhx, rhy, 15, SKIN, SKIN_SH)

    # neck & head
    neck(fig, hx, hy + 58, 22)
    fig.circle(hx - 82, hy + 26, 16, fill=SKIN)
    fig.circle(hx + 82, hy + 26, 16, fill=SKIN)
    fig.ellipse(hx, hy + 2, 84, 82, fill=SKIN)
    fig.ellipse(hx, hy + 60, 54, 32, fill=SKIN)
    fig.ellipse(hx - 48, hy + 42, 24, 14, fill=SKIN_SH)
    cheek(fig, hx - 56, hy + 46, 12, 6, 32)
    cheek(fig, hx + 56, hy + 46, 12, 6, 32)

    # hair cap / bangs
    cap = [(hx - 86, hy + 4), (hx - 88, hy - 34), (hx - 62, hy - 76),
           (hx - 20, hy - 94), (hx + 34, hy - 90), (hx + 76, hy - 70),
           (hx + 88, hy - 28), (hx + 84, hy + 2), (hx + 62, hy - 14),
           (hx + 48, hy - 42), (hx + 26, hy - 16), (hx + 12, hy - 46),
           (hx - 12, hy - 14), (hx - 26, hy - 44), (hx - 46, hy - 12),
           (hx - 62, hy - 34), (hx - 72, hy - 8)]
    fig.poly(cap, fill=COPPER)
    fig.line([(hx - 52, hy - 54), (hx - 20, hy - 72), (hx + 18, hy - 74)],
             fill=(176, 112, 76, 255), width=8)
    # topknot bun + gold ring
    fig.circle(hx + 6, hy - 108, 32, fill=COPPER)
    fig.circle(hx + 6, hy - 108, 26, fill=(148, 90, 60, 255))
    fig.circle(hx + 6, hy - 108, 16, fill=COPPER)
    fig.arc(hx + 6, hy - 104, 30, 30, 200, 340, fill=GOLD, width=6)
    fig.line([(hx + 26, hy - 122), (hx + 44, hy - 92)], fill=VERMILION, width=7)
    fig.circle(hx + 44, hy - 90, 7, fill=GOLD)
    # side locks
    fig.poly([(hx - 84, hy - 8), (hx - 96, hy + 82), (hx - 76, hy + 100),
              (hx - 64, hy + 24)], fill=COPPER)
    fig.poly([(hx + 83, hy - 8), (hx + 92, hy + 78), (hx + 74, hy + 96),
              (hx + 64, hy + 22)], fill=COPPER)

    blink = p.get("blink", False)
    eye(fig, hx - 36, hy + 24, 25, 14, VERMILION_HI, "closed" if blink else "calm", 0.1)
    eye(fig, hx + 36, hy + 24, 25, 14, VERMILION_HI, "closed" if blink else "calm", -0.1)
    brows(fig, hx - 37, hy - 16, 25, 7, COPPER, angle=-12)
    brows(fig, hx + 37, hy - 16, 25, 7, COPPER, angle=12)
    nose(fig, hx + 2, hy + 46)
    mouth(fig, hx + 2, hy + 62, "smile")
    # vermilion dot mark under eye
    fig.circle(hx + 54, hy + 38, 4, fill=VERMILION)

    base = fig.result(CAN, CAN)
    rims = [
        (AMBER_HI, 0.22, 3, 0.9, 0.0, 0.18, 0.0),
        (VERMILION_HI, 0.2, 3, 0.0, 0.5, 0.0, 0.45),
    ]
    base = finish_figure(base, outline=6, top=1.05, bottom=0.83, rims=rims,
                         grain_amt=4)
    # hand ember + talisman fire glow
    cx, cy = p["hand"]
    blobs = [(cx, cy - 10, 30, EMBER, int(90 * p["glow"])),
             (hx - 100, hy + 210, 20, VERMILION_HI, 40)]
    for x, y, a in p["papers"]:
        blobs.append((x, y, 18, AMBER, int(30 * p["glow"])))
    base.alpha_composite(glow_layer((CAN, CAN), blobs, blur=14))
    return base


# ---------------------------------------------------------------------------
# 桑小满 · 药修 / 回春 / 辅助
# ---------------------------------------------------------------------------
def _gourd_staff(fig, x, y, ang, glow=0.5):
    a = math.radians(ang)
    dx, dy = math.cos(a), math.sin(a)
    top = (x + dx * 116, y + dy * 116)
    bot = (x - dx * 84, y - dy * 84)
    fig.line([bot, top], fill=(93, 66, 44, 255), width=12)
    fig.line([bot, (x + dx * 10, y + dy * 10)], fill=(142, 104, 66, 255), width=5)
    # gourd at top
    gx, gy = top
    fig.ellipse(gx, gy - 26, 27, 24, fill=MOSS_HI)
    fig.ellipse(gx, gy - 56, 19, 17, fill=MOSS_HI)
    fig.circle(gx, gy - 40, 9, fill=MOSS_LO)
    fig.line([(gx - 8, gy - 74), (gx + 2, gy - 88)], fill=MOSS_LO, width=5)
    fig.line([(gx + 6, gy - 78), (gx + 16, gy - 88)], fill=MOSS_LO, width=4)
    fig.circle(gx, gy - 26, 11, fill=MINT_HI)
    fig.circle(gx, gy - 26, 6, fill=MINT)
    # mint leaf near gourd
    fig.poly([(gx + 14, gy - 44), (gx + 42, gy - 54), (gx + 30, gy - 32)],
             fill=MOSS_HI)


def _sang_pose(frame, anim):
    if anim == "attack":
        poses = [
            dict(bob=-2, head=(256, 176), staff=(362, 320, -82), glow=0.5,
                 petals=0, blink=False),
            dict(bob=-5, head=(256, 172), staff=(364, 258, -86), glow=0.9,
                 petals=0.5, blink=False),
            dict(bob=-8, head=(256, 168), staff=(360, 216, -90), glow=1.0,
                 petals=1.0, blink=False),
            dict(bob=-1, head=(256, 178), staff=(362, 298, -80), glow=0.5,
                 petals=0.4, blink=False),
        ]
        return poses[frame]
    bob = [0, -3, 0, 2][frame]
    sway = [0, 1.4, 0, -1.4][frame]
    return dict(bob=bob, head=(256, 182 + bob), staff=(360 + sway * 3, 340 + bob * 0.5, -78),
                glow=[0.4, 0.65, 0.9, 0.5][frame], petals=None,
                blink=(frame == 3), sway=sway)


def draw_sang(frame=0, anim="idle") -> Image.Image:
    p = _sang_pose(frame, anim)
    fig = Fig(CAN, CAN, 4)
    shadow(fig, 256, GROUND, 118, 26, 60)
    hx, hy = p["head"]
    bob = p["bob"]
    hipx, hipy = 256, 400 + bob * 0.4  # noqa

    # --- back: herb basket (big round silhouette on the right)
    bx, by = 168, 324 + bob * 0.5
    fig.ellipse(bx, by, 74, 66, fill=(120, 90, 54, 255))
    fig.ellipse(bx, by, 58, 50, fill=(160, 122, 74, 255))
    for i in range(7):
        a = -2.6 + i * 0.55
        ex = bx + math.cos(a) * 66
        ey = by + math.sin(a) * 58
        fig.line([(bx + math.cos(a) * 30, by + math.sin(a) * 26), (ex, ey)],
                 fill=(96, 72, 44, 255), width=5)
    fig.arc(bx, by, 74, 66, 0, 360, fill=(84, 58, 34, 255), width=7)
    # herbs sticking out of basket
    for i, (dx, h, c) in enumerate([(-44, 70, MOSS), (-20, 92, MOSS_HI),
                                    (2, 76, JADE), (24, 96, MOSS)]):
        x0, y0 = bx + dx, by - 48
        fig.line([(x0, y0), (x0 + 8 * p.get("sway", 0), y0 - h)], fill=(88, 112, 66, 255), width=5)
        fig.poly([(x0 - 16 + 8 * p.get("sway", 0), y0 - h + 18),
                  (x0 + 8 * p.get("sway", 0), y0 - h - 6),
                  (x0 + 20 + 8 * p.get("sway", 0), y0 - h + 16)], fill=c)
    # basket strap over shoulder
    fig.line([(bx + 30, by - 46), (hx - 54, hy + 120), (hx - 72, hy + 196)],
             fill=(120, 84, 46, 255), width=9)

    # --- legs
    boot(fig, 226, GROUND - 2, 25, 46, color=(47, 58, 44, 255), sole=AMBER_LO)
    boot(fig, 292, GROUND - 2, 25, 46, color=(47, 58, 44, 255), sole=AMBER_LO)
    fig.poly([(230, 404), (254, 404), (250, GROUND - 42), (228, GROUND - 42)],
             fill=(63, 78, 56, 255))
    fig.poly([(266, 404), (290, 404), (292, GROUND - 42), (270, GROUND - 42)],
             fill=(63, 78, 56, 255))

    # --- robe: moss green short robe + cream apron
    fig.poly([(hx - 78, hy + 96), (hx + 78, hy + 96), (hipx + 92, hipy + 60),
              (hipx + 30, hipy + 86), (hipx - 30, hipy + 86),
              (hipx - 92, hipy + 60)], fill=MOSS)
    fig.poly([(hipx - 6, hipy + 82), (hipx + 30, hipy + 86), (hipx + 92, hipy + 60),
              (hipx + 86, hipy + 106), (hipx + 4, hipy + 106)], fill=MOSS_LO)
    # apron
    fig.poly([(hipx - 50, hy + 160), (hipx + 50, hy + 160), (hipx + 60, hipy + 96),
              (hipx - 60, hipy + 96)], fill=PAPER)
    fig.line([(hipx - 50, hy + 176), (hipx + 50, hy + 176)], fill=MOSS_HI, width=5)
    fig.line([(hipx - 56, hipy + 60), (hipx - 52, hipy + 94)],
             fill=PAPER_LO, width=14)
    # hem trim
    fig.line([(hipx - 92, hipy + 60), (hipx - 30, hipy + 88), (hipx + 30, hipy + 88),
              (hipx + 92, hipy + 60)], fill=MOSS_HI, width=6)
    # little herb-leaf motif on robe
    for xx, yy in [(hipx - 66, hipy + 34), (hipx + 66, hipy + 30)]:
        fig.poly([(xx - 12, yy + 6), (xx, yy - 12), (xx + 12, yy + 6)], fill=MOSS_HI)
    # sash
    fig.poly([(hx - 74, hy + 160), (hx + 74, hy + 160), (hx + 78, hy + 192),
              (hx - 78, hy + 192)], fill=MOSS_LO)
    fig.line([(hx - 74, hy + 170), (hx + 74, hy + 170)], fill=MOSS_HI, width=5)
    # pouches
    fig.circle(hx - 56, hy + 204, 18, fill=(146, 112, 68, 255))
    fig.rrect(hx - 72, hy + 214, hx - 40, hy + 228, 6, fill=(90, 66, 42, 255))
    fig.circle(hx + 54, hy + 200, 16, fill=(126, 156, 96, 255))
    # shoulder capelet (cream)
    fig.poly([(hx - 90, hy + 92), (hx - 50, hy + 82), (hx + 50, hy + 82),
              (hx + 90, hy + 92), (hx + 84, hy + 122), (hx + 44, hy + 112),
              (hx - 44, hy + 112), (hx - 84, hy + 122)], fill=PAPER_LO)
    fig.line([(hx - 88, hy + 104), (hx - 44, hy + 114), (hx + 44, hy + 114),
              (hx + 88, hy + 104)], fill=MOSS_HI, width=4)
    # neck / head
    neck(fig, hx, hy + 62, 22)
    fig.circle(hx - 88, hy + 30, 17, fill=SKIN)
    fig.circle(hx + 88, hy + 30, 17, fill=SKIN)
    fig.ellipse(hx, hy + 6, 90, 84, fill=SKIN)
    fig.ellipse(hx, hy + 64, 60, 34, fill=SKIN)
    fig.ellipse(hx - 52, hy + 48, 26, 15, fill=SKIN_SH)
    cheek(fig, hx - 60, hy + 52, 14, 7, 46)
    cheek(fig, hx + 60, hy + 52, 14, 7, 46)

    # double buns + ribbons
    for s in (-1, 1):
        bxx, byy = hx + s * 80, hy - 66
        fig.circle(bxx, byy, 38, fill=(104, 78, 52, 255))
        fig.circle(bxx, byy - 6, 30, fill=(134, 100, 66, 255))
        fig.arc(bxx, byy, 38, 38, 20, 160, fill=(80, 58, 38, 255), width=6)
        # ribbon
        fig.poly([(bxx - s * 18, byy + 24), (bxx + s * 4, byy + 44),
                  (bxx - s * 10, byy + 62), (bxx - s * 26, byy + 40)],
                 fill=MOSS_HI)
        fig.circle(bxx - s * 10, byy + 38, 8, fill=MOSS)
    # hair cap / bangs
    cap = [(hx - 92, hy + 8), (hx - 90, hy - 34), (hx - 64, hy - 74),
           (hx - 20, hy - 94), (hx + 30, hy - 92), (hx + 72, hy - 70),
           (hx + 90, hy - 26), (hx + 86, hy + 8), (hx + 58, hy - 6),
           (hx + 40, hy - 38), (hx + 14, hy - 10), (hx - 4, hy - 42),
           (hx - 26, hy - 8), (hx - 44, hy - 38), (hx - 62, hy - 6),
           (hx - 82, hy - 20)]
    fig.poly(cap, fill=(104, 78, 52, 255))
    fig.line([(hx - 54, hy - 56), (hx - 22, hy - 74), (hx + 14, hy - 76)],
             fill=(150, 116, 78, 255), width=8)
    fig.line([(hx + 30, hy - 66), (hx + 54, hy - 50)], fill=(150, 116, 78, 255), width=5)
    # side locks
    fig.poly([(hx - 88, hy), (hx - 94, hy + 60), (hx - 78, hy + 76),
              (hx - 68, hy + 18)], fill=(104, 78, 52, 255))
    fig.poly([(hx + 88, hy), (hx + 94, hy + 60), (hx + 78, hy + 76),
              (hx + 68, hy + 18)], fill=(104, 78, 52, 255))

    blink = p.get("blink", False)
    eye(fig, hx - 38, hy + 28, 29, 21, MINT_LO, "closed" if blink else "round", 0.05)
    eye(fig, hx + 38, hy + 28, 29, 21, MINT_LO, "closed" if blink else "round", -0.05)
    brows(fig, hx - 39, hy - 14, 25, 7, (104, 78, 52, 255), angle=-6)
    brows(fig, hx + 39, hy - 14, 25, 7, (104, 78, 52, 255), angle=6)
    nose(fig, hx, hy + 50)
    mouth(fig, hx + 1, hy + 68, "open")
    # freckles
    for xx, yy in [(hx - 62, hy + 56), (hx - 50, hy + 62), (hx + 56, hy + 56),
                   (hx + 68, hy + 60)]:
        fig.circle(xx, yy, 2.5, fill=(168, 112, 82, 255))

    # staff arm (screen right) — staff behind the hand, hand gripping on top
    shx, shy, ang = p["staff"]
    _gourd_staff(fig, shx, shy, ang, p["glow"])
    bent_arm(fig, hx + 76, hy + 112, shx - 4, shy + 4, bend=28, w0=32, w1=25,
             color=MOSS_HI, shade=MOSS_LO, cuff=PAPER, cuff_w=10,
             elbow_up=1.0)
    hand(fig, shx - 2, shy + 2, 16, SKIN, SKIN_SH)
    fig.line([(shx - 14, shy - 4), (shx + 10, shy + 8)], fill=MOSS_LO, width=4)
    # left arm (front) resting on hip
    bent_arm(fig, hx - 76, hy + 112, hx - 106, hy + 206, bend=24, w0=32, w1=26,
             color=MOSS_HI, shade=MOSS_LO, cuff=PAPER, cuff_w=10,
             elbow_up=-1.0)
    hand(fig, hx - 108, hy + 212, 14, SKIN, SKIN_SH)

    base = fig.result(CAN, CAN)
    rims = [
        (AMBER_HI, 0.22, 3, 0.95, 0.0, 0.18, 0.0),
        (MINT, 0.20, 2, 0.15, 0.6, 0.0, 0.55),
    ]
    base = finish_figure(base, outline=6, top=1.06, bottom=0.84, rims=rims,
                         grain_amt=4)
    gx = shx + math.cos(math.radians(ang)) * 116
    gy = shy + math.sin(math.radians(ang)) * 116 - 26
    blobs = [(gx, gy - 26, 44, MINT, int(90 * p["glow"])),
             (gx, gy - 26, 20, MINT_HI, int(70 * p["glow"]))]
    base.alpha_composite(glow_layer((CAN, CAN), blobs, blur=14))
    return base


# ---------------------------------------------------------------------------
# portraits / avatars from the same 1024 render
# ---------------------------------------------------------------------------
def render_frame(name, frame=0, anim="idle", scale=2):
    """Render one character frame at 2x for portrait cropping."""
    fn = {"shen": draw_shen, "cen": draw_cen, "sang": draw_sang}[name]
    # draw at 512 then upscale for portrait use; the sprite output is 512
    return fn(frame, anim)


def make_portrait(name, frame=0, size=512):
    img = render_frame(name, frame, "idle", scale=2)
    big = img.resize((1024, 1024), Image.LANCZOS)
    crop = big.crop((150, 40, 874, 764))  # head + shoulders
    crop = crop.resize((size, size), Image.LANCZOS)
    return crop


if __name__ == "__main__":
    import os
    here = os.path.dirname(os.path.abspath(__file__))
    out = os.path.join(here, "..", "..", "docs", "shots", "art-impl")
    os.makedirs(out, exist_ok=True)
    sheet = Image.new("RGBA", (3 * 512, 2 * 512), (24, 27, 30, 255))
    for i, (name, fn) in enumerate([("shen", draw_shen), ("cen", draw_cen), ("sang", draw_sang)]):
        sheet.alpha_composite(fn(0), (i * 512, 0))
        sheet.alpha_composite(fn(1, "attack"), (i * 512, 512))
    sheet.save(os.path.join(out, "wip_characters.png"))
    print("WIP chars saved")


def build_sheets():
    """Write 2048x512 4-frame sheets for the game."""
    import os
    root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
    out = os.path.join(root, "assets", "art", "chars")
    os.makedirs(out, exist_ok=True)
    for name, fn in (("shen", draw_shen), ("cen", draw_cen), ("sang", draw_sang)):
        for anim in ("idle", "attack"):
            sheet = Image.new("RGBA", (4 * 512, 512), (0, 0, 0, 0))
            for f in range(4):
                sheet.alpha_composite(fn(f, anim), (f * 512, 0))
            sheet.save(os.path.join(out, f"{name}_{anim}_4.png"))
            print("wrote", name, anim)
