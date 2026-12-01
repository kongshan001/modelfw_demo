#!/usr/bin/env python3
"""Original concept sheets for the T-20261201-010 Tripo asset proposal.

Draws four candidates in the project's "暖光手绘玩具箱" language:
  01 grilled whole fish on a serving board
  02 baker's display set (bread / tart / cheese on a board)
  03 dried herb bundle
  04 egg basket

Outputs (all original, no reference-game material):
  concept_01_grilled_fish.png ... concept_04_egg_basket.png  (FRONT / SIDE / BACK)
  tripo_input_01_grilled_fish.png / tripo_input_02_display_set.png (1024² white-bg)
  contact_sheet.png

No Tripo API is called here; these are only the original reference images that
would be fed to image-to-3D after user approval.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

OUT = os.path.dirname(os.path.abspath(__file__))
S = 2  # supersample factor
W, H = 1600, 960

INK = "#3d2b1c"
PAPER = "#f4ead2"
PANEL = "#fbf4e2"
PANEL_LINE = "#c9b68d"
MUTED = "#6f5a44"


def font(size, bold=False):
    # PingFang covers Latin + CJK; used only to render the internal concept sheets.
    for p in ("/System/Library/Fonts/PingFang.ttc",
              "/System/Library/Fonts/Supplemental/Arial Unicode.ttf",
              "/System/Library/Fonts/Helvetica.ttc"):
        try:
            return ImageFont.truetype(p, size)
        except Exception:
            continue
    return ImageFont.load_default()


def arc(d, box, start, end, fill, width=4):
    d.arc([box[0] * S, box[1] * S, box[2] * S, box[3] * S], start, end,
          fill=fill, width=width * S)


def new_sheet():
    im = Image.new("RGB", (W * S, H * S), PAPER)
    d = ImageDraw.Draw(im)
    # three panels
    margin, gap, top = 40, 24, 120
    pw = (W - margin * 2 - gap * 2) // 3
    ph = H - top - 40
    for i, label in enumerate(("FRONT", "SIDE", "BACK")):
        x = margin + i * (pw + gap)
        d.rounded_rectangle([x * S, top * S, (x + pw) * S, (top + ph) * S],
                            radius=18 * S, fill=PANEL, outline=PANEL_LINE, width=2 * S)
        d.text(((x + 20) * S, (top + 14) * S), label, font=font(22 * S, True), fill=MUTED)
    return im, d, (margin, gap, top, pw, ph)


def finish_sheet(im, d, title, subtitle, palette, note, path):
    d.text((40 * S, 26 * S), title, font=font(40 * S, True), fill=INK,
           stroke_width=S)
    d.text((40 * S, 78 * S), subtitle, font=font(20 * S), fill=MUTED)
    # palette swatches bottom-right of the header
    x0 = W - 40 - len(palette) * 46
    for i, c in enumerate(palette):
        x = x0 + i * 46
        d.rounded_rectangle([x * S, 40 * S, (x + 34) * S, 74 * S], radius=8 * S,
                            fill=c, outline=INK, width=2 * S)
    # footnote
    d.text((40 * S, (H - 34) * S), note, font=font(18 * S), fill=MUTED)
    im = im.resize((W, H), Image.LANCZOS)
    im.save(path)
    print("wrote", path)


def bez(p0, p1, p2, p3, n=24):
    out = []
    for i in range(n + 1):
        t = i / n
        mt = 1 - t
        x = (mt ** 3) * p0[0] + 3 * (mt ** 2) * t * p1[0] + 3 * mt * t * t * p2[0] + t ** 3 * p3[0]
        y = (mt ** 3) * p0[1] + 3 * (mt ** 2) * t * p1[1] + 3 * mt * t * t * p2[1] + t ** 3 * p3[1]
        out.append((x, y))
    return out


def s_pts(pts, ox, oy, scale=1.0):
    return [((x + ox) * S * scale, (y + oy) * S * scale) for x, y in pts]


def poly(d, pts, fill, outline=INK, width=5):
    d.polygon(s_pts(pts, 0, 0), fill=fill)
    if outline:
        d.line(s_pts(pts + [pts[0]], 0, 0), fill=outline, width=width * S, joint="curve")


def ellipse(d, box, fill, outline=INK, width=5):
    d.ellipse([box[0] * S, box[1] * S, box[2] * S, box[3] * S], fill=fill,
              outline=outline, width=width * S)


def line(d, pts, fill, width=4):
    d.line(s_pts(pts, 0, 0), fill=fill, width=width * S, joint="curve")


def rrect(d, box, r, fill, outline=INK, width=5):
    d.rounded_rectangle([box[0] * S, box[1] * S, box[2] * S, box[3] * S],
                        radius=r * S, fill=fill, outline=outline, width=width * S)


def arrow_dim(d, x1, y1, x2, y2, text):
    line(d, [(x1, y1), (x2, y2)], MUTED, 2)
    for x, y in ((x1, y1), (x2, y2)):
        line(d, [(x - 5, y - 5), (x + 5, y + 5)], MUTED, 2)
        line(d, [(x - 5, y + 5), (x + 5, y - 5)], MUTED, 2)
    d.text(((min(x1, x2) + 6) * S, (min(y1, y2) - 26) * S), text,
           font=font(18 * S), fill=MUTED)


# ---------------------------------------------------------------- candidate 01
def fish_body(cx, cy, L, Hh):
    nose = (cx - L * 0.5, cy)
    tail_t = (cx + L * 0.44, cy - Hh * 0.16)
    tail_b = (cx + L * 0.40, cy + Hh * 0.30)
    top = bez(nose, (cx - L * 0.30, cy - Hh * 0.62), (cx + L * 0.12, cy - Hh * 0.62), tail_t)
    bottom = bez(tail_b, (cx + L * 0.05, cy + Hh * 0.52), (cx - L * 0.28, cy + Hh * 0.55), nose)
    return top + bottom[1:]


def draw_fish(d, cx, cy, L, Hh, view="side"):
    body_c = "#8fb7c4"
    belly_c = "#d7e6e4"
    fin_c = "#6f96a8"
    dark = "#5d8192"
    if view in ("side", "front34"):
        # tail fin behind body
        tx = cx + L * 0.42
        poly(d, [(tx, cy), (tx + L * 0.26, cy - Hh * 0.42), (tx + L * 0.18, cy),
                 (tx + L * 0.26, cy + Hh * 0.42)], fin_c)
        pts = fish_body(cx, cy, L, Hh)
        poly(d, pts, belly_c, outline=None)
        # upper half in the back colour, bounded by the mid line
        top_half = bez((cx - L * 0.5, cy), (cx - L * 0.30, cy - Hh * 0.62),
                       (cx + L * 0.12, cy - Hh * 0.62), (cx + L * 0.44, cy - Hh * 0.16))
        top_half += [(cx + L * 0.44, cy + Hh * 0.02), (cx - L * 0.5, cy + Hh * 0.02)]
        poly(d, top_half, body_c, outline=None)
        poly(d, pts, None)
        # dorsal fin
        poly(d, [(cx - L * 0.12, cy - Hh * 0.46), (cx + L * 0.02, cy - Hh * 0.80),
                 (cx + L * 0.18, cy - Hh * 0.40)], fin_c)
        # pectoral fin
        poly(d, [(cx - L * 0.08, cy + Hh * 0.10), (cx - L * 0.18, cy + Hh * 0.34),
                 (cx + L * 0.02, cy + Hh * 0.28)], fin_c)
        # gill
        line(d, [(cx - L * 0.28, cy - Hh * 0.28), (cx - L * 0.22, cy),
                 (cx - L * 0.28, cy + Hh * 0.26)], dark, 4)
        # grill marks
        for i in range(4):
            gx = cx - L * 0.12 + i * L * 0.13
            line(d, [(gx, cy - Hh * 0.34), (gx + L * 0.05, cy + Hh * 0.34)], "#7a4a2c", 6)
        # eye + mouth
        ellipse(d, (cx - L * 0.40, cy - Hh * 0.16, cx - L * 0.31, cy - Hh * 0.05),
                "#f7f1e0", INK, 3)
        ellipse(d, (cx - L * 0.372, cy - Hh * 0.125, cx - L * 0.345, cy - Hh * 0.085),
                INK, None, 0)
        line(d, [(cx - L * 0.49, cy + Hh * 0.05), (cx - L * 0.42, cy + Hh * 0.10)], INK, 4)
        # herb sprigs
        for dy, ang in ((-0.30, -18), (0.22, 14)):
            bx = cx + L * 0.08
            by = cy + dy * Hh
            ex = bx + L * 0.20
            ey = by + Hh * 0.06 + ang * 0.01
            line(d, [(bx, by), (ex, ey)], "#5d7a35", 4)
            for k in range(3):
                t = 0.35 + k * 0.22
                lx = bx + (ex - bx) * t
                ly = by + (ey - by) * t
                ellipse(d, (lx - 9, ly - 6, lx + 9, ly + 6), "#87a24c", "#3d2b1c", 2)
    elif view == "front":
        # head-on: round body, tail peeking above
        poly(d, [(cx - 10, cy - Hh * 0.55), (cx + 10, cy - Hh * 1.05),
                 (cx + 34, cy - Hh * 0.52)], fin_c)
        ellipse(d, (cx - Hh * 0.46, cy - Hh * 0.55, cx + Hh * 0.46, cy + Hh * 0.52), body_c)
        ellipse(d, (cx - Hh * 0.30, cy - Hh * 0.10, cx + Hh * 0.30, cy + Hh * 0.48), belly_c,
                INK, 3)
        # side fins
        poly(d, [(cx - Hh * 0.44, cy - Hh * 0.02), (cx - Hh * 0.70, cy + Hh * 0.20),
                 (cx - Hh * 0.36, cy + Hh * 0.26)], fin_c)
        poly(d, [(cx + Hh * 0.44, cy - Hh * 0.02), (cx + Hh * 0.70, cy + Hh * 0.20),
                 (cx + Hh * 0.36, cy + Hh * 0.26)], fin_c)
        # eyes both sides
        for sx in (-1, 1):
            ellipse(d, (cx + sx * Hh * 0.22 - 12, cy - Hh * 0.32 - 12,
                        cx + sx * Hh * 0.22 + 12, cy - Hh * 0.32 + 12), "#f7f1e0", INK, 3)
            ellipse(d, (cx + sx * Hh * 0.22 - 5, cy - Hh * 0.32 - 5,
                        cx + sx * Hh * 0.22 + 5, cy - Hh * 0.32 + 5), INK, None, 0)
        ellipse(d, (cx - 10, cy + Hh * 0.12, cx + 10, cy + Hh * 0.22), "#7a4a2c", INK, 3)
    else:  # back: tail-on, caudal fin nearest the camera
        ellipse(d, (cx - Hh * 0.34, cy - Hh * 0.52, cx + Hh * 0.34, cy + Hh * 0.52),
                body_c)
        poly(d, [(cx, cy - Hh * 0.10), (cx - Hh * 0.30, cy - Hh * 0.95),
                 (cx + Hh * 0.30, cy - Hh * 0.95), (cx, cy - Hh * 0.55),
                 (cx + Hh * 0.30, cy + Hh * 0.95), (cx - Hh * 0.30, cy + Hh * 0.95),
                 (cx, cy + Hh * 0.10)], fin_c)
        line(d, [(cx, cy - Hh * 0.08), (cx, cy + Hh * 0.08)], dark, 4)


def draw_board(d, cx, cy, w, h, thick=22):
    rrect(d, (cx - w / 2, cy, cx + w / 2, cy + thick), 10, "#8a5a38")
    rrect(d, (cx - w / 2 + 6, cy - h, cx + w / 2 - 6, cy + 4), 16, "#a8744a")
    for i in range(3):
        x = cx - w * 0.30 + i * w * 0.30
        line(d, [(x, cy - h + 10), (x, cy + 2)], "#8a5a38", 2)
    ellipse(d, (cx + w * 0.30, cy + 8, cx + w * 0.30 + 16, cy + 16), "#6b4526", INK, 2)


def sheet_01():
    im, d, (margin, gap, top, pw, ph) = new_sheet()
    cx = [margin + i * (pw + gap) + pw / 2 for i in range(3)]
    cy = top + ph * 0.55
    L, Hh = 330, 150

    # FRONT: low 3/4 head-on view
    draw_board(d, cx[0], cy + 150, 360, 44)
    draw_fish(d, cx[0], cy + 10, L * 0.82, Hh * 1.05, "front")
    arrow_dim(d, cx[0] - 150, cy + 205, cx[0] + 150, cy + 205, "board 0.56 m")

    # SIDE
    draw_board(d, cx[1], cy + 150, 430, 48)
    draw_fish(d, cx[1], cy + 15, L, Hh, "side")
    arrow_dim(d, cx[1] - 170, cy + 210, cx[1] + 170, cy + 210, "fish 0.46 m")

    # BACK
    draw_board(d, cx[2], cy + 150, 360, 44)
    draw_fish(d, cx[2], cy + 10, L * 0.82, Hh * 1.05, "back")

    finish_sheet(im, d,
                 "C1 · 香草烤鱼（整鱼 + 木盘）",
                 "Original concept · grilled whole fish · FRONT / SIDE / BACK",
                 ["#8fb7c4", "#6f96a8", "#8a5a38", "#87a24c"],
                 "Project-owned concept (PIL, T-010). Tripo input: side/3-4 view, 1024², subject 75–85%, plain bg. Target ≤3k tris after retopo.",
                 os.path.join(OUT, "concept_01_grilled_fish.png"))


# ---------------------------------------------------------------- candidate 02
def draw_loaf(d, cx, cy, w=150, h=78):
    pts = bez((cx - w / 2, cy), (cx - w * 0.40, cy - h * 1.30),
              (cx + w * 0.30, cy - h * 1.30), (cx + w / 2, cy), 24)
    pts += bez((cx + w / 2, cy), (cx + w * 0.32, cy + h * 0.28),
               (cx - w * 0.32, cy + h * 0.28), (cx - w / 2, cy), 16)[1:]
    poly(d, pts, "#c48a4c")
    for i in range(3):
        sx = cx - w * 0.24 + i * w * 0.24
        line(d, [(sx - 12, cy - h * 0.72), (sx + 10, cy - h * 0.30)], "#9a6436", 7)
        line(d, [(sx - 8, cy - h * 0.70), (sx + 7, cy - h * 0.36)], "#e0b878", 3)
    line(d, [(cx - w * 0.42, cy - h * 0.02), (cx + w * 0.42, cy - h * 0.02)], "#a8744a", 3)


def draw_tart(d, cx, cy, r=78):
    ellipse(d, (cx - r, cy - r * 0.62, cx + r, cy + r * 0.62), "#d9a441")
    ellipse(d, (cx - r * 0.78, cy - r * 0.46, cx + r * 0.78, cy + r * 0.46), "#b0503a", INK, 3)
    for i in range(4):
        x = cx - r * 0.55 + i * r * 0.37
        line(d, [(x, cy - r * 0.40), (x + r * 0.25, cy + r * 0.38)], "#e8c98a", 6)
    for a in range(0, 360, 60):
        x = cx + r * 0.45 * math.cos(math.radians(a))
        y = cy + r * 0.28 * math.sin(math.radians(a))
        ellipse(d, (x - 5, y - 4, x + 5, y + 4), "#e8c98a", None, 0)


def draw_cheese(d, cx, cy, w=120, h=86):
    poly(d, [(cx - w / 2, cy), (cx + w * 0.10, cy - h * 0.55), (cx + w / 2, cy - h * 0.10),
             (cx + w / 2, cy + h * 0.22), (cx - w / 2, cy + h * 0.30)], "#e6c070")
    poly(d, [(cx + w * 0.10, cy - h * 0.55), (cx + w / 2, cy - h * 0.10),
             (cx + w / 2, cy + h * 0.22), (cx + w * 0.10, cy + h * 0.18)], "#d4a94f")
    for x, y, rr in ((cx - w * 0.18, cy + 6, 9), (cx + w * 0.05, cy - 14, 7),
                     (cx + w * 0.22, cy + 12, 6)):
        ellipse(d, (x - rr, y - rr, x + rr, y + rr), "#c99a3f", None, 0)


def draw_display(d, cx, cy, view="front34"):
    w = 300 if view == "side" else 430
    rrect(d, (cx - w / 2, cy + 120, cx + w / 2, cy + 152), 10, "#8a5a38")
    rrect(d, (cx - w / 2 + 8, cy - 4, cx + w / 2 - 8, cy + 126), 14, "#a8744a")
    for i in range(3):
        x = cx - w * 0.30 + i * w * 0.30
        line(d, [(x, cy + 2), (x, cy + 124)], "#8a5a38", 2)
    if view == "front34":
        draw_tart(d, cx - w * 0.26, cy + 82, 74)
        draw_loaf(d, cx + w * 0.08, cy + 78, 168, 82)
        draw_cheese(d, cx + w * 0.33, cy + 108, 128, 82)
        # jam jar
        rrect(d, (cx - w * 0.45, cy + 30, cx - w * 0.45 + 44, cy + 90), 8, "#c8564a")
        rrect(d, (cx - w * 0.45 - 4, cy + 22, cx - w * 0.45 + 48, cy + 36), 6, "#e8dcc0")
    elif view == "side":
        draw_tart(d, cx - w * 0.26, cy + 82, 70)
        draw_loaf(d, cx + w * 0.05, cy + 80, 160, 74)
        draw_cheese(d, cx + w * 0.33, cy + 108, 120, 78)
        rrect(d, (cx - w * 0.45, cy + 38, cx - w * 0.45 + 42, cy + 90), 8, "#c8564a")
    else:  # back
        draw_tart(d, cx - w * 0.26, cy + 82, 70)
        draw_loaf(d, cx + w * 0.06, cy + 80, 160, 74)
        draw_cheese(d, cx + w * 0.33, cy + 108, 120, 78)
        rrect(d, (cx - w * 0.45, cy + 38, cx - w * 0.45 + 42, cy + 90), 8, "#b0503a")
        line(d, [(cx - w * 0.44, cy + 60), (cx - w * 0.44 + 40, cy + 60)], "#8a3a2a", 2)


def sheet_02():
    im, d, (margin, gap, top, pw, ph) = new_sheet()
    cx = [margin + i * (pw + gap) + pw / 2 for i in range(3)]
    cy = top + ph * 0.52
    for i, view in enumerate(("front34", "side", "back")):
        draw_display(d, cx[i], cy - 20, view)
    arrow_dim(d, cx[1] - 200, cy + 210, cx[1] + 200, cy + 210, "board 0.55 × 0.30 m")
    finish_sheet(im, d,
                 "C2 · 面包 / 挞 / 奶酪展示组（单板）",
                 "Original concept · baker's display set · one connected platter",
                 ["#c48a4c", "#d9a441", "#e6c070", "#a8744a"],
                 "Project-owned concept (PIL, T-010). Items touch one board = single image-to-3D object; flag fusion risk at contacts. Target ≤3k tris after retopo.",
                 os.path.join(OUT, "concept_02_food_display_set.png"))


# ---------------------------------------------------------------- candidate 03
def draw_herb(d, cx, cy, view="front"):
    top_y = cy - 190
    knot_y = cy - 120
    # twine loop, connected down to the knot (ink outline + rope colour)
    arc(d, (cx - 34, top_y - 30, cx + 34, top_y + 34), 200, 340, INK, 8)
    arc(d, (cx - 34, top_y - 30, cx + 34, top_y + 34), 200, 340, "#b99a6a", 4)
    line(d, [(cx - 32, top_y + 14), (cx - 22, knot_y - 4)], INK, 8)
    line(d, [(cx + 32, top_y + 14), (cx + 22, knot_y - 4)], INK, 8)
    line(d, [(cx - 32, top_y + 14), (cx - 22, knot_y - 4)], "#b99a6a", 4)
    line(d, [(cx + 32, top_y + 14), (cx + 22, knot_y - 4)], "#b99a6a", 4)
    # stems fan
    spread = 100 if view != "side" else 44
    for i in range(7):
        t = i / 6
        sx = cx + (t - 0.5) * spread * 2
        tx = cx + (t - 0.5) * (spread * 1.7)
        ty = cy + 150 - abs(t - 0.5) * 60
        line(d, [(cx, knot_y), (sx * 0.65 + cx * 0.35, cy + 4), (tx, ty)], "#6f8a3f", 4)
        # leaf clusters along each stem
        for k in range(3):
            u = 0.30 + k * 0.26
            lx = cx + (tx - cx) * u
            ly = knot_y + (ty - knot_y) * u
            rx = 26 if view != "side" else 14
            ellipse(d, (lx - rx, ly - 12, lx + rx, ly + 12), "#87a24c", INK, 2)
            line(d, [(lx - rx + 4, ly), (lx + rx - 4, ly)], "#5d7a35", 2)
    # twine wrap at knot
    line(d, [(cx - 22, knot_y - 4), (cx + 22, knot_y - 4)], "#b99a6a", 8)
    line(d, [(cx - 22, knot_y + 10), (cx + 22, knot_y + 10)], "#b99a6a", 8)
    # label tag
    rrect(d, (cx + 26, knot_y + 2, cx + 86, knot_y + 40), 4, "#e8dcc0")
    line(d, [(cx + 40, knot_y + 16), (cx + 72, knot_y + 16)], "#6f5a44", 2)
    line(d, [(cx + 40, knot_y + 26), (cx + 66, knot_y + 26)], "#6f5a44", 2)


def sheet_03():
    im, d, (margin, gap, top, pw, ph) = new_sheet()
    cx = [margin + i * (pw + gap) + pw / 2 for i in range(3)]
    cy = top + ph * 0.54
    for i, view in enumerate(("front", "side", "back")):
        draw_herb(d, cx[i], cy, view)
    arrow_dim(d, cx[0] - 90, cy + 195, cx[0] + 90, cy + 195, "0.34 m")
    finish_sheet(im, d,
                 "C3 · 干香草束（晾晒架）",
                 "Original concept · dried herb bundle with twine · FRONT / SIDE / BACK",
                 ["#6f8a3f", "#87a24c", "#b99a6a"],
                 "Project-owned concept (PIL, T-010). Optional candidate: thin stems/leaves are Tripo's weak spot; validate at 360° or skip. Target ≤1.5k tris.",
                 os.path.join(OUT, "concept_03_herb_bundle.png"))


# ---------------------------------------------------------------- candidate 04
def draw_basket(d, cx, cy, view="front"):
    w = 250 if view != "side" else 120
    body_top = cy - 30
    body_bot = cy + 118
    # body trapezoid
    poly(d, [(cx - w / 2, body_top), (cx + w / 2, body_top),
             (cx + w * 0.40, body_bot), (cx - w * 0.40, body_bot)], "#b98a4e")
    # weave
    for i in range(4):
        y = body_top + 18 + i * 26
        line(d, [(cx - w * 0.47 + i * 4, y), (cx + w * 0.47 - i * 4, y)], "#8a6434", 4)
    for i in range(9):
        x = cx - w * 0.44 + i * (w * 0.88 / 8)
        line(d, [(x, body_top + 6), (x + (x - cx) * 0.10, body_bot - 4)], "#8a6434", 3)
    # rim
    ellipse(d, (cx - w / 2 - 10, body_top - 22, cx + w / 2 + 10, body_top + 22), "#a06e3c")
    ellipse(d, (cx - w / 2 + 2, body_top - 14, cx + w / 2 - 2, body_top + 12), "#6b4526", INK, 3)
    # eggs
    eggs = [(-0.30, -26, 0), (-0.10, -34, 1), (0.12, -32, 2), (0.30, -24, 3), (0.0, -14, 4)]
    if view == "side":
        eggs = [(-0.18, -28, 0), (0.14, -26, 1)]
    for ex, ey, k in eggs:
        x = cx + ex * w
        y = body_top + ey
        ellipse(d, (x - 26, y - 30, x + 26, y + 18), "#f2e3c2")
        ellipse(d, (x - 18, y - 22, x - 2, y - 8), "#fbf4e2", None, 0)
    # straw + handle
    for i in range(6):
        x = cx - w * 0.42 + i * w * 0.16
        line(d, [(x, body_top - 6), (x + 10, body_top + 6)], "#d9b770", 3)
    arc(d, (cx - w * 0.42, body_top - 150, cx + w * 0.42, body_top + 40), 190, 350, INK, 8)
    arc(d, (cx - w * 0.36, body_top - 142, cx + w * 0.36, body_top + 32), 190, 350,
        "#a06e3c", 5)


def sheet_04():
    im, d, (margin, gap, top, pw, ph) = new_sheet()
    cx = [margin + i * (pw + gap) + pw / 2 for i in range(3)]
    cy = top + ph * 0.55
    for i, view in enumerate(("front", "side", "back")):
        draw_basket(d, cx[i], cy, view)
    arrow_dim(d, cx[1] - 70, cy + 200, cx[1] + 70, cy + 200, "0.26 m")
    finish_sheet(im, d,
                 "C4 · 鸡蛋篮（草编篮 + 6 蛋）",
                 "Original concept · egg basket · FRONT / SIDE / BACK",
                 ["#b98a4e", "#d9b770", "#f2e3c2"],
                 "Project-owned concept (PIL, T-010). Optional: eggs are Tripo-friendly; weave may fuse into texture. Target ≤2k tris.",
                 os.path.join(OUT, "concept_04_egg_basket.png"))


# ---------------------------------------------------------------- Tripo inputs
def make_input(path, draw_fn):
    im = Image.new("RGB", (1024, 1024), "#ffffff")
    d = ImageDraw.Draw(im)
    draw_fn(d)
    im.save(path)
    print("wrote", path)


def input_fish():
    # one object per image: fish only (the serving board stays procedural in InnMesh)
    tmp = Image.new("RGB", (1024 * S, 1024 * S), "#ffffff")
    td = ImageDraw.Draw(tmp)
    draw_fish(td, 512, 520, 680, 300, "front34")
    im = tmp.resize((1024, 1024), Image.LANCZOS)
    im.save(os.path.join(OUT, "tripo_input_01_grilled_fish.png"))
    print("wrote", os.path.join(OUT, "tripo_input_01_grilled_fish.png"))


def input_display():
    # 600² composition upscaled to 1024 so the subject fills ~72% of the width
    tmp = Image.new("RGB", (600 * S, 600 * S), "#ffffff")
    td = ImageDraw.Draw(tmp)
    draw_display(td, 300, 180, "front34")
    im = tmp.resize((1024, 1024), Image.LANCZOS)
    im.save(os.path.join(OUT, "tripo_input_02_display_set.png"))
    print("wrote", os.path.join(OUT, "tripo_input_02_display_set.png"))


def contact_sheet():
    files = ["concept_01_grilled_fish.png", "concept_02_food_display_set.png",
             "concept_03_herb_bundle.png", "concept_04_egg_basket.png"]
    cells = [Image.open(os.path.join(OUT, f)).resize((780, 468), Image.LANCZOS) for f in files]
    sheet = Image.new("RGB", (1600, 976), PAPER)
    for i, cell in enumerate(cells):
        x = 10 + (i % 2) * 790
        y = 10 + (i // 2) * 483
        sheet.paste(cell, (x, y))
    sheet.save(os.path.join(OUT, "contact_sheet.png"))
    print("wrote", os.path.join(OUT, "contact_sheet.png"))


if __name__ == "__main__":
    sheet_01()
    sheet_02()
    sheet_03()
    sheet_04()
    input_fish()
    input_display()
    contact_sheet()
