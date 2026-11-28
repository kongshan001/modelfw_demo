"""原创蚀灵敌人与 Boss：灰魇 / 蚀脉蛛 / 熔壳蜥 / 炭傀 / 噬脉傀·赤炉.

256px battle sprites (4-frame idle + 4-frame attack/fuse), 768px Boss.
Silhouette-first: wraith blob, wide spider, squat armored lizard, barrel
puppet, furnace colossus. Palette: ash gray-purple + ember amber + mint core.
"""
from __future__ import annotations

import math
import os

from PIL import Image

from theme import (
    AMBER, AMBER_HI, AMBER_LO, ASH, BASALT, BASALT_2, BLACK, BONE, CHARCOAL,
    EMBER, EMBER_DEEP, GRAY_PURPLE, GRAY_PURPLE_HI, GRAY_PURPLE_LO, INK,
    INK_2, INK_SOFT, JADE, MINT, MINT_HI, MINT_LO, PAPER, PAPER_HI, SLATE, VERMILION,
    VERMILION_DEEP, WHITE, Fig, finish_figure, glow_layer, mix, rgba, save,
)

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "art", "enemies")
BOSS_OUT = os.path.join(ROOT, "assets", "art", "boss")
WIP = os.path.join(ROOT, "docs", "shots", "art-impl")


def bob(frame, amp=3.0, speed=1.0):
    return [0, -amp, 0, amp * 0.7][frame % 4] * speed


def crack(fig, pts, color=AMBER, width=3, glow=True):
    fig.line(pts, fill=color, width=width)
    if glow:
        fig.line(pts, fill=mix(color, WHITE, 0.35), width=max(1, width - 2))


def ember_eye(fig, x, y, r=8, color=EMBER):
    fig.ellipse(x, y, r * 1.25, r, fill=(18, 12, 12, 255))
    fig.ellipse(x, y, r * 0.85, r * 0.62, fill=color)
    fig.circle(x - r * 0.2, y - r * 0.15, r * 0.28, fill=PAPER)


