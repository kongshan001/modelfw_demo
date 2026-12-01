#!/usr/bin/env python3
"""Generate the HUD icon atlas (original art, project-owned).

12 icons, 40x40 px each inside a 44x44 cell with a 2 px quality frame.
Style: silhouette first, 2 colors + 1 accent, flat toon — no reference UI copied.
Output: assets/ui/hud_icons.png  (6 columns x 2 rows = 264x88)
"""
from PIL import Image, ImageDraw

S = 4  # supersample factor
CELL = 44
COLS, ROWS = 6, 2
INK = (12, 18, 20, 200)
BONE = (201, 193, 171, 255)
TEAL = (79, 224, 194, 255)
GOLD = (200, 179, 122, 235)
DIM = (58, 70, 75, 230)
CORE = (246, 255, 253, 255)


def canvas():
    im = Image.new("RGBA", (CELL * S, CELL * S), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([2 * S, 2 * S, 41 * S, 41 * S], radius=6 * S, fill=INK)
    d.rounded_rectangle([2 * S, 2 * S, 41 * S, 41 * S], radius=6 * S, outline=(58, 70, 75, 255), width=1 * S)
    d.rounded_rectangle([4 * S, 4 * S, 39 * S, 39 * S], radius=4 * S, outline=GOLD, width=2 * S)
    return im, d


def sword(d, cx=22, cy=22, long=False, color=CORE, edge=TEAL):
    L = 20 if long else 14
    w = 3 if long else 2
    d.polygon([(cx - w, cy + 8), (cx + w, cy + 8), (cx + w, cy - L), (cx, cy - L - 4), (cx - w, cy - L)], fill=color)
    d.line([(cx + w, cy + 6), (cx + w, cy - L)], fill=edge, width=1)
    d.line([(cx - 7, cy + 8), (cx + 7, cy + 8)], fill=GOLD, width=2)
    d.line([(cx, cy + 9), (cx, cy + 15)], fill=BONE, width=2)
    if long:
        d.line([(cx - 7, cy - 2), (cx + 7, cy - 2)], fill=GOLD, width=1)


def icon_light(d):
    sword(d)


def icon_heavy(d):
    sword(d, long=True)


def icon_roll(d):
    d.arc([8, 8, 36, 36], 35, 300, fill=TEAL, width=3)
    d.polygon([(33, 7), (38, 13), (31, 15)], fill=TEAL)
    d.ellipse([17, 16, 25, 24], fill=BONE)
    d.line([(21, 24), (21, 32)], fill=BONE, width=3)
    d.line([(14, 28), (28, 28)], fill=GOLD, width=2)


def icon_block(d):
    d.polygon([(22, 7), (34, 12), (32, 28), (22, 36), (12, 28), (10, 12)], fill=DIM, outline=BONE)
    d.polygon([(22, 11), (30, 15), (29, 26), (22, 32), (15, 26), (14, 15)], fill=INK)
    d.line([(22, 16), (22, 26)], fill=GOLD, width=2)
    d.line([(17, 21), (27, 21)], fill=TEAL, width=2)


def icon_execute(d):
    d.ellipse([13, 10, 31, 26], fill=BONE)
    d.rectangle([17, 24, 27, 29], fill=BONE)
    d.ellipse([17, 16, 20, 20], fill=INK)
    d.ellipse([24, 16, 27, 20], fill=INK)
    d.line([(22, 4), (22, 12)], fill=CORE, width=3)
    d.polygon([(18, 4), (26, 4), (22, 0)], fill=TEAL)


def icon_flask(d):
    d.line([(19, 8), (25, 8)], fill=GOLD, width=2)
    d.line([(22, 8), (22, 15)], fill=BONE, width=2)
    d.polygon([(22, 15), (12, 33), (32, 33)], fill=DIM, outline=BONE)
    d.polygon([(22, 22), (16, 31), (28, 31)], fill=TEAL)
    d.ellipse([20, 26, 24, 30], fill=CORE)


def icon_lock(d):
    for x0, y0, sx, sy in [(9, 9, 1, 1), (35, 9, -1, 1), (9, 35, 1, -1), (35, 35, -1, -1)]:
        d.line([(x0, y0), (x0 + 8 * sx, y0)], fill=TEAL, width=2)
        d.line([(x0, y0), (x0, y0 + 8 * sy)], fill=TEAL, width=2)
    d.ellipse([19, 19, 25, 25], fill=GOLD)
    d.ellipse([21, 21, 23, 23], fill=INK)


def icon_sprint(d):
    for i, x in enumerate([11, 20, 29]):
        d.line([(x, 20), (x + 9, 12)], fill=TEAL if i == 1 else BONE, width=4)
        d.line([(x, 29), (x + 9, 21)], fill=TEAL if i == 1 else BONE, width=4)
    d.ellipse([6, 30, 37, 36], fill=(79, 224, 194, 90))


def icon_pause(d):
    d.rounded_rectangle([15, 10, 20, 32], radius=1, fill=BONE)
    d.rounded_rectangle([24, 10, 29, 32], radius=1, fill=BONE)


def icon_hp(d):
    d.pieslice([10, 11, 23, 24], 180, 360, fill=(200, 82, 74, 255))
    d.pieslice([21, 11, 34, 24], 180, 360, fill=(200, 82, 74, 255))
    d.polygon([(10, 17), (34, 17), (22, 34)], fill=(200, 82, 74, 255))
    d.line([(22, 13), (22, 20)], fill=GOLD, width=2)
    d.line([(18, 17), (26, 17)], fill=GOLD, width=2)


def icon_stamina(d):
    d.polygon([(24, 6), (12, 23), (21, 23), (18, 36), (31, 18), (22, 18)], fill=GOLD, outline=TEAL)


def icon_wave(d):
    for i, y in enumerate([14, 22, 30]):
        d.arc([8, y - 5, 26, y + 5], 200, 340, fill=TEAL if i == 1 else BONE, width=2)
        d.arc([18, y - 5, 36, y + 5], 20, 160, fill=TEAL if i == 1 else BONE, width=2)
    for x in [14, 22, 30]:
        d.ellipse([x - 1, 32, x + 1, 34], fill=GOLD)


ICONS = [
    icon_light, icon_heavy, icon_roll, icon_block,
    icon_execute, icon_flask, icon_lock, icon_sprint,
    icon_pause, icon_hp, icon_stamina, icon_wave,
]


def main():
    atlas = Image.new("RGBA", (CELL * COLS, CELL * ROWS), (0, 0, 0, 0))
    for idx, fn in enumerate(ICONS):
        frame, _ = canvas()
        icon = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        fn(ImageDraw.Draw(icon))
        icon = icon.resize((CELL * S, CELL * S), Image.LANCZOS)
        frame.alpha_composite(icon)
        frame = frame.resize((CELL, CELL), Image.LANCZOS)
        atlas.alpha_composite(frame, ((idx % COLS) * CELL, (idx // COLS) * CELL))
    atlas.save("assets/ui/hud_icons.png")
    print("wrote assets/ui/hud_icons.png", atlas.size)

    # 9-patch 面板：外金线 α0.5 + 内发丝线 #3a464b + 黑玻璃 #0c1214 α0.72
    panel = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    pd = ImageDraw.Draw(panel)
    pd.rounded_rectangle([0, 0, 31, 31], radius=6, fill=(12, 18, 20, 184), outline=(200, 179, 122, 128), width=1)
    pd.rounded_rectangle([1, 1, 30, 30], radius=5, outline=(58, 70, 75, 255), width=1)
    panel.save("assets/ui/panel_glass.png")
    print("wrote assets/ui/panel_glass.png", panel.size)


if __name__ == "__main__":
    main()
