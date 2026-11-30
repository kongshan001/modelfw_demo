"""《拾烬行 · 回焰坪》原创程序化美术 · 绘制工具包.

All pixels are generated from primitives in this repository (Pillow + NumPy).
No reference-game art, UI, characters, logos or palettes are sampled.
Palette follows docs/design/cultivation-sect-hub-brief.md §7.2 (paper/ink/
celadon tile/vermilion/dawn), extended with shading steps.
"""
from __future__ import annotations

import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

# ---------------------------------------------------------------------------
# palette (§7.2 + shading steps)
# ---------------------------------------------------------------------------
INK = (28, 36, 34, 255)
INK_DEEP = (17, 23, 22, 255)
INK_TEAL = (33, 52, 47, 255)
INK_SOFT = (46, 62, 57, 255)
OUTLINE = (26, 42, 38, 255)

PAPER = (239, 230, 210, 255)
PAPER_HI = (250, 245, 231, 255)
PAPER_LO = (216, 201, 174, 255)
OLD_PAPER = (198, 180, 152, 255)

TILE = (62, 122, 110, 255)
TILE_HI = (97, 154, 140, 255)
TILE_LO = (44, 88, 80, 255)
TILE_DEEP = (29, 61, 57, 255)
JADE = (143, 183, 168, 255)
JADE_HI = (188, 216, 203, 255)
JADE_DEEP = (84, 131, 115, 255)
JADE_DARK = (58, 96, 84, 255)

VERMILION = (168, 69, 47, 255)
VERMILION_HI = (201, 96, 67, 255)
VERMILION_LO = (128, 48, 34, 255)
VERMILION_DEEP = (97, 35, 25, 255)

EMBER = (200, 75, 49, 255)
EMBER_HI = (236, 118, 70, 255)
GOLD = (217, 164, 65, 255)
GOLD_HI = (247, 209, 133, 255)
GOLD_LO = (158, 108, 38, 255)
GOLD_DEEP = (112, 74, 26, 255)
DAWN = (242, 201, 138, 255)
DAWN_HI = (255, 232, 184, 255)

STONE = (201, 192, 172, 255)
STONE_HI = (228, 221, 204, 255)
STONE_LO = (163, 152, 132, 255)
STONE_DEEP = (126, 117, 101, 255)

MOSS = (110, 139, 87, 255)
MOSS_HI = (150, 174, 119, 255)
MOSS_LO = (74, 97, 62, 255)
LEAF = (128, 148, 96, 255)
LEAF_HI = (174, 187, 126, 255)
LEAF_GOLD = (198, 165, 94, 255)

WATER = (127, 184, 173, 255)
WATER_HI = (182, 222, 210, 255)
WATER_LO = (66, 124, 118, 255)
WATER_DEEP = (39, 84, 82, 255)

MIST = (199, 216, 210, 255)
MIST_HI = (228, 238, 232, 255)
SKY_TOP = (138, 176, 168, 255)
SKY_MID = (198, 218, 207, 255)
SKY_LOW = (244, 224, 186, 255)

BRONZE = (140, 101, 61, 255)
BRONZE_HI = (181, 140, 88, 255)
BRONZE_LO = (96, 68, 43, 255)
WOOD = (111, 74, 52, 255)
WOOD_HI = (152, 109, 76, 255)
WOOD_LO = (78, 51, 37, 255)
SOIL = (96, 79, 62, 255)
SOIL_HI = (126, 104, 80, 255)

SKIN = (246, 214, 184, 255)
SKIN_SH = (221, 177, 148, 255)
BLUSH = (234, 152, 130, 255)
HAIR = (38, 45, 48, 255)
HAIR_HI = (66, 78, 80, 255)

WHITE = (255, 255, 255, 255)
BLACK = (0, 0, 0, 255)


def rgba(c, a):
    return (c[0], c[1], c[2], max(0, min(255, int(a))))


def mix(c1, c2, t):
    return (
        int(c1[0] + (c2[0] - c1[0]) * t),
        int(c1[1] + (c2[1] - c1[1]) * t),
        int(c1[2] + (c2[2] - c1[2]) * t),
        255,
    )


# ---------------------------------------------------------------------------
# fonts (OFL Noto subsets; build_fonts.py)
# ---------------------------------------------------------------------------
FONT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.dirname(
    os.path.abspath(__file__)))), "assets", "fonts")