# ---------------------------------------------------------------------------
# 灰魇 · ash wraith (melee swarmer)
# ---------------------------------------------------------------------------
def draw_gray_nightmare(frame=0, anim="idle"):
    W = 256
    fig = Fig(W, W, 4)
    b = bob(frame, 3)
    attack = anim == "attack"
    lean = 8 if attack else 0
    phase = [0, 1, 2, 3][frame]
    fig.ellipse(128, 244, 62, 14, fill=(0, 0, 0, 52))
    cx = 128 + lean
    cy = 150 + b

    # smoke tail wisps
    for i, (dx, w, l, a) in enumerate([(-36, 18, 70, 150), (-10, 22, 88, 190),
                                        (20, 17, 76, 160), (42, 12, 58, 120)]):
        sway = math.sin((frame + i) * 1.3) * 6
        fig.poly([(cx + dx - w, cy + 50), (cx + dx + w, cy + 50),
                  (cx + dx + w * 0.4 + sway, 246), (cx + dx - w * 0.3 + sway, 242)],
                 fill=rgba(GRAY_PURPLE_LO, a))
    # tattered lower body
    fig.poly([(cx - 52, cy + 6), (cx + 52, cy + 6), (cx + 46, cy + 78),
              (cx + 28, cy + 64), (cx + 20, cy + 96), (cx + 4, cy + 74),
              (cx - 12, cy + 100), (cx - 26, cy + 68), (cx - 44, cy + 92),
              (cx - 52, cy + 60)], fill=GRAY_PURPLE)
    fig.poly([(cx - 16, cy + 8), (cx + 52, cy + 6), (cx + 46, cy + 78),
              (cx + 28, cy + 64), (cx + 20, cy + 96), (cx + 4, cy + 74),
              (cx - 6, cy + 92)], fill=GRAY_PURPLE_LO)
    # body
    fig.ellipse(cx, cy - 10, 54, 58, fill=GRAY_PURPLE)
    fig.ellipse(cx - 12, cy - 18, 38, 44, fill=GRAY_PURPLE_HI)
    # chest ember cracks
    crack(fig, [(cx - 22, cy - 22), (cx - 6, cy - 2), (cx + 12, cy - 12),
                (cx + 22, cy + 14)], AMBER_LO, 3)
    # arms + claws
    if attack:
        hands = [(cx - 88, cy - 34), (cx + 94, cy - 40)]
        elbow = [(cx - 62, cy - 6), (cx + 62, cy - 10)]
    else:
        hands = [(cx - 70, cy + 44 + math.sin(frame) * 4), (cx + 74, cy + 38)]
        elbow = [(cx - 58, cy + 4), (cx + 60, cy + 2)]
    for (sx, sy), (ex, ey), (hx, hy), flip in (
            ((cx - 44, cy - 30), elbow[0], hands[0], -1),
            ((cx + 44, cy - 30), elbow[1], hands[1], 1)):
        fig.poly([(sx - 9, sy), (sx + 9, sy), (ex + 7 * flip, ey),
                  (hx + 6 * flip, hy), (hx - 6 * flip, hy), (ex - 8 * flip, ey)],
                 fill=GRAY_PURPLE)
        # claws
        for k in (-1, 0, 1):
            fx = hx + k * 9 + flip * 6
            fy = hy - abs(k) * 2
            fig.poly([(fx - 3, fy), (fx + k * 3 + flip * 16, fy + 14 - abs(k) * 4),
                      (fx + 3, fy)], fill=BONE)
    # head
    hx0, hy0 = cx + (6 if attack else 0), cy - 74
    fig.ellipse(hx0, hy0, 40, 36, fill=GRAY_PURPLE_LO)
    fig.ellipse(hx0 - 6, hy0 - 6, 30, 26, fill=GRAY_PURPLE)
    # faceless: only hollow ember eyes
    ember_eye(fig, hx0 - 15, hy0 + 4, 6, EMBER)
    ember_eye(fig, hx0 + 15, hy0 + 4, 6, EMBER)
    # shoulder spikes
    fig.poly([(cx - 46, cy - 46), (cx - 30, cy - 82), (cx - 20, cy - 44)],
             fill=GRAY_PURPLE_HI)
    fig.poly([(cx + 40, cy - 48), (cx + 52, cy - 84), (cx + 60, cy - 42)],
             fill=GRAY_PURPLE_HI)

    base = fig.result(W, W)
    base = finish_figure(base, outline=4, top=1.06, bottom=0.8,
                         rims=[(AMBER_HI, 0.38, 3, 1.0, 0, 0.2, 0), (MINT, 0.16, 2, 0.0, 0.5, 0.0, 0.5)],
                         grain_amt=3)
    blobs = [(hx0 - 15, hy0 + 4, 16, EMBER, 110),
             (hx0 + 15, hy0 + 4, 16, EMBER, 110),
             (cx, cy + 10, 30, AMBER, 26)]
    base.alpha_composite(glow_layer((W, W), blobs, blur=10))
    return base


# ---------------------------------------------------------------------------
# 蚀脉蛛 · vein spider (ranged)
# ---------------------------------------------------------------------------
def draw_vein_spider(frame=0, anim="idle"):
    W = 256
    fig = Fig(W, W, 4)
    attack = anim == "attack"
    b = bob(frame, 2)
    rear = -10 if attack else 0
    fig.ellipse(128, 244, 86, 15, fill=(0, 0, 0, 55))
    body_y = 150 + b + rear
    abdomen = (160, body_y + 4)
    head = (86, body_y + 10)

    # legs (4 per side, wide spider silhouette; knees above the carapace)
    leg_sets = {
        -1: [((116, 156), (58, 126), (26, 240)),
             ((112, 172), (40, 150), (14, 242)),
             ((114, 186), (46, 188), (22, 244)),
             ((120, 198), (66, 216), (44, 246))],
        1: [((140, 156), (198, 126), (230, 240)),
            ((144, 172), (216, 150), (242, 242)),
            ((142, 186), (210, 188), (234, 244)),
            ((136, 198), (190, 216), (212, 246))],
    }
    for side, legs in leg_sets.items():
        for i, (base, knee, foot) in enumerate(legs):
            sway = math.sin(frame * 1.6 + i * 1.2) * 4
            kx, ky = knee[0], knee[1] + sway + (10 if attack and i < 2 else 0)
            fx, fy = foot[0], foot[1]
            fig.line([(base[0], base[1] + b + rear), (kx, ky + b)],
                     fill=mix(GRAY_PURPLE_LO, INK, 0.25), width=13)
            fig.line([(kx, ky + b), (fx, fy)], fill=GRAY_PURPLE, width=10)
            fig.circle(kx, ky + b, 6, fill=GRAY_PURPLE_HI)
            fig.line([(fx - 7, fy), (fx + 7, fy - 2)], fill=INK, width=4)
            # leg spike
            fig.poly([(kx, ky + b), (kx + side * 14, ky + b - 16),
                      (kx + side * 16, ky + b + 2)], fill=GRAY_PURPLE_HI)

    # abdomen with rune + amber veins
    fig.ellipse(abdomen[0], abdomen[1], 54, 46, fill=GRAY_PURPLE)
    fig.ellipse(abdomen[0] + 8, abdomen[1] - 6, 40, 32, fill=GRAY_PURPLE_HI)
    fig.arc(abdomen[0], abdomen[1], 28, 24, 0, 360, fill=VERMILION_DEEP, width=4)
    fig.arc(abdomen[0], abdomen[1], 16, 13, 0, 360, fill=AMBER, width=3)
    for a in (30, 120, 210, 300):
        x1 = abdomen[0] + math.cos(math.radians(a)) * 42
        y1 = abdomen[1] + math.sin(math.radians(a)) * 34
        x2 = abdomen[0] + math.cos(math.radians(a)) * 26
        y2 = abdomen[1] + math.sin(math.radians(a)) * 20
        crack(fig, [(x1, y1), (x2, y2)], AMBER_LO, 2, False)
    # cephalothorax
    fig.ellipse(head[0], head[1], 38, 34, fill=GRAY_PURPLE_LO)
    fig.ellipse(head[0] - 6, head[1] - 6, 28, 24, fill=GRAY_PURPLE)
    # fangs
    fig.poly([(head[0] - 14, head[1] + 18), (head[0] - 6, head[1] + 40),
              (head[0] - 2, head[1] + 18)], fill=BONE)
    fig.poly([(head[0] + 8, head[1] + 18), (head[0] + 14, head[1] + 38),
              (head[0] + 20, head[1] + 16)], fill=BONE)
    # eyes
    for ex, ey, r in ((-24, -10, 5), (-8, -16, 4), (6, -14, 4), (20, -8, 5)):
        ember_eye(fig, head[0] + ex, head[1] + ey, r, EMBER)
    # spinneret glow
    fig.circle(abdomen[0] + 46, abdomen[1] + 24, 10, fill=AMBER)
    fig.circle(abdomen[0] + 46, abdomen[1] + 24, 6, fill=MINT_HI)

    base = fig.result(W, W)
    base = finish_figure(base, outline=4, top=1.05, bottom=0.82,
                         rims=[(AMBER_HI, 0.38, 3, 1.0, 0, 0.2, 0), (MINT, 0.14, 2, 0.0, 0.5, 0.0, 0.5)],
                         grain_amt=3)
    blobs = [(head[0], head[1] - 6, 26, EMBER, 60),
             (abdomen[0], abdomen[1], 34, AMBER, 55 if attack else 35),
             (abdomen[0] + 46, abdomen[1] + 24, 18, MINT, 50)]
    base.alpha_composite(glow_layer((W, W), blobs, blur=10))
    return base