SERIF = os.path.join(FONT_DIR, "NotoSerifSC-Bold.otf")
SERIF_BLACK = os.path.join(FONT_DIR, "NotoSerifSC-Black.otf")
SANS = os.path.join(FONT_DIR, "NotoSansSC-Regular.otf")
SANS_BOLD = os.path.join(FONT_DIR, "NotoSansSC-Bold.otf")


def font(path, size):
    from PIL import ImageFont
    if os.path.exists(path):
        return ImageFont.truetype(path, size)
    for fb in ("/System/Library/Fonts/Supplemental/Songti.ttc",
               "/System/Library/Fonts/PingFang.ttc"):
        if os.path.exists(fb):
            return ImageFont.truetype(fb, size)
    return ImageFont.load_default()


# ---------------------------------------------------------------------------
# canvas / primitives (supersampled; alpha-safe soft fills)
# ---------------------------------------------------------------------------
class Fig:
    def __init__(self, w: int, h: int, s: int = 4):
        self.W, self.H, self.S = int(w), int(h), int(s)
        self.img = Image.new("RGBA", (self.W * s, self.H * s), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img)

    def _pt(self, p):
        return (p[0] * self.S, p[1] * self.S)

    def _pts(self, pts):
        return [(x * self.S, y * self.S) for x, y in pts]

    def _soft_draw(self, bbox, fn, fill):
        if fill is not None and fill[3] < 255:
            x0, y0, x1, y1 = [int(v) - 2 for v in bbox]
            x1 = int(bbox[2]) + 3
            y1 = int(bbox[3]) + 3
            x0 = max(0, x0); y0 = max(0, y0)
            x1 = min(self.img.size[0], x1); y1 = min(self.img.size[1], y1)
            if x1 <= x0 or y1 <= y0:
                return
            layer = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
            fn(ImageDraw.Draw(layer), -x0, -y0)
            self.img.alpha_composite(layer, (x0, y0))
        else:
            fn(self.d, 0, 0)

    def ellipse(self, cx, cy, rx, ry, fill=None, outline=None, width=1.0):
        box = [(cx - rx) * self.S, (cy - ry) * self.S,
               (cx + rx) * self.S, (cy + ry) * self.S]
        if fill is not None and fill[3] < 255:
            def f(d, ox, oy):
                d.ellipse([box[0] + ox, box[1] + oy, box[2] + ox, box[3] + oy],
                          fill=fill, outline=outline,
                          width=max(1, int(width * self.S)))
            self._soft_draw(box, f, fill)
        elif (fill is None and outline is not None and outline[3] < 255):
            pad = int(width * self.S) + 2
            x0 = max(0, int(box[0]) - pad); y0 = max(0, int(box[1]) - pad)
            x1 = min(self.img.size[0], int(box[2]) + pad)
            y1 = min(self.img.size[1], int(box[3]) + pad)
            if x1 <= x0 or y1 <= y0:
                return
            layer = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
            d.ellipse([box[0] - x0, box[1] - y0, box[2] - x0, box[3] - y0],
                      outline=outline, width=max(1, int(width * self.S)))
            self.img.alpha_composite(layer, (x0, y0))
        else:
            self.d.ellipse(box, fill=fill, outline=outline,
                           width=max(1, int(width * self.S)))

    def circle(self, cx, cy, r, fill=None, outline=None, width=1.0):
        self.ellipse(cx, cy, r, r, fill, outline, width)

    def poly(self, pts, fill=None, outline=None, width=1.0, joint="curve"):
        pp = self._pts(pts)
        if fill is not None and fill[3] < 255:
            xs = [p[0] for p in pp]; ys = [p[1] for p in pp]
            box = (min(xs), min(ys), max(xs), max(ys))

            def f(d, ox, oy):
                q = [(x + ox, y + oy) for x, y in pp]
                d.polygon(q, fill=fill)
                if outline is not None and width > 0:
                    d.line(q + [q[0]], fill=outline,
                           width=max(1, int(width * self.S)), joint=joint)
            self._soft_draw(box, f, fill)
            return
        if fill is not None:
            self.d.polygon(pp, fill=fill)
        if outline is not None and width > 0:
            self.d.line(pp + [pp[0]], fill=outline,
                        width=max(1, int(width * self.S)), joint=joint)

    def _alpha_line(self, pts, fill, width, joint="curve"):
        pp = self._pts(pts)
        xs = [p[0] for p in pp]; ys = [p[1] for p in pp]
        pad = int(max(width, 2) * self.S) + 2
        x0 = max(0, int(min(xs)) - pad); y0 = max(0, int(min(ys)) - pad)
        x1 = min(self.img.size[0], int(max(xs)) + pad)
        y1 = min(self.img.size[1], int(max(ys)) + pad)
        if x1 <= x0 or y1 <= y0:
            return
        layer = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
        d = ImageDraw.Draw(layer)
        d.line([(x - x0, y - y0) for x, y in pp], fill=fill,
               width=max(1, int(width * self.S)), joint=joint)
        self.img.alpha_composite(layer, (x0, y0))

    def line(self, pts, fill, width=1.0, joint="curve"):
        if fill[3] < 255:
            self._alpha_line(pts, fill, width, joint)
            return
        self.d.line(self._pts(pts), fill=fill,
                    width=max(1, int(width * self.S)), joint=joint)

    def rrect(self, x0, y0, x1, y1, r, fill=None, outline=None, width=1.0):
        if fill is not None and fill[3] < 255:
            pad = int(max(width, r) * self.S) + 3
            ax = int(x0 * self.S) - pad; ay = int(y0 * self.S) - pad
            bx = int(x1 * self.S) + pad; by = int(y1 * self.S) + pad
            ax = max(0, ax); ay = max(0, ay)
            bx = min(self.img.size[0], bx); by = min(self.img.size[1], by)
            if bx <= ax or by <= ay:
                return
            layer = Image.new("RGBA", (bx - ax, by - ay), (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
            d.rounded_rectangle([x0 * self.S - ax, y0 * self.S - ay,
                                 x1 * self.S - ax, y1 * self.S - ay],
                                radius=r * self.S, fill=fill, outline=outline,
                                width=max(1, int(width * self.S)))
            self.img.alpha_composite(layer, (ax, ay))
            return
        self.d.rounded_rectangle(
            [x0 * self.S, y0 * self.S, x1 * self.S, y1 * self.S],
            radius=r * self.S, fill=fill, outline=outline,
            width=max(1, int(width * self.S)))

    def arc(self, cx, cy, rx, ry, a0, a1, fill, width=1.0):
        box = [(cx - rx) * self.S, (cy - ry) * self.S,
               (cx + rx) * self.S, (cy + ry) * self.S]
        if fill[3] < 255:
            pad = int(width * self.S) + 2
            x0 = max(0, int(box[0]) - pad); y0 = max(0, int(box[1]) - pad)
            x1 = min(self.img.size[0], int(box[2]) + pad)
            y1 = min(self.img.size[1], int(box[3]) + pad)
            if x1 <= x0 or y1 <= y0:
                return
            layer = Image.new("RGBA", (x1 - x0, y1 - y0), (0, 0, 0, 0))
            d = ImageDraw.Draw(layer)
            d.arc([box[0] - x0, box[1] - y0, box[2] - x0, box[3] - y0],
                  a0, a1, fill=fill, width=max(1, int(width * self.S)))
            self.img.alpha_composite(layer, (x0, y0))
            return
        self.d.arc(box, a0, a1, fill=fill, width=max(1, int(width * self.S)))

    def text(self, xy, s, fnt, fill, anchor="la", stroke=0, stroke_fill=None):
        self.d.text((xy[0] * self.S, xy[1] * self.S), s, font=fnt, fill=fill,
                    anchor=anchor, stroke_width=int(stroke * self.S),
                    stroke_fill=stroke_fill)

    def result(self, w=None, h=None):
        out = self.img
        if w is not None and h is not None and out.size != (w, h):
            out = out.resize((w, h), Image.LANCZOS)
        return out


# ---------------------------------------------------------------------------
# post FX
# ---------------------------------------------------------------------------
def alpha_of(img):
    return img.getchannel("A")


def dilated_outline(img, width_px, color=OUTLINE):
    a = alpha_of(img)
    k = max(3, int(width_px * 2 + 1))
    if k % 2 == 0:
        k += 1
    grown = a.filter(ImageFilter.MaxFilter(k))
    out = Image.new("RGBA", img.size, color)
    out.putalpha(grown)
    return out


def outline_figure(img, width_px, color=OUTLINE):
    base = Image.new("RGBA", img.size, (0, 0, 0, 0))
    base.alpha_composite(dilated_outline(img, width_px, color))
    base.alpha_composite(img)
    return base


def erode_alpha(img, width_px):
    a = alpha_of(img)
    k = int(width_px * 2 + 1)
    return a.filter(ImageFilter.MinFilter(k))


def shade_vertical(img, top=1.05, bottom=0.86, x_bias=0.0):
    arr = np.asarray(img).astype(np.float32)
    h, w = arr.shape[:2]
    yy = np.linspace(0.0, 1.0, h)[:, None]
    xx = np.linspace(0.0, 1.0, w)[None, :]
    g = top + (bottom - top) * (yy + (xx - 0.5) * x_bias)
    arr[..., :3] *= g[..., None]
    arr[..., :3] = np.clip(arr[..., :3], 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def rim_light(img, color, strength=0.6, width_px=4, w_left=0.6, w_top=0.5,
              inset=2):
    a = np.asarray(erode_alpha(img, inset)).astype(np.float32) / 255.0
    er = np.asarray(erode_alpha(img, inset + width_px)).astype(np.float32) / 255.0
    edge = np.clip(a - er, 0, 1)
    h, w = edge.shape
    yy = np.linspace(0.0, 1.0, h)[:, None]
    xx = np.linspace(0.0, 1.0, w)[None, :]
    mask = edge * np.clip(0.08 + w_top * (1.0 - yy) + w_left * (1.0 - xx), 0, 1) * strength
    ov = Image.new("RGBA", img.size, color)
    ov.putalpha(Image.fromarray((mask * 255).astype(np.uint8), "L"))
    out = img.copy()
    out.alpha_composite(ov)
    return out


def grain(img, amount=4, seed=7):
    rng = np.random.default_rng(seed)
    arr = np.asarray(img).astype(np.int16)
    h, w = arr.shape[:2]
    n = rng.normal(0, amount, (h, w, 1))
    arr[..., :3] = np.clip(arr[..., :3] + n, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def finish(img, outline=4, top=1.04, bottom=0.88, x_bias=0.0, rims=None,
           grain_amt=3, outline_color=OUTLINE):
    out = outline_figure(img, outline, outline_color)
    out = shade_vertical(out, top, bottom, x_bias)
    for color, strength, width, wl, wt in (rims or []):
        out = rim_light(out, color, strength, width, wl, wt, inset=outline + 2)
    if grain_amt:
        out = grain(out, grain_amt)
    return out


def glow_layer(size, blobs, blur=18):
    w, h = size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for cx, cy, r, c, a in blobs:
        d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=rgba(c, a))
    return layer.filter(ImageFilter.GaussianBlur(blur))


def paste_glow(base: Image.Image, blobs, blur=18):
    out = base.copy()
    out.alpha_composite(glow_layer(base.size, blobs, blur))
    return out


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    return path


def bez(p0, p1, p2, n=12):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t ** 2 * p2[0],
             (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t ** 2 * p2[1])
            for t in [i / (n - 1) for i in range(n)]]


def wobble_outline(pts, amp=1.0, seed=1, closed=False):
    """Slightly irregular hand-cut edge (paper-cut feel)."""
    rng = random.Random(seed)
    n = len(pts)
    out = []
    for i, (x, y) in enumerate(pts):
        out.append((x + rng.uniform(-amp, amp), y + rng.uniform(-amp, amp)))
    return out


def stone_poly(fig, pts, fill=STONE, hi=None, lo=None, seed=1):
    """Flagstone with warm top-left bevel and dark lower edge."""
    fig.poly(pts, fill=fill)
    n = len(pts)
    if hi is not None:
        fig.line(pts[: max(3, n // 2 - 1)], fill=hi, width=1.6)
    if lo is not None:
        fig.line([pts[-1], pts[0]], fill=lo, width=1.2)


def save_shadow(path, w, h, rx_frac=0.42, ry_frac=0.16, a=64):
    fig = Fig(w, h, s=2)
    fig.ellipse(w / 2, h / 2, w * rx_frac, h * ry_frac, fill=(12, 20, 18, a))
    img = fig.result(w, h)
    img = img.filter(ImageFilter.GaussianBlur(max(2, w / 48)))
    return save(img, path)