# ---------------------------------------------------------------------------
# 熔壳蜥 · molten-shell lizard (armored melee)
# ---------------------------------------------------------------------------
def draw_molten_lizard(frame=0, anim="idle"):
    W = 256
    fig = Fig(W, W, 4)
    attack = anim == "attack"
    b = bob(frame, 2)
    lunge = 12 if attack else 0
    fig.ellipse(128, 244, 100, 16, fill=(0, 0, 0, 58))

    # tail (right), segmented plates
    tsway = math.sin(frame * 1.5) * 6
    fig.poly([(176, 168), (214, 172), (240, 196 + tsway), (232, 204 + tsway),
              (206, 188), (172, 190)], fill=GRAY_PURPLE_LO)
    for i in range(3):
        tx = 202 + i * 14
        fig.poly([(tx, 178 + i * 4), (tx + 10, 168 + i * 5),
                  (tx + 16, 186 + i * 4)], fill=BASALT_2)
    # legs
    for sx, sy, fx, fy in ((84, 200, 60, 240), (112, 204, 100, 242),
                           (166, 200, 180, 240), (192, 198, 212, 238)):
        fig.poly([(sx - 16, sy), (sx + 16, sy), (fx + 14, fy), (fx - 14, fy)],
                 fill=GRAY_PURPLE_LO)
        fig.rrect(fx - 20, fy - 8, fx + 20, fy + 4, 6, fill=BASALT_2)
    # body + shell plates
    bx = 132 - lunge
    fig.ellipse(bx, 174 + b, 84, 44, fill=GRAY_PURPLE_LO)
    fig.ellipse(bx, 168 + b, 72, 34, fill=BASALT_2)
    for i, (px, py, rw, rh) in enumerate([(-52, -10, 24, 16), (-22, -22, 26, 18),
                                           (12, -22, 26, 18), (44, -12, 22, 16)]):
        fig.ellipse(bx + px, 168 + b + py, rw, rh, fill=BASALT)
        fig.arc(bx + px, 168 + b + py, rw - 3, rh - 3, 200, 340,
                fill=AMBER_LO, width=3)
    # dorsal spikes
    for i, px in enumerate((-38, 2, 40)):
        fig.poly([(bx + px - 10, 150 + b), (bx + px + 2, 128 + b - i * 4),
                  (bx + px + 12, 152 + b)], fill=GRAY_PURPLE_HI)
    # amber cracks
    crack(fig, [(bx - 60, 176), (bx - 24, 168), (bx + 4, 186), (bx + 40, 176)],
          AMBER, 3)
    crack(fig, [(bx - 8, 150), (bx + 2, 168), (bx + 22, 160)], AMBER_LO, 2)
    # head (left), jaw
    hx, hy = 58 - lunge, 168 + b
    fig.ellipse(hx, hy, 44, 34, fill=BASALT)
    fig.ellipse(hx - 4, hy - 6, 34, 26, fill=BASALT_2)
    # helmet crest
    fig.poly([(hx - 22, hy - 26), (hx - 6, hy - 46), (hx + 14, hy - 28)],
             fill=GRAY_PURPLE_HI)
    # jaw
    if attack:
        fig.poly([(hx - 36, hy + 8), (hx - 4, hy + 34), (hx + 22, hy + 12)],
                 fill=(40, 30, 30, 255))
        for i in range(4):
            fig.poly([(hx - 30 + i * 12, hy + 10), (hx - 24 + i * 12, hy + 24),
                      (hx - 18 + i * 12, hy + 10)], fill=BONE)
    else:
        fig.line([(hx - 38, hy + 18), (hx + 18, hy + 20)], fill=INK, width=4)
    ember_eye(fig, hx - 14, hy - 4, 5, EMBER)
    ember_eye(fig, hx + 14, hy - 6, 4, EMBER)
    # cracks on head
    crack(fig, [(hx + 2, hy - 22), (hx + 10, hy - 2), (hx + 24, hy + 6)], AMBER_LO, 2, False)

    base = fig.result(W, W)
    base = finish_figure(base, outline=4, top=1.05, bottom=0.8,
                         rims=[(AMBER_HI, 0.38, 3, 1.0, 0, 0.18, 0)],
                         grain_amt=3)
    blobs = [(bx, 172, 44, AMBER, 40),
             (hx - 14, hy - 4, 14, EMBER, 70), (hx + 14, hy - 6, 12, EMBER, 60)]
    base.alpha_composite(glow_layer((W, W), blobs, blur=9))
    return base


# ---------------------------------------------------------------------------
# 炭傀 · charcoal puppet (self-destruct)
# ---------------------------------------------------------------------------
def draw_charcoal_puppet(frame=0, anim="idle"):
    W = 256
    fig = Fig(W, W, 4)
    fuse = anim == "fuse"
    b = bob(frame, 2.5)
    pulse = [0.25, 0.5, 0.85, 1.0][frame] if fuse else [0.35, 0.5, 0.65, 0.5][frame]
    fig.ellipse(128, 244, 66, 14, fill=(0, 0, 0, 55))

    # legs
    fig.poly([(104, 202), (124, 202), (118, 242), (96, 242)], fill=INK_SOFT)
    fig.poly([(134, 202), (154, 202), (160, 242), (138, 242)], fill=INK_SOFT)
    fig.rrect(90, 232, 122, 246, 5, fill=CHARCOAL)
    fig.rrect(134, 232, 166, 246, 5, fill=CHARCOAL)
    # barrel body
    fig.poly([(94, 124 + b), (162, 124 + b), (174, 196 + b), (154, 212 + b),
              (102, 212 + b), (82, 196 + b)], fill=CHARCOAL)
    fig.poly([(94, 124 + b), (120, 124 + b), (112, 212 + b), (102, 212 + b),
              (82, 196 + b)], fill=(48, 46, 50, 255))
    # iron bands
    for yy in (146, 176):
        fig.line([(90, yy + b), (166, yy + b)], fill=(70, 64, 60, 255), width=7)
    # glowing cracks
    crack(fig, [(112, 136 + b), (124, 158 + b), (116, 182 + b), (132, 202 + b)],
          EMBER, 3)
    crack(fig, [(148, 128 + b), (142, 152 + b), (156, 174 + b)],
          mix(AMBER, EMBER, pulse), 2)
    # arms (long, knuckled)
    for side in (-1, 1):
        sx = 128 + side * 34
        hx = 128 + side * 78
        hy = 188 + b + (10 if fuse else 0)
        fig.poly([(sx - 10, 130 + b), (sx + 10, 130 + b),
                  (hx + 8, hy - 8), (hx - 10, hy - 6)], fill=(52, 50, 54, 255))
        fig.circle(hx, hy, 15, fill=CHARCOAL)
        fig.circle(hx, hy, 9, fill=(61, 58, 62, 255))
    # grate chest
    fig.ellipse(128, 168 + b, 26, 24, fill=(20, 18, 18, 255))
    for i in range(3):
        fig.line([(110 + i * 9, 150 + b), (110 + i * 9, 186 + b)],
                 fill=mix(AMBER_LO, EMBER, pulse), width=3)
    # head
    hx0, hy0 = 128, 106 + b
    fig.rrect(hx0 - 26, hy0 - 24, hx0 + 26, hy0 + 18, 10, fill=CHARCOAL)
    fig.poly([(hx0 - 26, hy0 - 12), (hx0 - 34, hy0 + 4), (hx0 - 26, hy0 + 10)],
             fill=(60, 56, 58, 255))
    fig.poly([(hx0 + 26, hy0 - 12), (hx0 + 34, hy0 + 4), (hx0 + 26, hy0 + 10)],
             fill=(60, 56, 58, 255))
    ember_eye(fig, hx0 - 11, hy0 - 2, 5, EMBER)
    ember_eye(fig, hx0 + 11, hy0 - 2, 5, EMBER)
    # fuse + sparks
    fuse_top = (hx0 + 4, hy0 - 48)
    fig.line([(hx0 + 2, hy0 - 24), (hx0 + 10, fuse_top[1] + 8),
              (hx0 + 6, fuse_top[1])], fill=(156, 134, 100, 255), width=5)
    fr = 7 + pulse * 7
    fig.circle(fuse_top[0], fuse_top[1], fr, fill=EMBER)
    fig.circle(fuse_top[0], fuse_top[1], fr * 0.55, fill=PAPER)
    if fuse:
        for k in range(4):
            a = frame * 1.7 + k * 1.57
            fig.circle(fuse_top[0] + math.cos(a) * (18 + pulse * 10),
                       fuse_top[1] - 10 - k * 6, 3 + k, fill=AMBER_HI)

    base = fig.result(W, W)
    base = finish_figure(base, outline=4, top=1.06, bottom=0.82,
                         rims=[(AMBER_HI, 0.24, 2, 0.95, 0, 0.15, 0)],
                         grain_amt=3)
    blobs = [(fuse_top[0], fuse_top[1], 26 + pulse * 18, EMBER, int(90 + 100 * pulse)),
             (128, 168 + b, 26, EMBER, int(40 + 110 * pulse)),
             (hx0 - 11, hy0 - 2, 12, EMBER, 80), (hx0 + 11, hy0 - 2, 12, EMBER, 80)]
    base.alpha_composite(glow_layer((W, W), blobs, blur=10))
    return base


# ---------------------------------------------------------------------------
# Boss 噬脉傀·赤炉 (furnace colossus)
# ---------------------------------------------------------------------------
def draw_boss(frame=0, anim="idle"):
    S = 3
    W = 768
    fig = Fig(W, W, S)
    cast = anim == "cast"
    b = [0, -4, 0, 3][frame] if not cast else [0, -6, -8, -2][frame]
    core_pulse = [0.55, 0.8, 1.0, 0.7][frame] if not cast else [0.7, 1.0, 1.0, 0.8][frame]
    fig.ellipse(384, 738, 250, 26, fill=(0, 0, 0, 70))

    # --- back chimney bone spikes (three)
    spikes = [(250, 250, 190, 78, 60), (384, 210, 150, 60, 70), (520, 246, 200, 72, 64)]
    for i, (bx, ty, tw, hw, ang) in enumerate(spikes):
        sway = math.sin(frame * 0.9 + i) * 4
        fig.poly([(bx - hw, 330 + b), (bx - tw * 0.42, ty + 40),
                  (bx - tw * 0.5 + sway, ty), (bx + tw * 0.3 + sway, ty + 10),
                  (bx + hw * 0.8, 330 + b)], fill=BASALT)
        fig.poly([(bx - hw * 0.5, 320 + b), (bx - tw * 0.3, ty + 50),
                  (bx - tw * 0.2 + sway, ty + 12), (bx + hw * 0.2, 316 + b)],
                 fill=BASALT_2)
        # ember slit along chimney
        fig.line([(bx - 6, ty + 70), (bx + 2, ty + 120), (bx - 4, 220 + b)],
                 fill=AMBER_LO, width=5)
    # smoke
    for i in range(3):
        sx = spikes[i][0] + math.sin(frame + i) * 14
        fig.ellipse(sx, spikes[i][1] - 20 - (frame % 4) * 6, 30 + i * 8, 18,
                    fill=(80, 76, 82, 60))

    # --- legs / feet
    for sx in (288, 480):
        fig.poly([(sx - 58, 620 + b), (sx + 58, 620 + b), (sx + 48, 706),
                  (sx + 76, 728), (sx - 76, 728), (sx - 46, 702)], fill=BASALT)
        fig.poly([(sx - 48, 690), (sx + 52, 690), (sx + 62, 722),
                  (sx - 66, 722)], fill=BASALT_2)
        fig.line([(sx - 40, 700), (sx - 10, 716), (sx + 30, 706)], fill=AMBER_LO, width=4)
    # --- furnace torso
    torso = [(250, 360 + b), (518, 360 + b), (560, 470 + b), (548, 610 + b),
             (492, 648 + b), (276, 648 + b), (220, 610 + b), (208, 470 + b)]
    fig.poly(torso, fill=(52, 55, 58, 255))
    fig.poly([(250, 360 + b), (384, 360 + b), (384, 648 + b), (276, 648 + b),
              (220, 610 + b), (208, 470 + b)], fill=(40, 43, 46, 255))
    # side plates
    for pts in ([(236, 400), (300, 392), (314, 468), (248, 476)],
                [(468, 392), (532, 400), (520, 476), (454, 468)],
                [(246, 512), (316, 504), (330, 596), (260, 604)],
                [(452, 504), (522, 512), (508, 604), (438, 596)]):
        fig.poly([(x, y + b) for x, y in pts], fill=(72, 72, 70, 255))
        fig.line([(pts[0][0] + 6, pts[0][1] + b + 6), (pts[1][0] - 6, pts[1][1] + b + 6)],
                 fill=(102, 101, 95, 255), width=3)
    # amber cracks
    for pts in ([(232, 380), (262, 420), (248, 470), (280, 500)],
                [(540, 390), (512, 440), (528, 500), (500, 540)],
                [(300, 620), (330, 590), (346, 620)], [(472, 620), (450, 590), (430, 622)]):
        crack(fig, [(x, y + b) for x, y in pts], AMBER, 5)
    # extra ebony-shell fractures
    for pts in ([(272, 546), (296, 566), (286, 600), (310, 616)],
                [(496, 548), (474, 570), (486, 604), (462, 618)],
                [(228, 458), (246, 484), (236, 512)],
                [(540, 462), (522, 488), (532, 520)],
                [(316, 640), (338, 624), (356, 642)],
                [(430, 642), (412, 624), (392, 644)],
                [(262, 356), (286, 372), (300, 356)],
                [(506, 358), (486, 378), (468, 360)]):
        crack(fig, [(x, y + b) for x, y in pts], AMBER, 4)
    # head horns (silhouette; head centre is 384, 300 + b)
    fig.poly([(384 - 58, 300 + b - 44), (384 - 92, 300 + b - 96), (384 - 76, 300 + b - 30)],
             fill=(78, 78, 74, 255))
    fig.poly([(384 + 58, 300 + b - 44), (384 + 92, 300 + b - 96), (384 + 76, 300 + b - 30)],
             fill=(78, 78, 74, 255))

    # --- furnace belly
    fig.ellipse(384, 512 + b, 138, 118, fill=(18, 17, 18, 255))
    fig.ellipse(384, 512 + b, 150, 130, fill=None, outline=(88, 62, 40, 255), width=10)
    # grate bars
    for i in range(5):
        xx = 384 - 96 + i * 48
        fig.line([(xx, 412 + b), (xx, 612 + b)], fill=(70, 47, 30, 255), width=12)
        fig.line([(xx - 3, 412 + b), (xx - 3, 612 + b)], fill=(122, 84, 48, 255), width=3)
    for yy in (452, 512, 572):
        fig.line([(248, yy + b), (520, yy + b)], fill=(66, 46, 30, 255), width=6)
    # core
    core_r = 44 + core_pulse * 12
    fig.circle(384, 520 + b, core_r, fill=mix(MINT_LO, AMBER, 0.3 if cast else 0.85))
    # wick: vertical lamp flame inside the furnace
    fig.poly([(384 - 26, 596 + b), (384 - 34, 528 + b), (384 - 16, 486 + b),
              (384 + 2, 508 + b), (384 + 18, 470 + b), (384 + 30, 522 + b),
              (384 + 26, 596 + b)], fill=mix(AMBER_HI, MINT_HI, 0.35 if cast else 0.6))
    fig.poly([(384 - 14, 590 + b), (384 - 18, 536 + b), (384 - 2, 512 + b),
              (384 + 10, 540 + b), (384 + 14, 590 + b)],
             fill=mix(PAPER_HI, MINT_HI, 0.4 if cast else 0.7))
    # --- shoulders + arms
    for side in (-1, 1):
        sx = 384 + side * 176
        sy = 396 + b
        fig.circle(sx, sy, 74, fill=(58, 60, 62, 255))
        fig.circle(sx, sy - 8, 58, fill=(80, 79, 74, 255))
        fig.arc(sx, sy, 70, 70, 200, 340, fill=AMBER_LO, width=6)
        # arm
        if cast:
            hx = sx + side * 30
            hy = 290 + b - 10
            ex = sx + side * 46
            ey = 356 + b
        else:
            hx = sx + side * 44
            hy = 600 + b
            ex = sx + side * 52
            ey = 500 + b
        fig.poly([(sx - 34, sy + 20), (sx + 34, sy + 20), (ex + 30, ey),
                  (hx + 34, hy), (hx - 40, hy), (ex - 34, ey)], fill=BASALT)
        fig.circle(hx, hy + 16, 44, fill=BASALT_2)
        fig.circle(hx, hy + 16, 28, fill=BASALT)
        # chain hanging from wrist
        if not cast:
            for k in range(4):
                fig.circle(hx - side * 8, hy + 66 + k * 18, 7, fill=(108, 92, 62, 255))
        # knuckle cracks
        crack(fig, [(hx - 18, hy + 12), (hx, hy + 22), (hx + 18, hy + 10)], AMBER_LO, 3)
    # --- head
    hx0, hy0 = 384, 300 + b
    fig.poly([(hx0 - 70, hy0 - 14), (hx0 - 58, hy0 - 62), (hx0 - 16, hy0 - 84),
              (hx0 + 34, hy0 - 80), (hx0 + 68, hy0 - 50), (hx0 + 62, hy0 + 10),
              (hx0 + 30, hy0 + 34), (hx0 - 34, hy0 + 30)], fill=BASALT)
    fig.poly([(hx0 - 56, hy0 - 20), (hx0 - 46, hy0 - 54), (hx0 - 8, hy0 - 70),
              (hx0 - 4, hy0 + 12), (hx0 - 34, hy0 + 8)], fill=BASALT_2)
    # furnace-crown plate
    fig.poly([(hx0 - 52, hy0 - 56), (hx0 - 30, hy0 - 96), (hx0 + 28, hy0 - 100),
              (hx0 + 52, hy0 - 58), (hx0 + 20, hy0 - 74), (hx0 - 8, hy0 - 90),
              (hx0 - 28, hy0 - 70)], fill=(58, 60, 62, 255))
    # ember slit eyes
    fig.poly([(hx0 - 42, hy0 - 18), (hx0 - 8, hy0 - 24), (hx0 - 12, hy0 - 8),
              (hx0 - 40, hy0 - 4)], fill=EMBER)
    fig.poly([(hx0 + 40, hy0 - 18), (hx0 + 8, hy0 - 24), (hx0 + 12, hy0 - 8),
              (hx0 + 38, hy0 - 4)], fill=EMBER)
    # mouth grate
    fig.rrect(hx0 - 36, hy0 + 8, hx0 + 36, hy0 + 26, 8, fill=(16, 14, 14, 255))
    for i in range(4):
        fig.line([(hx0 - 27 + i * 18, hy0 + 9), (hx0 - 27 + i * 18, hy0 + 25)],
                 fill=AMBER_LO, width=3)
    # cracks on head
    crack(fig, [(hx0 - 24, hy0 - 62), (hx0 - 36, hy0 - 30), (hx0 - 26, hy0 - 6)], AMBER, 3)
    crack(fig, [(hx0 + 26, hy0 - 66), (hx0 + 38, hy0 - 34), (hx0 + 30, hy0 + 2)], AMBER, 3)

    base = fig.result(W, W)
    base = finish_figure(base, outline=8, top=1.05, bottom=0.78,
                         rims=[(AMBER_HI, 0.55, 6, 1.0, 0, 0.2, 0), (MINT, 0.28, 4, 0.0, 0.55, 0.0, 0.55)],
                         grain_amt=4)
    blobs = [(384, 520 + b, 130, MINT if not cast else AMBER, int(70 + 90 * core_pulse)),
             (hx0 - 26, hy0 - 14, 34, EMBER, 120), (hx0 + 26, hy0 - 14, 34, EMBER, 120),
             (250, 200, 50, AMBER, 40), (520, 198, 50, AMBER, 40)]
    if cast:
        blobs += [(sx, sy, 90, AMBER, 30) for sx in (208, 560) for sy in (396,)]
    base.alpha_composite(glow_layer((W, W), blobs, blur=22))
    return base


ENEMIES = {
    "gray_nightmare": draw_gray_nightmare,
    "vein_spider": draw_vein_spider,
    "molten_lizard": draw_molten_lizard,
    "charcoal_puppet": draw_charcoal_puppet,
}
ENEMY_ANIMS = {
    "gray_nightmare": ("idle", "attack"),
    "vein_spider": ("idle", "attack"),
    "molten_lizard": ("idle", "attack"),
    "charcoal_puppet": ("idle", "fuse"),
}


def build_enemies():
    os.makedirs(OUT, exist_ok=True)
    for name, fn in ENEMIES.items():
        for anim in ENEMY_ANIMS[name]:
            sheet = Image.new("RGBA", (4 * 256, 256), (0, 0, 0, 0))
            for f in range(4):
                sheet.alpha_composite(fn(f, anim), (f * 256, 0))
            path = os.path.join(OUT, f"{name}_{anim}_4.png")
            save(sheet, path)
            print("wrote", os.path.relpath(path, ROOT))
    os.makedirs(BOSS_OUT, exist_ok=True)
    for anim in ("idle", "cast"):
        sheet = Image.new("RGBA", (2 * 768, 768), (0, 0, 0, 0))
        for f in range(2):
            sheet.alpha_composite(draw_boss(f, anim), (f * 768, 0))
        save(sheet, os.path.join(BOSS_OUT, f"boss_chilu_{anim}_2.png"))
    # portrait from idle
    boss = draw_boss(0, "idle")
    crop = boss.crop((110, 40, 658, 588)).resize((512, 512), Image.LANCZOS)
    save(crop, os.path.join(BOSS_OUT, "boss_chilu_portrait.png"))
    print("wrote boss")


def make_sheet():
    os.makedirs(WIP, exist_ok=True)
    sheet = Image.new("RGBA", (5 * 300, 2 * 300), (24, 27, 30, 255))
    for i, (name, fn) in enumerate(ENEMIES.items()):
        im = fn(0, ENEMY_ANIMS[name][0]).resize((256, 256), Image.LANCZOS)
        sheet.alpha_composite(im, (i * 300 + 22, 10))
        im2 = fn(1, ENEMY_ANIMS[name][1]).resize((256, 256), Image.LANCZOS)
        sheet.alpha_composite(im2, (i * 300 + 22, 310))
    boss = draw_boss(0, "idle").resize((576, 576), Image.LANCZOS)
    sheet.alpha_composite(boss, (4 * 300 + 12, 20))
    sheet.save(os.path.join(WIP, "wip_enemies.png"))
    print("wip enemies saved")


if __name__ == "__main__":
    build_enemies()
    make_sheet()
